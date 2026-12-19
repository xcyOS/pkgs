#!/bin/sh
# Tests for xcyos/claude-desktop-launch: backend choice and flags files.
set -eu
here=$(cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
printf '#!/bin/sh\nprintf "%%s\\n" "$@"\n' > "$tmp/bin"; chmod 755 "$tmp/bin"
fail=0
run() { CLAUDE_DESKTOP_BIN="$tmp/bin" XDG_CONFIG_HOME="$tmp/cfg" CLAUDE_DESKTOP_SECRETS_SERVICE="${svc:-$tmp/none}" sh "$here/xcyos/claude-desktop-launch" "$@" | tr '\n' ' '; }
check() { # name got want
  if [ "$2" = "$3" ]; then echo "PASS: $1"; else echo "FAIL: $1: got [$2] want [$3]"; fail=1; fi
}
mkdir -p "$tmp/cfg"
check "wayland session" "$(WAYLAND_DISPLAY=wayland-1 run claude://x)" \
  "--ozone-platform=wayland --enable-features=WaylandWindowDecorations claude://x "
check "x11 session: no backend flag" "$(WAYLAND_DISPLAY='' run x)" "x "
check "forced x11" "$(WAYLAND_DISPLAY=w CLAUDE_DESKTOP_X11=1 run)" "--ozone-platform=x11 "
printf '# comment\n  --renderer-process-limit=2   # trailing\n\n--foo --bar\n' > "$tmp/cfg/claude-desktop-flags.conf"
check "user flags file" "$(WAYLAND_DISPLAY='' run arg)" "--renderer-process-limit=2 --foo --bar arg "
rm "$tmp/cfg/claude-desktop-flags.conf"
# the keyring (cx 2026-12-17: XDG_CURRENT_DESKTOP=syndr got the basic store)
touch "$tmp/secrets.service"
check "syndr + secret service: libsecret store" \
  "$(svc=$tmp/secrets.service XDG_CURRENT_DESKTOP=syndr WAYLAND_DISPLAY='' run)" "--password-store=gnome-libsecret "
check "syndr, no secret service: left to the app" "$(XDG_CURRENT_DESKTOP=syndr WAYLAND_DISPLAY='' run x)" "x "
check "GNOME: the app picks itself" "$(svc=$tmp/secrets.service XDG_CURRENT_DESKTOP=GNOME WAYLAND_DISPLAY='' run x)" "x "
check "explicit argument wins" \
  "$(svc=$tmp/secrets.service XDG_CURRENT_DESKTOP=syndr WAYLAND_DISPLAY='' run --password-store=basic)" "--password-store=basic "
check "override variable" \
  "$(CLAUDE_DESKTOP_PASSWORD_STORE=kwallet6 XDG_CURRENT_DESKTOP=syndr WAYLAND_DISPLAY='' run)" "--password-store=kwallet6 "
exit $fail
