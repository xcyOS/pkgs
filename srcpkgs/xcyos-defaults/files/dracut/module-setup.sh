#!/bin/bash
# dracut module 95xcyos-bootcount (ADR-X27): puts the boot guard's first
# stage into the initramfs. dracut has no dracut.conf key that installs a
# hook (`include+=` in a conf file is ignored; the lab's guard-early test
# proved it twice), so the hook needs this module. It only registers
# xcyos-bootcount.sh at the three hook points and brings the FAT drivers.

check() {
    return 0
}

depends() {
    return 0
}

installkernel() {
    hostonly="" instmods vfat fat nls_cp437 nls_iso8859_1
}

install() {
    inst_multiple mount umount cat cp mkdir
    inst_hook pre-mount 10 "$moddir/xcyos-bootcount.sh"
    inst_hook initqueue/timeout 90 "$moddir/xcyos-bootcount.sh"
    inst_hook emergency 10 "$moddir/xcyos-bootcount.sh"
}
