#!/bin/sh
# trace-frames.sh [SECONDS]: kernel-trace the display pipeline for a few
# seconds (root). Answers: how many atomic commits per second does the
# compositor issue vs. how many vblanks/flips the 75 Hz panel delivers, who
# submits GPU work, who wakes whom, which IRQs and workqueue items run.
# Read-only: mounts tracefs if needed, enables events for SECONDS, then
# restores tracing state and unmounts what it mounted.
# Run as your user:  sh ~/xcyos-diag/deep/trace-frames.sh     (sudo once)
set -u
[ "$(id -u)" -eq 0 ] && { echo "run as your user (it calls sudo itself)" >&2; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); SECS=${1:-8}
O=${OUT_DIR:-$HERE/out}
OUT="$O/trace-$(date +%Y%m%dT%H%M%S).txt"; mkdir -p "$O"
sudo -v || exit 1
sudo env OUT="$OUT" SECS="$SECS" OWNER="$(id -u):$(id -g)" sh -s <<'ROOT'
set -u
exec > "$OUT" 2>&1
T=/sys/kernel/tracing; MOUNTED=0
if [ ! -e $T/trace ]; then mount -t tracefs nodev $T && MOUNTED=1; fi
[ -e $T/trace ] || { echo "no tracefs"; exit 0; }
echo "# trace-frames on $(hostname) at $(date -u +%FT%TZ), ${SECS}s"
OLDON=$(cat $T/tracing_on); OLDBUF=$(grep -o "[0-9][0-9]*" $T/buffer_size_kb | tail -1)
echo 0 > $T/tracing_on; echo > $T/trace; echo 32768 > $T/buffer_size_kb
EN=""
for e in drm amdgpu_dm; do [ -e $T/events/$e/enable ] && { echo 1 > $T/events/$e/enable; EN="$EN $e"; }; done
for e in amdgpu/amdgpu_cs_ioctl amdgpu/amdgpu_sched_run_job sched/sched_wakeup sched/sched_switch irq/irq_handler_entry workqueue/workqueue_execute_start; do
  [ -e $T/events/$e/enable ] && { echo 1 > $T/events/$e/enable; EN="$EN $e"; }; done
echo "events: $EN"
echo 1 > $T/tracing_on; sleep "$SECS"; echo 0 > $T/tracing_on
for e in $EN; do echo 0 > $T/events/$e/enable; done
cp $T/trace /tmp/.tf.$$; echo > $T/trace; echo "$OLDBUF" > $T/buffer_size_kb; echo "$OLDON" > $T/tracing_on
[ $MOUNTED = 1 ] && umount $T
F=/tmp/.tf.$$; S=$SECS
r() { gawk -v s="$S" '{c=$1; $1=""; printf "   %8.1f/s %s\n", c/s, $0}'; }
echo "lost-event markers: $(grep -c LOST $F)"
echo; echo "== all event types per second (drm/amdgpu_dm show the display pipeline)"
gawk '{ for (i=1;i<=NF;i++) if ($i ~ /^[a-z_0-9]+:$/ && $(i-1) ~ /^[0-9.]+:$/) { print $i; break } }' $F | sort | uniq -c | sort -nr | head -30 | r
echo; echo "== vblank events by crtc"; grep -o 'drm_vblank_event: crtc=[0-9]*' $F | sort | uniq -c | r
echo; echo "== amdgpu_dm events by task (who drives atomic commits)"
grep -E 'amdgpu_dm_[a-z_]*:' $F | gawk '{ t=$1; sub(/-[0-9]+$/,"",t); for (i=1;i<=NF;i++) if ($i ~ /^amdgpu_dm_[a-z_]*:$/) e=$i; print t, e }' | sort | uniq -c | sort -nr | head -15 | r
echo; echo "== GPU command submissions by process"
grep -E 'amdgpu_cs_ioctl:' $F | gawk '{ t=$1; sub(/-[0-9]+$/,"",t); print t }' | sort | uniq -c | sort -nr | head -12 | r
echo; echo "== wakeups: waker -> wakee"
grep sched_wakeup: $F | gawk '{ w=$1; sub(/-[0-9]+$/,"",w); gsub(/[0-9]+$/,"",w); match($0,/comm=[^ ]*/); e=substr($0,RSTART+5,RLENGTH-5); gsub(/[0-9]+$/,"",e); print w" -> "e }' | sort | uniq -c | sort -nr | head -30 | r
echo; echo "== IRQs"; grep -o 'irq_handler_entry: irq=[0-9]* name=[^ ]*' $F | sed 's/.*name=//' | sort | uniq -c | sort -nr | head -10 | r
echo; echo "== workqueue functions"; grep -o 'workqueue_execute_start: work struct [^ ]*: function [^ ]*' $F | sed 's/.*function //' | sort | uniq -c | sort -nr | head -20 | r
echo; echo "== tasks that sleep in D state (sched_switch prev_state=D)"
grep sched_switch: $F | grep -E 'prev_state=D' | grep -o 'prev_comm=[^ ]*' | sed 's/prev_comm=//; s/[0-9]*$//' | sort | uniq -c | sort -nr | head -10 | r
echo; echo "== sample of display-pipeline lines (first 60)"; grep -E 'drm_|amdgpu_dm_' $F | head -60 | cut -c1-200
rm -f $F; chown "$OWNER" "$OUT"
ROOT
echo "trace-frames: done -> $OUT"
