import java.nio.file.Files;
import java.nio.file.Path;

public final class ArmRendererSmoke {
    public static void main(String[] args) throws Exception {
        if (!"aarch64".equals(System.getProperty("os.arch")) || Runtime.version().feature() != 21) {
            throw new IllegalStateException("Expected Android OpenJDK21 on ARM64");
        }
        if (args.length != 1) throw new IllegalArgumentException("Expected loader group");
        String[] libs = switch (args[0]) {
            case "lwjgl" -> new String[] {"liblwjgl.so", "liblwjgl_opengl.so"};
            case "mobileglues" -> new String[] {"libmobileglues.so"};
            default -> throw new IllegalArgumentException("Unknown loader group");
        };
        for (String lib : libs) {
            System.out.println("ANDROID_ARM64_DLOPEN_TRY " + lib);
            System.out.flush();
            String path = "/renderers/" + lib;
            System.load(path);
            String maps = Files.readString(Path.of("/proc/self/maps"));
            if (!maps.contains(path) || !maps.contains("/system/lib64/libc.so")) {
                throw new IllegalStateException("Incorrect native mappings for " + lib);
            }
            System.out.println("ANDROID_ARM64_DLOPEN_OK " + lib);
        }
        System.out.println("ANDROID_ARM64_RENDERER_GROUP_LOADED " + args[0]);
    }
}
