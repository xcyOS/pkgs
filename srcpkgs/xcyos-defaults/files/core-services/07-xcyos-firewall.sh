# 07-xcyos-firewall.sh -- sourced by runit stage 1, after the filesystems
# are mounted and before any service starts. Loads the firewall rules
# before the network can come up: the nftables service loads the same file,
# but it starts in stage 2 next to NetworkManager, and the lab found the
# table missing in the first second of stage 2 (2026-12-10).
[ -r /etc/nftables.conf ] && [ -x /usr/bin/nft ] && /usr/bin/nft -f /etc/nftables.conf || :
