#!/usr/bin/env bash
set -euo pipefail
apk="${1:?APK}"
sdk="${ANDROID_HOME:?SDK}"
export PATH="$sdk/platform-tools:$sdk/emulator:$sdk/cmdline-tools/latest/bin:$PATH"
test -e /dev/kvm
sudo chmod a+rw /dev/kvm
image='system-images;android-35;google_apis;x86_64'
sdkmanager --install "$image" </dev/null
echo no | avdmanager create avd --force --name pocket_bridge --package "$image"
log="${RUNNER_TEMP:?}/pocket-bridge-avd.log"
emu=
trap 'if [[ "$?" != 0 ]]; then tail -80 "$log" 2>/dev/null || true; adb logcat -d -s AndroidRuntime:E 2>/dev/null | tail -80 || true; fi; if [[ -n "$emu" ]]; then kill "$emu" 2>/dev/null || true; fi' EXIT
emulator @pocket_bridge -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -memory 3072 > "$log" 2>&1 &
emu=$!
timeout 175 adb wait-for-device
ready=0
for unused in $(seq 1 90); do
  if [[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ]]; then ready=1; break; fi
  kill -0 "$emu"
  sleep 2
done
test "$ready" = 1
abis="$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
bridge="$(adb shell getprop ro.dalvik.vm.native.bridge | tr -d '\r')"
printf 'Android ABIs: %s; native bridge: %s\n' "$abis" "$bridge"
[[ ",$abis," == *",arm64-v8a,"* && -n "$bridge" && "$bridge" != 0 ]]
adb shell svc wifi disable
adb shell svc data disable
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put global device_provisioned 1
adb shell settings put secure user_setup_complete 1
pkg=net.sdvg.pocket.debug
adb install --no-incremental --abi arm64-v8a "$apk"
info=$(adb shell dumpsys package "$pkg")
grep -q 'primaryCpuAbi=arm64-v8a' <<< "$info"
new_activity="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$pkg" | tr -d '\r' | tail -1)"
[[ "$new_activity" = "$pkg/"* ]]
adb shell am start -W -n "$new_activity" | tee "$RUNNER_TEMP/pocket-launch.log"
grep -q 'Status: ok' "$RUNNER_TEMP/pocket-launch.log"
timeout 90 adb shell am instrument -w -r "$pkg/net.kdt.pojavlaunch.pockettest.BridgeSmoke" | tee "$RUNNER_TEMP/pocket-native.log"
grep -qx 'AARCH64_MOBILEGLUES_LOADED' "$RUNNER_TEMP/pocket-native.log"
grep -qx 'LWJGL_3_3_3_GLFW_CLASS_PRESENT' "$RUNNER_TEMP/pocket-native.log"
grep -q 'INSTRUMENTATION_CODE: -1' "$RUNNER_TEMP/pocket-native.log"

if [[ "${POCKET_JAVA_GUI:-0}" == 1 ]]; then
  timeout 110 adb shell am instrument -w -r "$pkg/net.kdt.pojavlaunch.pockettest.BridgeJvmSmoke" | tee "$RUNNER_TEMP/pocket-jvm-gui.log"
  grep -q '^POCKET_GUI_JVM_OK arch=aarch64 java=21\.' "$RUNNER_TEMP/pocket-jvm-gui.log"
  grep -q '^INSTRUMENTATION_CODE: -1' "$RUNNER_TEMP/pocket-jvm-gui.log"
fi
