#!/usr/bin/env bash
# Usage: scripts/analyze_logs.sh <access-log-path>
# Log format: ISO8601 HTTP_STATUS METHOD URL duration_ms=N
# Routes are counted without query strings; equal counts sort by route name.
set -euo pipefail
export LC_ALL=C

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <log-file>" >&2
  exit 2
fi

LOG="$1"
if [ ! -f "$LOG" ] || [ ! -r "$LOG" ]; then
  echo "ERROR: log file not found or unreadable: $LOG" >&2
  exit 1
fi

awk '
  NF >= 4 {
    total++
    s = $2
    status[s]++
    if (s ~ /^2/) c2++
    else if (s ~ /^4/) c4++
    else if (s ~ /^5/) c5++
  }
  END {
    printf "Total requests : %d\n", total
    printf "HTTP 2xx       : %d\n", c2
    printf "HTTP 4xx       : %d\n", c4
    printf "HTTP 5xx       : %d\n", c5
    printf "5xx rate       : %.2f%%\n", (total ? 100 * c5 / total : 0)
    print  "Status counts  :"
    for (k in status) printf "  %s %d\n", k, status[k] | "sort"
  }
' "$LOG"

echo "Top 3 routes (query string stripped):"
awk 'NF >= 4 { u = $4; sub(/\?.*/, "", u); n[u]++ } END { for (k in n) print n[k], k }' "$LOG" \
  | sort -k1,1nr -k2,2 | awk 'NR <= 3 { printf "  %-12s %d\n", $2, $1 }'
