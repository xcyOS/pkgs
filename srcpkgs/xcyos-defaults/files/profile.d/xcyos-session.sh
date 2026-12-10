# /etc/profile.d/xcyos-session.sh - start the Wayland session on tty1.
#
# For regular users logging in on tty1 (the live user via live.autologin,
# installed users at the console login): exec the runit-native launcher,
# which picks the compositor from /etc/xcyos/session.conf. Every other tty,
# root, nested shells and SSH stay plain shells. XCYOS_SESSION_GUARD stops a
# crash loop from relaunching; ~/.config/xcyos/no-autostart opts out.
# Only people (uid >= 1000), and never under greetd: greetd starts its
# greeter (_greeter, GREETD_SOCK set) through a login shell on tty1, and
# the first installed system launched niri as the greeter account.
if [ "$(id -u)" -ge 1000 ] \
	&& [ -z "${GREETD_SOCK:-}" ] \
	&& [ "$(tty 2>/dev/null)" = "/dev/tty1" ] \
	&& [ -z "${WAYLAND_DISPLAY:-}" ] \
	&& [ -z "${XCYOS_SESSION_GUARD:-}" ] \
	&& [ ! -e "${HOME}/.config/xcyos/no-autostart" ] \
	&& command -v xcyos-session >/dev/null 2>&1; then
	XCYOS_SESSION_GUARD=1
	export XCYOS_SESSION_GUARD
	exec xcyos-session
fi
