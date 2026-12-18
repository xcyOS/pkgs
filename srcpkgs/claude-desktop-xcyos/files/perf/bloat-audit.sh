#!/bin/sh
# bloat-audit.sh [LABEL]
# Finds installed weight this machine does not use, checked against its real
# hardware (lspci/sysfs): firmware and drivers for absent hardware (NVIDIA,
# Broadcom, Wi-Fi, Bluetooth, Intel GPU media), VM guest tools, live-ISO
# tooling, extra kernels/initramfs, dev headers, desktop-environment leftovers,
# caches. Ranks by installed size. Suggests nothing destructive; output only.
# Output: out/bloat-<label>.txt
. "$(dirname "$0")/lib.sh"
LABEL=${1:-$(date +%H%M%S)}
OUT="$OUT_DIR/bloat-$LABEL.txt"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# hardware facts
PCI=$(for d in /sys/bus/pci/devices/*; do echo "$(cat $d/vendor) $(cat $d/class)"; done)
has_vendor() { echo "$PCI" | grep -q "^$1"; }
HAS_NV=no; has_vendor 0x10de && HAS_NV=yes
HAS_INTELGPU=no; echo "$PCI" | grep -q '^0x8086 0x03' && HAS_INTELGPU=yes
HAS_WIFI=no; ls -d /sys/class/net/*/wireless >/dev/null 2>&1 && HAS_WIFI=yes
HAS_BT=no; [ -n "$(ls /sys/class/bluetooth 2>/dev/null)" ] && HAS_BT=yes
HAS_BCM=no; has_vendor 0x14e4 && HAS_BCM=yes
HAS_REALTEK=no; has_vendor 0x10ec && HAS_REALTEK=yes
VM=no; grep -qE 'hypervisor' /proc/cpuinfo && VM=yes

# name size_bytes manual(yes/no)
xbps-query -m | sed 's/-[^-]*$//' | sort -u > "$TMP/manual"
xbps-query -l | gawk '{print $2}' | while read -r pv; do
  n=${pv%-*}; s=$(xbps-query -p installed_size "$n" 2>/dev/null)
  printf '%s %s\n' "$n" "$s"; done |
  gawk '{ v=$2; u=$3; if (u=="KB") v*=1024; else if (u=="MB") v*=1048576; else if (u=="GB") v*=1073741824
          else { m=v; if (m ~ /KB$/) v=m*1024; else if (m ~ /MB$/) v=m*1048576; else if (m ~ /GB$/) v=m*1073741824; else if (m ~ /B$/) v=m+0 }
          printf "%s %.0f\n", $1, v }' > "$TMP/sizes"

flag() { # pattern reason
  grep -E "^($1) " "$TMP/sizes" | while read -r n s; do
    m=no; grep -qx "$n" "$TMP/manual" && m=yes
    rd=$(xbps-query -X "$n" 2>/dev/null | wc -l)
    printf '%010.0f %-34s %8.1f MB  manual=%-3s needed-by=%-3s %s\n' "$s" "$n" "$(gawk -v s="$s" 'BEGIN{print s/1048576}')" "$m" "$rd" "$2"; done; }

