import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.util.HashMap;
import java.util.Map;
import net.kdt.pojavlaunch.PocketGameStorage;
import net.kdt.pojavlaunch.prefs.PocketEditionDefaults;

public final class EditionDefaultsTest {
    private static void check(boolean condition, String name) {
        if (!condition) throw new AssertionError(name);
    }
    private static void equal(int actual, int expected) {
        check(actual == expected, "expected " + expected + " but got " + actual);
    }
    public static void main(String[] args) throws IOException {
        Map<String, Integer> prefs = new HashMap<>();
        equal(PocketEditionDefaults.allocation(prefs::getOrDefault, false, 2048), 2048);
        equal(PocketEditionDefaults.allocation(prefs::getOrDefault, true, 2048), 1152);
        equal(PocketEditionDefaults.allocation(prefs::getOrDefault, true, 936), 936);
        equal(PocketEditionDefaults.resolution(prefs::getOrDefault, false, true, 1080, 25, 5), 100);
        equal(PocketEditionDefaults.resolution(prefs::getOrDefault, true, true, 1080, 25, 5), 50);
        equal(PocketEditionDefaults.resolution(prefs::getOrDefault, false, false, 1080, 25, 5), 70);
        equal(PocketEditionDefaults.resolution(prefs::getOrDefault, true, false, 720, 25, 5), 75);
        equal(PocketEditionDefaults.resolution(prefs::getOrDefault, true, false, 3840, 25, 5), 25);
        for (boolean lite : new boolean[] { false, true }) {
            prefs.put("allocation", 1792);
            prefs.put("resolutionRatio", 85);
            equal(PocketEditionDefaults.allocation(prefs::getOrDefault, lite, 2048), 1792);
            equal(PocketEditionDefaults.resolution(prefs::getOrDefault, lite, true, 1080, 25, 5), 85);
        }

        File tmp = Files.createTempDirectory("sdvg-editions-").toFile();
        File pocket = PocketGameStorage.root(new File(tmp, "pocket/files"));
        File lite = PocketGameStorage.root(new File(tmp, "pocket-lite/files"));
        check(PocketGameStorage.writable(pocket) && PocketGameStorage.writable(lite), "Both app roots writable");
        File a = PocketGameStorage.profile(pocket, null, "amethyst://");
        File b = PocketGameStorage.profile(lite, null, "amethyst://");
        check(!a.equals(b) && !a.getPath().startsWith(lite.getCanonicalPath()), "Edition data remains separate");
        File local = PocketGameStorage.profile(lite, "amethyst://profiles/base", "amethyst://");
        check(local.getPath().startsWith(lite.getCanonicalPath() + File.separator), "Valid custom profile");
        try {
            PocketGameStorage.within(pocket, lite);
            throw new AssertionError("Accepted a different edition's root");
        } catch (IOException expected) { /* outside */ }
        check(PocketGameStorage.documentChild(pocket,pocket,"map.zip").equals(new File(pocket,"map.zip").getCanonicalFile()), "Valid DocumentsProvider file");
        System.out.println("PASS edition defaults (8 cases), overrides (both editions), isolated game folders and scoped profile paths");
    }
}
