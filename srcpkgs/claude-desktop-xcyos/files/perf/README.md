# Measuring Claude Desktop before and after a change

`claude-desktop-perf` answers one question with numbers: did a change (a
flag, a new Claude Desktop release, a kernel or compositor update, a package
split) make Claude Desktop, and the desktop around it, cheaper or dearer?

It combines two layers:

- **`xcy bench app`** (xcyOS toolchain, Rust, std-only) follows the whole
  Claude Desktop process tree, including Claude Code, the Cowork VM and crash
  handlers. It groups the tree by role (main, renderer, gpu, utility:network,
  claude-code, cowork-vm, and so on) and records, per role and in total:
  - CPU % of one core: per-interval series, mean, standard deviation and p95.
  - Wakeups/s (voluntary context switches) and preemptions/s.
  - Page faults.
  - PSS, USS, swap, anon and shmem.
  - Threads and fds.
  - GPU engine time and VRAM/GTT, from DRM fdinfo.
  - A PSS slope in MB/h with R², which is the leak signal.

  It also records the main process's flags, the session type and its own
  CPU overhead. `xcy bench app-compare` gives a verdict for each role and
  metric. A change counts only when it is at least the threshold (5 %) and,
  for CPU and wakeups, larger than twice the standard error of the
  difference, so a noisy window can't claim a win.
- **The deep scripts** from the first real xcyOS install (cx, 2026-12-17),
  unchanged except that each one writes to the run's folder:

  | script | what it measures | root |
  |---|---|---|
  | `cpu-threads.sh` | per-process and per-thread CPU, wakeups, preemptions, faults; system CPU split, ctxt/s, intr/s | no |
  | `mem-audit.sh` | PSS/USS/swap per process and per app, mapped files ranked by PSS, meminfo, zram, VRAM/GTT | no (root sees all) |
  | `gpu-drm.sh` | per-client GPU engine time and VRAM/GTT, busy %, DPM clocks, power, temperature, IRQ rate | no |
  | `io-pressure.sh` | PSI, per-disk throughput and await, per-process I/O, D-state sampler with wchan | no |
  | `leak-watch.sh` | PSS/anon/fd/thread series with least-squares growth and R², plus slab, shmem and VRAM | no |
  | `interact-probe.sh` | CPU per process at 2 Hz while you use the app or the desktop | no |
  | `trace-deep.sh` | 100 s in-kernel ftrace histograms: wakeup latency, syscalls, faults, IRQs, workqueues, block I/O, frame pacing | sudo |
  | `root-collect.sh` | D-state kernel stacks, vblank/flip rate, amdgpu debugfs, dmesg, runit uptimes | sudo |
  | `trace-frames.sh` | compositor commits against vblanks, GPU submissions per frame | sudo |
  | `boot-services.sh`, `kernel-tune.sh`, `bloat-audit.sh` | the system around the app: boot and services, kernel tunables, unused packages and modules | no |
  | `yarrod-syscalls.sh` | syscall profile of one process (strace -c), for the busy-loop hunts | sudo |
  | `run-all.sh` | the whole non-root pass in about 8 minutes | no |

## The loop

```sh
claude-desktop-perf before --note "idle, chat open, window focused"
# change ONE thing: a flag in ~/.config/claude-desktop-flags.conf, an update...
# quit Claude Desktop fully (tray too) and start it again, same state as before
claude-desktop-perf after --note "idle, chat open, window focused"
claude-desktop-perf compare before after
```

A snapshot never starts, stops or signals Claude Desktop. It measures the
app in whatever state it is in, so keep the state the same between before
and after: the same window, the same chat, Cowork on or off, and about the
same time since start. The `--note` is saved with the run, and `compare`
lists every difference in context (package version, flags, session, Cowork)
next to the numbers.

Options for `before`, `after` and `snapshot LABEL`:

- `-s SECONDS` (default 60) sets the measurement window.
- `--leak MIN` also runs leak-watch for MIN minutes.
- `--deep` also runs a 60 s in-kernel trace (sudo).
- `--once` (before only) skips the noise pass. By default `before` measures
  the app twice in the same state. `compare` then counts a change only when
  it beats twice what that repeat moved. On cx, two runs of one state, with
  a chat streaming, differed by 11% in p95 CPU and 33% in GPU time.
  `--repeat` turns the noise pass on for `after` or `snapshot` too.

The measurement leaves out its own processes: this script, everything it
starts, and the shell that ran it. That matters when you run it from
Claude Code, which runs inside Claude Desktop's own process tree.

Runs go to `~/.local/state/claude-desktop-perf/<label>/`: `app.json` (and `app-noise.json`),
`app.txt`, the text reports, `context.txt` and `SUMMARY.md`. `compare` writes
`compare-A-vs-B.md` there too.

## Against the baseline

`claude-desktop-perf baseline` prints the numbers measured on cx, the first
real xcyOS install, and `claude-desktop-perf baseline after` compares a run
with them. See [../baselines/](../baselines/): `SUMMARY.md` is Claude
Desktop per process role, `DESKTOP.md` the syndr compositor and the yarro
shell on the same machine.

On an installed system the suite is at `/usr/share/xcyos/perf/`, and
`/usr/share/xcyos/CLAUDE.md` (also `~/.claude/CLAUDE.md` of every new user)
names it to a Claude session.

## Whole desktop

`claude-desktop-perf system LABEL` runs the full deep pass. `probe`, `leak`,
`trace` and `root` run the single scripts.
