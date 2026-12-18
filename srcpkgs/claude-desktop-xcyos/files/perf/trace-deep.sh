#!/bin/sh
# trace-deep.sh [SECONDS]: long, low-overhead kernel trace (default 100 s).
# Everything heavy is aggregated IN THE KERNEL with ftrace hist triggers, so a
# 100 s run costs a few % CPU and no giant buffers. Measures:
#  - scheduler: context switches by task and sleep state, wakeups by task,
#    WAKEUP LATENCY (waking -> on CPU) per task as log2 histograms = how
#    long syndr / Xwayland / apps wait for a CPU after an event (snappiness)
#  - syscalls per process x syscall, page faults per process, process
#    exec/fork churn, task migrations
#  - IRQs by name, workqueue functions, kernel timers that fire (wakeup
#    sources), block I/O by process
#  - display: vblank vs compositor commits, commit_tail duration histogram,
#    and raw timestamps of every commit/vblank -> frame-pacing / missed-frame
#    analysis (intervals, jitter, frames that took >1 refresh)
#  - 1 Hz system samples: CPU MHz, C-state residency, GPU busy/SCLK, PSI,
#    run queue, blocked tasks
#  - scheduler/preempt tunables from debugfs
# Read-only. Restores tracing state and removes every trigger it added.
# Run as your user:  sh ~/xcyos-diag/deep/trace-deep.sh [SECONDS]   (sudo once)
set -u
[ "$(id -u)" -eq 0 ] && { echo "run as your user (it calls sudo itself)" >&2; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); SECS=${1:-100}
TS=$(date +%Y%m%dT%H%M%S)
O=${OUT_DIR:-$HERE/out}
OUT="$O/tracedeep-$TS.txt"; RAW="$O/tracedeep-$TS.raw"; mkdir -p "$O"
echo "trace-deep: ${SECS}s. Use the desktop normally (or leave it idle) meanwhile."
sudo -v || exit 1
sudo env OUT="$OUT" RAW="$RAW" SECS="$SECS" OWNER="$(id -u):$(id -g)" sh -s <<'ROOT'
set -u
exec > "$OUT" 2>"$OUT.err"
T=/sys/kernel/tracing; MOUNTED=0
[ -e $T/trace ] || { mount -t tracefs nodev $T && MOUNTED=1; }
[ -e $T/trace ] || { echo "no tracefs"; exit 0; }
mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug 2>/dev/null
S=$SECS
say(){ printf '\n== %s\n' "$*"; }
echo "# trace-deep on $(hostname) at $(date -u +%FT%TZ), ${S}s, kernel $(uname -r)"

