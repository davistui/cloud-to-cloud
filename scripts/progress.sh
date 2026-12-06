#!/usr/bin/env bash
# Show how much of a transfer has REALLY landed, by measuring both sides.
# (rclone's own progress counter includes retried data, so it can overstate progress.)
#
#   ./scripts/progress.sh FROM TO
#   e.g.  ./scripts/progress.sh mega: "gdrive:MEGA Backup"

set -o pipefail
[[ $# -eq 2 ]] || { sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

size_of() {  # prints: <files> <bytes>
  rclone size --fast-list --json "$1" 2>/dev/null \
    | sed -E 's/.*"count":([0-9]+).*"bytes":([0-9]+).*/\1 \2/'
}

echo "Measuring both sides (can take a minute for big accounts)..."
read -r SF SB <<<"$(size_of "$1")"
read -r DF DB <<<"$(size_of "$2")"
[[ -z "${SB:-}" || "$SB" -eq 0 ]] && { echo "Couldn't measure $1."; exit 1; }
DF=${DF:-0}; DB=${DB:-0}

awk -v sf="$SF" -v sb="$SB" -v df="$DF" -v db="$DB" -v from="$1" -v to="$2" 'BEGIN {
  gb = 1024^3
  printf "\n%-10s %10s %12s\n", "", "Files", "Size"
  printf "%-10s %10d %10.1f GB   %s\n", "Source", sf, sb/gb, from
  printf "%-10s %10d %10.1f GB   %s\n", "Copied", df, db/gb, to
  printf "\nDone: %.0f%% of the data, %.0f%% of the files. Left: %.1f GB.\n", 100*db/sb, 100*df/sf, (sb-db)/gb
}'
echo "Tip: run this again in an hour; the GB gained per hour is your real speed."
