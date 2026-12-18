# Baseline: Claude Desktop on the first real xcyOS install (2026-12-17)

These are the numbers every later run is compared against
(`claude-desktop-perf baseline after`). They were measured read-only. Claude
Desktop was never restarted for them.

**Machine.** i5-7600K (4C/4T, VT-x), 16 GB RAM, RX 580 8 GB (amdgpu), NVMe,
btrfs + zram, kernel 7.3.8-xcyos_2. The desktop is xcyOS premier (syndr +
yarro), 2560x1440 at 75 Hz, scale 1.25, 10-bit.

**Claude Desktop.** 19.28495.1 (Electron 45.7.0), upstream repackager
revision 3: no launcher, Cowork stack and gjs installed. The window is
native Wayland (`ELECTRON_OZONE_PLATFORM_HINT=wayland` from the session).
The state was window visible and focused, a chat streaming, Cowork idle (no
VM running), and Steam active in the background.

## Per role (2026-12-17 22:33 to 22:40 UTC)

| role | procs | PSS MB | USS MB | CPU % of a core | wakeups/s | VRAM MB |
|---|---|---|---|---|---|---|
| renderer | 1 | 828 to 886 | 799 to 855 | 14.9 to 19.4 (2 s windows: 7 to 60) | 302 to 494 | 0 |
| main (browser) | 1 | 256 to 269 | 216 to 227 | 4.2 to 4.6 | 239 to 407 | 0 (one DRM client, 2 MB GTT) |
| gpu | 1 | 116 to 118 | 91 to 92 | 7.9 to 10.4 | 555 to 603 | 238 to 239 (gfx 0.6 to 1.2 %) |
| utility:node | 3 | 114 | 73 | 0.0 | 1 | 0 |
| utility:network | 1 | 36 | 23 | 0.3 to 0.6 | 15 | 0 |
| utility:audio | 1 | 19 | 11 | 0.0 | 0 | 0 |
| zygote | 3 | 24 | 1 | 0.0 | 0 | 0 |
| claude-code (CLI) | 3 | 436 to 447 | 245 to 257 | 0.1 to 1.7 | 66 | 0 |
| cowork-helper | 1 | 4.5 | 4.5 | 0.0 | 0 | 0 |
| **Claude Desktop tree (Electron only)** | 12 | **1449** | **1273** | **about 32** | **1,100 to 1,500** | 239 |
| **with Claude Code and helpers** (a separate 60 s pass) | 23 | 1863 | 1490 | 32.7 | 1,189 | 239 |

The rows above come from several passes of a streaming chat, so each cell is
a range. The Electron-only wakeup cell is the sum of the per-role ranges.
The last row is one separate 60 s pass that happened to catch a quieter
moment. That is why its wakeups are lower even though it holds more
processes. Wakeups swing this much between passes of the same state, so
compare against them only with a noise pass (`before` takes one).

An earlier pass that day (20:53 to 21:13 UTC, window focused, idle) gave a
tree of 1341 MB PSS / 1161 MB USS across 12 processes. The renderer used
21.9 % of a core and the gpu process 6.0 %. Over 15 minutes the renderer's
PSS grew +176 MB/h with R² 0.06, which is churn, not a leak.

## Findings that the xcyOS package acts on

1. **Keyring off on syndr.** The app asks Chromium for the Secret Service
   only when `XDG_CURRENT_DESKTOP` is a desktop it knows. On syndr it fell
   back to "basic", so safeStorage was unavailable: 114 "Encryption not
   available" warnings in main.log, and tokens did not persist. The launcher
   now passes `--password-store=gnome-libsecret` when a Secret Service is
   there, and the app keeps that switch across its own relaunches.
2. **450 MB of Cowork stack on every machine.** It is now
   `claude-desktop-cowork`, installed only on VT-x/AMD-V CPUs.
3. **gjs and xdg-desktop-portal-gtk were forced.** gjs is only needed by a
   GNOME Shell search provider. Both are gone from the dependencies.
4. **191 MB .deb kept after the build.** It is now deleted once the package
   is in the repository (`--keep-deb` keeps it).
5. **Updates needed cron.** `xcy update` now builds and installs new
   releases through a post-update hook.

## Findings outside the package (Anthropic's app)

- Every Claude Code, `disclaimer` and `cowork-linux-helper` child inherits
  the browser's DRM fd and about 110 to 130 other fds.
- `chromiumFlags` in `claude_desktop_config.json` accepts GPU switches only.
  On relaunch the app keeps only `--password-store=` and
  `--ozone-platform=x11` from its argv, so other launcher flags apply from
  the next normal start.
- MCP servers that need `npx`/`uvx` fail when nodejs or uv is not installed.

The full raw outputs of these runs stay in the private toolchain at
docs/perf/2026-12-17-first-install/.
