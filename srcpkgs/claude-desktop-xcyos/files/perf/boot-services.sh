#!/bin/sh
# boot-services.sh [LABEL]
# Boot timeline and service cost on runit, without root:
#  - when each supervised service's daemon started, in seconds after kernel
#    start (from /proc/PID/stat starttime), so start order and gaps show up
#  - what each service costs since boot: CPU seconds, RSS, threads, wakeups
#  - the user session chain (greetd -> login -> compositor -> shell) timing
#  - services that ran and exited (one-shots parked in "sv down" / pause)
#  - cron/timer jobs and whether anything runs them
# Root adds: kernel dmesg boot gaps (see root-collect.sh). Output: out/boot-<label>.txt
. "$(dirname "$0")/lib.sh"
LABEL=${1:-$(date +%H%M%S)}
OUT="$OUT_DIR/boot-$LABEL.txt"
UP=$(cut -d' ' -f1 /proc/uptime)
st() { gawk -v HZ="$HZ" '{ s=$0; r=0; for(i=length(s);i>0;i--) if(substr(s,i,1)==")"){r=i;break}
        split(substr(s,r+2),f," "); printf "%.2f %.1f %d\n", f[20]/HZ, (f[12]+f[13])/HZ, f[18] }' "/proc/$1/stat" 2>/dev/null; }
rss() { gawk '$1=="VmRSS:"{print $2}' "/proc/$1/status" 2>/dev/null; }
vcs() { gawk '$1=="voluntary_ctxt_switches:"{print $2}' "/proc/$1/status" 2>/dev/null; }
descend() { # all descendants of $1
  for c in $(cat /proc/$1/task/*/children 2>/dev/null); do echo "$c"; descend "$c"; done; }

{
  echo "# boot-services $LABEL on $(hostname) at $(date -u +%FT%TZ), up ${UP}s, kernel $(uname -r)"
  say "kernel -> init"
  echo "init (pid 1) started at $(st 1 | cut -d' ' -f1)s after kernel start; runsvdir at $(st "$(pgrep -x runsvdir | head -1)" | cut -d' ' -f1)s"
  echo "cmdline: $(cat /proc/cmdline)"
  say "runit services: start offset (s after boot), daemon CPU since boot, RSS, wakeups/min of uptime"
  printf '%-26s %8s %7s %8s %8s %7s  %s\n' service start_s cpu_s rss_MB tree_MB wake/m state
  for d in /var/service/*/; do
    s=$(basename "$d")
    rs=$(pgrep -f "^runsv $s\$" | head -1)
    kids=$(cat /proc/$rs/task/*/children 2>/dev/null)
    main=""; for k in $kids; do [ "$(cat /proc/$k/comm)" = svlogd ] || main=$k; done
    if [ -z "$main" ]; then
      printf '%-26s %8s %7s %8s %8s %7s  %s\n' "$s" - - - - - "no process (exited / down / one-shot finished)"; continue; fi
    set -- $(st "$main"); start=$1; cpu=$2
    tree="$main $(descend "$main")"; t=0; tc=0; w=0
    for p in $tree; do r=$(rss "$p"); t=$((t+${r:-0})); c=$(st "$p" | cut -d' ' -f2); tc=$(gawk -v a="$tc" -v b="${c:-0}" 'BEGIN{print a+b}'); w=$((w+$(vcs "$p" || echo 0))); done
    printf '%-26s %8s %7s %8.1f %8.1f %7.0f  %s\n' "$s" "$start" "$tc" "$(gawk -v r="$(rss $main)" 'BEGIN{print r/1024}')" \
      "$(gawk -v r="$t" 'BEGIN{print r/1024}')" "$(gawk -v w="$w" -v u="$UP" 'BEGIN{print w/u*60}')" "$(cat /proc/$main/comm)$( [ "$(echo $tree | wc -w)" -gt 1 ] && echo " +$(( $(echo $tree | wc -w) - 1 )) children: $(for p in $tree; do cat /proc/$p/comm; done | sort | uniq -c | gawk '{printf "%s%s ", $2, ($1>1?"x"$1:"")}' | cut -c1-80)")"
  done | sort -k2 -n
  say "user session chain (start offset s, cpu s since start, RSS MB)"
  for c in greetd xcy-login syndr Xwayland xwayland-satellite yarrod yarro-agents xcy pipewire wireplumber pipewire-pulse dbus-daemon xdg-desktop-portal gnome-keyring-daemon steam claude-desktop; do
    for p in $(pgrep -x "$c" 2>/dev/null; pgrep -f "^/[^ ]*/$c( |\$)" 2>/dev/null); do echo "$p"; done
  done | sort -un | while read -r p; do set -- $(st "$p"); [ -n "${1:-}" ] || continue
    printf '%8ss  %7ss cpu  %7.1f MB  %-7s %s\n' "$1" "$2" "$(gawk -v r="$(rss $p)" 'BEGIN{print r/1024}')" "$p" "$(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-90)"; done | sort -n
  say "all processes by CPU seconds since they started (lifetime average load)"
  for p in /proc/[0-9]*; do pid=${p#/proc/}; set -- $(st "$pid"); [ -n "${2:-}" ] || continue
    gawk -v p="$pid" -v s="$1" -v c="$2" -v u="$UP" -v n="$(tr ' ' _ < $p/comm)" 'BEGIN{ if (c>=1) printf "%8.1f s cpu  %5.1f%% avg  started %7.1fs  %-7s %s\n", c, 100*c/(u-s+0.01), s, p, n }'; done | sort -nr | head -30
  say "kernel threads with notable CPU since boot (>1 s)"
  for p in $(ps -eo pid=,ppid= | gawk '$2==2{print $1}'); do set -- $(st "$p"); gawk -v c="${2:-0}" -v n="$(cat /proc/$p/comm 2>/dev/null)" 'BEGIN{ if (c>1) printf "%8.1f s  %s\n", c, n }'; done | sort -nr | head -15
  say "periodic jobs"
  echo "cron daemons running: $(pgrep -l -x 'crond|cron|snooze|fcron|dcron|cronie' | tr '\n' ' ')"
  for d in /etc/cron.hourly /etc/cron.daily /etc/cron.weekly /etc/cron.monthly /etc/cron.d; do [ -d "$d" ] && echo "$d: $(ls $d | tr '\n' ' ')"; done
  ls /var/spool/cron* 2>/dev/null
  say "loaded kernel modules not in use (refcount 0, no holders), possibly unneeded"
  gawk '$3==0 && $4=="-" { printf "%s(%dK) ", $1, $2/1024 } END { print "" }' /proc/modules | fold -w 160
  echo "total modules: $(wc -l < /proc/modules), size $(gawk '{s+=$2} END{printf "%.1f MB", s/1048576}' /proc/modules)"
} > "$OUT"
echo "boot-services: $OUT"
