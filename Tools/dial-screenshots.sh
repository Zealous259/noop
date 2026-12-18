#!/usr/bin/env bash
#
# Screenshot every dial tab in the iOS simulator on synthetic data, light and dark.
#
# Usage:
#   Tools/dial-screenshots.sh path/to/derivedData path/to/output

set -euo pipefail

DD="${1:?usage: $0 derivedData output}"
OUT="${2:?usage: $0 derivedData output}"
APP=$(find "$DD/Build/Products/Debug-iphonesimulator" -maxdepth 1 -name '*.app' -type d | head -1)
[ -n "$APP" ] || { echo "no simulator app under $DD" >&2; exit 1; }
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
mkdir -p "$OUT"

# The app's clock: late afternoon, so a day has something in it whenever this runs.
HOUR=$((10#$(date -u +%H)))
SHIFT=$((17 - HOUR))
if [ "$SHIFT" -ge 0 ]; then ZONE="Etc/GMT-$SHIFT"; else ZONE="Etc/GMT+$((-SHIFT))"; fi
[ "$SHIFT" -gt 14 ] && ZONE="Etc/GMT-14"
[ "$SHIFT" -lt -12 ] && ZONE="Etc/GMT+12"
export SIMCTL_CHILD_TZ="$ZONE"
echo "zone $ZONE"

pick() {
  xcrun simctl list devices available | grep -E "^ *$1 \(" | head -1 | grep -oE '[0-9A-F-]{36}'
}

shoot() { # udid name args...
  local udid=$1 name=$2; shift 2
  xcrun simctl terminate "$udid" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl launch "$udid" "$BUNDLE" --demo-seed "$@" >/dev/null
  sleep "${SETTLE:-9}"
  xcrun simctl io "$udid" screenshot --type=png "$OUT/$name.png" >/dev/null 2>&1
  echo "shot $name"
}

run_device() { # label udid
  local label=$1 udid=$2
  xcrun simctl boot "$udid" || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time 17:00 --batteryState charged --batteryLevel 100 \
    --cellularBars 4 --wifiBars 3 || true
  xcrun simctl install "$udid" "$APP"
  xcrun simctl ui "$udid" appearance light
  SETTLE=30 shoot "$udid" "$label-warmup"      # the first launch writes the demo data
  shoot "$udid" "$label-1-today"
  shoot "$udid" "$label-2-sleep" --dial-tab 1
  shoot "$udid" "$label-3-train" --dial-tab 2
  shoot "$udid" "$label-4-body"  --dial-tab 3
  shoot "$udid" "$label-5-strap" --dial-push strap
  if [ "$label" = "max" ]; then
    shoot "$udid" "$label-6-hrv"      --dial-tab 3 --dial-push hrv
    shoot "$udid" "$label-7-settings" --dial-push settings
    shoot "$udid" "$label-8-trends"   --dial-push trends
    xcrun simctl ui "$udid" appearance dark
    shoot "$udid" "$label-dark-1-today"
    shoot "$udid" "$label-dark-2-sleep" --dial-tab 1
    shoot "$udid" "$label-dark-3-train" --dial-tab 2
    shoot "$udid" "$label-dark-4-body"  --dial-tab 3
    shoot "$udid" "$label-dark-5-strap" --dial-push strap
  fi
  xcrun simctl shutdown "$udid" || true
}

xcrun simctl list devices available | grep iPhone || true
MAX=$(pick "iPhone 18 Pro Max" || pick "iPhone 17 Pro Max" || pick "iPhone 16 Pro Max")
SMALL=$(pick "iPhone 18" || pick "iPhone 17" || pick "iPhone 16" || pick "iPhone 16e" || true)
run_device max "$MAX"
[ -n "$SMALL" ] && run_device small "$SMALL"
ls -la "$OUT"
