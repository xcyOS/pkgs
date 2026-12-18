#!/bin/sh
# cpu-threads.sh [INTERVAL_S] [COUNT] [LABEL]
# Per-process and per-thread CPU, context switches (voluntary = sleeps/wakeups,
# involuntary = preemptions) and page faults over time, from /proc alone
# (a pidstat -t -w replacement). Also system /proc/stat deltas per interval:
# user/sys/iowait/irq/softirq, ctxt/s, intr/s, running and blocked tasks.
# Output: out/cpu-<label>.txt (ranked summary) + out/cpu-<label>.series.tsv
# Read-only; root not needed (root sees the same counters).
. "$(dirname "$0")/lib.sh"
IV=${1:-5}; CNT=${2:-12}; LABEL=${3:-$(date +%H%M%S)}
OUT="$OUT_DIR/cpu-$LABEL.txt"; SER="$OUT_DIR/cpu-$LABEL.series.tsv"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

sysline() { # epoch_ns user nice sys idle iowait irq softirq steal ctxt intr running blocked
  gawk -v t="$(now_ns)" '
    /^cpu / { u=$2; n=$3; s=$4; id=$5; io=$6; irq=$7; sirq=$8; stl=$9 }
    /^ctxt/ { c=$2 } /^intr/ { in_=$2 } /^procs_running/ { r=$2 } /^procs_blocked/ { b=$2 }
    END { print t, u, n, s, id, io, irq, sirq, stl, c, in_, r, b }' /proc/stat
}

echo "# interval	pid	comm	cpu%	vcsw/s	nvcsw/s	minflt/s" > "$SER"
snap_threads "$TMP/s0"; sysline > "$TMP/y0"; cp "$TMP/s0" "$TMP/first"; cp "$TMP/y0" "$TMP/yfirst"
i=1
while [ "$i" -le "$CNT" ]; do
  sleep "$IV"
  snap_threads "$TMP/s1"; sysline > "$TMP/y1"
  gawk -v iv="$i" -v HZ="$HZ" '
    NR==FNR { k=$1" "$2; u[k]=$3; s[k]=$4; v[k]=$5; n[k]=$6; m[k]=$7; next }
    FNR==1 { getline y0 < Y0; getline y1 < Y1; split(y0,a," "); split(y1,b," "); dt=(b[1]-a[1])/1e9 }
    { k=$1" "$2; if (!(k in u)) { u[k]=$3; s[k]=$4; v[k]=$5; n[k]=$6; m[k]=$7 } # new thread: count from 0 would overstate
      P[$1]+= ($3+$4-u[k]-s[k]); V[$1]+=($5-v[k]); N[$1]+=($6-n[k]); M[$1]+=($7-m[k])
      if ($1==$2) C[$1]=$10 }
    END { for (p in P) if (P[p]>0 || V[p]/dt>=20)
            printf "%d\t%d\t%s\t%.1f\t%.0f\t%.0f\t%.0f\n", iv, p, (p in C?C[p]:"?"), 100*P[p]/HZ/dt, V[p]/dt, N[p]/dt, M[p]/dt }
  ' Y0="$TMP/y0" Y1="$TMP/y1" "$TMP/s0" "$TMP/s1" >> "$SER"
  paste -d' ' "$TMP/y0" "$TMP/y1" | gawk -v iv="$i" -v HZ="$HZ" -v NC="$NCPU" '{
      dt=($14-$1)/1e9; tot=0; for(j=2;j<=9;j++){ d[j]=$(j+13)-$j; tot+=d[j] }
      printf "%d\tsys\tuser=%.1f%% sys=%.1f%% iowait=%.1f%% irq=%.1f%% softirq=%.1f%% idle=%.1f%% ctxt/s=%.0f intr/s=%.0f running=%d blocked=%d\n",
        iv, 100*(d[2]+d[3])/tot, 100*d[4]/tot, 100*d[6]/tot, 100*d[7]/tot, 100*d[8]/tot, 100*d[5]/tot,
        ($23-$10)/dt, ($24-$11)/dt, $25, $26 }' >> "$TMP/sys"
  mv "$TMP/s1" "$TMP/s0"; mv "$TMP/y1" "$TMP/y0"
  i=$((i+1))
