#!/bin/sh
# Samples the host's memory while the scan-preview UI tests run (see docs/ios-ci.md).
#   sample-memory.sh                 every 20 s: free memory, swap and the ten largest processes
#   sample-memory.sh --summary LOG   the peak resident size of the processes that matter in LOG
if [ "$1" = "--summary" ]; then
  echo "Peak resident memory (MB) while testing:"
  awk '$1 == "rss" { name = $3; for (i = 4; i <= NF; i++) name = name " " $i; if ($2 > peak[name]) peak[name] = $2 }
    END { for (n in peak) printf "%8d  %s\n", peak[n], n }' "$2" | sort -rn | head -15
  grep '^free' "$2" | sort -k2 -n | head -1 | sed 's/^/Lowest: /'
  exit 0
fi
while :; do
  echo "== $(date -u +%H:%M:%S)"
  echo "free $(memory_pressure -Q 2>/dev/null | awk -F': ' '/percentage/ { print $2 }') $(sysctl -n vm.swapusage | awk '{ print "swap-used", $6 }')"
  # Resident size in MB and the executable's name, largest first.
  ps -axo rss=,comm= | sort -rn | head -10 | awk '{ mb = $1 / 1024; $1 = ""; n = substr($0, 2); sub(".*/", "", n); printf "rss %d %s\n", mb, n }'
  sleep 20
done
