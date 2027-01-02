"""Remove only known non-ARM64 LWJGL component assets; preserve all license notices.

Never treat this as proof of ELF provenance or runtime compatibility.
"""
from pathlib import Path
import re
import sys
import zipfile

ABI = re.compile(r"^assets/components/lwjgl-(3\.3\.3|3\.4\.1)-natives/([^/]+)/")
versions = {"3.3.3", "3.4.1"}

def verified(names):
    arm = set()
    for name in names:
        m = ABI.match(name)
        if m is None:
            continue
        version, abi = m.groups()
        assert abi == "arm64-v8a", name
        if name.endswith("/liblwjgl.so"):
            arm.add(version)
    return arm

p = Path(sys.argv[1]).resolve(strict=True)
if p.is_dir():
    for version in sorted(versions):
        aar = p / f"lwjgl-{version}-natives-release.aar"
        dst = aar.with_suffix(".temporary")
        kept = []
        removed = []
        with zipfile.ZipFile(aar) as z, zipfile.ZipFile(dst, "w") as w:
            assert f"assets/components/lwjgl-{version}-natives/arm64-v8a/liblwjgl.so" in z.namelist()
            assert "assets/licenses/lwjgl_license.txt" in z.namelist()
            for item in z.infolist():
                m = ABI.match(item.filename)
                if m is not None and m.group(2) != "arm64-v8a":
                    removed.append(item.filename)
                    continue
                w.writestr(item, z.read(item))
                kept.append(item.filename)
        assert removed and verified(kept) == {version}
        dst.replace(aar)
        print(f"LWJGL {version}: retained ARM64 assets and licenses; removed {len(removed)} non-ARM64 entries")
else:
    with zipfile.ZipFile(p) as apk:
        assert verified(apk.namelist()) == versions
        assert apk.read("assets/licenses/lwjgl_license.txt")
    print("Both LWJGL native asset trees now contain only ARM64; license text verified")
