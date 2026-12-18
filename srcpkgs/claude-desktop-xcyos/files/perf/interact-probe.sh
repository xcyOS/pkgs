#!/bin/sh
# interact-probe.sh [SECONDS]
# Attributes CPU and GPU to the xcyOS desktop pieces while YOU interact:
# start it, then pan/zoom the canvas, open the dock/launcher, move windows
# for SECONDS (default 20). Prints, every 0.5 s, CPU% of syndr, yarrod,
# Xwayland, xwayland-satellite and xcy, plus GPU busy% and syndr camera
# position, so you can see which action makes which process burn CPU.
# (yarrod renders on the CPU: it holds no DRM device, only shm/memfd buffers.)
# Output: out/probe-<time>.tsv + summary on screen. Read-only.
. "$(dirname "$0")/lib.sh"
SECS=${1:-20}; OUTF="$OUT_DIR/probe-$(date +%H%M%S).tsv"
GPU=$(ls /sys/class/drm/card[0-9]/device/gpu_busy_percent 2>/dev/null | head -1)
# PROBE_COMMS picks other processes (claude-desktop-perf adds Claude's)
P=""; for c in ${PROBE_COMMS:-syndr yarrod Xwayland xwayland-satellite xcy}; do for p in $(pgrep -x "$c"); do P="$P $p"; done; done
ticks() { for p in $P; do gawk '{s=$0; r=0; for(i=length(s);i>0;i--) if(substr(s,i,1)==")"){r=i;break}; split(substr(s,r+2),f," "); printf "%d ", f[12]+f[13]}' /proc/$p/stat 2>/dev/null || printf '0 '; done; }
{ printf 't'; for p in $P; do printf '\t%s' "$(cat /proc/$p/comm)"; done; printf '\tgpu%%\tcamera\n'; } | tee "$OUTF"
echo "go: interact with the desktop now for ${SECS}s" >&2
a=$(ticks); t=0; n=$((SECS*2))
while [ "$t" -lt "$n" ]; do
  sleep 0.5; b=$(ticks)
  printf '%.1f' "$(gawk -v t="$t" 'BEGIN{print (t+1)/2}')"
  echo "$a|$b" | gawk -F'|' -v HZ="$HZ" '{ n=split($1,x," "); split($2,y," "); for(i=1;i<=n;i++) printf "\t%.0f", 100*(y[i]-x[i])/HZ/0.5 }'
  printf '\t%s\t%s\n' "$(cat $GPU 2>/dev/null)" "$(syndr msg camera 2>/dev/null | tr '\n' ' ' | cut -c1-40)"
  a=$b; t=$((t+1))
done | tee -a "$OUTF"
echo "probe: $OUTF" >&2
