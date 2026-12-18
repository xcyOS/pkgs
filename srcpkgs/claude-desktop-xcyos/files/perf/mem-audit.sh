#!/bin/sh
# mem-audit.sh [LABEL]
# Real memory cost per process: PSS (fair share), USS (private = what you get
# back by killing it), swap PSS, from /proc/PID/smaps_rollup. Groups processes
# by app (steam, claude-desktop, ...). Then ranks shared libraries / mapped
# files by total PSS across processes, and accounts system memory: meminfo
# kernel side, zram compression, GPU VRAM/GTT. Non-root sees only your own
# processes; run via root-collect.sh for the root daemons.
# Output: out/mem-<label>.txt. Read-only.
. "$(dirname "$0")/lib.sh"
LABEL=${1:-$(date +%H%M%S)}
OUT="$OUT_DIR/mem-$LABEL.txt"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# pid uid pss uss rss swappss pss_anon pss_file pss_shmem comm
for p in /proc/[0-9]*; do
  [ -r "$p/smaps_rollup" ] || continue
  gawk -v pid="${p#/proc/}" -v comm="$(tr ' ' _ < "$p/comm" 2>/dev/null)" -v uid="$(stat -c %u "$p" 2>/dev/null)" '
    $1=="Rss:" { rss=$2 } $1=="Pss:" { pss=$2 } $1=="Pss_Anon:" { pa=$2 } $1=="Pss_File:" { pf=$2 }
    $1=="Pss_Shmem:" { ps=$2 } $1=="Private_Clean:" { u+=$2 } $1=="Private_Dirty:" { u+=$2 } $1=="SwapPss:" { sw=$2 }
    END { if (rss>0) print pid, uid, pss+0, u+0, rss+0, sw+0, pa+0, pf+0, ps+0, comm }' "$p/smaps_rollup" 2>/dev/null
done > "$TMP/procs"

app_of() { gawk '{ c=$10
  if (c ~ /^steam|^steamwebhelper|^reaper|^pressure-vessel|^srt-/) a="Steam"
  else if (c ~ /^claude-desktop|^chrome_crashpad|^Claude/) a="Claude Desktop"
  else if (c ~ /^claude$/) a="claude (CLI)"
  else if (c ~ /^(syndr|yarrod|xcy|xcy-|yarro|xwayland|Xwayland)/) a="xcyOS desktop: " c
  else a=c
  print a "\t" $0 }'; }

