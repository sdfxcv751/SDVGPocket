#!/usr/bin/env python3
"""Apply Pocket/PocketLite flavor definitions and app-private storage to a pinned SDVG checkout."""
import re
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
engine = Path(sys.argv[1]).resolve(strict=True)
if subprocess.check_output(["git", "-C", engine, "rev-parse", "HEAD"], text=True).strip() != "b0c24f8b7646aeda6dba23bdbb1c71d778ef904f":
    raise SystemExit("Expected the pinned Amethyst engine")
app = engine / "app_pojavlauncher"
main = app / "src/main"
java = main / "java/net/kdt/pojavlaunch"

def once(text, before, after):
    if text.count(before) != 1:
        raise SystemExit(f"Edition anchor not unique: {before.splitlines()[0]}")
    return text.replace(before, after)

def write(path, new):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(new, encoding="utf-8")

def change(path, transform):
    old = path.read_text(encoding="utf-8")
    new = transform(old)
    if old == new:
        raise SystemExit(f"No changes in {path}")
    write(path, new)

def configure_gradle(s):
    if "'SDVG_PREVIEW', 'true'" not in s:
        raise SystemExit("The editions overlay must start from the gated Pocket preview")
    s, count = re.subn(r"(?m)^\s{12}resValue (?:[\"']string[\"']), (?:[\"'](?:app_name|app_short_name|application_package|storageProviderAuthorities|shareProviderAuthority)[\"']), .*?\n", "", s)
    if count != 9:
        raise SystemExit(f"Expected 9 original edition-specific resources, got {count}")
    s = once(s, "    buildTypes {", '''    flavorDimensions += "edition"
    productFlavors {
        pocket {
            dimension "edition"
            applicationId "net.sdvg.pocket"
            buildConfigField "boolean", "SDVG_LITE", "false"
            resValue "string", "app_name", "SDVG Pocket"
            resValue "string", "app_short_name", "SDVG Pocket"
        }
        pocketLite {
            dimension "edition"
            applicationId "net.sdvg.pocket.lite"
            buildConfigField "boolean", "SDVG_LITE", "true"
            resValue "string", "app_name", "SDVG PocketLite"
            resValue "string", "app_short_name", "SDVG PocketLite"
        }
    }

    buildTypes {''')
    return once(s, "\nafterEvaluate {", '''
// Resolve authorities from the final app ID, including a build type's suffix.
androidComponents {
    onVariants(selector().all()) { variant ->
        def suffixes = [
            application_package: "",
            storageProviderAuthorities: ".scoped.gamefolder",
            shareProviderAuthority: ".scoped.controlfolder"
        ]
        suffixes.each { key, suffix ->
            variant.resValues.put(variant.makeResValueKey("string", key), variant.applicationId.map { id ->
                new com.android.build.api.variant.ResValue(id + suffix, "SDVG per-edition authority")
            })
        }
    }
}

afterEvaluate {''')

change(app / "build.gradle", configure_gradle)
change(main / "AndroidManifest.xml", lambda s: once(once(s, 'android:authorities="@string/storageProviderAuthorities"', 'android:authorities="${applicationId}.scoped.gamefolder"'), '''    <uses-permission
        android:name="android.permission.WRITE_EXTERNAL_STORAGE"
        android:maxSdkVersion="28" />
    <uses-permission
        android:name="android.permission.READ_EXTERNAL_STORAGE"
        android:maxSdkVersion="28" />
''', ""))

def configure_tools(s):
    s = once(s, '    public static String DIR_GAME_HOME = Environment.getExternalStorageDirectory().getAbsolutePath() + "/games/Amethyst";', "    public static String DIR_GAME_HOME;")
    a = s.index("    private static File getPojavStorageRoot(Context ctx) {")
    b = s.index("    /**", a)
    s = s[:a] + '''    private static File getPojavStorageRoot(Context ctx) {
        return PocketGameStorage.root(ctx.getFilesDir());
    }

''' + s[b:]
    a = s.index("    public static boolean checkStorageRoot(Context context) {")
    b = s.index("    /**", a)
    s = s[:a] + '''    public static boolean checkStorageRoot(Context context) {
        return PocketGameStorage.writable(getPojavStorageRoot(context));
    }

''' + s[b:]
    a = s.index("    public static File getGameDirPath(@NonNull MinecraftProfile minecraftProfile){")
    b = s.index("    public static void buildNotificationChannel", a)
    s = s[:a] + '''    public static File getGameDirPath(@NonNull MinecraftProfile minecraftProfile) {
        try {
            return PocketGameStorage.profile(new File(DIR_GAME_HOME), minecraftProfile.gameDir, LAUNCHERPROFILES_RTPREFIX);
        } catch (IOException e) {
            throw new IllegalArgumentException("The selected profile's game folder must be inside this Pocket edition.", e);
        }
    }

''' + s[b:]
    return s

