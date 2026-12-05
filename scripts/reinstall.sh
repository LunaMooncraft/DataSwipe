#!/bin/bash
# Builds DataSwipe and reinstalls it on the iPhone.
#
# With a free Apple ID, a self-installed app only runs for 7 days.
# This script fetches a fresh signing profile, so the app runs for
# another 7 days. Your data in the app is kept.
#
# Usage:
#   scripts/reinstall.sh          # only reinstalls if the last install was >= 5 days ago
#   scripts/reinstall.sh --force  # reinstalls right away
#
# Settings live in scripts/config.local.sh (created by scripts/setup-auto-reinstall.sh).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT="$REPO_DIR/DataSwipe.xcodeproj"
SCHEME="DataSwipe"
BUNDLE_ID="com.lunamooncraft.dataswipe"
BUILD_DIR="$REPO_DIR/build"
STATE_FILE="$HOME/Library/Application Support/DataSwipe/last-install"
MIN_DAYS_BETWEEN_INSTALLS=5

# Optional: DEVICE (name or ID of the iPhone) and DEVELOPMENT_TEAM
DEVICE="${DEVICE:-}"
DEVELOPMENT_TEAM="${DEVELOPMENT_TEAM:-}"
if [ -f "$SCRIPT_DIR/config.local.sh" ]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/config.local.sh"
fi

# launchd starts with a very short PATH
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin:$PATH"

log()    { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
notify() { /usr/bin/osascript -e "display notification \"$1\" with title \"DataSwipe\"" >/dev/null 2>&1 || true; }
fail()   { log "ERROR: $1"; notify "Reinstall failed: $1"; exit 1; }

# --- Is a reinstall due yet? ------------------------------------------------
if [ "${1:-}" != "--force" ] && [ -f "$STATE_FILE" ]; then
  last=$(cat "$STATE_FILE")
  now=$(date +%s)
  age_days=$(( (now - last) / 86400 ))
  if [ "$age_days" -lt "$MIN_DAYS_BETWEEN_INSTALLS" ]; then
    log "Last install was $age_days day(s) ago. Not needed yet."
    exit 0
  fi
fi

[ -n "$DEVICE" ] || fail "No iPhone configured. Please run scripts/setup-auto-reinstall.sh."

# --- Remove this app's old signing profiles so a new one (7 days) is created ---
for dir in "$HOME/Library/MobileDevice/Provisioning Profiles" \
           "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"; do
  [ -d "$dir" ] || continue
  for profile in "$dir"/*.mobileprovision; do
    [ -e "$profile" ] || continue
    if grep -aq "$BUNDLE_ID" "$profile"; then
      log "Removing old profile: $(basename "$profile")"
      rm -f "$profile"
    fi
  done
done

# --- Build -------------------------------------------------------------------
log "Building DataSwipe ..."
team_args=()
[ -n "$DEVELOPMENT_TEAM" ] && team_args=("DEVELOPMENT_TEAM=$DEVELOPMENT_TEAM")

if ! xcodebuild \
      -project "$PROJECT" \
      -scheme "$SCHEME" \
      -configuration Release \
      -destination "generic/platform=iOS" \
      -derivedDataPath "$BUILD_DIR" \
      -allowProvisioningUpdates \
      ${team_args[@]+"${team_args[@]}"} \
      build -quiet; then
  fail "Build failed (see the log for details)."
fi

APP_PATH="$BUILD_DIR/Build/Products/Release-iphoneos/DataSwipe.app"
[ -d "$APP_PATH" ] || fail "App not found: $APP_PATH"

# --- Install -----------------------------------------------------------------
log "Installing on \"$DEVICE\" ..."
if ! xcrun devicectl device install app --device "$DEVICE" "$APP_PATH"; then
  fail "iPhone not reachable. Is it unlocked and connected to the Mac via cable or Wi-Fi?"
fi

mkdir -p "$(dirname "$STATE_FILE")"
date +%s > "$STATE_FILE"
log "Done. DataSwipe will run for another 7 days."
notify "DataSwipe was reinstalled and will run for another 7 days."
