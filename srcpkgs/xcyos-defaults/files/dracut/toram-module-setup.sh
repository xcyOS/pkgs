#!/bin/bash
# dracut module 94xcyos-toram (K15): the live medium's "run from memory"
# entries. It registers one hook at the cmdline stage, before dracut's
# own live-image code reads the command line.

check() {
    return 0
}

depends() {
    return 0
}

install() {
    inst_multiple sed mkdir
    inst_hook cmdline 20 "$moddir/xcyos-toram.sh"
}
