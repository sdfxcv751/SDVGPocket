#!/usr/bin/env bash
set -euo pipefail
work="${1:?AVD work}"
emulator="${2:?emulator}"
sdk_image="${3:?emulator image}"
pocket="${4:?Pocket APK}"
lite="${5:?PocketLite APK}"
unset ADB_SERVER_SOCKET ADB_SERVER_PORT ANDROID_SERIAL
log="$work/avd.log"
proof="$RUNNER_TEMP/pocket-android-launcher-proof.txt"
: > "$proof"
stamp() { printf '%s\n' "$*" | tee -a "$proof"; }
emu=
trap 'ec=$?; if (( ec )); then tail -80 "$log" 2>/dev/null || true; timeout 5 adb logcat -d -s AndroidRuntime:E 2>/dev/null | tail -80 || true; for xml in "$work"/*.xml; do [ ! -f "$xml" ] || python3 -c "import xml.etree.ElementTree as e,sys; root=e.parse(sys.argv[1]); print([(n.attrib.get(\"package\"),n.attrib.get(\"text\"),n.attrib.get(\"resource-id\")) for n in root.iter(\"node\") if n.attrib.get(\"text\")])" "$xml" || true; done; fi; if [[ -n "$emu" ]]; then kill "$emu" 2>/dev/null || true; fi; adb kill-server >/dev/null 2>&1 || true' EXIT
"$emulator" @pocket_bridge -sysdir "$sdk_image" -accel on -no-window -no-audio -no-snapshot -no-boot-anim -gpu swiftshader_indirect -memory 3072 > "$log" 2>&1 &
emu=$!
sleep 2
kill -0 "$emu"
timeout --kill-after=10 175 adb wait-for-device
for _ in $(seq 1 90); do
  [[ "$(timeout 8 adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ]] && break
  kill -0 "$emu"
  sleep 2
done
[[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ]]
abis="$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
bridge="$(adb shell getprop ro.dalvik.vm.native.bridge | tr -d '\r')"
[[ ",$abis," == *",arm64-v8a,"* && -n "$bridge" && "$bridge" != 0 ]]
stamp "ANDROID=API_35 ABI=$abis NATIVE_BRIDGE=$bridge HOST_NETWORK=loopback-only"
adb shell svc wifi disable
adb shell svc data disable
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell settings put system screen_off_timeout 600000
adb shell settings put global device_provisioned 1
adb shell settings put secure user_setup_complete 1
for animation in window_animation_scale transition_animation_scale animator_duration_scale; do
  adb shell settings put global "$animation" 0
done

standard=net.sdvg.pocket.debug
small=net.sdvg.pocket.lite.debug
adb install --no-incremental --abi arm64-v8a -g "$pocket"
adb install --no-incremental --abi arm64-v8a -g "$lite"
aapt2="$(find "$ANDROID_HOME/build-tools" -type f -name aapt2 | sort -V | tail -1)"
for pkg in "$standard" "$small"; do
  if [[ "$pkg" = "$standard" ]]; then
    apk="$pocket"; title='SDVG Pocket'; heading='Your Java library'; ru='Библиотека Java'
  else
    apk="$lite"; title='SDVG PocketLite'; heading='PocketLite library'; ru='Библиотека PocketLite'
  fi
  archive="$(adb shell pm path "$pkg" | tr -d '\r' | sed -n 's/^package:\(.*\/base\.apk\)$/\1/p')"
  [[ "$archive" = /data/app/*/base.apk ]]
  expected="$(sha256sum "$apk" | cut -d' ' -f1)"
  installed="$(timeout 50 adb exec-out run-as "$pkg" cat "$archive" | sha256sum | cut -d' ' -f1)"
  [[ "$installed" = "$expected" ]]
  info="$(adb shell dumpsys package "$pkg")"
  grep -Fq 'primaryCpuAbi=arm64-v8a' <<< "$info"
  badging="$("$aapt2" dump badging "$apk")"
  grep -Fq "application-label:'$title'" <<< "$badging"
  stamp "INSTALLED id=$pkg label=$title archiveSHA256=$installed"

  target="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$pkg" | tr -d '\r' | tail -1)"
  [[ "$target" = "$pkg/"* ]]
  start="$(timeout 35 adb shell am start -W -n "$target")"
  echo "$start"
  grep -Fq 'Status: ok' <<< "$start"
  xml="$work/$pkg.xml"
  found=0
  visible=''
  for _ in $(seq 1 12); do
    # Do not read a stale dump after a command failure or use the other app's tree.
    if timeout 12 adb shell uiautomator dump --compressed /sdcard/pocket-demo-ui.xml >/dev/null 2>&1 &&
       adb exec-out cat /sdcard/pocket-demo-ui.xml > "$xml"; then
      if visible="$(python3 - "$xml" "$pkg" "$heading" "$ru" <<'PY'
import sys
from xml.etree import ElementTree as ET
path, pkg, *expected = sys.argv[1:]
for node in ET.parse(path).iter("node"):
    if node.get("package") == pkg and node.get("text") in expected:
        print(node.get("text"))
        break
else:
    raise SystemExit(1)
PY
)"; then found=1; break; fi
    fi
    sleep 2
  done
  [[ "$found" = 1 ]]
  focus="$(adb shell dumpsys activity activities | grep -E '(topResumedActivity|mResumedActivity)' || true)"
  grep -Fq "$pkg/" <<< "$focus"
  data="$(adb shell run-as "$pkg" pwd | tr -d '\r')"
  [[ "$data" = /data/user/0/"$pkg" || "$data" = /data/data/"$pkg" ]]
  adb shell run-as "$pkg" test -d files/game
  stamp "FOREGROUND id=$pkg installedTitle=$title visibleHeading=$visible privateGameHome=$data/files/game"
done

root_standard="$(adb shell run-as "$standard" pwd | tr -d '\r')"
root_lite="$(adb shell run-as "$small" pwd | tr -d '\r')"
uid_standard="$(adb shell run-as "$standard" id -u | tr -d '\r')"
uid_lite="$(adb shell run-as "$small" id -u | tr -d '\r')"
[[ "$root_standard" != "$root_lite" && "$uid_standard" != "$uid_lite" ]]
# Introduce disposable markers only in this isolated test device's app-private roots.
adb shell "run-as $standard touch files/game/.only-pocket"
adb shell "run-as $small touch files/game/.only-lite"
adb shell run-as "$standard" test -f files/game/.only-pocket
adb shell run-as "$small" test -f files/game/.only-lite
adb shell run-as "$standard" test '!' -e files/game/.only-lite
adb shell run-as "$small" test '!' -e files/game/.only-pocket
if adb shell run-as "$standard" cat "$root_lite/files/game/.only-lite" >/dev/null 2>&1; then exit 1; fi
if adb shell run-as "$small" cat "$root_standard/files/game/.only-pocket" >/dev/null 2>&1; then exit 1; fi
stamp "DUAL_INSTALL_AND_CROSS_EDITION_GAME_DATA_ISOLATION_PASSED UIDs=$uid_standard,$uid_lite"
stamp "Same verified APKs were installed; launching the preview UI does not test gameplay, renderer-in-game, native hardware, or sign-in."
