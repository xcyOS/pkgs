#!/bin/sh
# root-collect.sh: the root-only half of the deep diagnosis. Read-only: it
# changes no setting; it only turns kernel trace events on for ~6 s and
# restores the previous tracing state afterwards.
# Run as your user in a terminal:   sh ~/xcyos-diag/deep/root-collect.sh
# (asks for your sudo password once). Output: ~/xcyos-diag/deep/out/root-<time>.txt
#  1 D-state task kernel stacks (why I/O pressure is high on an idle disk)
#  2 tracefs, 6 s: vblank/page-flip rate per CRTC (real frame rate), wakeups
#    by waker and wakee, IRQ counts, workqueue functions executed, D-sleeps
#  3 DRM/amdgpu debugfs: pm info, clients, fences, display state
#  4 dmesg: boot-time gaps, firmware loads, errors
#  5 runit service uptimes, pm_qos holders, btrfs qgroups/balance/scrub
#  6 mem-audit.sh again as root (all processes, incl. root daemons)
set -u
[ "$(id -u)" -eq 0 ] && { echo "run as your user (it calls sudo itself)" >&2; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
TS=$(date +%Y%m%dT%H%M%S)
O=${OUT_DIR:-$HERE/out}
OUT="$O/root-$TS.txt"; mkdir -p "$O"
sudo -v || { echo "sudo failed: nothing collected"; exit 1; }
sudo env HERE="$HERE" O="$O" OUT="$OUT" OWNER="$(id -u):$(id -g)" HOME="$HOME" sh -s <<'ROOT'
set -u
say(){ printf '\n== %s\n' "$*"; }
exec > "$OUT" 2>&1
echo "# root-collect on $(hostname) at $(date -u +%FT%TZ), up $(cut -d' ' -f1 /proc/uptime)s"

say "1. D-state tasks: kernel stacks, 20 samples x 0.25 s"
i=0; while [ $i -lt 20 ]; do
  for t in /proc/[0-9]*/task/[0-9]*; do
    s=$(sed 's/.*) //' "$t/stat" 2>/dev/null | cut -d' ' -f1); [ "$s" = D ] || continue
    printf -- '-- %s %s wchan=%s\n' "$(cat $t/comm 2>/dev/null)" "${t#/proc/}" "$(cat $t/wchan 2>/dev/null)"
    head -12 "$t/stack" 2>/dev/null | sed 's/^/   /'
  done; sleep 0.25; i=$((i+1)); done > /tmp/.rc-d.$$
echo "distinct stacks, by how often seen:"
gawk '/^-- /{ if (k!="") c[k]++; split($2,a,"/"); n=$2; gsub(/[0-9]+/,"N",n); k=n" |"; next } { k=k" "$2 } END { if (k!="") c[k]++; for (x in c) printf "%4d  %s\n", c[x], x }' /tmp/.rc-d.$$ | sort -nr | head -15 | fold -w 220
echo "tasks in ANY state whose wchan is an I/O wait (procs_blocked/PSI io count these, incl. TASK_IDLE ones shown as I):"
for t in /proc/[0-9]*/task/[0-9]*; do w=$(cat $t/wchan 2>/dev/null); case $w in *io_schedule*|*bit_wait_io*|*folio_wait*|*wait_on_page*|*blk_*|*_io|*io_*|*btrfs*|*wait_for_completion_io*) echo "   $(cat $t/comm) ${t#/proc/} state=$(sed "s/.*) //" $t/stat | cut -d" " -f1) wchan=$w"; head -6 $t/stack | sed "s/^/      /";; esac; done | head -60
echo "procs_blocked now: $(grep procs_blocked /proc/stat)"
echo "raw first 60 lines:"; head -60 /tmp/.rc-d.$$; rm -f /tmp/.rc-d.$$

