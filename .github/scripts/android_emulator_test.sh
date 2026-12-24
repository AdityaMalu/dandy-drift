#!/bin/bash
# Installs an APK in an Android emulator (x86_64) and runs the game's own tests in it.
#   android_emulator_test.sh <app.apk> <results folder>
set -euo pipefail
APK=$1 OUT=$2 PKG=io.github.adityamalu.dandydrift
SDK=$ANDROID_HOME ADB=$ANDROID_HOME/platform-tools/adb
IMAGE="system-images;android-34;default;x86_64"
mkdir -p "$OUT"
export ANDROID_AVD_HOME=$HOME/.android/avd; mkdir -p "$ANDROID_AVD_HOME"  # one place for both tools below
(yes 2>/dev/null || true) | "$SDK/cmdline-tools/latest/bin/sdkmanager" "platform-tools" "emulator" "$IMAGE" > /dev/null
echo no | "$SDK/cmdline-tools/latest/bin/avdmanager" create avd -n test -k "$IMAGE" -d pixel_6 --force > /dev/null
sudo chmod 666 /dev/kvm
"$SDK/emulator/emulator" -avd test -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect > "$OUT/emulator.log" 2>&1 &
EMU=$!
trap '"$ADB" emu kill > /dev/null 2>&1 || true; kill $(jobs -p) 2>/dev/null || true' EXIT
sleep 5; kill -0 $EMU 2>/dev/null || { echo "The emulator did not start:"; cat "$OUT/emulator.log"; exit 1; }
timeout 300 "$ADB" wait-for-device
timeout 300 bash -c "until [ \"\$('$ADB' shell getprop sys.boot_completed | tr -d '\r')\" = 1 ]; do sleep 2; done"
"$ADB" root > /dev/null; sleep 3; "$ADB" wait-for-device
"$ADB" install "$APK"
# Android still applies its theme after "boot completed", and that restarts open apps.
# Wait until its settings have stayed the same for 15 seconds.
config() { "$ADB" shell am get-config 2>/dev/null | head -2; "$ADB" shell cmd overlay list 2>/dev/null | cksum; }
LAST=; SAME=0
for i in $(seq 1 30); do
  NOW=$(config || true)
  if [ "$NOW" = "$LAST" ]; then SAME=$((SAME + 1)); else SAME=0; LAST=$NOW; fi
  [ $SAME -ge 5 ] && break
  sleep 3
done
node server/dev/dev.mjs 8787 --seed > "$OUT/server.log" 2>&1 &

FAILED=0
for TEST in "$@"; do
  case $TEST in --*) ;; *) continue ;; esac
  NAME=${TEST#--}; mkdir -p "$OUT/$NAME"
  "$ADB" shell am force-stop $PKG
  "$ADB" logcat -c
  # The host PC is 10.0.2.2 inside the emulator.
  "$ADB" shell am start -n $PKG/com.godot.game.GodotApp --esa command_line_params "--,$TEST=user://$NAME,--server=http://10.0.2.2:8787,--https-check" > /dev/null
  for i in $(seq 1 200); do
    "$ADB" shell "test -f /data/data/$PKG/files/$NAME/result.txt" && break
    [ "$i" = 6 ] && "$ADB" exec-out screencap -p > "$OUT/$NAME/device.png"
    sleep 3
    if [ -z "$("$ADB" shell pidof $PKG | tr -d '\r')" ]; then
      sleep 2; "$ADB" shell "test -f /data/data/$PKG/files/$NAME/result.txt" || echo "$NAME: the app closed by itself"
      break
    fi
  done
  "$ADB" pull "/data/data/$PKG/files/$NAME/." "$OUT/$NAME/" > /dev/null 2>&1 || true
  "$ADB" logcat -d > "$OUT/$NAME/logcat.txt"
  if grep -q "PASSED" "$OUT/$NAME/result.txt" 2>/dev/null; then
    echo "$NAME: $(tail -1 "$OUT/$NAME/result.txt")"
  else
    FAILED=1; echo "$NAME did not pass"
    cat "$OUT/$NAME/result.txt" 2>/dev/null || true
    "$ADB" exec-out screencap -p > "$OUT/$NAME/stuck.png"
    grep -iE "godot|AndroidRuntime|FATAL|libc " "$OUT/$NAME/logcat.txt" | tail -40 || true
  fi
done
exit $FAILED
