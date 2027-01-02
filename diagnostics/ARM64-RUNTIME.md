# SDVG Pocket ARM64 runtime investigation

The tests in this branch are diagnostics only. They never distribute SDK, JRE or launcher binaries, carry no authentication or game code, run on disposable GitHub runners and never touch the user's device.

1. The native-userspace job attempts to run a tiny original Java 21 program using the downloaded AOSP Android ARM64 Bionic in an isolated userspace and a pinned upstream test JRE. This is not a full Android boot, APK install, Surface/GLFW test or graphics benchmark. The older test JRE is not proposed for production redistribution.
2. The independent MobileGlues-only APK cross-build is proven by [the prior green run](https://github.com/sdfxcv751/SDVGPocket/actions/runs/53153176718/job/164596850309), which never loaded native libraries on a device.
3. For production pin a supported JRE build from corresponding source; [FCL Android OpenJDK at 57a2ccf](https://github.com/FCL-Team/Android-OpenJDK-Build/commit/57a2ccf3a009c17718b527ffbb460b6023576bf1) is a candidate with a [successful ARM64 compile](https://github.com/FCL-Team/Android-OpenJDK-Build/actions/runs/36222346941/job/108349846973), not proof of running the launcher. Keep LGPL/GPL and other notices and corresponding source, and test the exact MobileGlues and matched LWJGL3/GLFW on Android ARM64 before distributing.

The first playable scope is ARM64 with vanilla 1.21.1; the own Microsoft app registration and Mojang service entitlement approval remain independent requirements. No account bypass or online launch is introduced.
