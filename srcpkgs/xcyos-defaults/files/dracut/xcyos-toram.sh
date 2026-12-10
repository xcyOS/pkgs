# xcyOS live medium: run from memory only when it fits (the image
# build writes the menu's words and does the arithmetic). The boot menu's RAM
# entries say xcyos.toram=<MiB>, the memory the build measured that a
# copy of the system image needs. With that much, dracut is told to copy
# (rd.live.ram); with less, the system runs from the medium and says so,
# where it used to stand still with a full tmpfs. Never fatal, plain
# POSIX sh.
if xcyos_need=$(getarg xcyos.toram=) || getargbool 0 xcyos.toram; then
    case "$xcyos_need" in '' | *[!0-9]*) xcyos_need=8192 ;; esac
    xcyos_have=$(sed -n 's/^MemTotal: *\([0-9]*\) kB$/\1/p' /proc/meminfo)
    case "$xcyos_have" in '' | *[!0-9]*) xcyos_have=0 ;; esac
    xcyos_have=$((xcyos_have / 1024))
    if [ "$xcyos_have" -ge "$xcyos_need" ]; then
        mkdir -p /etc/cmdline.d
        echo "rd.live.ram=1" >/etc/cmdline.d/90-xcyos-toram.conf
    else
        warn "xcyOS: this machine has $xcyos_have MiB of memory and running from memory needs $xcyos_need: running from the medium (do not remove it)"
    fi
    unset xcyos_need xcyos_have
fi