OLDON=$(cat $T/tracing_on); OLDBUF=$(grep -o '[0-9][0-9]*' $T/buffer_size_kb | tail -1)
echo 0 > $T/tracing_on; echo > $T/trace; echo 4096 > $T/buffer_size_kb
ADDED=""   # "file|spec" lines, removed in reverse order at the end
trig() { # event-dir spec
  if echo "$2" >> "$T/events/$1/trigger" 2>/dev/null; then ADDED="$1|$2
$ADDED"; else echo "  (trigger refused on $1: $2)"; fi; }
SYN=""
synth() { echo "$1" >> $T/synthetic_events 2>/dev/null && SYN="$SYN|$1" || echo "  (synthetic refused: $1)"; }

# --- synthetic events
synth 'wakeup_latency u64 lat; pid_t pid; char comm[16]'
synth 'commit_tail_lat u64 lat'
synth 'blk_lat u64 lat; char comm[16]'
# --- scheduler
trig sched/sched_waking 'hist:keys=pid:ts0=common_timestamp.usecs'
trig sched/sched_switch 'hist:keys=next_pid:wl=common_timestamp.usecs-$ts0:onmatch(sched.sched_waking).wakeup_latency($wl,next_pid,next_comm)'
trig synthetic/wakeup_latency 'hist:keys=comm,lat.log2:sort=comm,lat:size=8192'
trig synthetic/wakeup_latency 'hist:keys=lat.log2:sort=lat'
trig synthetic/wakeup_latency 'hist:keys=comm:vals=hitcount,lat:sort=lat.descending:size=4096'
trig sched/sched_switch 'hist:keys=prev_comm,prev_state:sort=hitcount.descending:size=8192'
trig sched/sched_wakeup 'hist:keys=comm:sort=hitcount.descending:size=4096'
trig sched/sched_migrate_task 'hist:keys=comm:sort=hitcount.descending'
trig sched/sched_process_exec 'hist:keys=filename:sort=hitcount.descending'
trig sched/sched_process_fork 'hist:keys=parent_comm:sort=hitcount.descending'
# --- syscalls / faults
trig raw_syscalls/sys_enter 'hist:keys=common_pid.execname,id.syscall:sort=hitcount.descending:size=16384'
trig exceptions/page_fault_user 'hist:keys=common_pid.execname:sort=hitcount.descending:size=4096'
# --- irq / workqueue / timers
trig irq/irq_handler_entry 'hist:keys=name:sort=hitcount.descending'
trig irq/softirq_entry 'hist:keys=vec:sort=hitcount.descending'
trig workqueue/workqueue_execute_start 'hist:keys=function.sym:sort=hitcount.descending:size=4096'
trig timer/hrtimer_expire_entry 'hist:keys=function.sym:sort=hitcount.descending:size=4096'
trig timer/timer_expire_entry 'hist:keys=function.sym:sort=hitcount.descending:size=4096'
# --- block I/O latency
trig block/block_rq_issue 'hist:keys=dev,sector:bt=common_timestamp.usecs:bc=comm'
trig block/block_rq_complete 'hist:keys=dev,sector:bl=common_timestamp.usecs-$bt:onmatch(block.block_rq_issue).blk_lat($bl,$bc)'
trig synthetic/blk_lat 'hist:keys=comm,lat.log2:sort=comm,lat'
# --- GPU / display
trig amdgpu/amdgpu_cs_ioctl 'hist:keys=common_pid.execname:sort=hitcount.descending'
trig amdgpu_dm/amdgpu_dm_atomic_commit_tail_begin 'hist:keys=common_pid:tb=common_timestamp.usecs'
trig amdgpu_dm/amdgpu_dm_atomic_commit_tail_finish 'hist:keys=common_pid:ct=common_timestamp.usecs-$tb:onmatch(amdgpu_dm.amdgpu_dm_atomic_commit_tail_begin).commit_tail_lat($ct)'
trig synthetic/commit_tail_lat 'hist:keys=lat.log2:sort=lat'
# raw (low-rate) events to the ring buffer for frame pacing
for e in drm/drm_vblank_event amdgpu_dm/amdgpu_dm_atomic_check_begin amdgpu_dm/amdgpu_dm_atomic_commit_tail_finish; do
  [ -e $T/events/$e/enable ] && echo 1 > $T/events/$e/enable; done

# --- 1 Hz sampler
sample() {
  i=0; prev=""
  while [ $i -lt "$S" ]; do
    cpu=$(gawk '/cpu MHz/{printf "%d,", $4}' /proc/cpuinfo)
    idle=$(cat /sys/devices/system/cpu/cpu*/cpuidle/state*/time 2>/dev/null | gawk '{s+=$1} END{print s}')
    st=$(gawk '/^procs_running/{r=$2} /^procs_blocked/{b=$2} /^ctxt/{c=$2} /^intr/{n=$2} END{print r, b, c, n}' /proc/stat)
    g=/sys/class/drm/card0/device
    printf '%s %s %s %s %s %s %s\n' "$i" "$cpu" "$idle" "$st" "$(cat $g/gpu_busy_percent 2>/dev/null)" "$(grep -n '\*' $g/pp_dpm_sclk | cut -d: -f1)" "$(gawk '/some/{print $2}' /proc/pressure/cpu | cut -d= -f2)"
    sleep 1; i=$((i+1))
  done
}
echo 1 > $T/tracing_on
sample > /tmp/.td-s.$$ &
SP=$!
sleep "$S"
echo 0 > $T/tracing_on
wait $SP 2>/dev/null
cp $T/trace "$RAW"

# ---------------- report
r() { gawk -v s="$S" '{printf "   %9.1f/s  %s\n", $1/s, substr($0, index($0,$2))}'; }
hc() { # hist file -> "count key..." lines
  gawk '/^\{/ { k=$0; sub(/^\{ */,"",k); sub(/ *\} .*/,"",k); gsub(/[a-z_]+: +/,"",k); gsub(/ +/," ",k)
         if (match($0,/hitcount: *[0-9]+/)) { h=substr($0,RSTART,RLENGTH); sub(/hitcount: */,"",h); print h, k } }' "$T/events/$1/hist"; }

say "scheduler tunables"
echo "preempt: $(cat /sys/kernel/debug/sched/preempt 2>/dev/null)"
for f in base_slice_ns migration_cost_ns nr_migrate tunable_scaling verbose; do [ -e /sys/kernel/debug/sched/$f ] && echo "sched/$f=$(cat /sys/kernel/debug/sched/$f)"; done
grep -H . /proc/sys/kernel/sched_* 2>/dev/null | sed 's#/proc/sys/kernel/##' | tr '\n' ' '; echo
echo "cpuidle governor: $(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null) (available: $(cat /sys/devices/system/cpu/cpuidle/available_governors 2>/dev/null))"

say "1 Hz system samples: avg / max"
gawk 'NR>1 { split($2,f,","); m=0; for(i in f) if (f[i]+0>0) { m+=f[i]; nf++ } ; mhz+=m; n++
             di=$3-pi; dc=$6-pc; dn=$7-pn; idle+=di; ctx+=dc; intr+=dn; if (dc>mc) mc=dc
             run+=$4; blk+=$5; gpu+=$8; if ($8>mg) mg=$8; sc[$9]++; psi+=$10 }
           { pi=$3; pc=$6; pn=$7 }
     END { printf "cpu MHz avg=%.0f   idle(all cpus)=%.1f%%   ctxt/s avg=%.0f max=%.0f   intr/s=%.0f\n", mhz/nf, idle/(n*1e6*4)*100, ctx/n, mc, intr/n
           printf "procs_running avg=%.1f  procs_blocked avg=%.1f  psi cpu some avg10 mean=%.1f%%\n", run/n, blk/n, psi/n
           printf "gpu busy avg=%.1f%% max=%d%%   sclk level: ", gpu/n, mg; for (l in sc) printf "L%d=%.0f%% ", l-1, 100*sc[l]/n; print "" }' /tmp/.td-s.$$
