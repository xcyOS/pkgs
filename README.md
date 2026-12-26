<p align="center"><picture><source media="(prefers-reduced-motion: reduce)" srcset="assets/still/banner.svg"><img src="assets/banner.svg" alt="pkgs: every package, signed" width="100%"></picture></p>

# xcyOS packages

The signed packages of [xcyOS](https://github.com/xcyOS), served as GitHub
[releases](https://github.com/xcyOS/pkgs/releases). An xcyOS install follows
`stable` by itself. The first release is
[v0.1.0](https://github.com/xcyOS/pkgs/releases/tag/v0.1.0). There is also
[a small install image](https://github.com/xcyOS/pkgs/releases/tag/image-2026-12-26),
239 MB, which downloads the system while it installs. It is a first test: it has
run in virtual machines only.

## Channels

<p align="center"><picture><source media="(prefers-reduced-motion: reduce)" srcset="assets/still/channels.svg"><img src="assets/channels.svg" alt="Four kinds of release: testing, stable, frozen versions and the ledger" width="100%"></picture></p>

A package is built once. It goes to `testing`, the lab installs, updates and
breaks machines with it, and then the very same file moves to `stable`, which
every install follows.

## Trust

<p align="center"><picture><source media="(prefers-reduced-motion: reduce)" srcset="assets/still/trust.svg"><img src="assets/trust.svg" alt="How a package is trusted: package, signature, signed index, key, check, install" width="100%"></picture></p>

Every package and the index that names it are signed with one RSA-4096 key. Its
fingerprint is

```
5a:e3:66:17:05:de:e5:16:aa:27:3c:0b:56:4a:22:38
```

An xcyOS install has the key from the start, so there is nothing to add by hand.
The public key itself is in
[xcyOS/infra](https://github.com/xcyOS/infra/blob/main/system/srcpkgs/oxcy-keyring/files/oxcy.plist).

## Source code

Every GPL package we build is published with its complete source beside it, in
the same release: `<package>-<version>_<revision>-source.tar`. For at least three
years after we distribute a package or an image we also give that source to
anyone who asks, for no more than the cost of providing it:
[open an issue](https://github.com/xcyOS/pkgs/issues). Bugs in xcyOS go there too.

## Where the rest is

| Repository | What it is |
|---|---|
| [kernel](https://github.com/xcyOS/kernel) | the kernel recipe and experiments |
| [infra](https://github.com/xcyOS/infra) | how the image is made |
| [web](https://github.com/xcyOS/web) | the source of [os.xcy.cx](https://os.xcy.cx) |
| [apps](https://github.com/xcyOS/apps) | side apps: the Claude Desktop installer and appbench |

The package templates in this repository's history belonged to an earlier version
of the system.

## Licence

Each package keeps its own licence; `xbps-query -p license PACKAGE` names it.
This page and the drawings in `assets/` are GPL-3.0-or-later, see
[LICENSE](LICENSE); the letters in the drawings are outlines of the fonts Geist,
Geist Mono and Doto (OFL-1.1). Copyright (c) 2026 xCy and the xcyOS contributors.
