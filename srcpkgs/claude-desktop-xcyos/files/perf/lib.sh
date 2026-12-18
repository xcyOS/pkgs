# lib.sh: shared helpers for the xcyos-diag/deep scripts (POSIX sh, gawk).
# Sourced, not run. Everything here is read-only.

# Outputs go to OUT_DIR (claude-desktop-perf sets one per run); the
# default keeps the layout these scripts had on cx (~/xcyos-diag/deep/out).
DEEP_DIR=${DEEP_DIR:-"$HOME/xcyos-diag/deep"}
OUT_DIR=${OUT_DIR:-"$DEEP_DIR/out"}
mkdir -p "$OUT_DIR"
HZ=$(getconf CLK_TCK 2>/dev/null || echo 100)
NCPU=$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc)

say() { printf '\n== %s\n' "$*"; }
now_ns() { date +%s%N; }

# snap_threads FILE: one line per thread
#   tgid tid utime stime vcsw nvcsw minflt majflt state comm
# One gawk pass over every /proc/*/task/*/{stat,status}; files that vanish
# mid-read are skipped. comm keeps spaces as '_'.
snap_threads() {
  gawk '
    BEGINFILE { if (ERRNO != "") nextfile
                split(FILENAME, p, "/"); tg = p[3]; td = p[5] }
    FILENAME ~ /\/stat$/ {
      s = $0; l = index(s, "("); r = 0
      for (i = length(s); i > 0; i--) if (substr(s, i, 1) == ")") { r = i; break }
      c = substr(s, l + 1, r - l - 1); gsub(/[ \t]/, "_", c)
      n = split(substr(s, r + 2), f, " ")
      comm[tg" "td] = c; st[tg" "td] = f[1]
      mn[tg" "td] = f[8]; mj[tg" "td] = f[10]; ut[tg" "td] = f[12]; stt[tg" "td] = f[13]
      next }
    FILENAME ~ /\/status$/ {
      if ($1 == "voluntary_ctxt_switches:") v[tg" "td] = $2
      if ($1 == "nonvoluntary_ctxt_switches:") nv[tg" "td] = $2 }
    END { for (k in comm) printf "%s %d %d %d %d %d %d %s %s\n", k, ut[k], stt[k], v[k], nv[k], mn[k], mj[k], st[k], comm[k] }
  ' /proc/[0-9]*/task/[0-9]*/stat /proc/[0-9]*/task/[0-9]*/status 2>/dev/null > "$1"
}

# proc_name PID -> process comm (best effort)
proc_name() { cat "/proc/$1/comm" 2>/dev/null || echo "?"; }

# need_root: say whether root data will be missing
is_root() { [ "$(id -u)" -eq 0 ]; }
