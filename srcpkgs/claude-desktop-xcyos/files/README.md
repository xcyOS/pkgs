<p align="center">
  <a href="https://bongbetic.com">
    <img src="https://bongbetic.com/branding/bongbetic-logo-lockup.png#gh-light-mode-only" alt="Bongbetic" width="320">
  </a>
</p>

<h1 align="center">Claude Desktop for Void Linux</h1>

<p align="center">
  Install and update Anthropic's official Claude Desktop, including <b>Cowork</b>,
  on Void Linux with <code>xbps-install</code>.<br>
  A <a href="https://bongbetic.com">Bongbetic</a> open-source project.
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/Void_Linux-x86__64_glibc-478061">
  <img alt="Cowork" src="https://img.shields.io/badge/Cowork-supported-brightgreen">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue"></a>
</p>

> **xcyOS package.** This is xcyOS's copy of
> [soubarnak/Claude-Desktop-Void-Linux](https://github.com/soubarnak/Claude-Desktop-Void-Linux)
> (MIT, by Bongbetic), based on upstream commit 628e684, and kept as the local
> package `claude-desktop-xcyos` in the xcyOS package tree. What xcyOS adds:
>
> - **Wayland-native launcher.** `/usr/bin/claude-desktop` starts Electron's Wayland
>   backend on a Wayland session (syndr, niri, Hyprland, mango, labwc), so the window
>   is not copied through Xwayland. A flags file in `/etc/claude-desktop/flags.conf`
>   and `~/.config/claude-desktop-flags.conf` holds anything you have measured to help.
> - **Hardware-aware Cowork.** The Cowork VM stack (QEMU, OVMF, virtiofsd,
>   `vhost_vsock` at boot: about 450 MB) is its own package, `claude-desktop-cowork`,
>   which is installed only on a CPU with VT-x or AMD-V (`--cowork` / `--no-cowork`).
> - **Lighter by default.** No gjs (GNOME Shell search provider; `CLAUDE_VOID_GNOME=1`
>   keeps it) and no forced portal backend (the desktop picks its own).
> - **Packaged scripts.** The package installs these
>   scripts read-only. The builds then live in `/var/lib/claude-desktop-xcyos` (root) or
>   `~/.local/share/claude-desktop-xcyos`, and the scripts never `git pull` themselves.
> - **Measurement.** [`perf/`](perf/README.md) is the before/after measurement and
>   analysis suite: `claude-desktop-perf before`, change something, `after`, then
>   `compare before after`. It uses `xcy bench app` and the deep scripts from the
>   first real xcyOS install. [`baselines/`](baselines/) holds that install's numbers
>   as the ground to compare against.
> - **No GitHub Actions.** `tests/ci.sh` runs locally ([docs/update-script.md](docs/update-script.md)).
>
> Anthropic's binaries are never stored or published here or in the xcyOS package
> repository. Each machine downloads Claude Desktop from Anthropic and verifies it.

---

## What this repository does

Anthropic publishes Claude Desktop for Linux as a Debian package (`.deb`) in
its own APT repository. Void Linux uses XBPS, so it cannot install that
package directly.

This repository contains a script that does the whole job on your machine:

1. Finds the newest Claude Desktop release in Anthropic's APT repository.
2. Verifies the repository signature with Anthropic's signing key and checks
   the `.deb` SHA-256.
3. Repacks the `.deb` as a native XBPS package. The application files stay
   byte-for-byte identical to Anthropic's.
4. Adds the package to a local XBPS repository and registers that repository
   with XBPS.
5. Installs or upgrades `claude-desktop` with `xbps-install`.

After the first run, Claude Desktop is a normal XBPS package. New releases
arrive through `xbps-install -Syu`, like any other package.

The package also makes **Cowork** (Claude's sandboxed virtual machine) work
on Void. See [Cowork on Void Linux](docs/cowork.md).

> **This repository contains no Anthropic binaries.** Claude Desktop is
> proprietary software of Anthropic PBC. Each user downloads it directly from
> Anthropic. This project is not affiliated with or endorsed by Anthropic.

## Requirements

- Void Linux, **x86_64 glibc** (Anthropic publishes amd64 and arm64 Debian builds and no musl build, so this package supports x86_64 glibc only).
- `sudo` or `doas` rights, to register the repository and install the package.
  Commands in this README use `sudo`; substitute `doas` if that is what you use.
- About 1 GB of free disk space for the download, the build, and the package.
- These tools:

  ```sh
  sudo xbps-install -S git curl gnupg binutils xz zstd
  ```

- For Cowork: hardware virtualization (Intel VT-x or AMD-V) enabled in firmware.

## Install

Clone the repository to a permanent location. XBPS reads packages from the
`repo/` folder inside the clone, so do not move or delete the clone later.

```sh
# on xcyOS:  sudo xbps-install -S claude-desktop-xcyos && claude-desktop-update
git clone https://github.com/soubarnak/Claude-Desktop-Void-Linux.git \
  ~/.local/share/claude-desktop-void
cd ~/.local/share/claude-desktop-void
./update.sh --install-command   # adds the claude-desktop-update command
claude-desktop-update           # download, build, register, install
```

`--install-command` links the script to `~/.local/bin/claude-desktop-update`.
If `~/.local/bin` is not in your `PATH`, run `./update.sh` from the clone instead.

The first run asks for your `sudo` or `doas` password. It writes
`/etc/xbps.d/30-claude-desktop.conf` with this line:

```
repository=/home/<you>/.local/share/claude-desktop-void/repo
```

For Cowork, add your user to the `kvm` group, then log out and back in:

```sh
sudo usermod -aG kvm "$USER"
```

Start Claude from your application menu or run `claude-desktop`.

## Update

Two ways to get new Claude Desktop releases.

**Manual:** run the update command. It updates this repository's scripts
with `git pull`, builds the newest Claude Desktop release if needed, and
upgrades the installed package.

```sh
claude-desktop-update
```

**Automatic:** let cron build new releases in the background. Then your
normal system upgrade installs them:

```sh
sudo xbps-install -Syu
```

Set up the cron job once (Void does not install cron by default):

```sh
sudo xbps-install -S cronie
sudo ln -s /etc/sv/cronie /var/service/
mkdir -p ~/.cache
( crontab -l 2>/dev/null
  echo '0 */6 * * * $HOME/.local/bin/claude-desktop-update --no-install >>$HOME/.cache/claude-desktop-update.log 2>&1'
) | crontab -
```

Every 6 hours, the job checks Anthropic for a new release and adds it to
your local repository. It never installs anything by itself.

After an upgrade, quit and reopen Claude Desktop to use the new version.

## The update script

```
claude-desktop-update [options]
  -f, --force             rebuild even if the newest version is already in the repo
  -d, --deb FILE          use a local .deb instead of downloading
  -l, --link LINK         use this Anthropic link instead of the saved repository
  -n, --no-install        build and refresh the repository only
  -y, --yes               do not ask xbps-install for confirmation
      --cowork            also install the Cowork VM stack (default: when the CPU has VT-x/AMD-V)
      --no-cowork         never install the Cowork VM stack
      --keep-deb          keep the downloaded .deb after the build (default: delete it)
      --no-self-update    do not git pull this script's repository first
      --install-command   link this script as ~/.local/bin/claude-desktop-update
  -h, --help              show this help
```

If Anthropic moves its repository, the script asks for a new source. You can
give a downloaded `.deb`, the new repository URL, its `Packages` URL, the
whole `curl` command from Anthropic's install instructions, or a direct
`.deb` link. A repository link that works is saved for later runs.

Full details: [docs/update-script.md](docs/update-script.md).

## Uninstall

```sh
sudo xbps-remove claude-desktop-cowork claude-desktop
sudo rm /etc/xbps.d/30-claude-desktop.conf
rm ~/.local/bin/claude-desktop-update
rm -rf ~/.local/share/claude-desktop-void
crontab -e    # delete the claude-desktop-update line, if you added it
```

Your Claude settings and data stay in `~/.config/Claude`.

## Documentation

| Document | Contents |
|----------|----------|
| [docs/update-script.md](docs/update-script.md) | Every option, sources and fallbacks, verification, files the script writes |
| [docs/cowork.md](docs/cowork.md) | Cowork requirements, what the package changes for it, how to test it |
| [docs/packaging.md](docs/packaging.md) | How the `.deb` becomes an XBPS package, dependencies, differences from Debian |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Common problems and fixes |
| [perf/README.md](perf/README.md) | Before/after measurement and analysis (xcyOS) |
| [baselines/](baselines/) | Measured numbers to compare against (xcyOS) |

## License

The scripts and documentation in this repository use the [MIT License](LICENSE).
Claude Desktop is © Anthropic PBC and is licensed by Anthropic under its own
terms. "Claude" and "Anthropic" are trademarks of Anthropic PBC.

<p align="center">
  <sub>Made by <a href="https://bongbetic.com">Bongbetic</a>.</sub>
</p>
