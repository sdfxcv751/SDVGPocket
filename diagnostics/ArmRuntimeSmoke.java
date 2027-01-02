import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.concurrent.TimeUnit;
import java.util.regex.Pattern;

public final class ArmRuntimeSmoke {
    public static void main(String[] args) throws Exception {
        check(Runtime.version().feature() == 21, "Java 21 required");
        check(Pattern.matches("aarch64|arm64", System.getProperty("os.arch")), "ARM64 JVM required");
        Path maps = Path.of("/proc/self/maps");
        String libraries = Files.readString(maps, StandardCharsets.US_ASCII);
        check(libraries.contains("/system/lib64/libc.so"), "Android Bionic libc not loaded");
        check(libraries.contains("/runtime/lib/server/libjvm.so"), "Expected installed JVM not loaded");
        // Exercise class loading, file IO, threads and scheduling, not Minecraft or graphics.
        Path file = Files.createTempFile(Path.of("/data/local/tmp"), "pocket", ".txt");
        try {
            var task = new java.util.concurrent.FutureTask<>(() -> {
                Files.writeString(file, "SDVG Pocket ARM64");
                return Files.readString(file);
            });
            Thread.ofVirtual().start(task);
            check(task.get(5, TimeUnit.SECONDS).equals("SDVG Pocket ARM64"), "Java I/O failed");
        } finally {
            Files.deleteIfExists(file);
        }
        System.out.printf("ARM64_ANDROID_JVM_SMOKE_OK java=%s arch=%s%n",
                          Runtime.version(), System.getProperty("os.arch"));
    }

    private static void check(boolean condition, String reason) {
        if (!condition) throw new IllegalStateException(reason);
    }
}
