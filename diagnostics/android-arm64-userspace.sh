#!/usr/bin/env bash
# Workflow-only experiment. Android SDK image and historical upstream JRE
# are pinned, used privately in the ephemeral runner, and never uploaded.
set -euo pipefail
mode=${POCKET_TEST_CPU:-native}
case "$mode:$(uname -m)" in
  native:aarch64|translated:x86_64) ;;
  *) echo "Unsupported Android fixture host/mode" >&2; exit 2 ;;
esac
test "${POCKET_ARM64_LOAD_NATIVE:-0}" != 1 || test "$mode" = native
work=${1:?pass an empty temporary working directory}
mkdir -m 755 "${work}"
work="$(realpath "$work")"
mkdir -p "$work/root"/{apex,data/local/tmp,dev,proc,sys,runtime,test,renderers} "$work/mount"
img_url=https://dl.google.com/android/repository/sys-img/android/arm64-v8a-28_r02.zip
jre_url=https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/download/download_jre21/jre21-android-arm64.tar.xz
fetch() { curl --fail --location --silent --show-error --retry 2 --max-time 300 --proto '=https' "$1" -o "$2"; }
img="$work/sdk-image.zip"
jre="$work/jre.tar.xz"
fetch "$img_url" "$img"

# Google SDK repository catalog uses SHA-1 for this historical image.
echo "e209114dd0dfc2f4e0d328f5fd7367fec39ee1bd  $img" | sha1sum -c

unzip -p "$img" arm64-v8a/system.img > "$work/sparse.img"
rm "$img"
if [ "$(od -An -N4 -tx4 "$work/sparse.img" | tr -d '[:space:]')" = ed26ff3a ]; then
  simg2img "$work/sparse.img" "$work/system.img"
  rm "$work/sparse.img"
else
  mv "$work/sparse.img" "$work/system.img"
fi
file "$work/system.img"
if command -v qemu-img >/dev/null && qemu-img info --output=json "$work/system.img" | grep -Eq '"format": *"qcow2"'; then
  qemu-img convert -f qcow2 -O raw "$work/system.img" "$work/system.raw"
  mv "$work/system.raw" "$work/system.img"
fi
file "$work/system.img"
if [[ -n "${POCKET_JRE_TREE:-}" ]]; then
  java_tree="$(realpath -e "$POCKET_JRE_TREE")"
  test -x "$java_tree/bin/java"
  test -f "$java_tree/lib/server/libjvm.so"
  grep -Eq '^JAVA_VERSION="21[.]0[.]12[.]1([+-][^"]*)?"
grep -E '^(JAVA_VERSION|OS_ARCH|SOURCE)=' "$work/root/runtime/release"
javac --release 21 -d "$work/root/test" diagnostics/ArmRuntimeSmoke.java
test_native=${POCKET_ARM64_LOAD_NATIVE:-0}
if [[ "$test_native" = 1 ]]; then
  base=https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/b0c24f8b7646aeda6dba23bdbb1c71d778ef904f/app_pojavlauncher/libs
  fetch "$base/MobileGlues-release.aar" "$work/mobileglues.aar"
  fetch "$base/lwjgl-3.3.3-natives-release.aar" "$work/lwjgl.aar"
  echo "08e901726be96558c3193ec61aad1d0543c7fb237fcbe5a553e4ac8e07f17612  $work/mobileglues.aar" | sha256sum -c
  echo "3ec756806be63e5446964464777146d7c87660d3d4e238d5b74c76d68d6070d7  $work/lwjgl.aar" | sha256sum -c
  unzip -p "$work/mobileglues.aar" jni/arm64-v8a/libmobileglues.so > "$work/root/renderers/libmobileglues.so"
  for lib in liblwjgl.so liblwjgl_opengl.so; do
    unzip -p "$work/lwjgl.aar" "assets/components/lwjgl-3.3.3-natives/arm64-v8a/$lib" > "$work/root/renderers/$lib"
  done
  javac --release 21 -d "$work/root/test" diagnostics/ArmRendererSmoke.java
  for lib in "$work/root/renderers/"*.so; do
    sha256sum "$lib"
    readelf -h "$lib" | grep -q AArch64
    readelf -d "$lib" | grep NEEDED
  done
fi
chmod 1777 "$work/root/data/local/tmp"
# Mount and execute only in a local, disposable namespace without external networking.
sudo env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin timeout 180 \
 unshare --mount --pid --fork --net -- bash -s -- "$work" "$test_native" "$mode" <<'NAMESPACE'
