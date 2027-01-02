package net.kdt.pojavlaunch.pockettest;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Log;
import android.widget.TextView;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import net.kdt.pojavlaunch.JavaGUILauncherActivity;
import net.kdt.pojavlaunch.Tools;
import net.kdt.pojavlaunch.multirt.MultiRTUtils;

/** Diagnostic debug-only Activity: executes only an embedded, original test JAR. */
public final class BridgeJvmSmoke extends Activity {
    private static final String TAG = "PocketJvmSmoke";
    private static final String RUNTIME = "SDVGArm64Test";

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        TextView message = new TextView(this);
        message.setText("Preparing offline Java smoke test…");
        setContentView(message);
        if (state == null) new Thread(this::runSmoke, "PocketOfflineFixture").start();
    }

    private void runSmoke() {
        File marker = new File(getCacheDir(), "sdvg-own-jvm-smoke.ok");
        try {
            File jar = new File(getCacheDir(), "sdvg-own-jvm-smoke.jar");
            Files.deleteIfExists(marker.toPath());
            try (InputStream input = getAssets().open("sdvg-smoke/test.jar");
                 FileOutputStream stream = new FileOutputStream(jar)) {
                byte[] buf = new byte[8192];
                int len;
                while ((len = input.read(buf)) != -1) stream.write(buf, 0, len);
            }
            if (MultiRTUtils.forceReread(RUNTIME).versionString == null) {
                try (InputStream input = getAssets().open("sdvg-smoke/runtime21.tar.xz")) {
                    MultiRTUtils.installRuntimeNamed(getApplicationInfo().nativeLibraryDir, input, RUNTIME);
                    MultiRTUtils.postPrepare(RUNTIME);
                }
            }
            net.kdt.pojavlaunch.multirt.Runtime rt = MultiRTUtils.forceReread(RUNTIME);
            if (rt.javaVersion != 21) throw new IllegalStateException("Test JRE21 not imported");
            Log.i(TAG, "Offline JRE ready: " + rt.javaVersion + " " + rt.arch);
            runOnUiThread(() -> {
                Intent i = new Intent(this, JavaGUILauncherActivity.class);
                Log.i(TAG, "Offline fixture requests HotSpot -Xint via Execute JAR");
                i.putExtra("javaArgs", "-Xint -jar " + jar + " " + marker);
                i.putExtra("openLogOutput", true);
                startActivity(i);
            });
            long until = SystemClock.elapsedRealtime() + 55_000L;
            while (SystemClock.elapsedRealtime() < until) {
                if (marker.isFile()) {
                    String content = new String(Files.readAllBytes(marker.toPath()), StandardCharsets.UTF_8);
                    if (content.startsWith("POCKET_GUI_JVM_OK arch=aarch64 java=21.") && content.endsWith(" mode=interpreted")) {
                        Log.i(TAG, content);
                        return;
                    }
                }
                SystemClock.sleep(300);
            }
            throw new IllegalStateException("Java activity did not report a test marker");
        } catch (Throwable problem) {
            Log.e(TAG, "POCKET_GUI_JVM_FAILED", problem);
            // Disposable fixture only, network-disabled, no accounts or user files present.
            File latest = new File(Tools.DIR_GAME_HOME, "latestlog.txt");
            try (java.io.FileInputStream input = new java.io.FileInputStream(latest)) {
                byte[] data = new byte[4608];
                long offset = Math.max(0L, latest.length() - data.length);
                if (offset > 0) input.skip(offset);
                int n = input.read(data);
                if (n > 0) Log.e(TAG, "Offline fixture log tail: " + new String(data, 0, n, StandardCharsets.UTF_8));
            } catch (java.io.IOException ignored) {}
        }
    }
}