change(java / "Tools.java", configure_tools)
change(java / "PojavApplication.java", lambda s: once(once(s, 'File crashFile = new File(storagePermAllowed ? Tools.DIR_GAME_HOME : Tools.DIR_DATA, "latestcrash.txt");', 'File crashFile = new File(storagePermAllowed ? PocketGameStorage.root(getFilesDir()) : getFilesDir(), "latestcrash.txt");'), '''boolean storagePermAllowed = (Build.VERSION.SDK_INT < 23 || Build.VERSION.SDK_INT >= 29 ||
					ActivityCompat.checkSelfPermission(PojavApplication.this, android.Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED) && Tools.checkStorageRoot(PojavApplication.this);''', '''boolean storagePermAllowed = Tools.checkStorageRoot(PojavApplication.this);'''))

def storage_entry(s):
    a = s.index("    private final int REQUEST_STORAGE_REQUEST_CODE")
    b = s.index("    private void exit()", a)
    return s[:a] + '''    @Override
    protected void onCreate(@Nullable Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        exit();
    }

    public static boolean isStorageAllowed(Context context) {
        return Tools.checkStorageRoot(context);
    }

''' + s[b:]

change(java / "TestStorageActivity.java", storage_entry)

def prefs(s):
    s = once(s, 'DEFAULT_PREF.getInt("allocation", findBestRAMAllocation(ctx))',
        'PocketEditionDefaults.allocation(DEFAULT_PREF::getInt, BuildConfig.SDVG_LITE, findBestRAMAllocation(ctx))')
    s = once(s, 'DEFAULT_PREF.getInt("resolutionRatio", findBestResolution(ctx, isDevicePowerful))/100f',
        '''PocketEditionDefaults.resolution(DEFAULT_PREF::getInt, BuildConfig.SDVG_LITE, isDevicePowerful,
                Math.min(ctx.getResources().getDisplayMetrics().widthPixels, ctx.getResources().getDisplayMetrics().heightPixels),
                ctx.getResources().getInteger(R.integer.resolution_seekbar_min),
                ctx.getResources().getInteger(R.integer.resolution_seekbar_increment)) / 100f''')
    a = s.index("    /// Find a correct resolution")
    b = s.index("    /// Check if the device is considered powerful", a)
    return s[:a] + s[b:]

change(java / "prefs/LauncherPreferences.java", prefs)
change(java / "prefs/screens/LauncherPreferenceVideoFragment.java", lambda s: once(s,
    "(int) (LauncherPreferences.PREF_SCALE_FACTOR * 100)", "Math.round(LauncherPreferences.PREF_SCALE_FACTOR * 100)"))

