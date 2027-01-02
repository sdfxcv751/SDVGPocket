#!/usr/bin/env bash
# Based on the linked FCL-Team upstream build scripts; no packed runtime is published.
set -euo pipefail
out="${1:?empty scratch directory}"
test ! -e "$out"
build_pin=57a2ccf3a009c17718b527ffbb460b6023576bf1
jdk_pin=eac07229cf6cacc8a22eb79f4929e7fed61338b7
git init -q "$out"
git -C "$out" fetch --no-tags --depth=1 https://github.com/FCL-Team/Android-OpenJDK-Build.git "$build_pin"
git -C "$out" checkout -q --detach FETCH_HEAD
test "$(git -C "$out" rev-parse HEAD)" = "$build_pin"
cd "$out"
export TARGET=aarch64-linux-android TARGET_JDK=aarch64 NDK_PREBUILT_ARCH=aarch64 JDK_DEBUG_LEVEL=release
export JOBS=3 BUILD_FREETYPE_VERSION=2.10.0 JVM_VARIANTS=server
. ./set_devkit_path.sh
curl -fsSL --retry 2 --max-time 300 --proto '=https' "https://dl.google.com/android/repository/android-ndk-$NDK_VERSION-linux-x86_64.zip" -o "android-ndk-$NDK_VERSION-linux-x86_64.zip"
chmod u+x android-wrapped-clang android-wrapped-clang++
bash extract_ndk.sh
rm "android-ndk-$NDK_VERSION-linux-x86_64.zip"
bash get_boot_jdk.sh
bash get_libs.sh
bash build_libs.sh
bash clone_jdk.sh
test "$(git -C openjdk rev-parse HEAD)" = "$jdk_pin"
bash build_jdk.sh
git -C openjdk diff --stat
bash remove_jdk_debug_info.sh
# Non-distributed jreout is sufficient for inspection; packaging is not implied.
grep -E '^(JAVA_VERSION|OS_ARCH|SOURCE)=' jreout/release
readelf -h jreout/lib/server/libjvm.so | grep -q AArch64
readelf -l jreout/bin/java | grep -q '/system/bin/linker64'
test -n "$(find jreout/legal -type f -name LICENSE -print -quit)"
printf 'ANDROID_AARCH64_JRE_SOURCE_BUILD_OK %s %s\n' "$build_pin" "$jdk_pin"