say "2. tracefs 6 s sample"
T=/sys/kernel/tracing; [ -e $T/trace ] || mount -t tracefs nodev $T 2>/dev/null
if [ -w $T/trace ]; then
  OLDON=$(cat $T/tracing_on); OLDBUF=$(grep -o "[0-9][0-9]*" $T/buffer_size_kb | tail -1)
  echo 0 > $T/tracing_on; echo > $T/trace; echo 32768 > $T/buffer_size_kb
  EV="sched/sched_wakeup sched/sched_switch irq/irq_handler_entry workqueue/workqueue_execute_start drm/drm_vblank_event amdgpu/amdgpu_cs_ioctl dma_fence/dma_fence_signaled"
  for e in $EV; do [ -e $T/events/$e/enable ] && echo 1 > $T/events/$e/enable; done
  echo 1 > $T/tracing_on; sleep 6; echo 0 > $T/tracing_on
  for e in $EV; do [ -e $T/events/$e/enable ] && echo 0 > $T/events/$e/enable; done
  cp $T/trace /tmp/.rc-t.$$; echo > $T/trace; echo "$OLDBUF" > $T/buffer_size_kb; echo "$OLDON" > $T/tracing_on
  echo "lost events: $(grep -c 'LOST' /tmp/.rc-t.$$)"
  echo "-- vblank events per crtc per second (= real refresh being delivered to the compositor)"
  grep drm_vblank_event: /tmp/.rc-t.$$ | grep -o 'crtc=[0-9]*' | sort | uniq -c | gawk '{printf "   %s %.1f/s\n", $2, $1/6}'
  echo "-- amdgpu command submissions per second by process (GPU frames/jobs submitted)"
  grep amdgpu_cs_ioctl: /tmp/.rc-t.$$ | gawk '{ print $1 }' | sed 's/-[0-9]*$//' | sort | uniq -c | sort -nr | head -10 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $2}'
  echo "-- fences signaled per second by timeline"
  grep dma_fence_signaled: /tmp/.rc-t.$$ | grep -o 'timeline=[^ ]*' | sort | uniq -c | sort -nr | head -8 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $2}'
  echo "-- wakeups per second: who gets woken (wakee comm)"
  grep sched_wakeup: /tmp/.rc-t.$$ | grep -o 'comm=[^ ]*' | sed 's/[0-9]*$//' | sort | uniq -c | sort -nr | head -20 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $2}'
  echo "-- wakeups per second: who wakes them (waker task -> wakee)"
  grep sched_wakeup: /tmp/.rc-t.$$ | gawk '{ w=$1; sub(/-[0-9]+$/,"",w); match($0,/comm=[^ ]*/); e=substr($0,RSTART+5,RLENGTH-5); gsub(/[0-9]+$/,"",e); c[w" -> "e]++ } END { for (k in c) printf "%d %s\n", c[k], k }' | sort -nr | head -25 | gawk '{c=$1; $1=""; printf "   %7.1f/s %s\n", c/6, $0}'
  echo "-- IRQs per second"
  grep irq_handler_entry: /tmp/.rc-t.$$ | grep -o 'name=[^ ]*' | sort | uniq -c | sort -nr | head -10 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $2}'
  echo "-- workqueue functions executed per second"
  grep workqueue_execute_start: /tmp/.rc-t.$$ | grep -o 'function [^ ]*' | sort | uniq -c | sort -nr | head -20 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $3}'
  echo "-- context switches per second by previous task (sched_switch)"
  grep sched_switch: /tmp/.rc-t.$$ | grep -o 'prev_comm=[^ ]*' | sed 's/[0-9]*$//' | sort | uniq -c | sort -nr | head -15 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $2}'
  echo "-- tasks switching out in D state (uninterruptible), by comm"
  grep sched_switch: /tmp/.rc-t.$$ | grep 'prev_state=D' | grep -o 'prev_comm=[^ ]*' | sed 's/[0-9]*$//' | sort | uniq -c | sort -nr | head -10 | gawk '{printf "   %7.1f/s  %s\n", $1/6, $2}'
  rm -f /tmp/.rc-t.$$
else echo "tracefs not writable/available"; fi

say "3. DRM / amdgpu debugfs"
mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug 2>/dev/null
for d in /sys/kernel/debug/dri/[0-9]*; do [ -e $d/name ] || continue
  echo "-- $d: $(cat $d/name)"
  [ -r $d/amdgpu_pm_info ] && head -40 $d/amdgpu_pm_info
  [ -r $d/clients ] && cat $d/clients
  [ -r $d/amdgpu_fence_info ] && head -30 $d/amdgpu_fence_info
  [ -r $d/state ] && grep -E 'crtc|enable|active|mode:|vrr|fb=|plane\[|crtc-pos|src-pos|rotation|format' $d/state | head -60
  [ -r $d/amdgpu_gpu_recover ] && echo "(recover file present)"
done

say "4. dmesg"
dmesg -T >/dev/null 2>&1 || true
echo "-- errors and warnings"; dmesg --level=emerg,alert,crit,err,warn | tail -60
echo "-- biggest gaps between consecutive kernel messages during boot (first 30 s)"
dmesg | gawk -F'[][]' '{ t=$2+0; if (NR>1 && t<30 && t-p>0.15) printf "   +%.3fs before [%9.3f] %s\n", t-p, t, $3; p=t }' | sort -t+ -k2 -nr | head -15
echo "-- firmware loaded"; dmesg | grep -iE 'firmware|fw' | grep -viE 'efi:|bios' | head -20
echo "-- amdgpu / drm"; dmesg | grep -iE 'amdgpu|\[drm\]' | tail -30
echo "-- last boot message time: $(dmesg | tail -1 | cut -c1-16)"

say "5. services, pm_qos, btrfs"
for s in /var/service/*; do printf '%-26s %s\n' "${s##*/}" "$(sv status $s 2>&1 | cut -c1-120)"; done
echo "-- cpu_dma_latency holders (pin the CPU out of deep C-states)"; for p in /proc/[0-9]*; do ls -l $p/fd 2>/dev/null | grep -q cpu_dma_latency && echo "   $(cat $p/comm) pid ${p#/proc/}"; done
echo "-- btrfs"; btrfs filesystem usage -T / 2>&1 | head -20
btrfs qgroup show / 2>&1 | head -8; btrfs balance status / 2>&1; btrfs scrub status / 2>&1 | head -6
echo "-- snapper"; snapper list 2>&1 | tail -8; ls /etc/snapper/configs 2>&1; grep -E 'TIMELINE|NUMBER_LIMIT|QGROUP' /etc/snapper/configs/* 2>/dev/null
echo "-- the resident one-shot 'run' processes: what each one waits on"
for p in $(pgrep -x run); do echo "   pid $p ppid=$(ps -o ppid= -p $p) svc=$(readlink /proc/$(ps -o ppid= -p $p | tr -d ' ')/cwd) wchan=$(cat /proc/$p/wchan) cmd=$(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-80)"; done
echo "-- open sockets listening"; ss -lntup 2>/dev/null | head -20

say "6. memory as root (all processes)"
OUT_DIR="$O" sh "$HERE/mem-audit.sh" "root-$(date +%H%M%S)" >/dev/null 2>&1 && echo "written: $(ls -t "$O"/mem-root-* | head -1)"
echo "-- slab top"; sort -k3 -nr /proc/slabinfo 2>/dev/null | gawk 'NR>2{printf "   %-28s %8.1f MB\n", $1, $3*$4/1048576}' | sort -k2 -nr | head -12
chown -R "$OWNER" "$O"
ROOT
echo "root-collect: done -> $OUT"
