#!/usr/bin/env bash
set -euo pipefail
# Download/install runner tools first, then run the emulator with no network route.
repo="$(pwd -P)"
pocket="$(realpath "${1:?Pocket APK}")"
pocket_lite="$(realpath "${2:?PocketLite APK}")"
test -s "$pocket" && test -s "$pocket_lite"
runner="$(id -un)"
[[ "$runner" != root ]]
sdk="${ANDROID_HOME:?SDK}"
export PATH="$sdk/platform-tools:$sdk/emulator:$sdk/cmdline-tools/latest/bin:$PATH"
test -e /dev/kvm
sudo chmod a+rw /dev/kvm
sudo apt-get -qq update
sudo apt-get install -y --no-install-recommends libpulse0 libgl1 libx11-6 libxkbcommon0 libxcb-xinerama0 libxcb-cursor0 libdbus-1-3 libnss3 libxcomposite1 libxdamage1 libxi6 libxrandr2 libxtst6
api=35
archive=x86_64-35_r09.zip
digest=0103e6dab21290c4b9d16550a3ce99476f884eef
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
# The emulator, ADB, and the apps only see this namespace's loopback. Using a
# network-less namespace prevents app traffic even if the guest has a virtual NIC.
# No single-use APK or credentials leave this job; the original debug APKs are not patched.
sudo /usr/bin/unshare --net -- /usr/bin/env   "ANDROID_HOME=$sdk" "ANDROID_AVD_HOME=$ANDROID_AVD_HOME" "RUNNER_TEMP=$RUNNER_TEMP"   "HOME=$HOME" "PATH=$PATH" "LC_ALL=C" "ANDROID_SDK_ROOT=$sdk"   /bin/bash -c '
    set -euo pipefail
    ip link set lo up
    [[ "$(ip -o link show | wc -l)" -eq 1 ]]
    [[ -z "$(ip route show)" && -z "$(ip -6 route show default)" ]]
    echo LOOPBACK_ONLY_NAMESPACE_VERIFIED
    runner="$1"
    shift
    exec /usr/sbin/runuser -u "$runner" -m -- /bin/bash "$@"
  ' _ "$runner" "$repo/diagnostics/edition-bridge-ui.sh" "$work" "$emulator" "$sdk_image" "$pocket" "$pocket_lite"