rm -f /tmp/.td-s.$$

say "frame pacing (from raw events: compositor commits vs vblanks)"
gawk '
  /drm_vblank_event:/ { t=$4; sub(/:$/,"",t); nv++; if (lv) { d=(t-lv)*1000; vs+=d; if (d>maxv) maxv=d } lv=t }
  /amdgpu_dm_atomic_check_begin:/ && $1 ~ /^syndr/ { t=$4; sub(/:$/,"",t); nc++
      if (lc) { d=(t-lc)*1000; D[nc]=d; s+=d; ss+=d*d; if (d>13.4*1.5 && d<13.4*2.5) miss1++; else if (d>=13.4*2.5 && d<100) miss2++; else if (d>=100) idle++ } lc=t }
  END { printf "vblanks: %d (%.1f/s), mean interval %.2f ms, max %.2f ms\n", nv, nv/'"$S"', (nv>1?vs/(nv-1):0), maxv
        printf "syndr commits: %d (%.1f/s)\n", nc, nc/'"$S"'
        if (nc>2) { m=s/(nc-1); printf "commit interval mean=%.2f ms sd=%.2f ms\n", m, sqrt(ss/(nc-1)-m*m)
          printf "intervals of ~2 refreshes (one frame skipped while active): %d   3+ refreshes (<100 ms): %d   >=100 ms (idle gaps): %d\n", miss1, miss2, idle
          n=asort(D); printf "interval percentiles ms: p50=%.2f p90=%.2f p99=%.2f p99.9=%.2f\n", D[int(n*.5)], D[int(n*.9)], D[int(n*.99)], D[int(n*.999)] } }' "$RAW"
echo "-- commit_tail duration (atomic commit incl. wait for flip), usecs log2 buckets"
grep -E '^\{|Hits' $T/events/synthetic/commit_tail_lat/hist | head -20
echo "-- GPU command submissions per second by process"
hc amdgpu/amdgpu_cs_ioctl | sort -nr | head -12 | r

say "wakeup latency (time from wakeup to running on a CPU), all tasks, usecs log2"
grep -E '^\{|Totals|Hits' $T/events/synthetic/wakeup_latency/hist | gawk '/^\{ lat:/' | head -24
echo "-- per task: wakeups and worst-case latency (usecs) for the busiest 30"
gawk '/^\{ comm:/ && /lat:/ && !/lat: *~/ { if ($0 ~ /lat: *[0-9]+ *\}/) next }
  /^\{ comm:/ && /hitcount:/ && /lat: +[0-9]+$/ { c=$0; sub(/.*comm: */,"",c); sub(/ *\}.*/,"",c); h=$0; sub(/.*hitcount: */,"",h); sub(/ .*/,"",h); l=$NF; print h, l, c }' $T/events/synthetic/wakeup_latency/hist |
  gawk '{ H[$3]+=$1; L[$3]+=$2 } END { for (c in H) print H[c], L[c], c }' | sort -nr | head -30 | gawk -v s="$S" '{ printf "   %8.1f wakeups/s  avg=%7.1f us  %s\n", $1/s, $2/$1, $3 }'
