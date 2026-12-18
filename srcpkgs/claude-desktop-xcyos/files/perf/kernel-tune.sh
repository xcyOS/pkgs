#!/bin/sh
# kernel-tune.sh [LABEL]
# Read-only audit of kernel / scheduler / power settings against this
# hardware: cmdline params that do nothing here, cpufreq driver/governor/EPP,
# C-state residency (measured over 5 s), CPU mitigations, IRQ spread per CPU,
# clocksource, I/O scheduler and NVMe power states, btrfs mount options,
# vm/sched sysctls, THP/KSM, PCIe ASPM, audio/USB power saving, net qdisc.
# Output: out/kernel-<label>.txt
. "$(dirname "$0")/lib.sh"
LABEL=${1:-$(date +%H%M%S)}
OUT="$OUT_DIR/kernel-$LABEL.txt"
rd() { cat "$1" 2>/dev/null || echo "?"; }
VENDOR=$(gawk -F': ' '/vendor_id/{print $2; exit}' /proc/cpuinfo)
GPUDRV=$(for c in /sys/class/drm/card[0-9]; do basename "$(readlink -f $c/device/driver)"; done | sort -u | tr '\n' ' ')

{
  echo "# kernel-tune $LABEL on $(hostname) at $(date -u +%FT%TZ): $(uname -r), CPU $VENDOR $(gawk -F': ' '/model name/{print $2; exit}' /proc/cpuinfo), GPU driver(s): $GPUDRV"
  say "cmdline params checked against this hardware"
  for a in $(cat /proc/cmdline); do
    case $a in
      amd_pstate=*) [ "$VENDOR" = GenuineIntel ] && echo "NO-OP   $a  (Intel CPU: amd_pstate never loads; intel_pstate is in use)";;
      nvidia-drm.*|nvidia.*|nouveau.*) echo "$GPUDRV" | grep -q nvidia || echo "NO-OP   $a  (no NVIDIA GPU; driver: $GPUDRV)";;
      amdgpu.*|radeon.*) echo "SET     $a";;
      resume=*|resume_offset=*) echo "INFO    $a  (hibernation to swapfile: swapfile must stay >= RAM, $(swapon --show=NAME,SIZE --noheadings | tr '\n' ' '))";;
      zswap.enabled=0) echo "OK      $a  (zram is used instead)";;
      mitigations=*|nopti|pti=*) echo "SET     $a";;
      *) echo "        $a";;
    esac
  done
  say "cpufreq"
  C=/sys/devices/system/cpu/cpu0/cpufreq
  echo "driver=$(rd $C/scaling_driver) governor=$(rd $C/scaling_governor) epp=$(rd $C/energy_performance_preference) (avail: $(rd $C/energy_performance_available_preferences))"
  echo "min=$(( $(rd $C/scaling_min_freq)/1000 )) max=$(( $(rd $C/scaling_max_freq)/1000 )) MHz  no_turbo=$(rd /sys/devices/system/cpu/intel_pstate/no_turbo) hwp_dynamic_boost=$(rd /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost) status=$(rd /sys/devices/system/cpu/intel_pstate/status)"
  echo "power-profiles-daemon profile: $(powerprofilesctl get 2>/dev/null || echo ?)   platform_profile: $(rd /sys/firmware/acpi/platform_profile)"
  printf 'current MHz per cpu (5 samples): '; for i in 1 2 3 4 5; do gawk '/cpu MHz/{printf "%d ", $4}' /proc/cpuinfo; printf '| '; sleep 0.2; done; echo
  say "cpuidle: driver=$(rd /sys/devices/system/cpu/cpuidle/current_driver) governor=$(rd /sys/devices/system/cpu/cpuidle/current_governor_ro)"
  snapc() { for s in /sys/devices/system/cpu/cpu[0-9]*/cpuidle/state*; do printf '%s %s %s %s\n' "$(rd $s/name)" "$(rd $s/time)" "$(rd $s/usage)" "$(rd $s/disable)"; done; }
  snapc > /tmp/.kt0.$$; t0=$(now_ns); sleep 5; snapc > /tmp/.kt1.$$; t1=$(now_ns)
  paste -d' ' /tmp/.kt0.$$ /tmp/.kt1.$$ | gawk -v dt="$(( (t1-t0)/1000 ))" -v nc="$NCPU" '{ T[$1]+=$6-$2; U[$1]+=$7-$3; D[$1]=$4 } END {
     printf "residency over 5 s, averaged over %d CPUs (C0/busy = remainder):\n", nc; s=0
     for (k in T) { printf "  %-8s %5.1f%%  entries/s/cpu=%6.0f %s\n", k, 100*T[k]/dt/nc, U[k]/(dt/1e6)/nc, (D[k]?"DISABLED":""); s+=T[k] }
     printf "  busy/C0  %5.1f%%\n", 100-100*s/dt/nc }'; rm -f /tmp/.kt0.$$ /tmp/.kt1.$$
  echo "pm_qos cpu_dma_latency holders are visible only to root (root-collect.sh)"
  say "CPU vulnerabilities / mitigations (Kaby Lake: PTI makes every syscall dearer)"
  grep -H . /sys/devices/system/cpu/vulnerabilities/* | sed 's#.*/##' | grep -v 'Not affected'
  say "interrupt spread per CPU (top sources since boot)"
  gawk 'NR==1 { n=NF; next } { s=0; line=$1; for (i=2;i<=n+1;i++) { s+=$i; c[i]=$i } if (s>100000) { printf "%-12s total=%-10d", $1, s; for (i=2;i<=n+1;i++) printf " cpu%d=%3.0f%%", i-2, 100*c[i]/s; printf "  %s\n", $NF } }' /proc/interrupts | sort -t= -k2 -nr | head -14
  echo "irqbalance running: $(pgrep -x irqbalance >/dev/null && echo yes || echo no)"
  say "timekeeping / scheduler"
  echo "clocksource=$(rd /sys/devices/system/clocksource/clocksource0/current_clocksource) (avail: $(rd /sys/devices/system/clocksource/clocksource0/available_clocksource))"
  echo "preempt: $(uname -v | grep -o 'PREEMPT[_A-Z]*')  sched_autogroup=$(rd /proc/sys/kernel/sched_autogroup_enabled)  timer_migration=$(rd /proc/sys/kernel/timer_migration)"
  for k in sched_rt_runtime_us sched_rt_period_us sched_child_runs_first sched_energy_aware; do [ -e /proc/sys/kernel/$k ] && echo "kernel.$k=$(rd /proc/sys/kernel/$k)"; done
  if [ -r /proc/config.gz ]; then echo "config: $(zcat /proc/config.gz | grep -E '^CONFIG_(HZ|NO_HZ_FULL|NO_HZ_IDLE|PREEMPT_DYNAMIC|SCHED_CLASS_EXT|LRU_GEN_ENABLED|ZSWAP_DEFAULT_ON|TRANSPARENT_HUGEPAGE_ALWAYS)=' | tr '\n' ' ')"
  else echo "config: /proc/config.gz not available; $(ls /boot/config-$(uname -r) 2>/dev/null && grep -E '^CONFIG_(HZ|NO_HZ_IDLE|NO_HZ_FULL|SCHED_CLASS_EXT)=' /boot/config-$(uname -r) | tr '\n' ' ')"; fi
  echo "sched_ext: $(rd /sys/kernel/sched_ext/state) $(rd /sys/kernel/sched_ext/root/ops 2>/dev/null)"
  say "storage"
  for b in /sys/block/*; do n=${b##*/}; case $n in loop*|ram*|zram*) continue;; esac
    echo "$n: sched=$(rd $b/queue/scheduler) rotational=$(rd $b/queue/rotational) read_ahead_kb=$(rd $b/queue/read_ahead_kb) nr_requests=$(rd $b/queue/nr_requests) wbt_lat_usec=$(rd $b/queue/wbt_lat_usec) model=$(rd $b/device/model | tr -s ' ')"; done
  echo "nvme apst default_ps_max_latency_us=$(rd /sys/module/nvme_core/parameters/default_ps_max_latency_us)"
  findmnt -t btrfs,vfat,ext4,xfs -o TARGET,SOURCE,FSTYPE,OPTIONS | gawk 'NR==1 || !seen[$2 $4]++'
  echo "btrfs features: $(ls /sys/fs/btrfs/*/features 2>/dev/null | tr '\n' ' ')"
  for u in /sys/fs/btrfs/*-*; do [ -d "$u" ] || continue; echo "btrfs ${u##*/}: commit_stats=$(tr '\n' ' ' < $u/commit_stats 2>/dev/null) discard_kbps=$(rd $u/discard/kbps_limit) discard_iops=$(rd $u/discard/iops_limit) discardable_extents=$(rd $u/discard/discardable_extents) bg_reclaim=$(rd $u/bg_reclaim_threshold)"; done
  echo "fstrim/discard: $(findmnt -no OPTIONS / | grep -o 'discard[=a-z]*' || echo 'no discard mount option')"
  echo "snapper snapshots: $(ls /.snapshots 2>/dev/null | wc -l) (readable: $( [ -r /.snapshots ] && echo yes || echo no))"
  say "vm"
  for k in swappiness vfs_cache_pressure dirty_ratio dirty_bytes dirty_background_ratio dirty_background_bytes dirty_expire_centisecs dirty_writeback_centisecs page-cluster min_free_kbytes watermark_boost_factor watermark_scale_factor compaction_proactiveness max_map_count overcommit_memory zone_reclaim_mode stat_interval; do echo "vm.$k=$(rd /proc/sys/vm/$k)"; done | paste -sd' ' | fold -s -w 150
  echo "THP enabled=$(rd /sys/kernel/mm/transparent_hugepage/enabled) defrag=$(rd /sys/kernel/mm/transparent_hugepage/defrag) khugepaged/defrag=$(rd /sys/kernel/mm/transparent_hugepage/khugepaged/defrag)"
  echo "KSM run=$(rd /sys/kernel/mm/ksm/run) pages_sharing=$(rd /sys/kernel/mm/ksm/pages_sharing) full_scans=$(rd /sys/kernel/mm/ksm/full_scans)   MGLRU=$(rd /sys/kernel/mm/lru_gen/enabled) min_ttl_ms=$(rd /sys/kernel/mm/lru_gen/min_ttl_ms)"
  echo "kernel.nmi_watchdog=$(rd /proc/sys/kernel/nmi_watchdog) watchdog=$(rd /proc/sys/kernel/watchdog) soft_watchdog=$(rd /proc/sys/kernel/soft_watchdog) hung_task_timeout=$(rd /proc/sys/kernel/hung_task_timeout_secs) split_lock_mitigate=$(rd /proc/sys/kernel/split_lock_mitigate)"
  say "device power management"
  echo "pcie_aspm policy: $(rd /sys/module/pcie_aspm/parameters/policy)"
  echo "snd_hda_intel power_save=$(rd /sys/module/snd_hda_intel/parameters/power_save) controller=$(rd /sys/module/snd_hda_intel/parameters/power_save_controller)"
  echo "usb autosuspend default=$(rd /sys/module/usbcore/parameters/autosuspend)s; devices with control=on: $(grep -l '^on$' /sys/bus/usb/devices/*/power/control 2>/dev/null | wc -l) of $(ls /sys/bus/usb/devices/*/power/control 2>/dev/null | wc -l)"
  echo "sata link pm: $(cat /sys/class/scsi_host/host*/link_power_management_policy 2>/dev/null | sort | uniq -c | tr '\n' ' ')"
  echo "runtime-PM PCI devices active/suspended: $(cat /sys/bus/pci/devices/*/power/runtime_status 2>/dev/null | sort | uniq -c | tr '\n' ' ')"
  say "network"
  echo "tcp_congestion=$(rd /proc/sys/net/ipv4/tcp_congestion_control) default_qdisc=$(rd /proc/sys/net/core/default_qdisc) tcp_fastopen=$(rd /proc/sys/net/ipv4/tcp_fastopen)"
  for n in /sys/class/net/*; do [ "${n##*/}" = lo ] && continue; echo "${n##*/}: state=$(rd $n/operstate) speed=$(rd $n/speed) mtu=$(rd $n/mtu) wakeup=$(rd $n/device/power/wakeup)"; done
} > "$OUT"
echo "kernel-tune: $OUT"
