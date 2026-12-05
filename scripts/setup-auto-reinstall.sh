#!/bin/bash
# Sets up automatic reinstalls: every day at 12:00 the Mac checks whether
# DataSwipe needs to be reinstalled (every 5 days) and does it if so.
#
# Usage:       scripts/setup-auto-reinstall.sh
# Turn it off: scripts/setup-auto-reinstall.sh --remove

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LABEL="com.lunamooncraft.dataswipe.reinstall"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_FILE="$HOME/Library/Logs/DataSwipe-reinstall.log"
CONFIG="$SCRIPT_DIR/config.local.sh"

if [ "${1:-}" = "--remove" ]; then
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  rm -f "$PLIST"
  echo "Automatic reinstall is turned off."
  exit 0
fi

case "$SCRIPT_DIR" in
  "$HOME/Desktop"*|"$HOME/Documents"*|"$HOME/Downloads"*)
    echo "Note: this folder is in Desktop, Documents or Downloads."
    echo "macOS often blocks background scripts there. Better move it to e.g. ~/Developer."
    echo
    ;;
esac

echo "Connected devices:"
xcrun devicectl list devices || true
echo
read -r -p "Name of your iPhone (exactly as shown under 'Name' above): " DEVICE
[ -n "$DEVICE" ] || { echo "No name entered, aborting."; exit 1; }

cat > "$CONFIG" <<EOF
# Local settings for scripts/reinstall.sh (not uploaded to the Git repo)
DEVICE="$DEVICE"
# Only needed if you did not pick a team in Xcode under "Signing & Capabilities":
# DEVELOPMENT_TEAM="ABCDE12345"
EOF

chmod +x "$SCRIPT_DIR/reinstall.sh"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>$SCRIPT_DIR/reinstall.sh</string>
  </array>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key>
    <integer>12</integer>
    <key>Minute</key>
    <integer>0</integer>
  </dict>
  <key>StandardOutPath</key>
  <string>$LOG_FILE</string>
  <key>StandardErrorPath</key>
  <string>$LOG_FILE</string>
</dict>
</plist>
EOF

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"

echo
echo "Done! Every day at 12:00 your Mac now checks whether DataSwipe needs a reinstall."
echo "Log: $LOG_FILE"
echo "Test it right now: scripts/reinstall.sh --force"
