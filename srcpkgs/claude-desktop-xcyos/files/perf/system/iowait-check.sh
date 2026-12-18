#!/bin/sh
# iowait-check.sh: read-only look at why I/O pressure is ~70% while the disk is idle.
# Run in kitty:  sh ~/xcyos-diag/iowait-check.sh   (asks for your sudo password once)
OUT="${OUT_DIR:-$HOME/xcyos-diag}/iowait-check.txt"
sudo sh -c '
echo "== $(date -u +%FT%TZ)"
echo "== pressure"; cat /proc/pressure/io /proc/pressure/memory /proc/pressure/cpu
echo "== procs_blocked"; grep -E "procs_(blocked|running)" /proc/stat
for i in 1 2 3 4 5 6 7 8 9 10; do
  for t in /proc/[0-9]*/task/[0-9]*; do
    s=$(cut -d")" -f2 "$t/stat" 2>/dev/null | cut -d" " -f2)
    [ "$s" = D ] || continue
    echo "-- sample $i  $t  $(cat $t/comm)  wchan=$(cat $t/wchan)"
    cat "$t/stack" 2>/dev/null | head -20
  done
  sleep 0.3
done
echo "== dmesg (errors/warnings + last 60)"
dmesg --level=err,warn 2>/dev/null | tail -40
dmesg 2>/dev/null | tail -60
echo "== btrfs"
btrfs filesystem usage / 2>/dev/null | head -12
cat /sys/fs/btrfs/*/bg_reclaim_threshold 2>/dev/null
grep -H . /sys/fs/btrfs/*/discard/* 2>/dev/null | head -20
' > "$OUT" 2>&1
echo "iowait-check: done -> $OUT"
