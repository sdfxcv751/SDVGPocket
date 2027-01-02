#!/usr/bin/env bash
set -euo pipefail
apk="${1:?APK}"
sdk="${ANDROID_HOME:?SDK}"
export PATH="$sdk/platform-tools:$sdk/emulator:$sdk/cmdline-tools/latest/bin:$PATH"
test -e /dev/kvm
sudo chmod a+rw /dev/kvm
sudo apt-get -qq update
sudo apt-get install -y --no-install-recommends libpulse0 libgl1 libx11-6 libxkbcommon0 libxcb-xinerama0 libxcb-cursor0 libdbus-1-3 libnss3 libxcomposite1 libxdamage1 libxi6 libxrandr2 libxtst6
case "${POCKET_ANDROID_API:-35}" in
  35) api=35; archive=x86_64-35_r09.zip; digest=0103e6dab21290c4b9d16550a3ce99476f884eef ;;
  30) api=30; archive=x86_64-30_r16.zip; digest=6ae21030eaadc041078444d3798e4b399f3e787d ;;
  *) echo "Use the pinned Android API 30 or 35 bridge image." >&2; exit 2 ;;
esac
work="$(mktemp -d "${RUNNER_TEMP:?}/pocket-bridge.XXXXXX")"
sdk_image="$work/image/x86_64"
echo "Preparing checksum-pinned Android API $api Google APIs image"
curl --fail --location --silent --show-error --retry 2 --max-time 240 --proto '=https' \
 "https://dl.google.com/android/repository/sys-img/google_apis/$archive" -o "$work/image.zip"
printf '%s  %s\n' "$digest" "$work/image.zip" | sha1sum -c
unzip -q "$work/image.zip" -d "$work/image"
rm "$work/image.zip"
test -s "$sdk_image/system.img"
export ANDROID_AVD_HOME="$work/avd"
mkdir -p "$ANDROID_AVD_HOME/pocket_bridge.avd"
cat > "$ANDROID_AVD_HOME/pocket_bridge.ini" <<AVD
avd.ini.encoding=UTF-8
path=$ANDROID_AVD_HOME/pocket_bridge.avd
target=android-$api
AVD
cat > "$ANDROID_AVD_HOME/pocket_bridge.avd/config.ini" <<AVDCONFIG
AvdId=pocket_bridge
avd.ini.encoding=UTF-8
abi.type=x86_64
disk.dataPartition.size=6G
hw.cpu.arch=x86_64
hw.cpu.ncore=4
hw.gpu.enabled=yes
hw.gpu.mode=swiftshader_indirect
hw.keyboard=yes
hw.lcd.height=960
hw.lcd.width=540
hw.ramSize=3072
image.sysdir.1=$sdk_image/
tag.id=google_apis
tag.display=Google APIs
AVDCONFIG
echo "Preparing checksum-pinned Android Emulator (Linux x64)"
curl --fail --location --silent --show-error --retry 2 --max-time 180 --proto '=https' \
 "https://dl.google.com/android/repository/emulator-linux_x64-17302827.zip" -o "$work/emulator.zip"