set -euo pipefail
w="$1"
r="$w/root"
mount --make-rprivate /
img="$w/system.img"
if table="$(sfdisk --json "$img" 2>/dev/null)"; then
  mapfile -t parts < <(printf '%s' "$table" | python3 -c '
import json,sys
t=json.load(sys.stdin)["partitiontable"]
units=t.get("sectorsize",512)
for p in sorted(t["partitions"], key=lambda p: p.get("name") != "system"):
    print(p["start"]*units, p["size"]*units, p.get("name","").replace(" ", "_"))
')
else
  parts=("0 $(stat -c '%s' "$img") unpartitioned")
fi
found=0
for part in "${parts[@]}"; do
  read -r offset bytes name <<<"$part"
  printf 'Checking AOSP %s (offset %s, bytes %s)\n' "$name" "$offset" "$bytes"
  if mount -o "ro,loop,nosuid,nodev,offset=$offset,sizelimit=$bytes" "$img" "$w/mount"; then
    if [[ -f "$w/mount/system/bin/linker64" || -f "$w/mount/bin/linker64" ]]; then found=1; break; fi
    umount "$w/mount"
  fi
done
if [[ "$found" != 1 ]]; then echo "No system filesystem found in AOSP archive." >&2; exit 1; fi
if [[ -f "$w/mount/system/bin/linker64" ]]; then
  mkdir -p "$r/system"
  mount --bind "$w/mount/system" "$r/system"
elif [[ -f "$w/mount/bin/linker64" ]]; then
  mkdir -p "$r/system"
  mount --bind "$w/mount" "$r/system"
else
  echo 'No Android linker64 in SDK image' >&2
  exit 1
fi
mount -t proc -o nosuid,nodev,noexec proc "$r/proc"
for dev in /dev/null /dev/zero /dev/random /dev/urandom; do
  : > "$r$dev"
  mount --bind "$dev" "$r$dev"
done
test -f "$r/system/lib64/libc.so"
export LD_LIBRARY_PATH=/runtime/lib:/runtime/lib/jli:/runtime/lib/server:/system/lib64:/renderers
export JAVA_HOME=/runtime
export HOME=/data/local/tmp
runner=()
if [[ "$3" = translated ]]; then
  runner=(/qemu-aarch64-static)
  export QEMU_CPU=max
fi
printf 'ANDROID_BIONIC_EXECUTION_MODE %s\n' "$3"
chroot --userspec=65534:65534 "$r" "${runner[@]}" /runtime/bin/java -version
chroot --userspec=65534:65534 "$r" "${runner[@]}" /runtime/bin/java \
  -Xms24m -Xmx96m -XX:+UseSerialGC -Djava.io.tmpdir=/data/local/tmp -cp /test ArmRuntimeSmoke
if [[ "$2" = 1 ]]; then
  export MG_DIR_PATH=/data/local/tmp
  status=0
  ulimit -c 0
  for group in lwjgl mobileglues; do
    if ! chroot --userspec=65534:65534 "$r" /runtime/bin/java \
      -Xms24m -Xmx96m -XX:+UseSerialGC -Djava.io.tmpdir=/data/local/tmp -cp /test ArmRendererSmoke "$group"; then
      printf 'ANDROID_ARM64_RENDERER_GROUP_FAILED %s\n' "$group" >&2
      status=1
    fi
  done
  exit "$status"
fi
NAMESPACE
 "$java_tree/release"
  cp -a -- "$java_tree"/. "$work/root/runtime/"
  sha256sum "$work/root/runtime/bin/java" "$work/root/runtime/lib/server/libjvm.so"
  echo SOURCE_BUILT_JRE_FIXTURE_INPUT
else
  fetch "$jre_url" "$jre"
  echo "8d41ec401ee59f7722df60ed991f81ad146e130452804bfdd8a05d3436f7bbfe  $jre" | sha256sum -c
  tar -xJ -f "$jre" --no-same-owner -C "$work/root/runtime"
fi
if [[ "$mode" = translated ]]; then
  install -m 755 "$(command -v qemu-aarch64-static)" "$work/root/qemu-aarch64-static"
fi
grep -E '^(JAVA_VERSION|OS_ARCH|SOURCE)=' "$work/root/runtime/release"
javac --release 21 -d "$work/root/test" diagnostics/ArmRuntimeSmoke.java
test_native=${POCKET_ARM64_LOAD_NATIVE:-0}
if [[ "$test_native" = 1 ]]; then
  base=https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/b0c24f8b7646aeda6dba23bdbb1c71d778ef904f/app_pojavlauncher/libs
  fetch "$base/MobileGlues-release.aar" "$work/mobileglues.aar"
  fetch "$base/lwjgl-3.3.3-natives-release.aar" "$work/lwjgl.aar"
  echo "08e901726be96558c3193ec61aad1d0543c7fb237fcbe5a553e4ac8e07f17612  $work/mobileglues.aar" | sha256sum -c
  echo "3ec756806be63e5446964464777146d7c87660d3d4e238d5b74c76d68d6070d7  $work/lwjgl.aar" | sha256sum -c
  unzip -p "$work/mobileglues.aar" jni/arm64-v8a/libmobileglues.so > "$work/root/renderers/libmobileglues.so"
  for lib in liblwjgl.so liblwjgl_opengl.so; do
    unzip -p "$work/lwjgl.aar" "assets/components/lwjgl-3.3.3-natives/arm64-v8a/$lib" > "$work/root/renderers/$lib"
  done
  javac --release 21 -d "$work/root/test" diagnostics/ArmRendererSmoke.java
  for lib in "$work/root/renderers/"*.so; do
    sha256sum "$lib"
    readelf -h "$lib" | grep -q AArch64
    readelf -d "$lib" | grep NEEDED
  done
fi
chmod 1777 "$work/root/data/local/tmp"
# Mount and execute only in a local, disposable namespace without external networking.
sudo env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin timeout 180 \
 unshare --mount --pid --fork --net -- bash -s -- "$work" "$test_native" <<'NAMESPACE'
set -euo pipefail
w="$1"
r="$w/root"
mount --make-rprivate /
img="$w/system.img"
if table="$(sfdisk --json "$img" 2>/dev/null)"; then
  mapfile -t parts < <(printf '%s' "$table" | python3 -c '
import json,sys
t=json.load(sys.stdin)["partitiontable"]
units=t.get("sectorsize",512)
for p in sorted(t["partitions"], key=lambda p: p.get("name") != "system"):
    print(p["start"]*units, p["size"]*units, p.get("name","").replace(" ", "_"))
')
else
  parts=("0 $(stat -c '%s' "$img") unpartitioned")
fi
found=0
for part in "${parts[@]}"; do
  read -r offset bytes name <<<"$part"
  printf 'Checking AOSP %s (offset %s, bytes %s)\n' "$name" "$offset" "$bytes"
  if mount -o "ro,loop,nosuid,nodev,offset=$offset,sizelimit=$bytes" "$img" "$w/mount"; then
    if [[ -f "$w/mount/system/bin/linker64" || -f "$w/mount/bin/linker64" ]]; then found=1; break; fi
    umount "$w/mount"
  fi
done
if [[ "$found" != 1 ]]; then echo "No system filesystem found in AOSP archive." >&2; exit 1; fi
if [[ -f "$w/mount/system/bin/linker64" ]]; then
  mkdir -p "$r/system"
  mount --bind "$w/mount/system" "$r/system"
elif [[ -f "$w/mount/bin/linker64" ]]; then
  mkdir -p "$r/system"
  mount --bind "$w/mount" "$r/system"
else
  echo 'No Android linker64 in SDK image' >&2
  exit 1
fi
mount -t proc -o nosuid,nodev,noexec proc "$r/proc"
for dev in /dev/null /dev/zero /dev/random /dev/urandom; do
  : > "$r$dev"
  mount --bind "$dev" "$r$dev"
done
test -f "$r/system/lib64/libc.so"
export LD_LIBRARY_PATH=/runtime/lib:/runtime/lib/jli:/runtime/lib/server:/system/lib64:/renderers
export JAVA_HOME=/runtime
export HOME=/data/local/tmp
chroot --userspec=65534:65534 "$r" /runtime/bin/java -version
chroot --userspec=65534:65534 "$r" /runtime/bin/java \
  -Xms24m -Xmx96m -XX:+UseSerialGC -Djava.io.tmpdir=/data/local/tmp -cp /test ArmRuntimeSmoke
if [[ "$2" = 1 ]]; then
  export MG_DIR_PATH=/data/local/tmp
  status=0
  ulimit -c 0
  for group in lwjgl mobileglues; do
    if ! chroot --userspec=65534:65534 "$r" /runtime/bin/java \
      -Xms24m -Xmx96m -XX:+UseSerialGC -Djava.io.tmpdir=/data/local/tmp -cp /test ArmRendererSmoke "$group"; then
      printf 'ANDROID_ARM64_RENDERER_GROUP_FAILED %s\n' "$group" >&2
      status=1
    fi
  done
  exit "$status"
fi
NAMESPACE
