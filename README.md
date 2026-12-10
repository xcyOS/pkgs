# xcyOS-pkgs

The xbps-src templates of every package [xcyOS](https://os.xcy.cx) adds to
Void Linux, with their files. They lay over a checkout of
[void-packages](https://github.com/void-linux/void-packages):

```sh
git clone https://github.com/void-linux/void-packages
cp -a xcyOS-pkgs/srcpkgs/. void-packages/srcpkgs/
cd void-packages && ./xbps-src binary-bootstrap && ./xbps-src pkg xcyos-kernel
```

`common/shlibs` holds the lines of the libraries these packages provide;
they replace the lines for the same libraries in void-packages'
`common/shlibs`.

The kernel is `srcpkgs/xcyos-kernel`: the CachyOS tree named in
`files/upstream.env`, the patches in `files/patches/`, Void's
configuration (`files/x86_64-dotconfig`) with the xcyOS policy applied on
top (`files/xcyos-tweaks.cfg`). `files/patchsets.list` is the review of
other kernels' patches: which were taken, which were not, and why.

The `xcy` package is the xcyOS toolchain; it is distributed as a binary
and its template here cannot build it.

`EXPORT.md` has the commit of the xcyOS source tree this was written
from, and the SHA-256 of every file. The tree is written by a tool, not
by hand: changes made here are overwritten by the next export. A patch
is welcome all the same; it is applied to the source tree and comes back
with the next export.

Each file is under the license named in `NOTICE`.
