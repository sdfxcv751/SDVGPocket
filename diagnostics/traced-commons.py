"""Replace one unversioned repack and verify the five named Apache Maven inputs.

This audits the actual Gradle runtime JAR inputs, not every dependency in the APK.
"""
import hashlib
import io
import json
import sys
import urllib.request
from pathlib import Path
from zipfile import ZipFile

MAVEN = "https://repo.maven.apache.org/maven2"
OLD = "998e25037b91097c6a7a9063ab49d91a8a227865637bd59ac637eb1c4c053ca2"
LIBS = {
    "commons-io:commons-io:2.22.0": ("2b9a7b1f726fb86216dbd2c8321eabe0221dbd5b1be81c18e1cb53811b104758", "de5acfae5fa2735276df7facf46cdb0347374208ea47db246b554fae59277fb5"),
    "org.apache.commons:commons-compress:1.28.0": ("e1522945218456f3649a39bc4afd70ce4bd466221519dba7d378f2141a4642ca", "6de9de4559f12bba6d41789c72f6a2a424514f2d2a3f7f49e2a3c52414db9632"),
    "org.apache.commons:commons-collections4:4.5.0": ("00f93263c267be201b8ae521b44a7137271b16688435340bf629db1bac0a5845", "75f1bef9447cce189743f7d52f63a669bd796ae19ca863e1f22db1d5b6b504a6"),
    "commons-codec:commons-codec:1.19.0": ("5c3881e4f556855e9c532927ee0c9dfde94cc66760d5805c031a59887070af5f", "b0462142585d45fc15bc8091b7b02f1e3a85c83595068659548c82cac9cdc7a2"),
    "org.apache.commons:commons-lang3:3.18.0": ("4eeeae8d20c078abb64b015ec158add383ac581571cddc45c68f0c9ae0230720", "b15732a13e40df7f07c30f2cb8572874798e8dde581f1398943d2ad3765bafaa"),
}
NOTICE = ("LICENSE.txt", "NOTICE.txt")
ASSETS = "pocket-third-party"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def fetch(url, expected):
    with urllib.request.urlopen(url, timeout=30) as reply:
        assert reply.geturl() == url, reply.geturl()
        data = reply.read(4 * 1024 * 1024 + 1)
    assert len(data) <= 4 * 1024 * 1024 and digest(data) == expected, url
    return data


def prepare(engine):
    app = engine / "app_pojavlauncher"
    original = app / "libs/ExagearApacheCommons.jar"
    assert digest(original.read_bytes()) == OLD
    build = app / "build.gradle"
    text = build.read_text()
    assert "net.sdvg.pocket" in text
    assert "BuildConfig.SDVG_PREVIEW" in (app / "src/main/java/net/kdt/pojavlaunch/LauncherActivity.java").read_text()
    anchor = "    implementation fileTree(dir: 'libs', include: ['*.jar', '*.aar'])"
    old_codec = "    implementation 'commons-codec:commons-codec:1.15'\n"
    assert text.count(anchor) == text.count(old_codec) == 1
    additions = []
    pins = []
    inventory = []
    assets = app / "src/main/assets" / ASSETS
    assert not assets.exists(), "existing provenance directory"
    for coordinate, (jar_hash, source_hash) in LIBS.items():
        group, module, version = coordinate.split(":")
        artifact = f"{module}-{version}"
        base = f"{MAVEN}/{group.replace('.', '/')}/{module}/{version}/{artifact}"
        binary = fetch(base + ".jar", jar_hash)
        source = fetch(base + "-sources.jar", source_hash)
        with ZipFile(io.BytesIO(binary)) as jar, ZipFile(io.BytesIO(source)) as src:
            assert any(name.endswith(".java") for name in src.namelist()), coordinate
            path = assets / artifact
            path.mkdir(parents=True)
            for name in NOTICE:
                (path / name).write_bytes(jar.read(f"META-INF/{name}"))
        additions.append(f"    implementation '{coordinate}'")
        pins.append(f"    '{coordinate}': '{jar_hash}'")
        inventory.append({"coordinate": coordinate, "license": "Apache-2.0",
                          "binaryUrl": base + ".jar", "binarySha256": jar_hash,
                          "sourceUrl": base + "-sources.jar", "sourceSha256": source_hash})
        print(f"Traced Apache-2.0 input: {coordinate} sha256={jar_hash}, sources sha256={source_hash}")
    (assets / "apache-commons.json").write_text(json.dumps(inventory, indent=2) + "\n")
    text = text.replace(old_codec, "").replace(anchor, "\n".join(additions + [anchor]))
    build.write_text(text + "\n// SDVG provenance audit of exact runtime artifacts.\n"
                     "def sdvgTracedCommons = [\n" + ",\n".join(pins) + "\n]\n" + '''
tasks.register("verifyPocketCommons") {
    doLast {
        def modules = sdvgTracedCommons.keySet().collect { it.split(':')[1] } as Set
        ['pocketDebugRuntimeClasspath', 'pocketLiteDebugRuntimeClasspath'].each { config ->
            def actual = [:]
            // Filter before artifact selection; Android project dependencies expose many artifact types.
            def view = configurations.getByName(config).incoming.artifactView { selection ->
                selection.componentFilter { component ->
                    component instanceof org.gradle.api.artifacts.component.ModuleComponentIdentifier &&
                        component.module in modules
                }
            }
            view.artifacts.artifacts.each { artifact ->
                def identity = artifact.id.componentIdentifier
                def coordinate = "${identity.group}:${identity.module}:${identity.version}".toString()
                assert !actual.containsKey(coordinate) : "Duplicate Commons artifact: ${coordinate}"
                def hash = java.security.MessageDigest.getInstance("SHA-256")
                artifact.file.withInputStream { stream ->
                    byte[] buffer = new byte[16384]
                    int n
                    while ((n = stream.read(buffer)) != -1) { hash.update(buffer, 0, n) }
                }
                actual[coordinate] = hash.digest().encodeHex().toString()
            }
            assert actual == sdvgTracedCommons : "Unexpected resolved Apache components in ${config}: ${actual}"
            actual.each { coordinate, sha -> println("Verified ${config} ${coordinate} sha256=${sha}") }
        }
    }
}
''')
    original.unlink()


def verify_apk(apk, engine):
    assets = engine / "app_pojavlauncher/src/main/assets" / ASSETS
    with ZipFile(apk) as archive:
        for local in sorted(assets.rglob("*")):
            if local.is_file():
                name = f"assets/{ASSETS}/{local.relative_to(assets).as_posix()}"
                assert archive.read(name) == local.read_bytes(), name
        assert not any("exagear" in name.lower() for name in archive.namelist())
        assert archive.read("assets/licenses/mobileglues-lgplv2.1-license.txt")
    print("Apache source manifest + exact LICENSE/NOTICE bodies for all five components packaged.")


if len(sys.argv) == 2:
    prepare(Path(sys.argv[1]).resolve(strict=True))
elif len(sys.argv) == 3:
    verify_apk(Path(sys.argv[1]).resolve(strict=True), Path(sys.argv[2]).resolve(strict=True))
else:
    raise SystemExit("Usage: traced-commons.py ENGINE or traced-commons.py APK ENGINE")
