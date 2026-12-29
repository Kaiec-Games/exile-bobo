#!/bin/sh
# Sums up bot matches: tests/balance.sh [matches, default 16]. Four processes, well under a minute.
cd "$(dirname "$0")/.."
n=${1:-16}; tmp=$(mktemp -d)
for p in 0 1 2 3; do
  seeds=$(seq $((1000 + p)) 4 $((999 + n)))
  TW_HOME="$tmp/$p" LIMIT=${LIMIT:-170} tests/run.sh --headless --fixed-fps 60 -s tests/balance.gd -- $seeds > "$tmp/$p.log" 2>&1 &
done
wait
grep -hE "SCRIPT ERROR|TIMEOUT|at:" "$tmp"/*.log
cat "$tmp"/*.log | python3 -I -c '
import sys, json
m = [json.loads(l[4:]) for l in sys.stdin if l.startswith("JSON")]
print(len(m), "matches, per match:")
for k in sorted({k for x in m for k in x}): print("  %-34s %.2f" % (k, sum(x.get(k, 0) for x in m) / len(m)))'
