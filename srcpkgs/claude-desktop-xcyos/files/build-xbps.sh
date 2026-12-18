#!/usr/bin/env bash
# Repackage an upstream Claude Desktop Debian binary release for Void x86_64 glibc.
# Usage: build-xbps.sh DEB [EXPECTED_SHA256]
# The version comes from the Debian control file. REVISION overrides the
# XBPS revision (default 4). Builds two packages:
#   claude-desktop          the app, its desktop integration and the launcher
#   claude-desktop-cowork   the Cowork VM stack (QEMU, OVMF links, virtiofsd,
#                           vhost_vsock at boot); update.sh installs it only
#                           on a CPU with VT-x or AMD-V.
# CLAUDE_VOID_DATA puts repo/ and the build directory somewhere else than
# next to this script (the xcyOS package installs the scripts read-only).
# CLAUDE_VOID_GNOME=1 keeps the GNOME Shell search provider (needs gjs).
set -euo pipefail
umask 022

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
deb=${1:?usage: build-xbps.sh DEB [EXPECTED_SHA256]}
expected=${2:-}
revision=${REVISION:-4}
data=${CLAUDE_VOID_DATA:-$here}

for tool in ar tar xz zstd sha256sum xbps-create xbps-rindex; do
  command -v "$tool" >/dev/null || { printf 'Missing tool: %s\n' "$tool" >&2; exit 1; }
done
if [ -n "$expected" ]; then
  printf '%s  %s\n' "$expected" "$deb" | sha256sum -c -
fi
mkdir -p "$data"
tmp=$(mktemp -d "$data/.build.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/control" "$tmp/stage" "$tmp/cowork" "$data/repo"
# Extract a deb member (control/data) whatever its compression.
deb_extract() {
  local member flag
  member=$(ar t "$deb" | grep -m1 "^$1\.tar") || { printf 'No %s in %s\n' "$1" "$deb" >&2; exit 1; }
  case $member in
    *.xz) flag=-J ;; *.zst) flag=--zstd ;; *.gz) flag=-z ;; *) flag= ;;
  esac
  ar p "$deb" "$member" | tar $flag -xpf - -C "$2" --no-same-owner
}
deb_extract control "$tmp/control"
control="$tmp/control/control"
grep -qx 'Package: claude-desktop' "$control"
grep -qx 'Architecture: amd64' "$control"
version=$(sed -n 's/^Version: //p' "$control")
[[ $version =~ ^[0-9]+(\.[0-9]+)*$ ]] || { printf 'Unexpected version: %s\n' "$version" >&2; exit 1; }
pkgver="claude-desktop-${version}_${revision}"
cowork_pkgver="claude-desktop-cowork-${version}_${revision}"
deb_extract data "$tmp/stage"
app="$tmp/stage/usr/lib/claude-desktop"
[ -x "$app/claude-desktop" ] && [ -x "$app/resources/cowork-linux-helper" ] \
  || { printf 'Unexpected package layout\n' >&2; exit 1; }

# Do through package-owned files what the Debian postinst does at runtime.
# APT repository and Ubuntu AppArmor registration are intentionally skipped.
# The GNOME Shell search provider runs on gjs (about 40 MB of SpiderMonkey)
# and only GNOME Shell asks it anything, so it is opt-in.
gnome=${CLAUDE_VOID_GNOME:-0}
provider="$app/resources/gnome-search-provider"
if [ "$gnome" = 1 ]; then
  install -Dm644 "$provider/com.anthropic.Claude.search-provider.ini" \
    "$tmp/stage/usr/share/gnome-shell/search-providers/com.anthropic.Claude.search-provider.ini"
  install -Dm644 "$provider/com.anthropic.Claude.SearchProvider.service" \
    "$tmp/stage/usr/share/dbus-1/services/com.anthropic.Claude.SearchProvider.service"
fi
# .mcpb, .dxt and .skill MIME types (shared-mime-info cache refreshed by hooks).
if [ -f "$app/resources/linux-mime/com.anthropic.Claude.xml" ]; then
  install -Dm644 "$app/resources/linux-mime/com.anthropic.Claude.xml" \
    "$tmp/stage/usr/share/mime/packages/com.anthropic.Claude.xml"
fi
# `ccd` terminal launcher, linked only when the build ships one.
if [ -x "$app/resources/bin/ccd" ]; then
  ln -s ../lib/claude-desktop/resources/bin/ccd "$tmp/stage/usr/bin/ccd"
fi
# App icon: keep the Claude logo wherever launchers and docks look for it.
# Upstream ships hicolor PNGs named claude-desktop (the .desktop Icon=) and a
# 512 px logo in resources/icon.png. Add the 512 px size, a pixmaps fallback,
# and com.anthropic.Claude aliases for docks that resolve icons by app_id.
hicolor="$tmp/stage/usr/share/icons/hicolor"
if [ -f "$app/resources/icon.png" ]; then
  [ -f "$hicolor/512x512/apps/claude-desktop.png" ] \
    || install -Dm644 "$app/resources/icon.png" "$hicolor/512x512/apps/claude-desktop.png"
  [ -e "$tmp/stage/usr/share/pixmaps/claude-desktop.png" ] || [ -L "$tmp/stage/usr/share/pixmaps/claude-desktop.png" ] \
    || install -Dm644 "$app/resources/icon.png" "$tmp/stage/usr/share/pixmaps/claude-desktop.png"