def scope_provider(s):
    s = once(s, "import net.kdt.pojavlaunch.BuildConfig;", "import net.kdt.pojavlaunch.BuildConfig;\nimport net.kdt.pojavlaunch.PocketGameStorage;")
    s = once(s, '''        for (File file : children) {
            includeFile(result, null, file);
        }''', '''        for (File file : children) {
            try { includeFile(result, null, file); }
            catch (FileNotFoundException ignored) { /* Not in this app's game folder or no longer exists. */ }
        }''')
    s = once(s, "        BASE_DIR = new File(Tools.DIR_GAME_HOME);", '''        try { BASE_DIR = new File(Tools.DIR_GAME_HOME).getCanonicalFile(); }
        catch (IOException ignored) { return false; }''')
    s = once(s, "        File newFile = new File(parentDocumentId, displayName);", '''        File parent = getFileForDocId(parentDocumentId);
        File newFile = childPath(parent, displayName);''')
    s = once(s, '            newFile = new File(parentDocumentId, displayName + " (" + noConflictId++ + ")");',
        '            newFile = childPath(parent, displayName + " (" + noConflictId++ + ")");')
    s = once(s, '''        if(sourceParent == null) throw new FileNotFoundException("Cannot rename root");
        File targetFile = new File(getDocIdForFile(sourceParent) + "/" + displayName);''', '''        if(sourceParent == null || sourceFile.equals(BASE_DIR)) throw new FileNotFoundException("Cannot rename root");
        File targetFile = childPath(sourceParent, displayName);
        if (sourceFile.equals(targetFile)) return getDocIdForFile(sourceFile);
        if (targetFile.exists()) throw new FileNotFoundException("A document with this name already exists");''')
    s = once(s, '''        File sourceFile = getFileForDocId(sourceParentDocumentId + sourceDocumentId);
        File targetFile = new File(targetParentDocumentId + sourceDocumentId);''', '''        File sourceFile = getFileForDocId(sourceDocumentId);
        File sourceParent = getFileForDocId(sourceParentDocumentId);
        File targetParent = getFileForDocId(targetParentDocumentId);
        if (sourceFile.equals(BASE_DIR) || !sourceParent.equals(sourceFile.getParentFile()))
            throw new FileNotFoundException("Invalid source folder");
        File targetFile = childPath(targetParent, sourceFile.getName());
        if (targetFile.exists()) throw new FileNotFoundException("A document with this name already exists");''')
    s = once(s, '        deleteDocument(parentDocumentId + "/" + documentId);', '''        File file = getFileForDocId(documentId);
        if (!getFileForDocId(parentDocumentId).equals(file.getParentFile()))
            throw new FileNotFoundException("Invalid parent folder");
        deleteDocument(documentId);''')
    s = once(s, '''        final int MAX_SEARCH_RESULTS = 50;
        while''', '''        final int MAX_SEARCH_RESULTS = 50;
        final java.util.HashSet<File> visited = new java.util.HashSet<>();
        while''')
    a = s.index("            final File file = pending.removeFirst();")
    b = s.index("            if (isInsideHome) {", a)
    s = s[:a] + '''            File file;
            try { file = PocketGameStorage.within(BASE_DIR, pending.removeFirst()); }
            catch (IOException ignored) { continue; }
            if (visited.add(file)) {''' + s[b+len("            if (isInsideHome) {"):]
    s = once(s, '        return documentId.startsWith(parentDocumentId);', '''        try {
            File parent = getFileForDocId(parentDocumentId);
            return getFileForDocId(documentId).getPath().startsWith(parent.getPath() + File.separator);
        } catch (FileNotFoundException ignored) { return false; }''')
    s = once(s, '''    private static File getFileForDocId(String docId) throws FileNotFoundException {
        final File f = new File(docId);
        if (!f.exists()) throw new FileNotFoundException(f.getAbsolutePath() + " not found");
        return f;
    }''', '''    private File getFileForDocId(String docId) throws FileNotFoundException {
        try {
            File f = PocketGameStorage.within(BASE_DIR, new File(docId));
            if (!f.exists()) throw new FileNotFoundException("Document not found");
            return f;
        } catch (IOException ignored) { throw new FileNotFoundException("Document not available in this edition"); }
    }

    private File childPath(File parent, String name) throws FileNotFoundException {
        try { return PocketGameStorage.documentChild(BASE_DIR, parent, name); }
        catch (IOException ignored) { throw new FileNotFoundException("Invalid document path"); }
    }''')
    s = once(s, '''        if (docId == null) {
            docId = getDocIdForFile(file);''', '''        if (docId == null) {
            file = getFileForDocId(getDocIdForFile(file));
            docId = getDocIdForFile(file);''')
    s = once(s, "        if(parent != null) { // Only fails in one case: when the parent is /, which you can't delete.",
        "        if(parent != null && !file.equals(BASE_DIR)) {")
    s = once(s, '''    public void deleteDocument(String documentId) throws FileNotFoundException {
        File file = getFileForDocId(documentId);''', '''    public void deleteDocument(String documentId) throws FileNotFoundException {
        File file = getFileForDocId(documentId);
        if (file.equals(BASE_DIR)) throw new FileNotFoundException("Cannot delete root");''')
    s = once(s, '''        List<String> pathIds = new ArrayList<>();
        while(!source.equals(destination) && destination != null)''', '''        if (!source.equals(destination) && !isChildDocument(getDocIdForFile(source), childDocumentId))
            throw new FileNotFoundException("Document is not inside the parent");
        List<String> pathIds = new ArrayList<>();
        while(!source.equals(destination) && destination != null)''')
    return s.replace("R.mipmap.ic_launcher", "R.drawable.sdvg_pocket_icon")

change(java / "scoped/FolderProvider.java", scope_provider)
write(java / "PocketGameStorage.java", (root / "editions/PocketGameStorage.java").read_text(encoding="utf-8"))
write(java / "prefs/PocketEditionDefaults.java", (root / "editions/PocketEditionDefaults.java").read_text(encoding="utf-8"))
for locale, label in [("values", "PocketLite library"), ("values-ru", "Библиотека PocketLite")]:
    write(app / "src/pocketLite/res" / locale / "sdvg_editions.xml",
        '<?xml version="1.0" encoding="utf-8"?>\n<resources><string name="sdvg_home_heading">' + label + '</string></resources>\n')
icon = (main / "res/drawable/sdvg_pocket_icon.xml").read_text(encoding="utf-8")
write(app / "src/pocketLite/res/drawable/sdvg_pocket_icon.xml",
    icon.replace("#F4F2FF", "#E4FBF7").replace("#544184", "#126A63"))
print("Pocket & PocketLite hardened edition overlay enabled; gameplay gate unchanged.")
