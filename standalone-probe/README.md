# SDVG Android Java Check

A single-tap ARM64 diagnostic, not a game or the full SDVGPocket launcher. The public branch contains only source. No network permission, credentials, game code or assets. Android 8+; designed to test an Android 15 ARM64 tablet. It loads the pinned source-built JVM with the documented JNI Invocation API in an ordinary second Android app process, executes one fixed original JAR and checks app-private file I/O. It does not expose a Java chooser or arbitrary downloads. A pass establishes JVM execution in this app; it does not establish Java Edition login, graphics or performance.

## Build and corresponding source
OpenJDK 21.0.12.1: [source](https://github.com/openjdk/jdk21u/tree/eac07229cf6cacc8a22eb79f4929e7fed61338b7) (GPL v2 with Classpath Exception), [Android build and patches](https://github.com/FCL-Team/Android-OpenJDK-Build/tree/57a2ccf3a009c17718b527ffbb460b6023576bf1). The repository's `diagnostics/build-android-jdk21.sh` applies pinned upstream Android patches plus OpenJDK's documented bundled zlib option. Preserve the OpenJDK and Android build checkout, build-patch diff and the produced runtime's complete `legal/` tree; any binary delivery must be accompanied by corresponding source and notices, including linked FreeType. Do not copy upstream prebuilt libraries or publish debug keys. Original probe sources use GPL-2.0-only WITH Classpath-exception-2.0 alongside the exact runtime.

1. Prepare Linux x86_64 build prerequisites from the public job, Temurin JDK 21, official Android SDK 35, build-tools 35.0.0 and NDK 27.3.13750724 for the tiny JNI shim.
2. Run `POCKET_BUNDLED_ZLIB=1 bash diagnostics/build-android-jdk21.sh /path/to/empty-jdk-build`. The output is `jreout` after the dependency checks.
3. Run `bash standalone-probe/build-probe.sh /path/to/empty-jdk-build/jreout /path/to/probe-output`. Keep the resulting temporary test key private.