{
  echo "# bloat-audit $LABEL on $(hostname) at $(date -u +%FT%TZ)"
  echo "# hardware: nvidia=$HAS_NV intel-gpu=$HAS_INTELGPU wifi=$HAS_WIFI bluetooth=$HAS_BT broadcom=$HAS_BCM realtek=$HAS_REALTEK vm=$VM"
  echo "# $(wc -l < "$TMP/sizes") packages, $(gawk '{s+=$2} END{printf "%.2f GB", s/1073741824}' "$TMP/sizes") installed; $(wc -l < "$TMP/manual") manual"
  say "candidates (size, manual?, how many packages need it, why)"
  {
    [ $HAS_NV = no ] && flag 'nvidia[0-9a-z-]*|linux-firmware-nvidia|libnvidia.*|nvidia-.*|nv-codec-headers|libva-vdpau-driver|xf86-video-nouveau|mesa-nouveau.*' "no NVIDIA GPU"
    [ $HAS_INTELGPU = no ] && flag 'intel-media-driver|libva-intel-driver|intel-video-accel|mesa-vulkan-intel|vulkan-intel|xf86-video-intel|intel-gpu-tools|libvpl|intel-compute-runtime|intel-gmmlib' "no Intel GPU (i5-7600K iGPU not in use / not exposed)"
    [ $HAS_WIFI = no ] && flag 'iwd|wpa_supplicant|wireless_tools|iw|linux-firmware-network|wifi-firmware|b43-firmware|broadcom-wl-dkms' "no Wi-Fi adapter"
    [ $HAS_BT = no ] && flag 'bluez|bluez-alsa|blueman|bluetuith|libspa-bluetooth|overskride' "no Bluetooth adapter"
    [ $HAS_BCM = no ] && flag 'linux-firmware-broadcom|broadcom-.*' "no Broadcom device"
    [ $VM = no ] && flag 'virtualbox-ose-guest.*|open-vm-tools|qemu-ga|spice-vdagent|xf86-video-vmware|xf86-video-qxl|hyperv-daemons' "bare metal, not a VM"
    flag 'dracut-network|squashfs-tools|xorriso|grub-.*efi|syslinux|memtest86\+|calamares.*|xcyos-live.*|.*-live|ventoy.*|archiso|mkinitcpio' "live-ISO / installer tooling"
    flag 'linux[0-9.]+|linux-headers|linux[0-9.]+-headers|dkms' "kernel/headers: keep running kernel ($(uname -r)) + one fallback"
    flag 'gcc|gcc-.*|clang.*|llvm[0-9]*|cmake|meson|ninja|rust|cargo|go|base-devel|autoconf|automake|make|pkg-config' "toolchain: only needed for building"
    flag 'Waybar|swaybg|swayidle|swaylock|hyprland.*|hyprlock|hypridle|niri|mango.*|ironbar|xfce4.*|labwc|sway|wofi|rofi.*|dunst|mako|fuzzel|foot|alacritty|kitty|ghostty|wezterm' "other desktop / alternative terminal (keep the one you use)"
    flag 'gvfs-afc|gvfs-mtp|gvfs-gphoto2|gvfs-smb|gvfs-goa|gvfs-google|gnome-online-accounts|tracker.*|localsearch|evolution-data-server' "desktop integration daemons for phones/cameras/cloud"
    flag 'espeakup|espeak-ng|orca|brltty|speech-dispatcher' "accessibility speech (live-ISO default)"
    flag 'cups.*|system-config-printer|gutenprint|hplip|foomatic.*|sane.*' "printing/scanning"
    flag 'flatpak|snapd|appimagelauncher' "extra app store runtimes"
    flag 'man-pages.*|mdocml|texinfo|.*-doc' "documentation"
  } | sort -u | sort -nr | cut -d' ' -f2-
  say "largest 30 packages"
  sort -k2 -nr "$TMP/sizes" | head -30 | gawk '{ printf "%8.1f MB  %s\n", $2/1048576, $1 }'
  say "orphans (auto-installed, nothing depends on them)"; xbps-query -O 2>/dev/null | head -40
  say "kernels and boot images"
  ls -la /boot 2>/dev/null | gawk 'NR>1'; echo "running: $(uname -r)"; ls /usr/lib/modules
  du -sh /usr/lib/modules/* 2>/dev/null
  say "caches and big dirs (readable parts)"
  du -sh /var/cache/xbps ~/.cache /usr/share/doc /usr/share/locale /usr/share/fonts /usr/share/icons /usr/lib/firmware /usr/share/man 2>/dev/null
  echo "locales generated: $(locale -a 2>/dev/null | wc -l); firmware dirs (top): $(du -sm /usr/lib/firmware/* 2>/dev/null | sort -nr | head -10 | gawk '{printf "%s=%sMB ", substr($2,20), $1}')"
  say "firmware actually loaded this boot (needs root dmesg; see root-collect.sh)"
} > "$OUT"
echo "bloat-audit: $OUT"
