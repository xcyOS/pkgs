#!/bin/sh
# Read-only performance/memory profile of xcyOS. Writes into ~/xcyos-diag/perf/.
D="${OUT_DIR:-$HOME/xcyos-diag/perf}"; mkdir -p "$D"; cd "$D" || exit 1
SAMPLE=${SAMPLE:-60}

# ---- process snapshot: pid ppid comm utime+stime vcsw nvcsw rss threads fds
snap() {
    for p in /proc/[0-9]*; do
        pid=${p#/proc/}
        [ -r "$p/stat" ] || continue
        st=$(cat "$p/stat" 2>/dev/null) || continue
        # fields after the ") " of comm
        rest=${st##*) }
        set -- $rest
        ppid=$2; ut=${12}; stt=${13}; nlwp=${18}
        comm=$(cat "$p/comm" 2>/dev/null)
        v=$(awk '/^voluntary_ctxt_switches/{v=$2}/^nonvoluntary_ctxt_switches/{n=$2}/^VmRSS/{r=$2}END{print v+0, n+0, r+0}' "$p/status" 2>/dev/null)
        fds=$(ls "$p/fd" 2>/dev/null | wc -l)
        echo "$pid $ppid $((ut+stt)) $v $nlwp $fds $comm"
    done
}

echo "== start $(date -u)" >summary.txt
cat /proc/uptime >uptime.txt

# ---- (1) memory
{ free -m; echo; grep -E 'MemTotal|MemAvailable|^Cached|Shmem:|^Slab|SReclaimable|SUnreclaim|KernelStack|PageTables|AnonPages|SwapTotal|SwapFree|Zswap|VmallocUsed|Percpu|HugePages_Total|AnonHugePages' /proc/meminfo
  echo; zramctl 2>&1; echo "mm_stat: $(cat /sys/block/zram0/mm_stat 2>/dev/null)"
  echo "comp_algorithm: $(cat /sys/block/zram0/comp_algorithm 2>/dev/null)"; } >memory.txt

# per-process PSS table (own processes have smaps_rollup; others RSS only)
{ printf '%-7s %-7s %-10s %8s %8s %8s %8s %6s %-18s %s\n' PID PPID USER PSS PSS_ANON PSS_FILE RSS SWAP COMM ARGS
for p in /proc/[0-9]*; do
    pid=${p#/proc/}
    comm=$(cat "$p/comm" 2>/dev/null) || continue
    user=$(stat -c %U "$p" 2>/dev/null)
    ppid=$(awk '/^PPid/{print $2}' "$p/status" 2>/dev/null)
    rss=$(awk '/^VmRSS/{print $2}' "$p/status" 2>/dev/null); [ -n "$rss" ] || continue
    if [ -r "$p/smaps_rollup" ]; then
        set -- $(awk '/^Pss:/{a=$2}/^Pss_Anon:/{b=$2}/^Pss_File:/{c=$2}/^Swap:/{d=$2}END{print a+0,b+0,c+0,d+0}' "$p/smaps_rollup" 2>/dev/null)
        pss=$1; pa=$2; pf=$3; sw=$4
    else pss=-; pa=-; pf=-; sw=-; fi
    args=$(tr '\0' ' ' <"$p/cmdline" 2>/dev/null | cut -c1-120)
    printf '%-7s %-7s %-10s %8s %8s %8s %8s %6s %-18s %s\n' "$pid" "$ppid" "$user" "$pss" "$pa" "$pf" "$rss" "$sw" "$comm" "$args"
done | sort -k4,4nr -k7,7nr; } >pss.txt

# ---- (6) long-running processes
ps -eo pid,ppid,user,etimes,rss,nlwp,args --sort=-rss | cut -c1-230 >ps.txt
ps -eLo pid,tid,comm,stat | awk '$1==$2 || 1' >/dev/null

# ---- (3) syndr counters + (2)(4) sampling
syndr msg debug-counters >syndr-counters-0.txt 2>&1
snap >snap0.txt
sleep $((SAMPLE/2))
syndr msg debug-counters >syndr-counters-1.txt 2>&1
sleep $((SAMPLE - SAMPLE/2))
snap >snap1.txt
syndr msg debug-counters >syndr-counters-2.txt 2>&1
top -b -n 1 -o %MEM | head -40 >top-mem.txt

HZ=$(getconf CLK_TCK)
# cpu% and wakeups/s per pid over the window
awk -v hz="$HZ" -v t="$SAMPLE" '
NR==FNR { c0[$1]=$3; v0[$1]=$4; n0[$1]=$5; r0[$1]=$6; next }
($1 in c0) {
  cpu=($3-c0[$1])/hz/t*100; vw=($4-v0[$1])/t; nw=($5-n0[$1])/t; drss=$6-r0[$1]
  comm=$9; for(i=10;i<=NF;i++) comm=comm" "$i
  printf "%-7s %-7s %6.2f %8.1f %8.1f %6s %5s %8d %s\n", $1, $2, cpu, vw, nw, $7, $8, drss, comm
}' snap0.txt snap1.txt | sort -k3,3nr -k4,4nr >cpu.txt
sed -i '1i PID     PPID     CPU%  VCSW/s   NVCSW/s THR    FDS  dRSS_kB COMM' cpu.txt

# ---- (5) boot
{ echo "uptime: $(cat /proc/uptime)"
  cat "$XDG_RUNTIME_DIR"/xcyos-session-start 2>/dev/null
  cat "$XDG_RUNTIME_DIR"/xcyos-desktop-ready 2>/dev/null
  grep -h 'ready in' "$HOME"/.local/state/xcyos/shell.log 2>/dev/null
  ls -la --time-style=full-iso "$XDG_RUNTIME_DIR"/xcyos-* "$XDG_RUNTIME_DIR"/yarro-agents.started 2>/dev/null
  echo; echo "runit service processes (etimes s):"
  ps -eo etimes,args | grep -E 'runsv |runsvdir' | grep -v grep
  echo; echo "socklog boot markers:"; grep -hE 'kernel: \[ *[0-9.]+\] (Run /init|Freeing unused kernel)|runit|greetd' /var/log/socklog/everything/current 2>/dev/null | head -20; } >boot.txt 2>&1

# ---- (7) kernel tunables
{ echo "cmdline: $(cat /proc/cmdline)"
  for f in /sys/kernel/sched_ext/state /sys/kernel/sched_ext/root/ops \
           /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor \
           /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference /sys/devices/system/cpu/intel_pstate/status \
           /sys/devices/system/cpu/intel_pstate/no_turbo /sys/kernel/mm/transparent_hugepage/enabled /sys/kernel/mm/transparent_hugepage/defrag \
           /sys/module/zswap/parameters/enabled /sys/kernel/mm/lru_gen/enabled /sys/block/nvme0n1/queue/scheduler; do
      printf '%s = %s\n' "$f" "$(cat "$f" 2>&1)"; done
  sysctl vm.swappiness vm.vfs_cache_pressure vm.dirty_ratio vm.dirty_background_ratio vm.dirty_bytes vm.dirty_background_bytes \
         vm.dirty_expire_centisecs vm.dirty_writeback_centisecs vm.page-cluster vm.watermark_scale_factor vm.min_free_kbytes \
         vm.max_map_count kernel.sched_autogroup_enabled net.core.default_qdisc net.ipv4.tcp_congestion_control 2>&1
  echo; echo "cpu MHz:"; grep MHz /proc/cpuinfo
  echo; echo "interrupts/s (10 s):"; } >kernel.txt
i0=$(awk '/^intr/{print $2}' /proc/stat); c0=$(awk '/^ctxt/{print $2}' /proc/stat); sleep 10
i1=$(awk '/^intr/{print $2}' /proc/stat); c1=$(awk '/^ctxt/{print $2}' /proc/stat)
echo "intr/s $(( (i1-i0)/10 ))  ctxt/s $(( (c1-c0)/10 ))" >>kernel.txt
cat /proc/loadavg >>kernel.txt
echo "== end $(date -u)" >>summary.txt
echo "profile: done -> $D"
