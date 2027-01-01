import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(sys.argv[1])
app = root / "app_pojavlauncher"
main = app / "src/main"
res = main / "res"
android = "{http://schemas.android.com/apk/res/android}"
java = main / "java/net/kdt/pojavlaunch"
gradle = (app / "build.gradle").read_text()
assert 'applicationId "net.sdvg.pocket"' in gradle
assert 'abiFilters "arm64-v8a"' in gradle
assert "'SDVG_PREVIEW', 'true'" in gradle
assert 'signingConfigs.custom' not in gradle
assert 'org.angelauramc.amethyst' not in gradle

manifest = ET.parse(main / "AndroidManifest.xml").getroot().find("application")
assert manifest.attrib[android+"allowBackup"] == "false"
assert manifest.attrib[android+"icon"] == "@drawable/sdvg_pocket_icon"

ui_ids = {"play_button", "mc_version_spinner", "edit_profile_button"}
for qualifier in ("layout", "layout-land"):
    variants = ET.parse(res / qualifier / "fragment_launcher.xml")
    nodes = {item.attrib.get(android+"id","").split("/")[-1]: item for item in variants.iter()}
    assert ui_ids <= set(nodes), qualifier
    assert nodes["edit_profile_button"].attrib[android+"contentDescription"] == "@string/sdvg_edit_profile"

for qual in ("values", "values-night"):
    data = ET.parse(res / qual / "colors.xml").getroot()
    val = {e.attrib["name"]: e.text for e in data}
    assert val["sdvg_light_system_bars"] == ("true" if qual == "values" else "false")
    def luminance(c):
        def linear(n):
            return n / 12.92 if n <= .04045 else ((n + .055) / 1.055) ** 2.4
        return sum(w * linear(int(c[i:i+2],16)/255) for i,w in [(1,.2126),(3,.7152),(5,.0722)])
    def contrast(a,b):
        hi, lo = sorted((luminance(a),luminance(b)),reverse=True)
        return (hi+.05)/(lo+.05)
    assert contrast(val["primary_text"],val["background_app"]) >= 4.5, qual
    assert contrast(val["secondary_text"],val["background_app"]) >= 4.5, qual
    assert contrast(val["sdvg_cta_text"],val["minebutton_color"]) >= 4.5, qual
for qual in ("values", "values-ru"):
    strings = ET.parse(res / qual / "sdvg_strings.xml").getroot()
    assert len(strings) == 6
    msg = next(e.text for e in strings if e.attrib["name"] == "sdvg_device_summary")
    assert set(re.findall(r'%\d\$[ds]',msg))=={"%1$d","%2$s","%3$s","%4$s","%5$s"}

login = (java/"fragments/MicrosoftLoginFragment.java").read_text()
assert "WebView" not in re.sub(r"/\*.*?\*/","",login,flags=re.S) and "loadUrl(" not in login
assert "ActivityManager.MemoryInfo" in login and "getAvailableBytes()" in login
assert "LocalLoginFragment.class" not in (java/"fragments/SelectAuthFragment.java").read_text()
auth = (java/"authenticator/microsoft/MicrosoftBackgroundLogin.java").read_text()
assert "00000000402b5328" not in auth
assert "throw new IOException" in auth[auth.index("getAuthorizedClientId()"):auth.index("public String acquireAccessToken(")]
assert not re.search(r"\bLog\.", auth)
launch = (java/"LauncherActivity.java").read_text().split("mLaunchGameListener =",1)[1]
assert launch.index("if (BuildConfig.SDVG_PREVIEW)") < launch.index("String selectedProfile")
assert launch.index("isLocal()") < launch.index("String selectedProfile")
print("OK: package, two themes, layouts, device checks, sign-in and launch gate")

