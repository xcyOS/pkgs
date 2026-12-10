# 06-xcyos-rshared.sh -- shared mount propagation on / (runit core service)
# systemd makes / shared at boot; rootless Podman and Flatpak sandboxes
# need it, and runit does not do it (an idea from Odyssey).
mount --make-rshared / 2>/dev/null || true
