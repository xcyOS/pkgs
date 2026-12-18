#!/bin/sh
# run-all.sh [LABEL]: the whole non-root deep pass in ~8 minutes.
# Then, for the root half:  sh root-collect.sh  and  sh trace-frames.sh
# For a leak hunt, run separately and longer:  sh leak-watch.sh 60 30 long
# For interaction cost (pan/zoom/dock):         sh interact-probe.sh 20
cd "$(dirname "$0")" || exit 1
L=${1:-$(date +%Y%m%dT%H%M)}
sh cpu-threads.sh 10 18 "$L"   # 3 min
sh io-pressure.sh 20 "$L"
sh gpu-drm.sh 20 "$L"
sh mem-audit.sh "$L"
sh boot-services.sh "$L"
sh kernel-tune.sh "$L"
sh bloat-audit.sh "$L"
echo "all outputs: $(pwd)/out/*-$L.txt"