done

{
  echo "# cpu-threads $LABEL: $CNT x ${IV}s on $(hostname) at $(date -u +%FT%TZ), $NCPU CPUs, HZ=$HZ"
  echo "# cpu% is of ONE cpu (400% = all $NCPU busy). vcsw/s ~ times the task slept and was woken."
  say "system per interval"; cat "$TMP/sys"
  say "per process, whole window (ranked by cpu%)"
  gawk -v HZ="$HZ" '
    NR==FNR { k=$1" "$2; u[k]=$3+$4; v[k]=$5; n[k]=$6; m[k]=$7; j[k]=$8; next }
    FNR==1 { getline y0 < Y0; getline y1 < Y1; split(y0,a," "); split(y1,b," "); dt=(b[1]-a[1])/1e9 }
    { k=$1" "$2; if (!(k in u)) { u[k]=$3+$4; v[k]=$5; n[k]=$6; m[k]=$7; j[k]=$8 }
      P[$1]+=$3+$4-u[k]; V[$1]+=$5-v[k]; N[$1]+=$6-n[k]; M[$1]+=$7-m[k]; J[$1]+=$8-j[k]; T[$1]++
      if ($1==$2) C[$1]=$10 }
    END { printf "%-7s %-22s %7s %8s %8s %9s %7s %5s\n","pid","comm","cpu%","vcsw/s","nvcsw/s","minflt/s","majflt","thr"
      for (p in P) printf "%-7d %-22s %7.1f %8.0f %8.0f %9.0f %7d %5d\n", p, substr(C[p],1,22), 100*P[p]/HZ/dt, V[p]/dt, N[p]/dt, M[p]/dt, J[p], T[p] }
  ' Y0="$TMP/yfirst" Y1="$TMP/y0" "$TMP/first" "$TMP/s0" | { read -r h; echo "$h"; sort -k3,3 -nr | head -40; }
  say "per process ranked by wakeups (vcsw/s), the idle-power and latency cost"
  gawk -F'\t' 'NR>1 && $2!="sys" { V[$2]+=$5; c[$2]=$3; n[$2]++ } END { for (p in V) printf "%-7d %-22s %8.0f\n", p, c[p], V[p]/'"$CNT"' }' "$SER" | sort -k3,3 -nr | head -25
  say "top threads, whole window"
  gawk -v HZ="$HZ" '
    NR==FNR { k=$1" "$2; u[k]=$3+$4; v[k]=$5; n[k]=$6; next }
    FNR==1 { getline y0 < Y0; getline y1 < Y1; split(y0,a," "); split(y1,b," "); dt=(b[1]-a[1])/1e9 }
    { k=$1" "$2; if (!(k in u)) next; c=$3+$4-u[k]; w=$5-v[k]
      if (c>0 || w/dt>=50) printf "%-7d %-7d %-20s %7.1f %8.0f %8.0f\n", $1, $2, substr($10,1,20), 100*c/HZ/dt, w/dt, ($6-n[k])/dt }
  ' Y0="$TMP/yfirst" Y1="$TMP/y0" "$TMP/first" "$TMP/s0" | sort -k4,4 -nr | head -40 |
    sed '1i tgid    tid     thread                  cpu%   vcsw/s  nvcsw/s'
  say "steadiness: top-12 processes, cpu% per interval (flat = constant load, spiky = bursts)"
  gawk -F'\t' 'NR>1 && $2!="sys" { s[$2]+=$4; c[$2]=$3; x[$2","$1]=$4 } END {
      n=asorti(s, o, "@val_num_desc"); for (r=1; r<=n && r<=12; r++) { p=o[r]; printf "%-7s %-18s", p, substr(c[p],1,18)
        for (i=1;i<='"$CNT"';i++) printf " %5.1f", x[p","i]+0; printf "\n" } }' "$SER"
} > "$OUT"
echo "cpu-threads: $OUT"
