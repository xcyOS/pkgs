#!/bin/sh
# gpu-drm.sh [SECONDS] [LABEL]
# GPU (amdgpu) load and who causes it, without root:
#  - per-process GPU engine time (gfx/compute/dma) from DRM fdinfo deltas,
#    i.e. which client keeps the GPU busy, plus per-client VRAM/GTT
#  - gpu_busy_percent sampled at 10 Hz (avg/p50/p95), sclk/mclk DPM residency
#  - amdgpu interrupt rate (vblank + page flip + fence irqs), board power, temp
#  - output modes / VRR as the compositor reports them
# True flip/vblank frame rate needs tracefs (root): see root-collect.sh.
# Output: out/gpu-<label>.txt. Read-only.
. "$(dirname "$0")/lib.sh"
SECS=${1:-15}; LABEL=${2:-$(date +%H%M%S)}
OUT="$OUT_DIR/gpu-$LABEL.txt"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
D=$(for c in /sys/class/drm/card[0-9]; do [ "$(basename "$(readlink -f $c/device/driver)")" = amdgpu ] && echo "$c/device" && break; done)
[ -n "$D" ] || { echo "no amdgpu card" >&2; exit 1; }
HW=$(ls -d "$D"/hwmon/hwmon* | head -1)

fdi() { # pid client_id engine ns  (+ vram/gtt KiB lines); dedupe on client id per pid
  for f in /proc/[0-9]*/fdinfo/*; do
    case $(readlink "${f%/fdinfo/*}/fd/${f##*/}" 2>/dev/null) in /dev/dri/*) ;; *) continue;; esac
    p=${f#/proc/}; p=${p%%/*}
    gawk -v pid="$p" '$1=="drm-client-id:"{c=$2} $1~/^drm-engine-/{e=$1; sub(/drm-engine-/,"",e); sub(/:$/,"",e); E[e]=$2}
      $1=="drm-memory-vram:"{v=$2} $1=="drm-memory-gtt:"{g=$2}
      END { if (c=="") exit; for (e in E) print pid, c, e, E[e]; print pid, c, "vramKiB", v+0; print pid, c, "gttKiB", g+0 }' "$f" 2>/dev/null
  done | sort -u
}
irq() { gawk '/amdgpu/ { for (i=2;i<=NF;i++) if ($i ~ /^[0-9]+$/) s+=$i; else break } END { print s+0 }' /proc/interrupts; }

fdi > "$TMP/f0"; i0=$(irq); t0=$(now_ns)
n=$((SECS*10)); k=0
while [ "$k" -lt "$n" ]; do
  printf '%s %s %s %s\n' "$(cat $D/gpu_busy_percent)" "$(cat $D/mem_busy_percent 2>/dev/null || echo -)" \
    "$(grep -n '\*' $D/pp_dpm_sclk | cut -d: -f1)" "$(grep -n '\*' $D/pp_dpm_mclk | cut -d: -f1)" >> "$TMP/busy"
  [ $((k % 10)) -eq 0 ] && printf '%s %s\n' "$(cat $HW/power1_average 2>/dev/null || cat $HW/power1_input 2>/dev/null)" "$(cat $HW/temp1_input)" >> "$TMP/pw"
  sleep 0.1; k=$((k+1))
done
fdi > "$TMP/f1"; i1=$(irq); t1=$(now_ns)
dt=$(gawk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.3f",(b-a)/1e9}')

{
  echo "# gpu-drm $LABEL: ${dt}s on $(hostname) at $(date -u +%FT%TZ), card $(basename "$(readlink -f $D)")"
  say "load"
  sort -n "$TMP/busy" | gawk '{ a[NR]=$1; s+=$1; m+=$2 } END { printf "gpu_busy: avg=%.1f%% p50=%d%% p95=%d%% max=%d%%   mem_busy avg=%.1f%%\n", s/NR, a[int(NR*0.5)+1], a[int(NR*0.95)], a[NR], m/NR }'
  printf 'sclk level residency (0=300MHz .. 7=max): '; cut -d' ' -f3 "$TMP/busy" | sort | uniq -c | gawk -v n="$(wc -l < $TMP/busy)" '{ printf "L%d=%.0f%% ", $2-1, 100*$1/n }'; echo
  printf 'mclk level residency: '; cut -d' ' -f4 "$TMP/busy" | sort | uniq -c | gawk -v n="$(wc -l < $TMP/busy)" '{ printf "L%d=%.0f%% ", $2-1, 100*$1/n }'; echo
  gawk '{ p+=$1; t+=$2 } END { printf "board power avg=%.1f W   temp avg=%.1f C\n", p/NR/1e6, t/NR/1000 }' "$TMP/pw"
  echo "fan: $(cat $HW/fan1_input 2>/dev/null) rpm   power cap: $(( $(cat $HW/power1_cap)/1000000 )) W"
  echo "amdgpu irq/s: $(gawk -v a="$i0" -v b="$i1" -v d="$dt" 'BEGIN{printf "%.0f",(b-a)/d}')   (idle desktop at 75 Hz should be ~0-150)"
  echo "dpm: force_level=$(cat $D/power_dpm_force_performance_level) state=$(cat $D/power_dpm_state) profile=$(grep '\*' $D/pp_power_profile_mode | gawk '{print $2}')"
  echo "pcie: $(cat $D/current_link_speed) x$(cat $D/current_link_width)  (max $(cat $D/max_link_speed) x$(cat $D/max_link_width))"
  say "per-process GPU engine time (% of one engine over the window) and memory"
  gawk -v dt="$dt" 'NR==FNR { a[$1" "$2" "$3]=$4; next }
    { k=$1" "$2" "$3; if ($3 ~ /KiB$/) { M[$1" "$3]+=$4; next } if (k in a) { E[$1" "$3]+=($4-a[k]) } }
    END { for (k in E) { split(k,x," "); if (E[k]>0) U[x[1]]=U[x[1]] sprintf(" %s=%.1f%%", x[2], 100*E[k]/dt/1e9); T[x[1]]+=E[k] }
      for (k in M) { split(k,x," "); P[x[1]]=1 }
      for (p in P) { c=""; getline c < ("/proc/"p"/comm"); close("/proc/"p"/comm")
        printf "%012.0f %-7s %-20s vram=%5.0fMB gtt=%5.0fMB %s\n", T[p], p, c, M[p" vramKiB"]/1024, M[p" gttKiB"]/1024, U[p] } }' "$TMP/f0" "$TMP/f1" |
    sort -nr | cut -d' ' -f2- | head -20
  say "outputs (compositor view)"
  command -v syndr >/dev/null && syndr msg outputs 2>&1 | head -20
  say "DRM connectors"
  for c in /sys/class/drm/card*-*; do [ "$(cat $c/status 2>/dev/null)" = connected ] && echo "${c##*/}: $(head -1 $c/modes) dpms=$(cat $c/dpms)"; done
} > "$OUT"
echo "gpu-drm: $OUT"
