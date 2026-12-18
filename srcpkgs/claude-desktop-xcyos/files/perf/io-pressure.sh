#!/bin/sh
# io-pressure.sh [SECONDS] [LABEL]
# Explains I/O pressure: PSI io/mem/cpu, per-disk throughput/IOPS/await/util
# from /proc/diskstats, per-process read/write bytes from /proc/PID/io, and a
# 4 Hz sampler of uninterruptible (D-state) tasks with their wchan, so you can
# tell real disk I/O from tasks that only *count* as iowait (GPU fence waits,
# btrfs metadata, writeback). Kernel stacks of D tasks need root (run as root
# via root-collect.sh for those). Output: out/io-<label>.txt. Read-only.
. "$(dirname "$0")/lib.sh"
SECS=${1:-20}; LABEL=${2:-$(date +%H%M%S)}
OUT="$OUT_DIR/io-$LABEL.txt"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

pio() { # pid read_bytes write_bytes cancelled syscr syscw (procs we may read)
  gawk 'BEGINFILE { if (ERRNO != "") nextfile; split(FILENAME,p,"/") }
        $1=="read_bytes:" { r=$2 } $1=="write_bytes:" { w=$2 } $1=="cancelled_write_bytes:" { c=$2 }
        $1=="syscr:" { sr=$2 } $1=="syscw:" { sw=$2 }
        ENDFILE { print p[3], r+0, w+0, c+0, sr+0, sw+0 }' /proc/[0-9]*/io 2>/dev/null; }

cat /proc/diskstats > "$TMP/d0"; pio > "$TMP/p0"; t0=$(now_ns)
for f in io memory cpu; do sed "s/^/$f /" /proc/pressure/$f; done > "$TMP/psi0"
# D-state sampler
n=$((SECS*4)); k=0
while [ "$k" -lt "$n" ]; do
  gawk 'BEGINFILE { if (ERRNO != "") nextfile; split(FILENAME,p,"/") }
        { s=$0; r=0; for (i=length(s);i>0;i--) if (substr(s,i,1)==")") { r=i; break }
          split(substr(s,r+2),f," "); if (f[1]=="D") { c=substr(s,index(s,"(")+1,r-index(s,"(")-1); gsub(/[0-9]+/,"N",c); print p[3], p[5], c } }' \
       /proc/[0-9]*/task/[0-9]*/stat 2>/dev/null | while read -r tg td c; do
         printf '%s %s %s\n' "$c" "$(cat /proc/$tg/task/$td/wchan 2>/dev/null || echo ?)" "$td"; done >> "$TMP/dstate"
  echo "tick" >> "$TMP/ticks"
  sleep 0.25; k=$((k+1))
done
cat /proc/diskstats > "$TMP/d1"; pio > "$TMP/p1"; t1=$(now_ns)
dt=$(gawk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.3f",(b-a)/1e9}')

{
  echo "# io-pressure $LABEL: ${dt}s on $(hostname) at $(date -u +%FT%TZ)$(is_root && echo ' (root)')"
  say "PSI at start / end (some = >=1 task stalled, full = all non-idle tasks stalled)"
  cat "$TMP/psi0"; for f in io memory cpu; do sed "s/^/$f /" /proc/pressure/$f; done
  say "disks (whole devices with traffic)"
  gawk -v dt="$dt" 'NR==FNR { a[$3]=$0; next } ($3 in a) && $3 !~ /[0-9]p[0-9]+$|^loop|^ram|^(sd|vd|hd)[a-z]+[0-9]+$/ {
      split(a[$3],o," "); rd=$4-o[4]; wr=$8-o[8]; rs=$6-o[6]; ws=$10-o[10]; rt=$7-o[7]; wt=$11-o[11]; busy=$13-o[13]
      if (rd+wr==0) next
      printf "%-9s r=%6.1f/s %7.2f MB/s  w=%6.1f/s %7.2f MB/s  r_await=%.2fms w_await=%.2fms util=%.1f%% inflight=%d\n",
        $3, rd/dt, rs*512/dt/1e6, wr/dt, ws*512/dt/1e6, rd?rt/rd:0, wr?wt/wr:0, busy/dt/10, $12 }' "$TMP/d0" "$TMP/d1"
  say "per process I/O, bytes that hit the block layer (readable processes only)"
  gawk -v dt="$dt" 'NR==FNR { r[$1]=$2; w[$1]=$3; cr[$1]=$5; cw[$1]=$6; next } ($1 in r) {
      dr=$2-r[$1]; dw=$3-w[$1]; sr=$5-cr[$1]; sw=$6-cw[$1]
      if (dr+dw>0 || sr+sw > 50*dt) { c=""; getline c < ("/proc/"$1"/comm"); close("/proc/"$1"/comm")
        printf "%012.0f %-7d %-20s read=%8.1f KB/s write=%8.1f KB/s  syscr/s=%6.0f syscw/s=%6.0f\n", dr+dw+(sr+sw)*1000, $1, c, dr/dt/1024, dw/dt/1024, sr/dt, sw/dt } }' \
    "$TMP/p0" "$TMP/p1" | sort -nr | cut -d" " -f2- | head -25
  T=$(wc -l < "$TMP/ticks")
  say "D-state tasks: average count per sample = $(gawk -v t="$T" 'END{printf "%.2f", NR/t}' "$TMP/dstate" 2>/dev/null) over $T samples"
  echo "(load average counts these; PSI io counts the ones sleeping in io_schedule)"
  echo "share  thread(digits->N)               wchan"
  gawk -v t="$T" '{ k=$1" "$2; c[k]++ } END { for (k in c) { split(k,a," "); printf "%5.0f%%  %-30s %s\n", 100*c[k]/t, a[1], a[2] } }' "$TMP/dstate" | sort -nr | head -20
  say "loadavg / blocked"; cat /proc/loadavg; grep -E 'procs_(running|blocked)' /proc/stat
} > "$OUT"
echo "io-pressure: $OUT"
