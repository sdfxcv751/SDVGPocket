#!/usr/bin/env python3
"""Evidence about packaging, not runtime performance, licensing or release approval."""
import hashlib
import io
import sys
from pathlib import Path
from zipfile import ZipFile

apk = Path(sys.argv[1])
denied = ("lwjglx", "glxshim", "kopper")
legacy_classes = {
    "org/lwjgl/opengl/Display.class",
    "org/lwjgl/input/Keyboard.class",
    "org/lwjgl/input/Mouse.class",
    "org/lwjgl/util/vector/Vector3f.class",
}
with ZipFile(apk) as archive:
    entries = archive.namelist()
    assert "AndroidManifest.xml" in entries
    abis = {name.split("/")[1] for name in entries if name.startswith("lib/") and name.endswith(".so")}
    assert abis == {"arm64-v8a"}, abis
    renderer = "lib/arm64-v8a/libmobileglues.so"
    assert renderer in entries, "MobileGlues runtime library is missing"
    forbidden = [entry for entry in entries if any(word in entry.lower() for word in denied)]
    assert not forbidden, f"Unexpected packaged files: {forbidden}"
    modern = []
    for entry in entries:
        if "/components/lwjgl3/" not in entry or not entry.endswith(".jar"):
            continue
        with ZipFile(io.BytesIO(archive.read(entry))) as jar:
            names = set(jar.namelist())
            bad = names & legacy_classes
            assert not bad, (entry, bad)
            if entry.endswith("-merged-modules.jar"):
                modern.append(entry.rsplit("/", 1)[-1])
    assert "lwjgl-3.3.3-merged-modules.jar" in modern, modern
    assert "lwjgl-3.4.1-merged-modules.jar" in modern, modern
print("PACKAGE VERIFIED: ARM64 MobileGlues and merged LWJGL3 modules; no Kopper, GLXShim, LWJGLX names or legacy class signatures.")
print("APK sha256:", hashlib.file_digest(apk.open("rb"), "sha256").hexdigest())
