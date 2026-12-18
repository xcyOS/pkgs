#!/bin/sh
# XBPS hook of claude-desktop-cowork: load vhost_vsock now, so Cowork works
# before the next boot (modules-load.d covers later boots). Only on the
# running system, never into another root.
case "$1" in
  post)
    if [ "$(pwd)" = / ] && [ -e /proc/modules ] && ! grep -q '^vhost_vsock ' /proc/modules; then
      modprobe vhost_vsock 2>/dev/null || true
    fi
    ;;
esac
exit 0
