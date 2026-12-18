#!/bin/sh
# xcyos-diag.sh: collect everything useful about an installed xcyOS into one
# text file for analysis. Read-only. Secrets are masked.
OUT="${OUT_DIR:-$HOME}/xcyos-diag-$(date -u +%Y%m%dT%H%M%SZ).txt"
TAILN=400
if [ "$(id -u)" -eq 0 ]; then echo "run as your normal user" >&2; exit 1; fi
if command -v sudo >/dev/null 2>&1; then ROOT=sudo; elif command -v doas >/dev/null 2>&1; then ROOT=doas; else ROOT=""; fi
if [ -n "$ROOT" ]; then
    if [ "$ROOT" = sudo ]; then sudo -n true 2>/dev/null || sudo -v || ROOT=""; else doas -n true 2>/dev/null || doas true || ROOT=""; fi
fi
if [ "$ROOT" = sudo ]; then ( while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done ) & fi
mask() {
    sed -E \
        -e 's/((psk|passphrase|password|passwd|secret|token|api[_-]?key|wep_key[0-9]?|private[_-]?key)[[:space:]]*[=:][[:space:]]*).*/\1<masked>/I' \
        -e 's/([0-9a-fA-F]{2}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}):[0-9a-fA-F]{2}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}/\1:xx:xx:xx/g'
}
sec() { printf '\n\n######## %s ########\n' "$*" >>"$OUT"; }
run() {
    printf '\n$ %s\n' "$*" >>"$OUT"
    if ! command -v "$1" >/dev/null 2>&1; then echo "($1: not installed)" >>"$OUT"; return; fi
    timeout 60 "$@" 2>&1 | mask >>"$OUT"
    echo "(exit ${?})" >>"$OUT"
}
rrun() {
    printf '\n# %s\n' "$*" >>"$OUT"
    if [ -z "$ROOT" ]; then echo "(skipped: needs root)" >>"$OUT"; return; fi
    if ! command -v "$1" >/dev/null 2>&1 && [ ! -x "$1" ]; then echo "($1: not installed)" >>"$OUT"; return; fi
    $ROOT timeout 120 "$@" 2>&1 | mask >>"$OUT"
}
ftail() {
    n="${2:-$TAILN}"
    printf '\n== %s (last %s lines) ==\n' "$1" "$n" >>"$OUT"
    if [ -r "$1" ]; then tail -n "$n" "$1" 2>&1 | mask >>"$OUT"
    elif [ -e "$1" ] && [ -n "$ROOT" ]; then $ROOT tail -n "$n" "$1" 2>&1 | mask >>"$OUT"
    else echo "(absent or unreadable)" >>"$OUT"; fi
}
fcat() { ftail "$1" 100000; }
echo "xcyos-diag: writing $OUT"
: >"$OUT"
sec "identity"
run date -u; run uname -a; fcat /etc/os-release; fcat /usr/share/xcyos/edition; run xcy version; run cat /proc/cmdline; run uptime; run id
sec "hardware"
run lscpu; run free -h; run lspci -nnk; run lsusb
fcat /sys/class/dmi/id/board_name; fcat /sys/class/dmi/id/bios_version; fcat /sys/class/dmi/id/bios_date
run cat /sys/firmware/efi/fw_platform_size
sec "xcy diagnostics"
run xcy doctor; run xcy verify; run xcy info; run xcy about; run xcy session status; run xcy gpu status; run xcy boot status; run xcy kernel status; run xcy repo health; run xcy crash list; run xcy audit; run xcy svc status; run xcy logs --errors
fcat /var/lib/xcyos/firstboot.json
ftail /var/log/xcyos/doctor.log
for f in /var/log/xcyos/install-*.log; do [ -e "$f" ] && ftail "$f" 600; done
for f in /var/log/xcyos/*.log; do case "$f" in */doctor.log | */install-*) ;; *) [ -e "$f" ] && ftail "$f" 200 ;; esac; done
run ls -la /var/log/xcyos
sec "kernel log (dmesg): errors and warnings"
rrun dmesg -T --level=emerg,alert,crit,err,warn
sec "kernel log: GPU, display, HDMI, DSC, firmware lines"
[ -n "$ROOT" ] && $ROOT dmesg -T 2>&1 | grep -iE 'nvidia|nouveau|drm|nvkm|simpledrm|efifb|hdmi|dsc|edid|vrr|amdgpu|gsp|firmware|i915|fbcon|backlight' | mask >>"$OUT"
sec "kernel log: whole boot (first 300 + last 600 lines)"
if [ -n "$ROOT" ]; then $ROOT dmesg -T 2>&1 | head -n 300 | mask >>"$OUT"; echo "....." >>"$OUT"; $ROOT dmesg -T 2>&1 | tail -n 600 | mask >>"$OUT"; fi
sec "NVIDIA / GPU driver"
run nvidia-smi; run nvidia-smi -q
fcat /proc/driver/nvidia/version; fcat /proc/driver/nvidia/params
for p in /sys/module/nvidia_drm/parameters/* /sys/module/nvidia/parameters/*; do [ -e "$p" ] && printf '%s = %s\n' "$p" "$(cat "$p" 2>/dev/null)" >>"$OUT"; done
run sh -c 'lsmod | grep -iE "nvidia|nouveau|drm|amdgpu|i915|simpledrm|video"'
run sh -c 'cat /etc/modprobe.d/*.conf /usr/lib/modprobe.d/*.conf 2>/dev/null'
run sh -c 'ls /etc/dracut.conf.d/ /usr/lib/dracut/dracut.conf.d/ 2>/dev/null; cat /etc/dracut.conf.d/*.conf 2>/dev/null'
run dkms status
run ls -la /dev/dri /dev/dri/by-path
run sh -c 'for c in /sys/class/drm/card[0-9]; do echo "$c -> $(readlink -f $c/device) driver=$(basename $(readlink $c/device/driver) 2>/dev/null) boot_vga=$(cat $c/device/boot_vga 2>/dev/null)"; done'
sec "displays: connectors, modes, EDID"
for c in /sys/class/drm/card*-*; do
    [ -e "$c/status" ] || continue
    printf '\n== %s: status=%s enabled=%s dpms=%s\n' "$c" "$(cat "$c/status")" "$(cat "$c/enabled" 2>/dev/null)" "$(cat "$c/dpms" 2>/dev/null)" >>"$OUT"
    head -n 40 "$c/modes" 2>/dev/null >>"$OUT"
    if [ "$(cat "$c/status")" = connected ]; then
        if command -v edid-decode >/dev/null 2>&1; then edid-decode "$c/edid" 2>&1 | mask >>"$OUT"
        elif command -v di-edid-decode >/dev/null 2>&1; then di-edid-decode <"$c/edid" 2>&1 | mask >>"$OUT"
        else echo "(no edid-decode; raw EDID hex)" >>"$OUT"; od -An -tx1 -v "$c/edid" >>"$OUT" 2>&1; fi
    fi
done
run drm_info; run wlr-randr; run syndr msg outputs; run syndr msg --json outputs
sec "graphics stacks"
run vulkaninfo --summary; run eglinfo -B; run glxinfo -B
run sh -c 'ls /usr/share/vulkan/icd.d /usr/share/glvnd/egl_vendor.d /usr/share/egl/egl_external_platform.d 2>/dev/null'
sec "session"
run sh -c 'env | grep -E "^(XDG_|WAYLAND|DISPLAY|DESKTOP|DBUS_SESSION|GBM|__GL|__EGL|LIBVA|WLR|AQ_|SYNDR|YARRO|XCY|QT_|GDK|MOZ_|ELECTRON|SDL_|NVD_|LANG|LC_|SHELL|TERM)" | sort'
run sh -c 'ls -la "$XDG_RUNTIME_DIR"; for f in "$XDG_RUNTIME_DIR"/*renderer* "$XDG_RUNTIME_DIR"/xcyos*; do [ -f "$f" ] && { echo "== $f"; cat "$f"; }; done'
run loginctl list-sessions; run sh -c 'loginctl show-session "$XDG_SESSION_ID" 2>&1'; run loginctl seat-status seat0
run sh -c 'ps -eo pid,ppid,user,etime,rss,args --sort=pid | grep -vE "\[k|ps -eo|grep" | cut -c1-220'
run sh -c 'for n in syndr yarrod yarro quickshell qs greetd xcy-login Xwayland xwayland-satellite pipewire wireplumber niri Hyprland mango labwc; do for p in $(pgrep -x "$n"); do echo "== $n pid $p"; ls -l /proc/$p/fd/1 /proc/$p/fd/2 2>/dev/null; done; done'
sec "syndr"
run syndr --version; run syndr msg state; run syndr msg settings get; run syndr msg debug-counters; run syndr msg bindings
fcat "${XDG_CONFIG_HOME:-$HOME/.config}/syndr/config.toml"; fcat "${XDG_CONFIG_HOME:-$HOME/.config}/syndr/settings.toml"; fcat /etc/xdg/syndr/config.toml
for f in "$HOME"/.local/state/syndr/* "$HOME"/.cache/syndr/*; do [ -f "$f" ] && ftail "$f" 300; done
sec "yarro"
run yarrod --version; run yarro --version; run yarrod msg status
for f in "$HOME"/.local/state/yarro/*.log "$HOME"/.local/state/yarro/safe-mode "$HOME"/.local/state/xcyos/*.log "$HOME"/.local/state/xcyos/*.json; do [ -f "$f" ] && ftail "$f" 300; done
run ls -la "$HOME/.local/state/yarro" "$HOME/.local/state/xcyos" "$HOME/.config/yarro"
for f in /tmp/xcyos-*.log "${XDG_RUNTIME_DIR:-/tmp}"/*.log; do [ -f "$f" ] && ftail "$f" 300; done
for f in "$HOME"/.local/share/xorg/*.log; do [ -f "$f" ] && ftail "$f" 200; done
sec "login: greetd, xcy-login"
fcat /etc/greetd/config.toml
run sh -c 'ls -la /etc/greetd /usr/libexec/xcy-login 2>&1'
run xcy greeter status; run xcy-login --version
for f in /var/log/greetd* /var/log/xcy-login* /var/lib/greetd/*.log; do [ -e "$f" ] && ftail "$f" 300; done
sec "services (runit)"
rrun sv status /var/service/*
run ls -la /var/service
sec "system log (socklog / svlogd)"
run ls -la /var/log /var/log/socklog
for f in /var/log/socklog/*/current; do [ -e "$f" ] && ftail "$f" 300; done
for f in /var/log/*/current; do case "$f" in /var/log/socklog/*) ;; *) [ -e "$f" ] && ftail "$f" 200 ;; esac; done
sec "every error / warning / crash line in the system log"
[ -n "$ROOT" ] && $ROOT sh -c 'cat /var/log/socklog/*/current /var/log/*/current 2>/dev/null' | grep -iE 'error|fail|warn|panic|segfault|denied|crash|core dump|abort|traceback|cannot|unable|timeout|not found|oom' | sort -u | tail -n 800 | mask >>"$OUT"
sec "packages (xbps)"
run sh -c 'xbps-query -l | wc -l'
run sh -c 'xbps-query -l | grep -iE " (xcy|xcyos|syndr|yarro|nvidia|linux|mesa|libdrm|wayland|greetd|pipewire|wireplumber|elogind|seatd|turnstile|limine|snapper|btrfs|quickshell|niri|hyprland|mango|labwc|dbus|xdg-desktop)"'
rrun xbps-pkgdb -a
run sh -c 'cat /etc/xbps.d/*.conf /usr/share/xbps.d/*.conf 2>/dev/null'
run xbps-install -nu; run xbps-query -O
sec "boot: Limine, EFI"
rrun efibootmgr -v
for f in /boot/limine.conf /boot/limine/limine.conf /boot/efi/limine.conf /boot/EFI/limine/limine.conf /boot/efi/EFI/limine/limine.conf; do [ -e "$f" ] && fcat "$f"; done
rrun sh -c 'ls -laR /boot | head -n 200'
fcat /etc/default/limine
sec "storage: disks, btrfs, snapper"
run lsblk -o NAME,SIZE,TYPE,FSTYPE,FSVER,LABEL,MOUNTPOINTS,MODEL,ROTA
run findmnt -t btrfs,vfat,ext4,xfs,tmpfs,swap
fcat /etc/fstab; run df -hT; run swapon --show
rrun btrfs filesystem usage /; rrun btrfs subvolume list /; rrun btrfs subvolume get-default /; rrun btrfs device stats /
rrun snapper list-configs; rrun snapper -c root list
sec "audio"
run wpctl status; run pactl info; run aplay -l
sec "network (no keys)"
run ip -br link; run ip -br addr; run ip route; run sh -c 'cat /etc/resolv.conf'; run nmcli device status; run iwctl station list
run sh -c 'ping -c 2 -W 3 1.1.1.1'
sec "power, cpu"
run sh -c 'cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference /sys/devices/system/cpu/amd_pstate/status 2>&1'
run sensors
run sh -c 'cat /sys/kernel/sched_ext/state /sys/kernel/sched_ext/root/ops 2>&1'
sec "done"
command -v xcy >/dev/null 2>&1 && xcy report --output "${OUT%.txt}.report.tar" >/dev/null 2>&1 && echo "also wrote ${OUT%.txt}.report.tar"
echo "xcyos-diag: done -> $OUT ($(du -h "$OUT" | cut -f1))"
