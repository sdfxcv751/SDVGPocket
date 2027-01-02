#!/usr/bin/env python3
"""Narrow Native Bridge ABI correction for pinned Pocket Java entry smoke."""
from pathlib import Path
import sys

root = Path(sys.argv[1]) / "app_pojavlauncher/src/main/java/net/kdt/pojavlaunch"

def replace(file, before, after):
    path = root / file
    source = path.read_text()
    if source.count(before) != 1:
        raise SystemExit(f"Unexpected source shape for {file}")
    path.write_text(source.replace(before, after, 1))

replace(
    "Architecture.java", "\tpublic static int getDeviceArchitecture(){",
    """\t/** Resolve the application's installed native ABI, not the host CPU under Native Bridge. */
\tpublic static int getInstalledArchitecture(String nativeLibDir) {
\t\tif (nativeLibDir != null) {
\t\t\tString basename = new java.io.File(nativeLibDir).getName();
\t\t\tswitch (basename) {
\t\t\t\tcase "arm64": case "arm64-v8a": return ARCH_ARM64;
\t\t\t\tcase "arm": case "armeabi-v7a": return ARCH_ARM;
\t\t\t\tcase "x86_64": return ARCH_X86_64;
\t\t\t\tcase "x86": return ARCH_X86;
\t\t\t}
\t\t}
\t\treturn getDeviceArchitecture();
\t}

\tpublic static int getDeviceArchitecture(){""",
)
replace(
    "PojavApplication.java",
    "Tools.DEVICE_ARCHITECTURE = Architecture.getDeviceArchitecture();",
    "Tools.DEVICE_ARCHITECTURE = BuildConfig.SDVG_PREVIEW\n"
    "\t\t\t\t\t? Architecture.getInstalledArchitecture(getApplicationInfo().nativeLibraryDir)\n"
    "\t\t\t\t\t: Architecture.getDeviceArchitecture();",
)
replace(
    "utils/JREUtils.java",
    "archAsStringAndroid(getDeviceArchitecture())));",
    "archAsStringAndroid(BuildConfig.SDVG_PREVIEW ? Tools.DEVICE_ARCHITECTURE : getDeviceArchitecture())));",
)
replace(
    "utils/JREUtils.java",
    "        JREUtils.relocateLibPath(runtime, runtimeHome);\n\n        setJavaEnvironment",
    """        if (BuildConfig.SDVG_PREVIEW) {
            int runtimeAbi = runtime.arch == null ? Architecture.UNSUPPORTED_ARCH : Architecture.archAsInt(runtime.arch);
            if (runtimeAbi != Tools.DEVICE_ARCHITECTURE)
                throw new IllegalArgumentException("Java runtime and launcher process architectures do not match");
            Log.i("PocketJavaAbi", "SDVG_JAVA_ABI " + archAsStringAndroid(runtimeAbi));
        }
        JREUtils.relocateLibPath(runtime, runtimeHome);

        setJavaEnvironment""",
)