{
  echo "# mem-audit $LABEL on $(hostname) at $(date -u +%FT%TZ)$(is_root && echo ' (root: all processes)' || echo ' (user: own processes only)')"
  say "meminfo (MB)"
  gawk '{ v[$1]=$2 } END { for (k in v) m[k]=v[k]/1024
    printf "total=%.0f  used(total-avail)=%.0f  available=%.0f  free=%.0f\n", m["MemTotal:"], m["MemTotal:"]-m["MemAvailable:"], m["MemAvailable:"], m["MemFree:"]
    printf "page cache=%.0f  shmem/tmpfs=%.0f  anon=%.0f  mlocked=%.0f\n", m["Cached:"], m["Shmem:"], m["AnonPages:"], m["Mlocked:"]
    printf "kernel: slab_unrecl=%.0f slab_recl=%.0f kstack=%.0f pagetables=%.0f vmalloc=%.0f percpu=%.0f\n", m["SUnreclaim:"], m["SReclaimable:"], m["KernelStack:"], m["PageTables:"], m["VmallocUsed:"], m["Percpu:"]
    printf "swap used=%.0f of %.0f  AnonHugePages=%.0f  dirty=%.0f writeback=%.0f\n", m["SwapTotal:"]-m["SwapFree:"], m["SwapTotal:"], m["AnonHugePages:"], m["Dirty:"], m["Writeback:"] }' /proc/meminfo
  say "tmpfs usage"; df -m -t tmpfs -t devtmpfs 2>/dev/null | gawk 'NR==1||$3>0'
  say "zram"
  for z in /sys/block/zram*; do [ -e "$z/mm_stat" ] || continue
    printf '%s alg=%s disksize=%sMB ' "${z##*/}" "$(sed 's/.*\[\(.*\)\].*/\1/' $z/comp_algorithm)" "$(( $(cat $z/disksize)/1048576 ))"
    gawk '{ printf "orig=%.1fMB compr=%.1fMB mem_used=%.1fMB ratio=%.2f same_pages=%d\n", $1/1048576, $2/1048576, $3/1048576, ($2?$1/$2:0), $6 }' $z/mm_stat; done
  echo "swappiness=$(cat /proc/sys/vm/swappiness) page-cluster=$(cat /proc/sys/vm/page-cluster) vfs_cache_pressure=$(cat /proc/sys/vm/vfs_cache_pressure) min_free_kbytes=$(cat /proc/sys/vm/min_free_kbytes)"
  echo "watermark_scale_factor=$(cat /proc/sys/vm/watermark_scale_factor) dirty_ratio=$(cat /proc/sys/vm/dirty_ratio) dirty_bg=$(cat /proc/sys/vm/dirty_background_ratio) mglru=$(cat /sys/kernel/mm/lru_gen/enabled 2>/dev/null)"
  say "GPU memory (amdgpu)"
  for d in /sys/class/drm/card[0-9]/device; do [ -r "$d/mem_info_vram_used" ] || continue
    printf '%s: vram %d/%d MB  gtt %d/%d MB  vis_vram %d MB\n' "$(basename $(readlink -f $d))" \
      $(( $(cat $d/mem_info_vram_used)/1048576 )) $(( $(cat $d/mem_info_vram_total)/1048576 )) \
      $(( $(cat $d/mem_info_gtt_used)/1048576 )) $(( $(cat $d/mem_info_gtt_total)/1048576 )) $(( $(cat $d/mem_info_vis_vram_used)/1048576 )); done
  say "by app (MB): PSS = fair share incl. shared libs, USS = freed if killed"
  printf "%-34s %5s %8s %8s %8s\n" app procs PSS USS swapPSS
  app_of < "$TMP/procs" | gawk -F'\t' '{ split($2,f," "); P[$1]+=f[3]; U[$1]+=f[4]; S[$1]+=f[6]; N[$1]++ }
    END { for (a in P) printf "%010.0f %-34s %5d %8.1f %8.1f %8.1f\n", P[a], substr(a,1,34), N[a], P[a]/1024, U[a]/1024, S[a]/1024 }' | sort -r | cut -c12- | head -30
  echo "total PSS of listed processes: $(gawk '{s+=$3} END{printf "%.0f MB", s/1024}' "$TMP/procs")"
  say "top processes (MB)"
  printf '%-7s %-22s %8s %8s %8s %8s %8s\n' pid comm PSS USS anon file shmem
  sort -k3 -nr "$TMP/procs" | head -30 | gawk '{ printf "%-7d %-22s %8.1f %8.1f %8.1f %8.1f %8.1f\n", $1, substr($10,1,22), $3/1024, $4/1024, $7/1024, $8/1024, $9/1024 }'
  say "mapped files ranked by total PSS across processes (libs, fonts, icon caches, memfd)"
  for p in $(sort -k3 -nr "$TMP/procs" | head -60 | cut -d' ' -f1); do
    [ -r /proc/$p/smaps ] && gawk -v pid="$p" '
      /^[0-9a-f]+-[0-9a-f]+ / { f=($6==""?"[anon]":$6); for(i=7;i<=NF;i++) f=f" "$i; next }
      $1=="Pss:" { P[f]+=$2 } $1=="Rss:" { R[f]+=$2 }
      END { for (f in P) if (P[f]>0) print P[f], R[f], pid, f }' /proc/$p/smaps 2>/dev/null
  done | gawk '$4!~/^\[/ || $4~/^\[anon:/ { P[$4]+=$1; R[$4]+=$2; N[$4]++ } END { for (f in P) printf "%8.1f MB pss %8.1f MB rss %3d procs  %s\n", P[f]/1024, R[f]/1024, N[f], f }' |
    sort -nr | head -35
} > "$OUT"
echo "mem-audit: $OUT"
