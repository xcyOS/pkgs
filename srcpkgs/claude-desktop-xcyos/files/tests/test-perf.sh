#!/bin/sh
# Tests for perf/claude-desktop-perf that need no running Claude Desktop:
# the refusal to measure nothing, compare's report, and the shipped baseline.
set -eu
here=$(cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export CLAUDE_DESKTOP_PERF_DIR="$tmp/runs"
perf="$here/perf/claude-desktop-perf"
fail=0
ok() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fail=1; }

if pgrep -f '^/usr/lib/claude-desktop/' >/dev/null 2>&1; then
  ok "snapshot refusal skipped (Claude Desktop is running here)"
elif sh "$perf" snapshot x -s 1 2>"$tmp/err"; then
  bad "snapshot without Claude Desktop must fail"
else
  grep -q 'not running' "$tmp/err" && ok "snapshot refuses when Claude Desktop is not running" || bad "refusal message: $(cat "$tmp/err")"
fi

# compare two fake runs with a stub xcy
mkdir -p "$tmp/bin" "$tmp/runs/a" "$tmp/runs/b"
printf '#!/bin/sh\necho "stub app-compare $*"\n' > "$tmp/bin/xcy"; chmod 755 "$tmp/bin/xcy"
printf 'label: a\nflags file x: --old\n' > "$tmp/runs/a/context.txt"
printf 'label: b\nflags file x: --new\n' > "$tmp/runs/b/context.txt"
echo '{}' > "$tmp/runs/a/app.json"; echo '{}' > "$tmp/runs/b/app.json"
printf 'Claude Desktop 12 1340.7 1161.1\n' > "$tmp/runs/a/mem-a.txt"
printf 'Claude Desktop 9 900.0 800.0\n' > "$tmp/runs/b/mem-b.txt"
PATH="$tmp/bin:$PATH" sh "$perf" compare a b > "$tmp/out" 2>/dev/null
grep -q 'stub app-compare .*a/app.json .*b/app.json' "$tmp/out" && ok "compare runs xcy bench app-compare" || bad "compare: $(cat "$tmp/out")"
grep -q -- '--new' "$tmp/out" && ok "compare reports changed flags" || bad "flags diff missing"
grep -q '1340.7' "$tmp/out" && grep -q '900.0' "$tmp/out" && ok "compare shows both mem rows" || bad "mem rows missing"
[ -s "$tmp/runs/compare-a-vs-b.md" ] && ok "compare writes a report" || bad "no report file"

# the shipped baseline
CLAUDE_DESKTOP_PERF_BASELINES="$here/baselines" sh "$perf" baseline > "$tmp/base"
grep -q 'Claude Desktop' "$tmp/base" && ok "baseline summary prints" || bad "baseline summary empty"
# a noise pass in the before run goes to app-compare as --noise
echo '{}' > "$tmp/runs/a/app-noise.json"
PATH="$tmp/bin:$PATH" sh "$perf" compare a b > "$tmp/out" 2>/dev/null
grep -q -- '--noise .*a/app-noise.json' "$tmp/out" && ok "compare holds changes to the noise pass" || bad "noise not passed: $(cat "$tmp/out")"

# cx bug: the shipped baseline has no app.json/context.txt; compare must say
# so instead of a diff error and an empty table
mkdir -p "$tmp/base1/2026-x"; echo '# Claude Desktop old' > "$tmp/base1/2026-x/SUMMARY.md"
PATH="$tmp/bin:$PATH" CLAUDE_DESKTOP_PERF_BASELINES="$tmp/base1" sh "$perf" baseline b > "$tmp/out" 2>"$tmp/err"
grep -q 'no app.json on one side' "$tmp/out" && ! grep -q 'diff:' "$tmp/err" && ok "baseline without app.json says so" || bad "baseline compare: $(cat "$tmp/out" "$tmp/err")"

# cx bug: run from the unpacked package (not installed), the baselines sit
# in usr/share next to usr/libexec, not beside the script
pk="$tmp/pkg/usr"; mkdir -p "$pk/libexec/claude-desktop-xcyos" "$pk/share/claude-desktop-xcyos/baselines/b1"
cp -r "$here/perf" "$pk/libexec/claude-desktop-xcyos/perf"
echo '# Claude Desktop unpacked' > "$pk/share/claude-desktop-xcyos/baselines/b1/SUMMARY.md"
(unset CLAUDE_DESKTOP_PERF_BASELINES; sh "$pk/libexec/claude-desktop-xcyos/perf/claude-desktop-perf" baseline) > "$tmp/out" 2>&1
grep -q 'Claude Desktop unpacked' "$tmp/out" && ok "baselines found in an unpacked package" || bad "unpacked baselines: $(cat "$tmp/out")"

# cx bug: the measurement's own shells and sleeps counted as Claude Desktop
grep -q "exclude-tree %s' \"\$\$\"" "$perf" && [ "$(grep -c '$(exclude_args)' "$perf")" -ge 2 ] && ok "bench app gets --exclude-tree for the script" || bad "no --exclude-tree in the bench app calls"

# cx: `sh update.sh` (dash) broke on bash syntax; it now re-runs itself in bash
sh "$here/update.sh" --help 2>&1 | grep -q '^Usage: update.sh' && ok "update.sh under sh re-runs in bash" || bad "sh update.sh --help failed"

# the whole header is the help (it outgrew a fixed line range)
sh "$perf" help > "$tmp/help" 2>&1 || true
grep -q -- '--repeat' "$tmp/help" && grep -q 'CLAUDE_DESKTOP_PERF_DIR' "$tmp/help" && ! grep -q '^set -u' "$tmp/help" && ok "help prints the whole header" || bad "help: $(cat "$tmp/help")"

for f in "$here"/perf/*.sh "$perf" "$here"/xcyos/*; do sh -n "$f" || bad "syntax: $f"; done
exit $fail
