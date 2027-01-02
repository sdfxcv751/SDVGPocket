package net.kdt.pojavlaunch.pockettest;

import android.app.Instrumentation;
import android.content.Context;
import android.os.Bundle;
import java.io.File;
import java.util.zip.ZipInputStream;

public final class BridgeSmoke extends Instrumentation {
    private static native String loadRenderer(String dataDirectory);

    @Override public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        start();
    }

    @Override public void onStart() {
        Bundle result = new Bundle();
        try {
            Context context = getTargetContext();
            File dir = new File(context.getFilesDir(), "mg-smoke");
            if (!dir.mkdirs() && !dir.isDirectory()) throw new IllegalStateException("mkdir failed");
            System.loadLibrary("pocket_native_smoke");
            String outcome = loadRenderer(dir.getAbsolutePath());
            if (!outcome.startsWith("AARCH64_MOBILEGLUES_LOADED"))
                throw new IllegalStateException(outcome);
            // Packaging scope only: these are Java SE classfiles, not ART/dex modules.
            boolean classesPresent = false;
            try (ZipInputStream jar = new ZipInputStream(context.getAssets().open(
                  "components/lwjgl3/3.3.3/lwjgl-3.3.3-merged-modules.jar"))) {
                java.util.zip.ZipEntry entry;
                while ((entry = jar.getNextEntry()) != null) {
                    if (entry.getName().equals("org/lwjgl/glfw/GLFW.class")) {
                        classesPresent = true;
                        break;
                    }
                }
            }
            if (!classesPresent) throw new IllegalStateException("Expected GLFW class absent");
            result.putString("stream", "\n" + outcome + "\nLWJGL_3_3_3_GLFW_CLASS_PRESENT\n");
            finish(-1, result);
        } catch (Throwable problem) {
            result.putString("stream", "\nPOCKET_NATIVE_SMOKE_FAILED " + problem + "\n");
            finish(0, result);
        }
    }
}
