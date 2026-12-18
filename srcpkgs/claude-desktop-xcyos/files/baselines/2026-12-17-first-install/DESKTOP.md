# Baseline: the desktop itself on the first real xcyOS install (2026-12-17)

The compositor and the shell, measured on the same machine and day as
[SUMMARY.md](SUMMARY.md) (i5-7600K, 16 GB RAM, RX 580 8 GB on amdgpu,
2560x1440 at 75 Hz, xcyOS premier). These are the numbers a later run of
`claude-desktop-perf system LABEL` is read against: a change to syndr,
yarro, the kernel or the session is cheaper or dearer than this.

| | syndr (compositor) | yarrod (yarro shell) |
|---|---|---|
| RAM, RSS / PSS / USS | 200 / 139 / 115 MB | 36 / 28 / 22 MB |
| CPU at rest | 19% of one core on average with Steam open; 38% at the time of the later pass | 0.6 to 0.9% |
| CPU while the desktop is used | 20 to 64% while panning | spikes of 28 to 32%; about 3,000 loop turns/s with the settings window open (fixed in yarro 3.4.3.11) |
| CPU since boot | 27.7% of a core on average | 10.7% on average (bursts) |
| Wakeups per second | 1,400 to 3,700 | about 3 |
| GPU share (gfx engine) | 6 to 17% with Steam open; 22% at the time of the later pass | 0%: it draws everything on the CPU and has no GPU device open |
| GPU jobs per second | 548 at rest (9 per frame), 1,695 while the desktop is used (28 per frame) | none |
| Video memory (VRAM) | 158 to 254 MB | none |

With Steam closed, the whole card calmed down to about 17 W and lower
clocks (it was 36 to 41 W). syndr was still the biggest GPU user, at about
1,700 interrupts a second.

## Reading a new run against it

```sh
claude-desktop-perf system after-change     # the whole-desktop pass, about 8 minutes
claude-desktop-perf frames 20               # GPU jobs per frame (sudo)
claude-desktop-perf run cpu-threads.sh L    # one script of the suite
```

The rows map to the suite like this: RAM comes from `mem-audit.sh`, the CPU
and wakeup rows from `cpu-threads.sh` and `interact-probe.sh`, the GPU rows
from `gpu-drm.sh` and `trace-frames.sh`. The numbers depend on the machine:
compare a run with this table only on like hardware, and otherwise take a
`before` on the machine first and compare `after` with that.
