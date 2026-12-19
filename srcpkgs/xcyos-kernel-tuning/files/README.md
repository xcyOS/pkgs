# xcyos-kernel-tuning

Runtime settings that go with the xcyOS kernel on stock Void Linux. Two
files, no program and no service:

| file | what it sets |
|---|---|
| `/usr/lib/sysctl.d/60-xcyos-kernel.conf` | latency, memory and network sysctls, each with its reason in the file |
| `/usr/lib/udev/rules.d/60-xcyos-kernel-iosched.rules` | ADIOS on flash, BFQ on rotating disks |

Override: put a file of the same name into `/etc/sysctl.d` or
`/etc/udev/rules.d`. Remove: `xbps-remove xcyos-kernel-tuning`, then
reboot (sysctls keep their value until then).

## sched_ext schedulers

The kernel has sched_ext with BTF, so a scheduler written in BPF can be
loaded while the system runs, and BORE takes over again the moment it is
stopped. Void packages them; nothing of ours is needed:

```sh
sudo xbps-install scx scx-loader
sudo ln -s /etc/sv/scx-loader /var/service/
scxctl start --sched lavd        # or: bpfland, rusty
scxctl get
scxctl stop                      # back to BORE
```

One scheduler, kept: `scx_lavd` and `scx_bpfland` adapt to load by
themselves, and swapping schedulers on every game start costs a stall
each time.

## What this package leaves alone, on purpose

* **Real-time priority for the compositor or a user group.** A compositor
  that spins at a real-time priority freezes the machine. rtkit and seatd
  already hand a compositor's page-flip thread what it needs.
* **The GPU's power level.** Forcing it high raises idle power and fan
  noise; the drivers' automatic level costs no frame time on a desktop.
* **The 3D V-Cache mode.** The driver's default (frequency) is the
  firmware's; switch it yourself where it helps:
  `echo cache | sudo tee /sys/bus/platform/drivers/amd_x3d_vcache/*/amd_x3d_mode`.
* **CPU energy preference and PCIe power saving.** They belong to the
  power tool the machine already runs (tlp, power-profiles-daemon).
* **zram.** Void has `zramen`; the kernel has zstd and lz4 for it.

A value belongs here only when a before and after measurement on a real
machine showed it helps.
