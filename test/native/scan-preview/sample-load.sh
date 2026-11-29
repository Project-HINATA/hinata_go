#!/bin/sh
# Samples the host's memory and CPU while the scan-preview UI tests run (see docs/ios-ci.md).
#   sample-load.sh                every 20 s: free memory, swap, the ten largest processes and the
#                                 ten busiest (percent of one core)
#   sample-load.sh --summary LOG  each process's peak resident size, and the samples where the
#                                 busiest processes together took more than two cores
if [ "$1" = "--summary" ]; then
  echo "Peak resident memory (MB) while testing:"
  awk '$1 == "rss" { name = $3; for (i = 4; i <= NF; i++) name = name " " $i; if ($2 > peak[name]) peak[name] = $2 }
    END { for (n in peak) printf "%8d  %s\n", peak[n], n }' "$2" | sort -rn | head -15
  grep '^free' "$2" | sort -k2 -n | head -1 | sed 's/^/Lowest: /'
  echo "Samples where the busiest processes together used more than two cores:"
  awk '/^==/ { if (sum > 200) print t, sum "%", top; t = $2; sum = 0; top = "" }
    $1 == "cpu" { sum += $2; if (length(top) < 120) top = top " " $3 "(" $2 ")" }
    END { if (sum > 200) print t, sum "%", top }' "$2"
  exit 0
fi
while :; do
  echo "== $(date -u +%H:%M:%S)"
  echo "free $(memory_pressure -Q 2>/dev/null | awk -F': ' '/percentage/ { print $2 }') $(sysctl -n vm.swapusage | awk '{ print "swap-used", $6 }')"
  # Resident size in MB and the executable's name, largest first.
  ps -axo rss=,comm= 2>/dev/null | sort -rn 2>/dev/null | head -10 | awk '{ mb = $1 / 1024; $1 = ""; n = substr($0, 2); sub(".*/", "", n); printf "rss %d %s\n", mb, n }'
  ps -axo pcpu=,comm= 2>/dev/null | sort -rn 2>/dev/null | head -10 | awk '{ c = $1; $1 = ""; n = substr($0, 2); sub(".*/", "", n); printf "cpu %s %s\n", c, n }'
  sleep 20
done
