# xcyOS boot guard, stage 1 (ADR-X27; the same logic is in `xcy` and
# tested there). dracut sources this from the pre-mount, initqueue/timeout
# and emergency hooks, so a root that never appears is counted too. Once
# per boot: while xcy staged a fallback menu on the boot partition (named
# by xcyos.boot=<fs uuid>), count this attempt there; at attempt 2 put the
# staged menu in place, so the next boot starts the pre-update snapshot.
# Never fatal, plain POSIX sh (xcy itself is not in the initramfs). The
# once-per-boot marker is written only once the partition is mounted: a
# boot partition that is not there yet at pre-mount is tried again by the
# timeout and emergency hooks, instead of never being counted.
if [ ! -e /run/xcyos-bootcount ] && xcyos_uuid=$(getarg xcyos.boot=) && [ -n "$xcyos_uuid" ]; then
    xcyos_m=/run/xcyos-boot
    mkdir -p "$xcyos_m"
    if mount -t vfat -o rw,noatime "/dev/disk/by-uuid/$xcyos_uuid" "$xcyos_m" 2>/dev/null; then
        echo 0 >/run/xcyos-bootcount
        if [ -d "$xcyos_m/xcyos/armed" ]; then
            xcyos_n=$(cat "$xcyos_m/xcyos/attempts" 2>/dev/null)
            case "$xcyos_n" in '' | *[!0-9]*) xcyos_n=0 ;; esac
            xcyos_n=$((xcyos_n + 1))
            echo "$xcyos_n" >"$xcyos_m/xcyos/attempts"
            echo "$xcyos_n" >/run/xcyos-bootcount
            if [ "$xcyos_n" -ge 2 ]; then
                cp -R "$xcyos_m/xcyos/armed/." "$xcyos_m/"
            fi
        fi
        umount "$xcyos_m"
    fi
    unset xcyos_uuid xcyos_m xcyos_n
fi
