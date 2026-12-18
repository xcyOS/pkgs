#!/bin/sh
# leak-watch.sh [MINUTES] [STEP_S] [LABEL]
# Leak detector: samples every readable process's PSS / anon PSS / fd count /
# thread count every STEP seconds for MINUTES, then fits a least-squares line
# per process and ranks by growth (MB/hour) with R^2 (1.0 = steady, monotonic
# growth = leak-like; low R^2 = normal churn). Also tracks system-wide slab,
# GPU VRAM/GTT and shmem so kernel-side or GPU-side leaks show up too.
# Output: out/leak-<label>.txt + out/leak-<label>.tsv. Read-only.
. "$(dirname "$0")/lib.sh"
MIN=${1:-10}; STEP=${2:-20}; LABEL=${3:-$(date +%H%M%S)}
TSV="$OUT_DIR/leak-$LABEL.tsv"; OUT="$OUT_DIR/leak-$LABEL.txt"
N=$(( MIN*60/STEP )); t0=$(date +%s)
echo "# t	pid	comm	pss_kb	pss_anon_kb	fds	threads" > "$TSV"
i=0
while [ "$i" -le "$N" ]; do
  t=$(( $(date +%s) - t0 ))
  for p in /proc/[0-9]*; do
    [ -r "$p/smaps_rollup" ] || continue
    pid=${p#/proc/}
    set -- $(gawk '$1=="Pss:"{a=$2} $1=="Pss_Anon:"{b=$2} END{print a+0, b+0}' "$p/smaps_rollup" 2>/dev/null)
    [ "${1:-0}" -gt 0 ] || continue
    fds=$(ls "$p/fd" 2>/dev/null | wc -l); thr=$(ls "$p/task" 2>/dev/null | wc -l)
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$t" "$pid" "$(tr ' \t' __ < $p/comm 2>/dev/null)" "$1" "$2" "$fds" "$thr"
  done >> "$TSV"
  # system-wide pseudo processes (pid 0)
  gawk -v t="$t" '$1=="SUnreclaim:"{s=$2} $1=="Shmem:"{h=$2} $1=="PageTables:"{pt=$2}
    END { printf "%s\t0\t[kernel-slab_unrecl]\t%d\t%d\t0\t0\n%s\t0\t[shmem]\t%d\t%d\t0\t0\n%s\t0\t[pagetables]\t%d\t%d\t0\t0\n", t,s,s,t,h,h,t,pt,pt }' /proc/meminfo >> "$TSV"
  for d in /sys/class/drm/card[0-9]/device; do [ -r "$d/mem_info_vram_used" ] &&
    printf '%s\t0\t[gpu-vram]\t%s\t0\t0\t0\n%s\t0\t[gpu-gtt]\t%s\t0\t0\t0\n' "$t" $(( $(cat $d/mem_info_vram_used)/1024 )) "$t" $(( $(cat $d/mem_info_gtt_used)/1024 )) >> "$TSV"; done
  i=$((i+1)); [ "$i" -le "$N" ] && sleep "$STEP"
done

{
  echo "# leak-watch $LABEL: $MIN min, every ${STEP}s, $(hostname), ended $(date -u +%FT%TZ)"
  echo "# slope by least squares over all samples; only processes alive in >=80% of samples"
  printf '%-7s %-22s %9s %9s %10s %6s %8s %8s\n' pid comm start_MB end_MB MB/hour R2 dfds dthreads
  gawk -F'\t' -v need="$N" 'NR>1 { k=$2" "$3; n[k]++; x=$1; y=$4/1024
      sx[k]+=x; sy[k]+=y; sxx[k]+=x*x; sxy[k]+=x*y; syy[k]+=y*y
      if (!(k in f)) { f[k]=y; ff[k]=$6; ft[k]=$7 } l[k]=y; lf[k]=$6; lt[k]=$7 }
    END { for (k in n) { if (n[k] < 0.8*(need+1) || n[k]<3) continue
        d=n[k]*sxx[k]-sx[k]^2; if (d==0) continue
        b=(n[k]*sxy[k]-sx[k]*sy[k])/d; vy=n[k]*syy[k]-sy[k]^2
        r2=(vy>0)? ((n[k]*sxy[k]-sx[k]*sy[k])^2)/(d*vy) : 0
        split(k,a," "); printf "%09.3f %-7s %-22s %9.1f %9.1f %10.2f %6.2f %8d %8d\n", b*3600+1000, a[1], substr(a[2],1,22), f[k], l[k], b*3600, r2, lf[k]-ff[k], lt[k]-ft[k] } }' "$TSV" |
    sort -nr | cut -d' ' -f2- | head -30
  echo
  echo "verdict hints: >5 MB/hour with R2>0.8 = sustained growth worth a longer run;"
  echo "fd or thread counts that only rise = handle leak."
} > "$OUT"
echo "leak-watch: $OUT"
