#!/usr/bin/env bash
set -euo pipefail
engine="${1:?engine}"
sdk="${2:?SDK}"
app="$engine/app_pojavlauncher"
ndk="$sdk/ndk/27.3.13750724/toolchains/llvm/prebuilt/linux-x86_64/bin"
src="$app/src/debug"
test ! -f "$src/AndroidManifest.xml"
grep -q 'BuildConfig.SDVG_PREVIEW' "$app/src/main/java/net/kdt/pojavlaunch/LauncherActivity.java"
grep -Eq 'applicationId[[:space:]]+"net[.]sdvg[.]pocket"' "$app/build.gradle"
grep -q "applicationIdSuffix '.debug'" "$app/build.gradle"
mkdir -p "$src/jniLibs/arm64-v8a" "$src/java/net/kdt/pojavlaunch/pockettest"
cp diagnostics/BridgeSmoke.java "$src/java/net/kdt/pojavlaunch/pockettest/"
test_source=diagnostics/bridge-load.c
if [[ "${POCKET_FRAME_TEST:-0}" == 1 ]]; then test_source=diagnostics/render-frame.c; fi
"$ndk/aarch64-linux-android26-clang" -shared -fPIC -O2 -Wall -Wextra -Werror \
  "$test_source" -ldl -o "$src/jniLibs/arm64-v8a/libpocket_native_smoke.so"
cat > "$src/AndroidManifest.xml" <<'MANIFEST'
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
          xmlns:tools="http://schemas.android.com/tools">
    <uses-permission android:name="android.permission.INTERNET" tools:node="remove" />
    <instrumentation android:name="net.kdt.pojavlaunch.pockettest.BridgeSmoke"
                     android:targetPackage="net.sdvg.pocket.debug" />
</manifest>
MANIFEST
