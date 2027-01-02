import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;

public final class BridgeJar {
    public static void main(String[] args) throws Exception {
        String arch = System.getProperty("os.arch");
        if (!"aarch64".equals(arch) || Runtime.version().feature() != 21) {
            throw new AssertionError("Unexpected JVM or CPU: " + arch + " " + Runtime.version());
        }
        String mode = System.getProperty("java.vm.info", "");
        if (!mode.startsWith("interpreted mode")) {
            throw new AssertionError("Fixture did not get -Xint: " + mode);
        }
        String id = "POCKET_GUI_JVM_OK arch=" + arch + " java=" + Runtime.version() + " mode=interpreted";
        Files.writeString(Path.of(args[0]), id, StandardCharsets.UTF_8);
        System.out.println(id);
    }
}
