#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
jre="$(realpath "${1:?source-built bundled-zlib jreout directory}")"
out="$(realpath -m "${2:?build output directory}")"
sdk="${ANDROID_HOME:?Android SDK}"
bt="$sdk/build-tools/35.0.0"
ndk="$sdk/ndk/27.3.13750724/toolchains/llvm/prebuilt/linux-x86_64/bin"
androidjar="$sdk/platforms/android-35/android.jar"
mkdir -p "$out/java/android" "$out/java/fixture" "$out/add/lib/arm64-v8a" "$out/add/assets" "$out/dex"
test ! -f "$out/probe-unaligned.apk"
test -z "$(find "$jre" -type l ! -exec test -e {} \; -print -quit)"
grep -Eq '^JAVA_VERSION="21\.0\.12\.1' "$jre/release"
test -e "$jre/lib/modules"
for so in "$jre"/lib/{libjli,libzip,libinstrument}.so; do
  readelf -h "$so" | grep -q AArch64
  dep="$(readelf -d "$so")"
  printf '%s\n' "$dep"
  ! grep -Eq '\(NEEDED\).*\[libz\.so([.][^]]*)?\]' <<< "$dep"
done
find "$root/src" -name '*.java' -print0 | xargs -0 javac -source 8 -target 8 -bootclasspath "$androidjar" -d "$out/java/android"
find "$root/fixture" -name '*.java' -print0 | xargs -0 javac --release 21 -d "$out/java/fixture"
jar -cf "$out/android.jar" -C "$out/java/android" .
jar -cf "$out/add/assets/check.jar" -C "$out/java/fixture" .
"$bt/d8" --min-api 26 --lib "$androidjar" --output "$out/dex" "$out/android.jar"
"$ndk/aarch64-linux-android26-clang" -shared -fPIC -O2 -Wall -Wextra -Werror "$root/native/probe.c" -ldl -o "$out/add/lib/arm64-v8a/libpocketprobe.so"
cp "$out/dex/classes.dex" "$out/add/"
(cd "$jre" && zip -qr -1 "$out/add/assets/java21.zip" lib legal conf release)
sha256sum "$out/add/assets/java21.zip"
"$bt/aapt2" link --manifest "$root/AndroidManifest.xml" -I "$androidjar" --min-sdk-version 26 --target-sdk-version 35 -o "$out/probe-unaligned.apk"
(cd "$out/add" && zip -q -0 "$out/probe-unaligned.apk" classes.dex lib/arm64-v8a/libpocketprobe.so assets/check.jar assets/java21.zip)
"$bt/zipalign" -P 16 -f 4 "$out/probe-unaligned.apk" "$out/probe-aligned.apk"
keytool -genkeypair -keystore "$out/probe-test.p12" -storetype PKCS12 -storepass changeit -keypass changeit -alias sdvgprobe -dname 'CN=SDVG Private Diagnostic Test' -keyalg RSA -keysize 3072 -validity 365 -noprompt
"$bt/apksigner" sign --ks "$out/probe-test.p12" --ks-key-alias sdvgprobe --ks-pass pass:changeit --out "$out/SDVG-Android-Java-Check-ARM64.apk" "$out/probe-aligned.apk"
"$bt/apksigner" verify --verbose --print-certs "$out/SDVG-Android-Java-Check-ARM64.apk"
"$bt/aapt" dump badging "$out/SDVG-Android-Java-Check-ARM64.apk" | grep -E "^(native-code: 'arm64-v8a'|launchable-activity: name='io.sdvg.pocket.jvmprobe.MainActivity')"
if "$bt/aapt" dump permissions "$out/SDVG-Android-Java-Check-ARM64.apk" | grep -q 'uses-permission'; then
  echo 'Unexpected permission' >&2; exit 1
fi
sha256sum "$out/SDVG-Android-Java-Check-ARM64.apk"
