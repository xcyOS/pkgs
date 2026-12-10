# files/patches/ — STAGED, NEVER VENDORED
#
# CachyOS patches are downloaded here by `xcy sync kernel` at sync
# time, after a gate that applies them, in order, to a fresh tree of the
# exact tarball that will be built. The template's do_patch applies them
# (strip level 1). They live under files/, not patches/: xbps-src's own
# patch hook applies srcpkgs/<pkg>/patches IN ADDITION to do_patch, so a
# patches/ directory got every patch applied twice (first Void build), and
# files/ is shared by every flavor through the base package.
#
# Expected contents after a successful sync (default scheduler):
#   0001-bore-cachy.patch   (CachyOS/kernel-patches 7.3/sched — verified
#                            present, pass 3; BORE 7.0.0, Piotr Gorski's
#                            BORE-as-tuned-by-CachyOS. Standalone upstream:
#                            firelzrd/bore-scheduler — current 7.0.0 stable /
#                            7.0.1 testing, patches for 6.12/6.18/7.2/7.3/7.4)
#   dkms-clang.patch        (CachyOS/kernel-patches 7.3/misc — verified
#                            present; keeps DKMS modules buildable against
#                            Clang/ThinLTO kernels — what NVIDIA DKMS needs)
#
# With XCYOS_SCHED=prjc the scheduler patch becomes 0001-prjc-cachy.patch
# (7.3/sched — verified present; the PRJC PDS/BMQ alternative). A PRJC build
# must ALSO swap the template's post_patch marker and the SCHED_BORE symbol
# assertion — the sync prints a reminder.
#
# The complete verified 7.3 directory in CachyOS/kernel-patches (pass 3) is:
#   sched/ 0001-bore-cachy.patch, 0001-prjc-cachy.patch
#   misc/  0001-acpi-call.patch, 0001-aufs-7.3-merge-v20260914.patch,
#          0001-handheld.patch, 0001-rt-i915.patch, dkms-clang.patch,
#          nvidia/ (4 patches), nvidia-580xx/ (2), r8125/ (1)
# We deliberately consume ONLY the scheduler patch + dkms-clang.patch; the
# rest of the "sauce" is already inside the pre-patched tarball.
#
# DO NOT commit these files (.gitignore keeps them out). The xcyOS hardware
# quirk layer (future) goes into this directory too, but only as patches we
# author and maintain. Locked flavors (xcyos-kernel-znver5) link their
# patches/ here (`xcy flavor new` creates the link), so one sync serves all.
