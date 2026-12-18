#!/bin/sh
# verify-initramfs.sh: read-only check of the new host-only initramfs images before reboot.
# Run in kitty:  sh ~/xcyos-diag/verify-initramfs.sh
OUT="${OUT_DIR:-$HOME/xcyos-diag}/verify-initramfs.txt"
sudo sh -c '
for k in /boot/initramfs-*.img; do
  echo "=== $k ($(du -h "$k" | cut -f1))"
  command -v lsinitrd >/dev/null || { echo "no lsinitrd"; continue; }
  lsinitrd "$k" > /tmp/.lsinitrd.$$ 2>&1; echo "lsinitrd exit=$? lines=$(wc -l < /tmp/.lsinitrd.$$)"
  echo "-- dracut modules:"; lsinitrd -m "$k" 2>&1 | tail -n +1 | head -40
  echo "-- storage/fs kernel modules:"; grep -E "btrfs|nvme|ahci|xhci|libcrc32c|zstd|amdgpu|vfat" /tmp/.lsinitrd.$$ | awk "{print \$NF}" | head -40
  echo "-- root/resume/cmdline config:"; lsinitrd -f etc/cmdline.d/00-btrfs.conf "$k" 2>/dev/null; ls_out=$(grep -E "cmdline.d|hostonly" /tmp/.lsinitrd.$$ | awk "{print \$NF}"); echo "$ls_out"
  rm -f /tmp/.lsinitrd.$$
done
echo "=== kernel builtins (no module needed):"
for v in $(ls /lib/modules); do echo "$v: $(grep -c -E "nvme|btrfs" /lib/modules/$v/modules.builtin) builtin nvme/btrfs lines: $(grep -E "nvme.ko|btrfs.ko" /lib/modules/$v/modules.builtin | tr "\n" " ")"; done
' > "$OUT" 2>&1
echo "verify-initramfs: done -> $OUT"
