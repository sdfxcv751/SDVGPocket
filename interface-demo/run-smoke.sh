#!/usr/bin/env bash
set -euo pipefail

sdk="$1"
apk="$2"
tools="$sdk/cmdline-tools/latest/bin"
if [[ ! -x "$tools/sdkmanager" ]]; then
    manager=$(find "$sdk/cmdline-tools" -type f -path '*/bin/sdkmanager' | sort -V | tail -1)
    tools="$(dirname "$manager")"
fi
test -x "$tools/sdkmanager"
test -x "$tools/avdmanager"
image='system-images;android-35;google_apis;x86_64'
if [[ ! -f "$sdk/system-images/android-35/google_apis/x86_64/package.xml" ]]; then
    timeout 240s "$tools/sdkmanager" --sdk_root="$sdk" "$image"
fi
test -x "$sdk/emulator/emulator"
export PATH="$sdk/platform-tools:$PATH"
mkdir -p "$RUNNER_TEMP/sdvg-avd"
export ANDROID_AVD_HOME="$RUNNER_TEMP/sdvg-avd"
printf 'no\n' | "$tools/avdmanager" create avd --force --name sdvg-preview --package "$image" --device pixel_4
accel=off
if [[ -c /dev/kvm ]]; then
    sudo chown "$(id -u)" /dev/kvm
    sudo chmod u+rw /dev/kvm
    accel=on
fi
"$sdk/emulator/emulator" @sdvg-preview -accel "$accel" -no-window -no-audio -no-snapshot \
    -no-boot-anim -gpu swiftshader_indirect -memory 2048 -cores 2 \
    > "$RUNNER_TEMP/sdvg-emulator.log" 2>&1 &
emu=$!
cleanup() {
    adb emu kill >/dev/null 2>&1 || kill "$emu" >/dev/null 2>&1 || true
}
trap cleanup EXIT
if ! timeout 180s adb wait-for-device; then tail -70 "$RUNNER_TEMP/sdvg-emulator.log"; exit 1; fi
ready=0
for _ in $(seq 1 90); do
    if [[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" == "1" ]]; then
        ready=1
        break
    fi
    if ! kill -0 "$emu" 2>/dev/null; then break; fi
    sleep 2
done
if [[ "$ready" != 1 ]]; then tail -70 "$RUNNER_TEMP/sdvg-emulator.log"; exit 1; fi
adb shell wm size 1080x2340
adb shell wm density 360
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put global device_provisioned 1
adb shell settings put secure user_setup_complete 1
adb shell settings put system screen_off_timeout 600000
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell settings put global animator_duration_scale 0
adb install --no-incremental "$apk"
adb logcat -c
python3 interface-demo/smoke-device.py
