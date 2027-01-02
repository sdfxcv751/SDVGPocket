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
pkg=io.sdvg.pocket.jvmprobe
adb install --no-incremental --abi arm64-v8a "$apk"
info=$(adb shell dumpsys package "$pkg")
grep -q 'primaryCpuAbi=arm64-v8a' <<< "$info"
! grep -Eq '^ *android[.]permission[.]INTERNET([: ]|$)' <<< "$info"
timeout 35 adb shell am start -W -n "$pkg/.MainActivity" | tee "$work/activity.log"
grep -q 'Status: ok' "$work/activity.log"
timeout 30 adb shell uiautomator dump /data/local/tmp/sdvg-probe.xml
timeout 15 adb pull /data/local/tmp/sdvg-probe.xml "$work/screen.xml"
read -r x y < <(python3 - "$work/screen.xml" <<'PY'
import re,sys,xml.etree.ElementTree as ET
root=ET.parse(sys.argv[1])
buttons=[e for e in root.iter('node') if e.get('text','').casefold()=='проверить java' and e.get('clickable')=='true']
assert len(buttons)==1
x1,y1,x2,y2=map(int,re.findall(r'\d+',buttons[0].get('bounds','')))
print((x1+x2)//2, (y1+y2)//2)
PY
)
adb shell input tap "$x" "$y"
seen=0
for unused in $(seq 1 36); do
  timeout 12 adb shell uiautomator dump /data/local/tmp/sdvg-probe.xml >/dev/null || true
  timeout 6 adb pull /data/local/tmp/sdvg-probe.xml "$work/screen.xml" >/dev/null || true
  if grep -q 'Java 21 запустилась. Тест выполнен (ARM64).' "$work/screen.xml"; then
    echo ANDROID_STANDALONE_JVM_JAR_OK
    seen=1;break
  fi
  if grep -Eq 'Java не (завершила|прошла)|Не удалось подготовить' "$work/screen.xml"; then
    python3 -c 'import sys,xml.etree.ElementTree as E; print("Visible status:", [n.get("text") for n in E.parse(sys.argv[1]).iter("node") if "код " in n.get("text","") or "Этап:" in n.get("text","")])' "$work/screen.xml"
    break
  fi
  sleep 2
done
if [[ "$seen" != 1 ]]; then
  timeout 10 adb logcat -b crash -d | tail -100 || true
fi
test "$seen" = 1
