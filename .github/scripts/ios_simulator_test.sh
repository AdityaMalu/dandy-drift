#!/bin/bash
# Installs the game in an iPhone simulator and runs one of its own tests there,
# against a local copy of the leaderboard server.
#   ios_simulator_test.sh <DandyDrift.app> <bundle id> <results folder> [scores-test | features-test]
set -euo pipefail
APP=$1 BUNDLE=$2 OUT=$3 TEST=${4:-scores-test}
mkdir -p "$OUT"

# The newest iPhone available.
read -r UDID NAME < <(xcrun simctl list devices available --json | python3 -c '
import json, sys
found = [(rt, d) for rt, ds in json.load(sys.stdin)["devices"].items() if "iOS" in rt for d in ds if d["name"].startswith("iPhone")]
found.sort(key=lambda x: ([int(n) for n in x[0].split("iOS-")[1].split("-")], "Pro" in x[1]["name"], x[1]["name"]))
print(found[-1][1]["udid"], found[-1][1]["name"])')
echo "Simulator: $NAME"
xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b | tail -1

node server/dev/dev.mjs 8787 --seed > "$OUT/server.log" 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null || true; xcrun simctl shutdown "$UDID" || true' EXIT

xcrun simctl install "$UDID" "$APP"
DATA=$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)
xcrun simctl launch --stdout="$PWD/$OUT/game.log" --stderr="$PWD/$OUT/game-errors.log" "$UDID" "$BUNDLE" \
  --accessibility disabled -- --$TEST=user://shots --server=http://127.0.0.1:8787

RESULT=""
for i in $(seq 1 260); do
  RESULT=$(find "$DATA" -name result.txt -path "*shots*" | head -1)
  [ -n "$RESULT" ] && break
  if [ ! -f "$OUT/keyboard.png" ] && [ -n "$(find "$DATA" -name s0_keyboard.png)" ]; then
    xcrun simctl io "$UDID" screenshot "$OUT/keyboard.png" || true
  fi
  [ $((i % 20)) = 0 ] && echo "$((i * 3)) s: $(ls "$(find "$DATA" -type d -name shots | head -1)" 2>/dev/null | tr '\n' ' ')"
  sleep 3
done
SHOTS=$(find "$DATA" -type d -name shots | head -1)
[ -n "$SHOTS" ] && cp "$SHOTS"/* "$OUT/"
if [ -z "$RESULT" ]; then
  echo "The game never finished its test."
  xcrun simctl io "$UDID" screenshot "$OUT/stuck.png" || true
  tail -40 "$OUT/game.log" "$OUT/game-errors.log" || true
  find "$HOME/Library/Logs/DiagnosticReports" -name "DandyDrift*" -exec cp {} "$OUT/" \; 2>/dev/null || true
  exit 1
fi
cat "$RESULT"
grep -qE "^(SCORES|FEATURES) TEST PASSED" "$RESULT"
