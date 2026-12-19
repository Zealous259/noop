#!/usr/bin/env bash
#
# Screenshot the dial design in the iOS simulator on synthetic data. Fails if the app dies on any screen.
#
# Usage:
#   Tools/dial-screenshots.sh path/to/NOOP.app path/to/output check|light|dark|small|new|pages|settings|tour

set -euo pipefail

APP="${1:?usage: $0 app output set}"
OUT="${2:?usage: $0 app output set}"
SET="${3:?usage: $0 app output set}"
BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
mkdir -p "$OUT"
DIED=0

# The app's clock: late afternoon, so a day has something in it whenever this runs.
HOUR=$((10#$(date -u +%H)))
SHIFT=$((17 - HOUR))
if [ "$SHIFT" -gt 14 ]; then SHIFT=14; fi
if [ "$SHIFT" -lt -12 ]; then SHIFT=-12; fi
if [ "$SHIFT" -ge 0 ]; then export SIMCTL_CHILD_TZ="Etc/GMT-$SHIFT"; else export SIMCTL_CHILD_TZ="Etc/GMT+$((-SHIFT))"; fi

pick() { # first available device whose name is exactly one of the arguments
  local n id
  for n in "$@"; do
    id=$(xcrun simctl list devices available | grep -E "^ *$n \(" | tail -1 | grep -oE '[0-9A-F-]{36}' || true)
    if [ -n "$id" ]; then echo "$id"; return 0; fi
  done
  echo "none of: $*" >&2; return 1
}

frame() { xcrun simctl io "$UDID" screenshot --type=png "$1" >/dev/null 2>&1; }

launch() { # args...
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  PID=$(xcrun simctl launch "$UDID" "$BUNDLE" --demo-seed "$@" | awk '{print $NF}')
}

alive() { kill -0 "$PID" 2>/dev/null || { echo "DIED on $1"; DIED=1; }; }

drawn() { [ "$(stat -f %z "$1" 2>/dev/null || echo 0)" -gt 150000 ]; } # a launch screen is one flat colour and compresses to almost nothing

shoot() { # name args...
  local name=$1 i last="" now still=0; shift
  launch "$@"
  sleep "${SETTLE:-0}"
  # Keep the picture once two in a row match: a loading page has a spinner, and the first frames can still show
  # whatever was on screen before. Pages with a moving gauge never match, so nine drawn frames will do.
  for i in $(seq 1 45); do
    sleep 3
    frame "$OUT/$name.png" && drawn "$OUT/$name.png" || { last=""; continue; }
    now=$(shasum "$OUT/$name.png" | cut -c1-40)
    still=$((still + 1))
    if [ "$now" = "$last" ] || [ "$still" -ge 9 ]; then break; fi
    last=$now
  done
  drawn "$OUT/$name.png" || { echo "BLANK $name"; DIED=1; }
  alive "$name"
  echo "shot $name"
}

tabs() { # prefix extra args...
  local p=$1; shift
  shoot "$p-1-today" "$@"
  shoot "$p-2-sleep" --dial-tab 1 "$@"
  shoot "$p-3-train" --dial-tab 2 "$@"
  shoot "$p-4-body"  --dial-tab 3 "$@"
}

if [ "$SET" = small ]; then
  UDID=$(pick "iPhone 18e" "iPhone 17e" "iPhone 16e" "iPhone 17" "iPhone 16")
else
  UDID=$(pick "iPhone 18 Pro Max" "iPhone 17 Pro Max" "iPhone 16 Pro Max")
fi
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl install "$UDID" "$APP"
if [ "$SET" = dark ]; then xcrun simctl ui "$UDID" appearance dark; else xcrun simctl ui "$UDID" appearance light; fi

SEED=()
if [ "$SET" = new ]; then SEED=(--demo-days 2); fi
SETTLE=25 shoot "$SET-0-first" ${SEED[@]+"${SEED[@]}"}   # the first launch writes the demo data

case "$SET" in
  check)
    shoot check-1-look-top   --dial-push set:look
    shoot check-2-look-end   --dial-push set:look --dial-bottom
    tabs check-3
    shoot check-4-today-a    --dial-down 1
    shoot check-4-today-b    --dial-down 2
    shoot check-4-today-c    --dial-bottom
    shoot check-5-settings   --dial-push settings
    shoot check-5-scales     --dial-push set:units
    shoot check-5-strap      --dial-push set:connection
    shoot check-5-automations --dial-push set:automations
    shoot check-6-quick      --dial-push quick
    xcrun simctl ui "$UDID" content_size accessibility-medium
    shoot check-7-large-settings    --dial-push settings
    shoot check-7-large-profile     --dial-push set:profile
    shoot check-7-large-automations --dial-push set:automations --dial-bottom
    shoot check-7-large-backup      --dial-push set:backup
    xcrun simctl ui "$UDID" content_size large
    # The first nights: a fresh copy with two days in it, so what has never been measured can be seen named.
    xcrun simctl uninstall "$UDID" "$BUNDLE" && xcrun simctl install "$UDID" "$APP"
    SETTLE=25 shoot check-8-new-today --demo-days 2
    shoot check-8-new-today-end --demo-days 2 --dial-bottom
    shoot check-9-alarms     --dial-push set:alarms -behavior.smartAlarmEnabled '<true/>' -windDown.enabled '<true/>' ;;
  light)
    tabs light
    tabs light-end --dial-bottom
    shoot light-mid-1-today  --dial-down 1
    shoot light-mid-2-today  --dial-down 2 ;;
  pages)
    shoot pages-1-strap    --dial-push strap
    shoot pages-2-charge   --dial-push charge
    shoot pages-3-day      --dial-push day
    shoot pages-4-sleep    --dial-tab 1 --dial-push sleep
    shoot pages-5-coupled  --dial-tab 1 --dial-push coupled
    shoot pages-6-workout  --dial-tab 2 --dial-push workout
    shoot pages-7-hrv      --dial-tab 3 --dial-push hrv
    shoot pages-8-stress   --dial-tab 3 --dial-push stress
    xcrun simctl ui "$UDID" appearance dark
    shoot pages-dark-sleep --dial-tab 1 --dial-push sleep
    shoot pages-dark-charge --dial-push charge ;;
  dark)
    tabs dark
    tabs dark-end --dial-bottom
    shoot dark-mid-1-today   --dial-down 1
    shoot dark-5-strap       --dial-push strap
    shoot dark-6-settings    --dial-push settings
    shoot dark-7-automations --dial-push set:automations ;;
  settings)
    # `-key '<true/>'` turns a switch on for one launch, so the rows that wait for it can be seen.
    shoot settings-1-end         --dial-push settings --dial-bottom
    shoot settings-b-quick       --dial-push quick
    shoot settings-3-look        --dial-push set:look --dial-bottom
    shoot settings-4-automations --dial-push set:automations --dial-bottom
    shoot settings-5-power       --dial-push set:power -noopPowerSaving '<true/>'
    shoot settings-6-profile     --dial-push set:profile --dial-bottom
    shoot settings-7-tests       --dial-push set:tests --dial-bottom
    shoot settings-8-about       --dial-push set:about --dial-bottom
    shoot settings-9-sources     --dial-push set:sources --dial-bottom
    shoot settings-a-backup      --dial-push set:backup --dial-bottom
    shoot settings-z-alarms      --dial-push set:alarms -behavior.smartAlarmEnabled '<true/>' -windDown.enabled '<true/>' ;;
  small)
    tabs small
    tabs small-end --dial-bottom
    shoot small-mid-1-today --dial-down 1
    shoot small-5-settings  --dial-push settings
    shoot small-6-profile   --dial-push set:profile
    xcrun simctl ui "$UDID" content_size accessibility-medium
    tabs small-large
    shoot small-large-mid-1-today --dial-down 1
    shoot small-large-5-settings  --dial-push settings
    shoot small-large-6-scoring   --dial-push set:scoring ;;
  new)
    tabs new "${SEED[@]}"
    tabs new-end --dial-bottom "${SEED[@]}" ;;
  tour)
    xcrun simctl spawn "$UDID" log stream --style compact --predicate 'eventMessage CONTAINS "DIALTOUR"' > tour.log 2>/dev/null &
    LOGGER=$!
    sleep 2
    launch --dial-push tour
    SEEN=0
    for _ in $(seq 1 800); do
      N=$(grep -c 'DIALTOUR [a-zA-Z]' tour.log || true)
      if [ "$N" -gt "$SEEN" ]; then
        SEEN=$N
        NAME=$(grep -oE 'DIALTOUR [a-zA-Z]+' tour.log | tail -1 | awk '{print $2}')
        [ "$NAME" = done ] && break
        sleep 5
        frame "$OUT/tour-$(printf %02d "$N")-$NAME.png" || true
        alive "$NAME"
        echo "toured $NAME"
      fi
      [ "$DIED" = 1 ] && break
      sleep 1
    done
    kill "$LOGGER" 2>/dev/null || true
    grep -q 'DIALTOUR done' tour.log || { echo "tour did not finish"; DIED=1; } ;;
  *) echo "unknown set $SET" >&2; exit 1 ;;
esac

find ~/Library/Logs/DiagnosticReports -name 'NOOP*' -exec cp {} "$OUT/" \; 2>/dev/null || true
xcrun simctl shutdown "$UDID" || true
exit $DIED