printf '%s  %s\n' '353722f5ea175d007df3dab42df06b362f51bead' "$work/emulator.zip" | sha1sum -c
unzip -q "$work/emulator.zip" -d "$work/emulator-bin"
rm "$work/emulator.zip"
emulator="$work/emulator-bin/emulator/emulator"
test -x "$emulator"
"$emulator" -version | sed -n '1,8p'
echo "Booting Android API $api with KVM and SwiftShader"
log="$work/avd.log"
emu=
trap 'if [[ "$?" != 0 ]]; then tail -80 "$log" 2>/dev/null || true; timeout 5 adb logcat -d -s AndroidRuntime:E 2>/dev/null | tail -80 || true; fi; if [[ -n "$emu" ]]; then kill "$emu" 2>/dev/null || true; fi' EXIT
"$emulator" @pocket_bridge -sysdir "$sdk_image" -accel on -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -memory 3072 > "$log" 2>&1 &
emu=$!
sleep 2
kill -0 "$emu"
timeout --kill-after=10 175 adb wait-for-device
ready=0
for unused in $(seq 1 90); do
  if [[ "$(timeout 8 adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ]]; then ready=1; break; fi
  kill -0 "$emu"
  sleep 2
done
test "$ready" = 1
abis="$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
bridge="$(adb shell getprop ro.dalvik.vm.native.bridge | tr -d '\r')"
printf 'Android ABIs: %s; native bridge: %s\n' "$abis" "$bridge"
[[ ",$abis," == *",arm64-v8a,"* && -n "$bridge" && "$bridge" != 0 ]]
if [[ "${POCKET_EMU_PROBE:-0}" == 1 ]]; then echo ANDROID_NATIVE_BRIDGE_READY; exit 0; fi
adb shell svc wifi disable || true
# Some Android guest profiles correctly have no cellular phone service.
adb shell svc data disable || true
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put system screen_off_timeout 600000
adb shell settings put global device_provisioned 1
adb shell settings put secure user_setup_complete 1
pkg=net.sdvg.pocket.debug
adb install --no-incremental --abi arm64-v8a -g "$apk"
info=$(adb shell dumpsys package "$pkg")
grep -q 'primaryCpuAbi=arm64-v8a' <<< "$info"
! grep -Eq '^ *android[.]permission[.]INTERNET([: ]|$)' <<< "$info"
new_activity="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$pkg" | tr -d '\r' | tail -1)"
[[ "$new_activity" = "$pkg/"* ]]
timeout 35 adb shell am start -W -n "$new_activity" | tee "$RUNNER_TEMP/pocket-launch.log"
grep -q 'Status: ok' "$RUNNER_TEMP/pocket-launch.log"
timeout 90 adb shell am instrument -w -r "$pkg/net.kdt.pojavlaunch.pockettest.BridgeSmoke" | tee "$RUNNER_TEMP/pocket-native.log"
grep -qx 'AARCH64_MOBILEGLUES_LOADED' "$RUNNER_TEMP/pocket-native.log"
grep -qx 'LWJGL_3_3_3_GLFW_CLASS_PRESENT' "$RUNNER_TEMP/pocket-native.log"
grep -q 'INSTRUMENTATION_CODE: -1' "$RUNNER_TEMP/pocket-native.log"

if [[ "${POCKET_JAVA_GUI:-0}" == 1 ]]; then
  timeout 35 adb shell am start -W -n "$pkg/net.kdt.pojavlaunch.pockettest.BridgeJvmSmoke"
  pass=0
  for attempt in $(seq 1 36); do
    if timeout 8 adb shell run-as "$pkg" cat cache/sdvg-own-jvm-smoke.ok 2>/dev/null | grep -Eq '^POCKET_GUI_JVM_OK arch=aarch64 java=21\.[^[:space:]]+ mode=interpreted$'; then
      timeout 8 adb shell run-as "$pkg" cat cache/sdvg-own-jvm-smoke.ok
      pass=1
      break
    fi
    sleep 2
  done
  timeout 10 adb logcat -d -s PocketJvmSmoke:I PocketJavaAbi:I AndroidRuntime:E ActivityTaskManager:I | tail -140
  if [[ "$pass" != 1 ]]; then
    echo "--- Original fixture HotSpot crash summary (app sandbox, if written) ---"
    timeout 10 adb shell "run-as $pkg sh -c 'for f in /storage/emulated/0/Android/data/$pkg/files/.minecraft/hs_err_pid*.log; do if test -f \"\$f\"; then grep -E \"^#|^Native frames:|^V  |^J  |^j  |^C  \" \"\$f\" | head -70; fi; done'" || true
    echo "--- Android crash buffer ---"
    timeout 10 adb logcat -b crash -d | tail -140 || true
    echo "--- Application exit info ---"
    timeout 10 adb shell dumpsys activity exit-info "$pkg" | sed -n '1,105p' || true
  fi
  timeout 10 adb logcat -d -s PocketJavaAbi:I | grep -q 'SDVG_JAVA_ABI arm64-v8a'
  test "$pass" = 1
fi
