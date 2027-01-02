#!/usr/bin/env bash
# No rebuilt or original binaries are uploaded. Printed hashes establish exact scope.
set -euo pipefail
export LC_ALL=C
home="${1:?new scratch directory}"
sdk="${2:?Android SDK}"
test ! -e "$home"
mkdir -p "$home"
tree=/renderers/MobileGlues/MobileGlues
prebuilt=bbe72131b4bae1cbe113728454b3e23eff17cc4c
mg=fbc4e412e353302607ba36489b2dd573b5becb25
engine=b0c24f8b7646aeda6dba23bdbb1c71d778ef904f
vendor_blob=f6f5f5b158f00bc1d218405a532b94b19fa7a49c
out="$home/prebuilt"
git init -q "$out"
git -C "$out" remote add origin https://github.com/AngelAuraMC/amethyst-prebuilt-libraries.git
git -C "$out" fetch --no-tags --depth=1 origin "$prebuilt"
git -C "$out" checkout --detach "$prebuilt"
test "$(git -C "$out" rev-parse "HEAD:${tree#/}")" = "$mg"
git -C "$out" submodule update --init --recursive --depth=1 "${tree#/}"
test "$(git -C "$out$tree" rev-parse HEAD)" = "$mg"
test -z "$(git -C "$out$tree" status --porcelain)"
git -C "$out$tree" submodule status --recursive
export SOURCE_DATE_EPOCH="$(git -C "$out$tree" show -s --format=%ct HEAD)"
if [[ ! -x "$sdk/cmake/3.22.1/bin/cmake" ]]; then
  "$sdk/cmdline-tools/latest/bin/sdkmanager" --install 'cmake;3.22.1' </dev/null
fi
test -f "$sdk/ndk/27.3.13750724/source.properties"
if [[ ! -f "$sdk/platforms/android-36/android.jar" && ! -f "$sdk/platforms/android-36.0/android.jar" ]]; then
  "$sdk/cmdline-tools/latest/bin/sdkmanager" --install 'platforms;android-36' </dev/null
fi
curl -fsSL --retry 2 --max-time 120 --proto '=https' \
 "https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/$engine/app_pojavlauncher/libs/MobileGlues-release.aar" \
 -o "$home/original.aar"
test "$(git hash-object "$home/original.aar")" = "$vendor_blob"
module="$out/renderers/MobileGlues"
build_aar() {
  local lib="$1"
  (cd "$out" && ./gradlew --no-daemon :MobileGlues:assembleRelease)
  local aar="$module/build/outputs/aar/MobileGlues-release.aar"
  test -s "$aar"
  unzip -p "$aar" jni/arm64-v8a/libmobileglues.so > "$lib"
  unzip -Z1 "$aar" | grep -Fxq 'assets/licenses/mobileglues-lgplv2.1-license.txt'
  readelf -h "$lib" | grep -q AArch64
}
build_aar "$home/rebuilt-1.so"
# Force a second independent compile in the same fixed working directory.
rm -rf -- "$module/.cxx" "$module/build"
build_aar "$home/rebuilt-2.so"
unzip -p "$home/original.aar" jni/arm64-v8a/libmobileglues.so > "$home/original.so"
sha256sum "$home/"*.so
if cmp -s "$home/rebuilt-1.so" "$home/rebuilt-2.so"; then echo MOBILEGLUES_REPEAT_BUILD_MATCH; else echo MOBILEGLUES_REPEAT_BUILD_DIFFERS; fi
if cmp -s "$home/rebuilt-1.so" "$home/original.so"; then echo MOBILEGLUES_VENDOR_ARM64_ELF_MATCH; else echo MOBILEGLUES_VENDOR_ARM64_ELF_DIFFERS; fi
echo MOBILEGLUES_SOURCE_REBUILD_OK
