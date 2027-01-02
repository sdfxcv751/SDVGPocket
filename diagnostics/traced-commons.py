"""Check a scoped substitution for an unversioned repack, not a release clearance."""
from pathlib import Path
from zipfile import ZipFile
from io import BytesIO
import hashlib
import sys
import urllib.request

MAVEN = "https://repo.maven.apache.org/maven2/"
OLD = "998e25037b91097c6a7a9063ab49d91a8a227865637bd59ac637eb1c4c053ca2"
LIBS = {
    ("commons-io", "commons-io", "2.22.0"): "2b9a7b1f726fb86216dbd2c8321eabe0221dbd5b1be81c18e1cb53811b104758",
    ("org.apache.commons", "commons-compress", "1.28.0"): "e1522945218456f3649a39bc4afd70ce4bd466221519dba7d378f2141a4642ca",
    ("org.apache.commons", "commons-collections4", "4.5.0"): "00f93263c267be201b8ae521b44a7137271b16688435340bf629db1bac0a5845",
}
NOTICE = ("LICENSE.txt", "NOTICE.txt")
ASSETS = "pocket-third-party"
p = Path(sys.argv[1]).resolve(strict=True)
if p.is_dir():
    app = p / "app_pojavlauncher"
    original = app / "libs/ExagearApacheCommons.jar"
    assert hashlib.sha256(original.read_bytes()).hexdigest() == OLD
    build = app / "build.gradle"
    text = build.read_text()
    assert "net.sdvg.pocket" in text
    assert "BuildConfig.SDVG_PREVIEW" in (app / "src/main/java/net/kdt/pojavlaunch/LauncherActivity.java").read_text()
    anchor = "    implementation fileTree(dir: 'libs', include: ['*.jar', '*.aar'])"
    assert text.count(anchor) == 1
    additions = []
    notices = {}
    for (group, module, version), sha in LIBS.items():
        url = f"{MAVEN}{group.replace('.','/')}/{module}/{version}/{module}-{version}.jar"
        with urllib.request.urlopen(url, timeout=30) as reply:
            assert reply.geturl() == url
            data = reply.read(4 * 1024 * 1024)
        assert hashlib.sha256(data).hexdigest() == sha
        with ZipFile(BytesIO(data)) as jar:
            for name in NOTICE:
                notices[(f"{module}-{version}", name)] = jar.read(f"META-INF/{name}")
        # Gradle handles the pinned artifact's POM-declared transitive dependencies.
        additions.append(f"    implementation '{group}:{module}:{version}'")
        print(f"Traced Apache-2.0 input: {group}:{module}:{version} sha256={sha}")
    for (artifact, name), data in notices.items():
        dest = app / "src/main/assets" / ASSETS / artifact / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)
    updated = text.replace(anchor, "\n".join(additions + [anchor]))
    build.write_text(updated)
    original.unlink()
    assert not original.exists()
else:
    with ZipFile(p) as apk:
        for (_, module, version) in LIBS:
            for name in NOTICE:
                item = f"assets/{ASSETS}/{module}-{version}/{name}"
                assert len(apk.read(item)) > 100, item
        assert not any("exagear" in name.lower() for name in apk.namelist())
        assert any("mobileglues" in name.lower() and "license" in name.lower() for name in apk.namelist())
    print("Apache package notices embedded; no Exagear-named APK entry. Other native provenance still open.")
