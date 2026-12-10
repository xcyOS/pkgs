# /etc/runit/core-services/01-xcyos-gpu.sh -- sourced by runit stage 1
# after /run and /sys are mounted, before udev loads GPU drivers. Decides
# nouveau vs nvidia for this boot (xcy gpu policy, /run/modprobe.d).
[ -x /usr/bin/xcy ] && /usr/bin/xcy gpu policy || :
