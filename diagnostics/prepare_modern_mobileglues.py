#!/usr/bin/env python3
"""Narrow a fresh, pinned Pocket preview checkout to modern LWJGL3/MobileGlues.
This build-only profile is intentionally not a playable or redistributable APK.
"""
import re
import subprocess
import sys
from pathlib import Path

engine = Path(sys.argv[1]).resolve(strict=True)
expected = "b0c24f8b7646aeda6dba23bdbb1c71d778ef904f"
head = subprocess.check_output(["git", "-C", str(engine), "rev-parse", "HEAD"], text=True).strip()
if head != expected:
    raise SystemExit("Engine must be the exact pinned commit")
app = engine / "app_pojavlauncher"
main = app / "src/main"
java = main / "java/net/kdt/pojavlaunch"
launcher = (java / "LauncherActivity.java").read_text()
if "BuildConfig.SDVG_PREVIEW" not in launcher or "net.sdvg.pocket" not in (app / "build.gradle").read_text():
    raise SystemExit("Apply the source preview first; this diagnostic never enables the game")

def once(text, old, new, filename):
    if text.count(old) != 1:
        raise SystemExit(f"Unexpected source while replacing an anchor in {filename}")
    return text.replace(old, new)

def change(path, fn):
    old = path.read_text()
    new = fn(old, path.name)
    if new == old:
        raise SystemExit(f"No change in {path.name}")
    path.write_text(new)

def without_legacy(text, name):
    text = once(text, '        String lwjglxFile = lwjgl3Folder + "/lwjgl-lwjglx.jar";\n',
        '        if (iLwjglVersion < 300) throw new IllegalArgumentException("Only LWJGL3 profiles are supported in this diagnostic build.");\n', name)
    text = once(text, ' || !new File(lwjglxFile).exists()', '', name)
    text = once(text, '        // Anything LWJGL2 gets LWJGLX\n        if (iLwjglVersion <= 299) launchClasspath.append(":").append(lwjglxFile);\n', '', name)
    text = once(text, '            String rendererId = defaultRenderers[i];',
        '            String rendererId = defaultRenderers[i];\n            if (!"opengles_mobileglues".equals(rendererId)) continue;', name)
    return text

def mobileglues_only(text, name):
    start = text.index('        if(LOCAL_RENDERER != null) {\n            envMap.put("AMETHYST_RENDERER"')
    end = text.index('\n        if(LauncherPreferences.PREF_BIG_CORE_AFFINITY)', start)
    text = text[:start] + '''        envMap.put("AMETHYST_RENDERER", "opengles_mobileglues");
        envMap.put("MG_DIR_PATH", Tools.DIR_DATA + "/MobileGlues");
        envMap.put("LIBGL_ES", "3");
        envMap.put("POJAVEXEC_EGL", "libmobileglues.so");
''' + text[end:]
    text = once(text, '        setJavaEnvironment(activity, runtimeHome);',
        '        LOCAL_RENDERER = "opengles_mobileglues";\n        Tools.useSFPEW = false;\n        setJavaEnvironment(activity, runtimeHome);', name)
    text = once(text, '        // Only needed for lwjglx\n        if (Tools.iLwjglVersion <= 299) userArgs.add("-Dmiolibpatcher.alc10=true");\n', '', name)
    text = once(text, '''        if(LauncherPreferences.PREF_ARC_CAPES) {
            userArgs.add("-javaagent:"+new File(Tools.DIR_DATA,"arc_dns_injector/arc_dns_injector.jar").getAbsolutePath()+"=23.95.137.176");
        }
''', '', name)
    a = text.index('    public static String loadGraphicsLibrary(){')
    b = text.index('\n    /**', a)
    return text[:a] + '''    public static String loadGraphicsLibrary(){
        final String renderLibrary = "libmobileglues.so";
        if (!dlopen(renderLibrary) && !dlopen(findInLdLibPath(renderLibrary))) {
            throw new IllegalStateException("MobileGlues renderer could not be loaded.");
        }
        return renderLibrary;
    }
''' + text[b:]

def remove_native_shim(text, name):
    found = re.findall(r'(?m)^include \$\(CLEAR_VARS\)\nLOCAL_MODULE := glxshim\n(?:[^\n]*\n){1,12}?include \$\(BUILD_SHARED_LIBRARY\)\n\n', text)
    if len(found) != 1:
        raise SystemExit(f"Unexpected glxshim module in {name}")
    return once(text, found[0], "", name)

change(java / "Tools.java", without_legacy)
change(java / "utils/JREUtils.java", mobileglues_only)
change(main / "jni/Android.mk", remove_native_shim)

for version in ("3.3.3", "3.4.1"):
    gradle = engine / f"jre_lwjgl3glfw/lwjgl-{version}/build.gradle"
    change(gradle, lambda text, name: once(text, '            "lwjgl-lwjglx.jar",\n', '', name))
    for file in (
        main / f"assets/components/lwjgl3/{version}/lwjgl-lwjglx.jar",
        engine / f"jre_lwjgl3glfw/lwjgl-{version}/libs/lwjgl-{version}/lwjgl-lwjglx.jar",
    ):
        file.unlink()

(app / "libs/kopper-zink-release.aar").unlink()
print("Diagnostic profile: modern LWJGL3 only; MobileGlues selected; Kopper, GLXShim and LWJGLX inputs removed.")
