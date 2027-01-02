"""Inspect exact signed APK payloads. Record evidence; do not distribute APKs."""
import hashlib
import io
import json
import sys
from pathlib import Path
from zipfile import ZipFile


def sha(data):
    return hashlib.sha256(data).hexdigest()


def elf_machine(header):
    if not header.startswith(b"\x7fELF"):
        return None
    if len(header) < 20 or header[4:6] != b"\x02\x01":
        return "not ELF64 little-endian"
    return int.from_bytes(header[18:20], "little")


apk, rebuilt_elf, rebuilt_aar, result = map(Path, sys.argv[1:])
expected = rebuilt_elf.read_bytes()
renderer = "lib/arm64-v8a/libmobileglues.so"
license_path = "assets/licenses/mobileglues-lgplv2.1-license.txt"
inventory = {"apk": apk.name, "sha256": sha(apk.read_bytes()), "native": {},
             "notices": {}, "nestedArchives": {}, "scope": "Package evidence, not release clearance."}
with ZipFile(apk) as package, ZipFile(rebuilt_aar) as renderer_aar:
    assert package.read(renderer) == expected, "APK differs from source-built renderer"
    assert package.read(license_path) == renderer_aar.read(license_path)
    for member in package.infolist():
        name = member.filename
        with package.open(member) as entry:
            head = entry.read(20)
        machine = elf_machine(head)
        if machine is not None or name.endswith(".so"):
            assert machine == 183, (name, machine)  # EM_AARCH64
            inventory["native"][name] = sha(package.read(member))
        if any(part in name.lower() for part in ("license", "notice", "third-party", "copying")) and not member.is_dir():
            body = package.read(member)
            inventory["notices"][name] = {"bytes": len(body), "sha256": sha(body)}
        if name.lower().endswith((".jar", ".zip", ".aar")) and head.startswith(b"PK"):
            assert member.file_size < 128 * 1024 * 1024, name
            blob = package.read(member)
            nested_notices = {}
            nested_native = {}
            with ZipFile(io.BytesIO(blob)) as inner:
                for item in inner.infolist():
                    with inner.open(item) as part:
                        nested_head = part.read(20)
                    architecture = elf_machine(nested_head)
                    if architecture is not None or item.filename.endswith(".so"):
                        assert architecture == 183, (name, item.filename, architecture)
                        nested_native[item.filename] = sha(inner.read(item))
                    if any(x in item.filename.lower() for x in ("license", "notice", "copying")) and not item.is_dir():
                        nested_notices[item.filename] = sha(inner.read(item))
            inventory["nestedArchives"][name] = {"sha256": sha(blob), "notices": nested_notices, "native": nested_native}
assert inventory["native"][renderer] == sha(expected)
result.write_text(json.dumps(inventory, indent=2, sort_keys=True) + "\n")
print(f"{inventory['apk']} sha256={inventory['sha256']} renderer={sha(expected)}; "
      f"{len(inventory['native'])} ARM64 ELF files, {len(inventory['notices'])} labeled notice files, "
      f"{len(inventory['nestedArchives'])} immediate nested archives inspected")
for name, value in sorted(inventory["notices"].items()):
    print(f"NOTICE {name} {value['bytes']} bytes sha256={value['sha256']}")
