#!/usr/bin/env bash
# Connect a cloud account (Google Drive, Dropbox, MEGA, OneDrive, Box, pCloud, ...) to rclone.
#
#   ./scripts/connect.sh            add an account (asks you which service)
#   ./scripts/connect.sh --list     show connected accounts
#   ./scripts/connect.sh --export   copy your settings to ./rclone.conf (for the Colab notebook)
#   ./scripts/connect.sh --remove   disconnect an account
#
# Your logins are stored by rclone on this computer only (in rclone's own settings file).

set -euo pipefail
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"

need_rclone() {
  command -v rclone >/dev/null 2>&1 || {
    echo "rclone isn't installed yet. See 'Step 1' in the README."; exit 1; }
}
need_rclone

remote_exists() { rclone listremotes | grep -qx "$1:"; }

case "${1:-}" in
  --list)
    echo "Connected accounts:"; rclone listremotes | sed 's/^/  /'; exit 0 ;;
  --export)
    cp "$(rclone config file | tail -1)" "$REPO_DIR/rclone.conf"
    chmod 600 "$REPO_DIR/rclone.conf"
    echo "Saved: $REPO_DIR/rclone.conf"
    echo "This file contains your logins. Upload it only to your own Colab session,"
    echo "never share or commit it, and delete it when your transfer is done."
    exit 0 ;;
  --remove)
    echo "Connected accounts:"; rclone listremotes | sed 's/^/  /'
    read -r -p "Name of the account to disconnect: " NAME
    rclone config delete "${NAME%:}" && echo "Disconnected $NAME."
    exit 0 ;;
esac

echo "Which service do you want to connect?"
echo "  1) Google Drive"
echo "  2) Dropbox"
echo "  3) MEGA"
echo "  4) OneDrive"
echo "  5) Box"
echo "  6) pCloud"
echo "  7) Something else (opens rclone's full setup; 70+ services supported)"
read -r -p "Choose 1-7: " CHOICE

case "$CHOICE" in
  1) TYPE=drive;   DEFAULT=gdrive ;;
  2) TYPE=dropbox; DEFAULT=dropbox ;;
  3) TYPE=mega;    DEFAULT=mega ;;
  4) TYPE=onedrive; DEFAULT=onedrive ;;
  5) TYPE=box;     DEFAULT=box ;;
  6) TYPE=pcloud;  DEFAULT=pcloud ;;
  7) echo; echo "Starting rclone's own setup. Choose 'n' for a new remote and follow the questions."
     rclone config; exit 0 ;;
  *) echo "Please run again and choose 1-7."; exit 1 ;;
esac

read -r -p "Short name for this account [$DEFAULT]: " NAME
NAME="${NAME:-$DEFAULT}"
if remote_exists "$NAME"; then
  echo "An account called '$NAME' already exists. Use a different name, or remove it first with --remove."
  exit 1
fi

case "$TYPE" in
  mega)
    read -r -p "MEGA email: " MEGA_USER
    read -r -s -p "MEGA password (hidden): " MEGA_PASS; echo
    OBSCURED=$(printf '%s' "$MEGA_PASS" | rclone obscure -)
    unset MEGA_PASS
    rclone config create "$NAME" mega user "$MEGA_USER" pass "$OBSCURED" --no-obscure >/dev/null
    read -r -p "If your MEGA account uses 2FA, enter a fresh code to test the login (otherwise press Enter): " CODE
    if rclone lsd "$NAME:" ${CODE:+--mega-2fa "$CODE"} >/dev/null; then
      echo "MEGA connected as '$NAME'."
    else
      rclone config delete "$NAME"
      echo "Couldn't log in to MEGA. Check your email/password and try again."; exit 1
    fi ;;
  drive)
    echo
    echo "Optional: your own Google 'client ID' makes transfers faster and more reliable."
    echo "rclone's shared one is heavily rate-limited and being retired. See docs/LESSONS.md."
    read -r -p "Your Google client ID (press Enter to skip): " CID
    ARGS=(scope drive)
    if [[ -n "$CID" ]]; then
      read -r -s -p "Your Google client secret (hidden): " CSECRET; echo
      ARGS+=(client_id "$CID" client_secret "$CSECRET")
    fi
    echo "A browser window will open. Sign in to Google and click Allow."
    rclone config create "$NAME" drive "${ARGS[@]}" >/dev/null
    rclone about "$NAME:" >/dev/null && echo "Google Drive connected as '$NAME'." ;;
  *)
    echo "A browser window will open. Sign in and click Allow."
    rclone config create "$NAME" "$TYPE" >/dev/null
    rclone lsd "$NAME:" >/dev/null && echo "Connected as '$NAME'." ;;
esac

echo
echo "Connected accounts now:"; rclone listremotes | sed 's/^/  /'
