#!/bin/sh
# yarrod-syscalls.sh [SECONDS] [PROCESS]: per-THREAD syscall breakdown of yarrod
# (or another process) using an in-kernel ftrace hist (no strace needed, low
# overhead). Start it, then open/close the launcher and dock, hover the bar,
# for SECONDS (default 10). Also counts per-thread wakeups and context
# switches, and timerfd_settime arguments are not decoded (see note).
# Read-only; removes its triggers. Appends to out/yarrod-syscalls.txt.
# Run as your user:  sh ~/xcyos-diag/deep/yarrod-syscalls.sh 10   (sudo once)
set -u
[ "$(id -u)" -eq 0 ] && { echo "run as your user (it calls sudo itself)" >&2; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); SECS=${1:-10}; NAME=${2:-yarrod}
PID=$(pgrep -x "$NAME" | head -1); [ -n "$PID" ] || { echo "$NAME not running"; exit 1; }
TIDS=$(ls /proc/$PID/task | tr '\n' ' ')
O=${OUT_DIR:-$HERE/out}
OUT="$O/syscalls-$NAME.txt"; mkdir -p "$O"
echo "yarrod-syscalls: tracing $NAME ($PID, threads: $TIDS) for ${SECS}s. Open/close the launcher and dock now."
sudo -v || exit 1
sudo env OUT="$OUT" SECS="$SECS" PID="$PID" TIDS="$TIDS" NAME="$NAME" OWNER="$(id -u):$(id -g)" sh -s <<'ROOT'
set -u
T=/sys/kernel/tracing; M=0; [ -e $T/trace ] || { mount -t tracefs nodev $T && M=1; }
F=""; for t in $TIDS; do F="${F:+$F || }common_pid==$t"; done
S1="hist:keys=common_pid,id.syscall:sort=common_pid,hitcount.descending:size=4096 if $F"
WF=""; for t in $TIDS; do WF="${WF:+$WF || }pid==$t"; done
S2="hist:keys=pid:sort=hitcount.descending if $WF"
PF=""; for t in $TIDS; do PF="${PF:+$PF || }prev_pid==$t"; done
S3="hist:keys=prev_pid,prev_state:sort=hitcount.descending if $PF"
echo "$S1" >> $T/events/raw_syscalls/sys_enter/trigger
echo "$S2" >> $T/events/sched/sched_wakeup/trigger
echo "$S3" >> $T/events/sched/sched_switch/trigger
c0=$(gawk '{s=$0; r=index(s,") "); split(substr(s,r+2),f," "); print f[12]+f[13]}' /proc/$PID/stat)
sleep "$SECS"
c1=$(gawk '{s=$0; r=index(s,") "); split(substr(s,r+2),f," "); print f[12]+f[13]}' /proc/$PID/stat)
{
echo
echo "########## live per-thread trace: $NAME pid $PID, ${SECS}s, $(date -u +%FT%TZ), CPU used: $(( (c1-c0) )) ticks = $(gawk -v a="$c0" -v b="$c1" -v s="$SECS" 'BEGIN{printf "%.1f%% of one core", (b-a)/s}')"
echo "-- syscalls per second by thread (tid comm) and syscall"
grep '^{' $T/events/raw_syscalls/sys_enter/hist | gawk -v s="$SECS" '{
   match($0,/common_pid: *[0-9]+/); t=substr($0,RSTART,RLENGTH); sub(/.*: */,"",t)
   match($0,/sys_[a-z0-9_]+/); sc=substr($0,RSTART,RLENGTH)
   match($0,/hitcount: *[0-9]+/); h=substr($0,RSTART,RLENGTH); sub(/.*: */,"",h)
   c=""; getline c < ("/proc/'"$PID"'/task/" t "/comm"); close("/proc/'"$PID"'/task/" t "/comm")
   tot[t" "c]+=h; printf "%10.1f/s  %-7s %-16s %s\n", h/s, t, c, sc }' | sort -nr | head -40
echo "-- per thread total syscalls/s"
grep '^{' $T/events/raw_syscalls/sys_enter/hist | gawk -v s="$SECS" '{ match($0,/common_pid: *[0-9]+/); t=substr($0,RSTART,RLENGTH); sub(/.*: */,"",t); match($0,/hitcount: *[0-9]+/); h=substr($0,RSTART,RLENGTH); sub(/.*: */,"",h); T[t]+=h } END { for (t in T) { c=""; getline c < ("/proc/'"$PID"'/task/" t "/comm"); printf "%10.1f/s  %-7s %s\n", T[t]/s, t, c } }' | sort -nr
echo "-- wakeups/s by thread"
grep '^{' $T/events/sched/sched_wakeup/hist | gawk -v s="$SECS" '{ match($0,/pid: *[0-9]+/); t=substr($0,RSTART,RLENGTH); sub(/.*: */,"",t); match($0,/hitcount: *[0-9]+/); h=substr($0,RSTART,RLENGTH); sub(/.*: */,"",h); c=""; getline c < ("/proc/'"$PID"'/task/" t "/comm"); printf "%10.1f/s  %-7s %s\n", h/s, t, c }' | sort -nr
echo "-- context switches/s by thread and state (0 = preempted while runnable, 1 = sleeping)"
grep '^{' $T/events/sched/sched_switch/hist | gawk -v s="$SECS" '{ match($0,/prev_pid: *[0-9]+/); t=substr($0,RSTART,RLENGTH); sub(/.*: */,"",t); match($0,/prev_state: *[0-9]+/); st=substr($0,RSTART,RLENGTH); sub(/.*: */,"",st); match($0,/hitcount: *[0-9]+/); h=substr($0,RSTART,RLENGTH); sub(/.*: */,"",h); c=""; getline c < ("/proc/'"$PID"'/task/" t "/comm"); printf "%10.1f/s  %-7s %-16s state=%s\n", h/s, t, c, st }' | sort -nr
echo "-- timerfds right now (it_value = time left; 0 = disarmed)"
for f in /proc/$PID/fd/*; do case $(readlink $f) in *timerfd*) printf '   fd %s: %s\n' "${f##*/}" "$(grep -E 'it_value|it_interval' /proc/$PID/fdinfo/${f##*/} | tr '\n\t' '  ')";; esac; done
} >> "$OUT"
echo "!$S1" >> $T/events/raw_syscalls/sys_enter/trigger
echo "!$S2" >> $T/events/sched/sched_wakeup/trigger
echo "!$S3" >> $T/events/sched/sched_switch/trigger
[ $M = 1 ] && umount $T 2>/dev/null
chown "$OWNER" "$OUT"
ROOT
echo "yarrod-syscalls: appended to $OUT"