echo "-- latency distribution for the desktop-critical tasks"
for c in syndr syndr:cs0 Xwayland xwayland-satell yarrod pipewire wireplumber pipewire-pulse kitty ghostty; do
  gawk -v c="$c" 'index($0, "comm: " c " ")==3 && /lat: ~/ { l=$0; sub(/.*lat: */,"",l); sub(/ *\}.*/,"",l); h=$0; sub(/.*hitcount: */,"",h); b=l; sub(/.*\^/,"",b); C[b+0]+=h; t+=h } END { if (!t) exit; a=0; for (i=0;i<=20;i++) { a+=C[i]; if (!p5 && a>=t*.5) p5=2^(i+1); if (!p9 && a>=t*.99) p9=2^(i+1); if (!p99 && a>=t*.999) p99=2^(i+1) } printf "   %-16s n=%7d  p50<=%dus p99<=%dus p99.9<=%dus\n", c, t, p5, p9, p99 }' $T/events/synthetic/wakeup_latency/hist; done

say "context switches by task and state (state 0=preempted/runnable, 1=sleep S, 2=D uninterruptible, 0x400+=idle)"
hc sched/sched_switch | sort -nr | head -30 | r
say "wakeups by task"; hc sched/sched_wakeup | sort -nr | head -25 | r
say "migrations by task"; hc sched/sched_migrate_task | sort -nr | head -12 | r
say "process execs (short-lived helper churn)"; hc sched/sched_process_exec | sort -nr | head -20 | r
say "forks by parent"; hc sched/sched_process_fork | sort -nr | head -12 | r
say "syscalls by process and syscall"; hc raw_syscalls/sys_enter | sort -nr | head -40 | r
echo "-- syscalls per process (total)"; hc raw_syscalls/sys_enter | gawk '{ c=$2; S[c]+=$1 } END { for (k in S) print S[k], k }' | sort -nr | head -15 | r
say "user page faults by process"; hc exceptions/page_fault_user | sort -nr | head -15 | r
say "IRQs"; hc irq/irq_handler_entry | sort -nr | head -12 | r
say "softirqs (0=HI 1=TIMER 2=NET_TX 3=NET_RX 4=BLOCK 6=TASKLET 7=SCHED 8=HRTIMER 9=RCU)"; hc irq/softirq_entry | sort -nr | r
say "workqueue functions"; hc workqueue/workqueue_execute_start | sort -nr | head -25 | r
say "hrtimers that fire (wakeup sources)"; hc timer/hrtimer_expire_entry | sort -nr | head -20 | r
say "timer-wheel timers"; hc timer/timer_expire_entry | sort -nr | head -15 | r
say "block I/O latency by process, usecs log2"; grep -E '^\{' $T/events/synthetic/blk_lat/hist | head -30

# ---------------- cleanup (reverse order), restore state
for e in drm/drm_vblank_event amdgpu_dm/amdgpu_dm_atomic_check_begin amdgpu_dm/amdgpu_dm_atomic_commit_tail_finish; do
  [ -e $T/events/$e/enable ] && echo 0 > $T/events/$e/enable; done
# synthetic-event hists first, then onmatch producers, then the rest
printf '%s\n' "$ADDED" | grep 'synthetic/' | while IFS='|' read -r ev spec; do [ -n "$ev" ] && echo "!$spec" >> "$T/events/$ev/trigger"; done
printf '%s\n' "$ADDED" | grep 'onmatch' | while IFS='|' read -r ev spec; do [ -n "$ev" ] && echo "!$spec" >> "$T/events/$ev/trigger"; done
printf '%s\n' "$ADDED" | grep -v 'synthetic/' | grep -v onmatch | while IFS='|' read -r ev spec; do [ -n "$ev" ] && echo "!$spec" >> "$T/events/$ev/trigger"; done
echo "$SYN" | tr '|' '\n' | while read -r s; do [ -n "$s" ] && echo "!$s" >> $T/synthetic_events; done
echo > $T/trace; echo "$OLDBUF" > $T/buffer_size_kb; echo "$OLDON" > $T/tracing_on
left=$(grep -l hist $T/events/*/*/trigger 2>/dev/null | wc -l)
echo; echo "# cleanup: hist triggers left = $left, synthetic events left = $(wc -l < $T/synthetic_events)"
[ $MOUNTED = 1 ] && umount $T 2>/dev/null
chown "$OWNER" "$OUT" "$OUT.err" "$RAW"
ROOT
echo "trace-deep: done -> $OUT"
