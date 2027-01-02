package net.kdt.pojavlaunch;

import java.io.File;
import java.io.IOException;

/** Path policy for the application's install sandbox and its optional Android file picker. */
public final class PocketGameStorage {
    private PocketGameStorage() {}

    public static File root(File appFiles) {
        return new File(appFiles, "game");
    }

    public static boolean writable(File directory) {
        return (directory.isDirectory() || directory.mkdirs() || directory.isDirectory())
                && directory.canRead() && directory.canWrite();
    }

    public static File within(File root, File candidate) throws IOException {
        File home = root.getCanonicalFile();
        File path = candidate.getCanonicalFile();
        if (!path.equals(home) && !path.getPath().startsWith(home.getPath() + File.separator))
            throw new IOException("Path must stay inside the Pocket game folder.");
        return path;
    }

    public static File profile(File root, String requested, String prefix) throws IOException {
        if (requested == null || requested.isEmpty()) requested = ".minecraft";
        else if (requested.startsWith(prefix)) requested = requested.substring(prefix.length());
        if (new File(requested).isAbsolute())
            throw new IOException("Use a relative Pocket game folder.");
        return within(root, new File(root, requested));
    }

    public static File documentChild(File root, File parent, String name) throws IOException {
        if (name == null || name.isEmpty() || name.equals(".") || name.equals("..")
                || name.indexOf('/') >= 0 || name.indexOf('\\') >= 0)
            throw new IOException("Use a single valid document name.");
        return within(root, new File(within(root, parent), name));
    }
}