fi
icons=$(find "$hicolor" -path '*/apps/claude-desktop.*' 2>/dev/null || true)
[ -n "$icons" ] || { printf 'No Claude icon found in the package\n' >&2; exit 1; }
while IFS= read -r icon; do
  ln -sfn "${icon##*/}" "${icon%/*}/com.anthropic.Claude.${icon##*.}"
done <<<"$icons"
ln -sfn claude-desktop.png "$tmp/stage/usr/share/pixmaps/com.anthropic.Claude.png" 2>/dev/null || true
install -Dm644 "$tmp/stage/usr/share/doc/claude-desktop/copyright" \
  "$tmp/stage/usr/share/licenses/claude-desktop/copyright"
rm -rf -- "$tmp/stage/usr/share/lintian"
install -m755 "$here/package-hooks.sh" "$tmp/stage/INSTALL"
install -m755 "$here/package-hooks.sh" "$tmp/stage/REMOVE"

# Launcher: Wayland-native on a Wayland session, plus the user's flags file
# (see xcyos/claude-desktop-launch). It takes /usr/bin/claude-desktop only
# when upstream ships that as a link, so no file from the .deb changes.
launch="$tmp/stage/usr/libexec/claude-desktop-xcyos/launch"
install -Dm755 "$here/xcyos/claude-desktop-launch" "$launch"
if [ -L "$tmp/stage/usr/bin/claude-desktop" ] || [ ! -e "$tmp/stage/usr/bin/claude-desktop" ]; then
  rm -f -- "$tmp/stage/usr/bin/claude-desktop"
  mkdir -p "$tmp/stage/usr/bin"
  ln -s ../libexec/claude-desktop-xcyos/launch "$tmp/stage/usr/bin/claude-desktop"
fi
install -Dm644 "$here/xcyos/flags.conf" "$tmp/stage/etc/claude-desktop/flags.conf"

# Cowork, in its own package: edk2-ovmf owns /usr/share/OVMF -> edk2. Claude
# probes Debian's flat OVMF_CODE_4M.fd path and derives OVMF_VARS_4M.fd from
# it. Add links in the actual target directory without replacing the
# distro-owned symlink.
mkdir -p "$tmp/cowork/usr/share/edk2"
ln -s x64/OVMF_CODE.4m.fd "$tmp/cowork/usr/share/edk2/OVMF_CODE_4M.fd"
ln -s x64/OVMF_VARS.4m.fd "$tmp/cowork/usr/share/edk2/OVMF_VARS_4M.fd"

# Cowork: the guest agent connects over vsock, so load vhost_vsock at boot
# through Void's runit modules-load step. Only machines that run Cowork
# carry this, so the others never load the module.
mkdir -p "$tmp/cowork/usr/lib/modules-load.d"
printf 'vhost_vsock\n' > "$tmp/cowork/usr/lib/modules-load.d/claude-desktop.conf"
install -Dm644 "$tmp/stage/usr/share/doc/claude-desktop/copyright" \
  "$tmp/cowork/usr/share/licenses/claude-desktop-cowork/copyright"
install -m755 "$here/xcyos/cowork-hooks.sh" "$tmp/cowork/INSTALL"

# Preserve upstream sandbox permissions (4755), including its SUID fallback.
# Direct ELF dependencies, dlopen'd libraries, runtime helpers and the
# Claude Code sandbox tools (bubblewrap, socat). The portal backend is the
# desktop's choice (xcyOS ships its own), so only the portal frontend here.
packages='gtk+3 glib atk at-spi2-atk at-spi2-core libnotify nss nspr libdrm libgbm libxcb libsecret libXtst libuuid alsa-lib libpipewire cairo libcups dbus-libs expat libgcc libstdc++ eudev-libudev libX11 libXcomposite libXdamage libXext libXfixes libXrandr libxkbcommon libcap-ng libseccomp xdg-utils desktop-file-utils shared-mime-info hicolor-icon-theme xdg-desktop-portal ca-certificates bubblewrap socat'
[ "$gnome" = 1 ] && packages="$packages gjs"
printf -v deps '%s>=0 ' $packages
deps="glibc>=2.34 $deps"
cowork_deps="claude-desktop>=${version}_${revision} qemu-system-amd64>=0 qemu-img>=0 edk2-ovmf>=0 virtiofsd>=0"
(
  cd "$data/repo"
  xbps-create -q -A x86_64 -n "$pkgver" \
    -s 'Claude Desktop by Anthropic (prebuilt)' \
    -m 'Local Void repackager (xcyOS)' -H 'https://claude.ai/download' \
    -l 'Proprietary' -D "$deps" -F /etc/claude-desktop/flags.conf "$tmp/stage"
  xbps-create -q -A x86_64 -n "$cowork_pkgver" \
    -s 'Claude Desktop Cowork VM stack (QEMU, OVMF, virtiofsd, vsock)' \
    -m 'Local Void repackager (xcyOS)' -H 'https://claude.ai/download' \
    -l 'Proprietary' -D "$cowork_deps" "$tmp/cowork"
  xbps-rindex -f -a "${pkgver}.x86_64.xbps" "${cowork_pkgver}.x86_64.xbps"
  sha256sum "${pkgver}.x86_64.xbps" "${cowork_pkgver}.x86_64.xbps" > SHA256SUMS
)
printf 'Created %s/repo/%s.x86_64.xbps and %s.x86_64.xbps\n' "$data" "$pkgver" "$cowork_pkgver"
