#!/bin/sh
# Read-only: the root sections the first run did not reach.
OUT="${OUT_DIR:-$HOME/xcyos-diag}/root-rest.txt"
sudo sh -c '
s() { printf "\n######## %s ########\n" "$*"; }
s "efibootmgr -v"; efibootmgr -v
s "limine configs"; for f in /boot/limine.conf /boot/limine/limine.conf /boot/EFI/limine/limine.conf /boot/EFI/BOOT/limine.conf; do [ -e "$f" ] && { echo "== $f"; cat "$f"; }; done
s "/boot listing"; ls -laR /boot | head -n 200
s "btrfs filesystem usage /"; btrfs filesystem usage /
s "btrfs subvolume list /"; btrfs subvolume list /
s "btrfs subvolume get-default /"; btrfs subvolume get-default /
s "btrfs device stats /"; btrfs device stats /
s "snapper list-configs"; snapper list-configs
s "snapper -c root list"; snapper -c root list
s "xcy doctor (root)"; xcy doctor
s "xcy boot status"; xcy boot status
s "xcy kernel status"; xcy kernel status
s "xbps-pkgdb -a"; timeout 600 xbps-pkgdb -a; echo "(exit $?)"
s "done"
' >"$OUT" 2>&1
echo "root-rest: done -> $OUT"
