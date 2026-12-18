# xcyOS: measuring performance on this system

This file is for Claude (Claude Desktop, Claude Code) working on an xcyOS
machine. xcyOS ships a measurement suite; use it instead of writing new
scripts, and compare against the shipped baseline.

* The suite: `/usr/share/xcyos/perf/` (start with `README.md` there).
* The command: `claude-desktop-perf` (`claude-desktop-perf scripts` lists
  every script, `claude-desktop-perf run SCRIPT [ARGS]` runs one).
* The baselines: `/usr/share/claude-desktop-xcyos/baselines/`
  (`SUMMARY.md`: Claude Desktop per process role; `DESKTOP.md`: the syndr
  compositor and the yarro shell). `claude-desktop-perf baseline` prints
  the first one, `claude-desktop-perf baseline LABEL` compares a run with it.
* One application, by process role: `xcy bench app NAME`, and
  `xcy bench app-compare A.json B.json` for a verdict held to the noise.

The loop for any change (a flag, an update, a setting):

```sh
claude-desktop-perf before --note "the state measured"
# change ONE thing, bring the app back to the same state
claude-desktop-perf after --note "the state measured"
claude-desktop-perf compare before after
```

Whole desktop: `claude-desktop-perf system LABEL` (no root, about 8
minutes). The steps that need root (`trace`, `root`, `frames`, `syscalls`)
say so and ask through sudo or doas. Every snapshot is read-only: it
starts, stops and signals nothing. Runs are kept in
`~/.local/state/claude-desktop-perf/LABEL/`.
