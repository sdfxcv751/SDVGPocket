#!/usr/bin/env bash
set -euo pipefail
engine="${1:?engine}"
sdk="${2:?SDK}"
bash diagnostics/bridge-prepare.sh "$engine" "$sdk"
src="$engine/app_pojavlauncher/src/debug"
cp diagnostics/BridgeJvmSmoke.java "$src/java/net/kdt/pojavlaunch/pockettest/"
sed -i '/<\/manifest>/i\    <instrumentation android:name="net.kdt.pojavlaunch.pockettest.BridgeJvmSmoke" android:targetPackage="net.sdvg.pocket.debug" />' "$src/AndroidManifest.xml"
out="$src/assets/sdvg-smoke"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$out"
javac --release 21 -d "$work" diagnostics/BridgeJar.java
jar --create --file "$out/test.jar" --main-class BridgeJar -C "$work" BridgeJar.class
curl --fail --location --silent --show-error --protocol-default https --proto '=https' --retry 2 --max-time 120 \
 https://github.com/AngelAuraMC/angelauramc-openjdk-build/releases/download/download_jre21/jre21-android-arm64.tar.xz \
 -o "$out/runtime21.tar.xz"
printf '8d41ec401ee59f7722df60ed991f81ad146e130452804bfdd8a05d3436f7bbfe  %s\n' "$out/runtime21.tar.xz" | sha256sum -c
