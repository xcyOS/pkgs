# xcy update post-update hook (claude-desktop-xcyos): Claude Desktop is not
# in any xcyOS repository (Anthropic's licence), so `xcy update` builds the
# newest release from Anthropic's signed APT repository here and installs
# it. Only where Claude Desktop is installed; a failure is logged by xcy
# update and never stops it.
xbps-query -p pkgver claude-desktop >/dev/null 2>&1 || exit 0
exec /usr/libexec/claude-desktop-xcyos/update.sh --yes --no-self-update </dev/null
