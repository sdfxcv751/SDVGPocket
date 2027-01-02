#!/usr/bin/env python3
"""Validate edition overlay structure, isolation, and the unchanged preview gate."""
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
app = Path(sys.argv[1]) / "app_pojavlauncher"
main = app / "src/main"
java = main / "java/net/kdt/pojavlaunch"
gradle = (app / "build.gradle").read_text()
assert "productFlavors" in gradle and 'flavorDimensions += "edition"' in gradle
assert 'applicationId "net.sdvg.pocket.lite"' in gradle
assert all(s in gradle for s in ('"SDVG Pocket"', '"SDVG PocketLite"', '"SDVG_LITE", "false"', '"SDVG_LITE", "true"'))
assert 'variant.applicationId.map' in gradle
assert "'SDVG_PREVIEW', 'true'" in gradle
assert 'isLocal()' in (java / "LauncherActivity.java").read_text()
manifest = ET.parse(main / "AndroidManifest.xml").getroot()
frag = "{http://schemas.android.com/apk/res/android}"
assert manifest.find("application").attrib[frag+"allowBackup"] == "false"
f = manifest.find("application/provider")
assert f.attrib[frag+"authorities"] == "${applicationId}.scoped.gamefolder"
assert f.attrib[frag+"permission"] == "android.permission.MANAGE_DOCUMENTS"
perms = {e.attrib.get(frag+"name") for e in manifest.findall("uses-permission")}
assert not any(p and p.endswith("EXTERNAL_STORAGE") for p in perms)
tools = (java / "Tools.java").read_text()
assert "PocketGameStorage.root(ctx.getFilesDir())" in tools
assert "PocketGameStorage.profile(" in tools and "/games/Amethyst" not in tools
prefs = (java / "prefs/LauncherPreferences.java").read_text()
assert "PocketEditionDefaults.allocation(DEFAULT_PREF::getInt, BuildConfig.SDVG_LITE" in prefs
assert "PocketEditionDefaults.resolution(DEFAULT_PREF::getInt, BuildConfig.SDVG_LITE" in prefs
provider = (java / "scoped/FolderProvider.java").read_text()
assert "PocketGameStorage.within(BASE_DIR" in provider
assert "PocketGameStorage.documentChild(BASE_DIR" in provider
for locale in ("values","values-ru"):
    assert "PocketLite" in (app / f"src/pocketLite/res/{locale}/sdvg_editions.xml").read_text()
assert (app / "src/pocketLite/res/drawable/sdvg_pocket_icon.xml").read_bytes() != (main / "res/drawable/sdvg_pocket_icon.xml").read_bytes()
print("PASS separate IDs, names, icon and provider authorities; app-private game paths; fail-closed preview.")
