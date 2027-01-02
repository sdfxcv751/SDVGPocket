package net.kdt.pojavlaunch.pockettest;

import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import net.kdt.pojavlaunch.JavaGUILauncherActivity;
import net.kdt.pojavlaunch.multirt.MultiRTUtils;

public final class BridgeJvmSmoke extends Instrumentation {
    @Override public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        start();
    }

    private static void copy(InputStream input, File file) throws Exception {
        try (FileOutputStream stream = new FileOutputStream(file)) {
            byte[] buf = new byte[8192];
            int len;
            while ((len = input.read(buf)) != -1) stream.write(buf, 0, len);
        }
    }

    @Override public void onStart() {
        Bundle result = new Bundle();
        try {
            Context c = getTargetContext();
            File jar = new File(c.getCacheDir(), "sdvg-own-jvm-smoke.jar");
            File marker = new File(c.getCacheDir(), "sdvg-own-jvm-smoke.ok");
            Files.deleteIfExists(marker.toPath());
            try (InputStream input = c.getAssets().open("sdvg-smoke/test.jar")) {
                copy(input, jar);
            }
            if (MultiRTUtils.forceReread("SDVGArm64Test").versionString == null) {
                try (InputStream input = c.getAssets().open("sdvg-smoke/runtime21.tar.xz")) {
                    MultiRTUtils.installRuntimeNamed(c.getApplicationInfo().nativeLibraryDir,
                            input, "SDVGArm64Test");
                    MultiRTUtils.postPrepare("SDVGArm64Test");
                }
            }
            net.kdt.pojavlaunch.multirt.Runtime rt = MultiRTUtils.forceReread("SDVGArm64Test");
            if (rt == null || rt.javaVersion != 21) throw new IllegalStateException("Test JRE21 not imported");
            // Start the existing launcher activity used by its Execute a .jar action.
            Intent i = new Intent(c, JavaGUILauncherActivity.class);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            i.putExtra("javaArgs", "-jar " + jar + " " + marker);
            i.putExtra("openLogOutput", true);
            c.startActivity(i);
            long until = SystemClock.elapsedRealtime() + 55_000L;
            while (SystemClock.elapsedRealtime() < until) {
                if (marker.isFile()) {
                    String content = new String(Files.readAllBytes(marker.toPath()), StandardCharsets.UTF_8);
                    if (content.startsWith("POCKET_GUI_JVM_OK arch=aarch64 java=21.")) {
                        result.putString("stream", "\n" + content + "\n");
                        finish(-1, result);
                        return;
                    }
                }
                SystemClock.sleep(300);
            }
            throw new IllegalStateException("Java activity did not report a test marker");
        } catch (Throwable problem) {
            result.putString("stream", "\nPOCKET_GUI_JVM_FAILED " + problem + "\n");
            finish(0, result);
        }
    }
}
