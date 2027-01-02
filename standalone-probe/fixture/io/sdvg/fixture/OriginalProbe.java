package io.sdvg.fixture;
import java.nio.file.Files;
import java.nio.file.Path;
public final class OriginalProbe {
    public static boolean result(String work) throws Exception {
        Path p=Path.of(work,"java-selftest.txt");
        Files.writeString(p,"SDVG probe");
        boolean ok="SDVG probe".equals(Files.readString(p));
        Files.delete(p);
        return ok&&"aarch64".equals(System.getProperty("os.arch"))&&Runtime.version().feature()==21;
    }
}