#!/usr/bin/env bash
# Copy everything from one cloud account (or folder) to another, then check the copy.
#
#   ./scripts/transfer.sh FROM TO [options]
#
# FROM / TO examples:
#   mega:                      the whole MEGA account
#   "dropbox:Photos"           one folder (use quotes if the name has spaces)
#   "gdrive:MEGA Backup"       a folder in Google Drive (created if it doesn't exist)
#
# Options:
#   --stop-at HH:MM            stop at this time (24-hour clock). Run again later to continue.
#   --nightly HH:MM-HH:MM      (macOS) run every night in this window until finished, then stop by itself
#   --cancel-nightly           (macOS) cancel a nightly schedule
#   --gentle                   fewer files at once; can help when a service keeps throttling
#   --check                    only compare FROM and TO, don't copy anything
#
# Safe to run again any time: files already copied are skipped.

set -o pipefail
SCRIPT="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG_DIR="$REPO_DIR/logs"
LABEL="com.cloud-to-cloud.nightly"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
mkdir -p "$LOG_DIR"

usage() { sed -n '2,19p' "$SCRIPT" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

notify() {
  echo "$1"
  if command -v osascript >/dev/null 2>&1; then
    osascript -e "display notification \"$1\" with title \"cloud-to-cloud\"" 2>/dev/null || true
  elif command -v notify-send >/dev/null 2>&1; then
    notify-send "cloud-to-cloud" "$1" 2>/dev/null || true
  fi
}

# Seconds from now until HH:MM (today, or tomorrow if that time has passed).
secs_until() {
  local target now
  now=$(date +%s)
  if date -j >/dev/null 2>&1 <<<"" ; then           # macOS / BSD date
    target=$(date -j -f "%H:%M:%S" "$1:00" +%s)
  else                                              # Linux / GNU date
    target=$(date -d "$1" +%s)
  fi
  (( target <= now )) && target=$(( target + 86400 ))
  echo $(( target - now ))
}

remote_ok() {
  local name="${1%%:*}"
  [[ "$1" == *:* ]] || { echo "'$1' needs a colon, like  mega:  or  \"gdrive:Backup\""; return 1; }
  [[ "$1" == /* ]] && return 0
  rclone listremotes | grep -qx "$name:" || {
    echo "No connected account called '$name'. Connect it with ./scripts/connect.sh"; return 1; }
}

[[ $# -eq 1 && "$1" == "--cancel-nightly" ]] && {
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null; rm -f "$PLIST"
  echo "Nightly schedule cancelled."; exit 0; }
[[ $# -lt 2 || "$1" == -h || "$1" == --help ]] && usage 1

command -v rclone >/dev/null 2>&1 || { echo "rclone isn't installed yet. See the README."; exit 1; }

FROM="$1"; TO="$2"; shift 2
STOP_AT=""; NIGHTLY=""; GENTLE=0; CHECK_ONLY=0; AUTO=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --stop-at) STOP_AT="$2"; shift 2 ;;
    --nightly) NIGHTLY="$2"; shift 2 ;;
    --gentle)  GENTLE=1; shift ;;
    --check)   CHECK_ONLY=1; shift ;;
    --auto)    AUTO=1; shift ;;     # used by the nightly schedule
    *) echo "Unknown option: $1"; usage 1 ;;
  esac
done

remote_ok "$FROM" || exit 1
remote_ok "$TO" || exit 1
LOG="$LOG_DIR/transfer-$(date +%Y%m%d).log"

check() {
  echo; echo "== Checking: is every file from $FROM in $TO? =="
  if rclone check "$FROM" "$TO" --one-way --size-only --log-file "$LOG" --log-level NOTICE; then
    local dupes
    dupes=$(grep -c "Duplicate object" "$LOG" 2>/dev/null || true)
    notify "Done: every file is in $TO."
    [[ "$dupes" -gt 0 ]] && echo "Note: $dupes duplicate-named file(s) in the source were copied once. See docs/LESSONS.md."
    return 0
  else
    echo "Some files are missing or different. Run the same command again to retry them. Details: $LOG"
    return 1
  fi
}

[[ $CHECK_ONLY -eq 1 ]] && { check; exit $?; }

# ---------- Nightly schedule (macOS) ----------
if [[ -n "$NIGHTLY" ]]; then
  [[ "$(uname)" == Darwin ]] || { echo "--nightly is macOS-only. On Linux, use cron with --stop-at."; exit 1; }
  case "$REPO_DIR" in "$HOME/Desktop"*|"$HOME/Documents"*|"$HOME/Downloads"*)
    echo "macOS blocks scheduled jobs from reading Desktop, Documents and Downloads."
    echo "Move this folder somewhere else first, e.g.:  mv \"$REPO_DIR\" ~/cloud-to-cloud"; exit 1 ;;
  esac
  START="${NIGHTLY%-*}"; END="${NIGHTLY#*-}"
  mkdir -p "$HOME/Library/LaunchAgents"
  cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>/bin/bash</string><string>$SCRIPT</string>
    <string>$FROM</string><string>$TO</string>
    <string>--stop-at</string><string>$END</string><string>--auto</string>
  </array>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string></dict>
  <key>StartCalendarInterval</key><dict>
    <key>Hour</key><integer>$((10#${START%:*}))</integer><key>Minute</key><integer>$((10#${START#*:}))</integer>
  </dict>
  <key>StandardOutPath</key><string>$LOG_DIR/nightly-output.log</string>
  <key>StandardErrorPath</key><string>$LOG_DIR/nightly-output.log</string>
</dict></plist>
EOF
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
  launchctl bootstrap "gui/$(id -u)" "$PLIST"
  echo "Scheduled: every night $START-$END, copying $FROM -> $TO, until everything is copied."
  echo "Your Mac must be awake at $START. To make it wake itself, run once:"
  echo "    sudo pmset repeat wakeorpoweron MTWRFSU $(printf '%02d:%02d' $((10#${START%:*})) $((10#${START#*:})) ):00"
  echo "Progress log: $LOG_DIR   ·   Cancel: ./scripts/transfer.sh --cancel-nightly"
  exit 0
fi

# ---------- Copy ----------
TRANSFERS=8; [[ $GENTLE -eq 1 ]] && TRANSFERS=4
FLAGS=(--transfers "$TRANSFERS" --checkers $((TRANSFERS * 2)) --drive-chunk-size 64M
       --retries 5 --low-level-retries 20 --log-file "$LOG" --log-level NOTICE
       --stats 1m --stats-log-level NOTICE)
[[ -t 1 && $AUTO -eq 0 ]] && FLAGS+=(--progress)

if [[ -n "$STOP_AT" ]]; then
  SECS=$(secs_until "$STOP_AT")
  if [[ $AUTO -eq 1 && $SECS -gt 64800 ]]; then
    echo "$(date): started after $STOP_AT (computer was probably asleep), skipping." >> "$LOG"; exit 0
  fi
  FLAGS+=(--max-duration "${SECS}s" --cutoff-mode hard)
  echo "Will stop at $STOP_AT ($((SECS / 60)) minutes from now)."
fi

# Keep the computer awake while copying.
KEEP_AWAKE=()
if command -v caffeinate >/dev/null 2>&1; then KEEP_AWAKE=(caffeinate -i)
elif command -v systemd-inhibit >/dev/null 2>&1; then KEEP_AWAKE=(systemd-inhibit --what=sleep --why=cloud-to-cloud)
fi

echo "Copying $FROM -> $TO   (log: $LOG)"
echo "=== $(date) copy $FROM -> $TO ===" >> "$LOG"
"${KEEP_AWAKE[@]}" rclone copy "$FROM" "$TO" "${FLAGS[@]}"
RC=$?

if [[ $RC -eq 10 ]]; then
  notify "Paused at $STOP_AT. Run the same command again to continue."
  exit 0
elif [[ $RC -ne 0 ]]; then
  echo "rclone stopped with an error (code $RC). Running the same command again usually fixes it. See $LOG"
fi

if check && [[ $AUTO -eq 1 ]]; then
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null; rm -f "$PLIST"
  echo "Nightly schedule removed: transfer complete." >> "$LOG"
fi
