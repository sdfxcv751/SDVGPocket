import java.nio.file.*;
import java.util.*;
import javax.tools.*;
import com.sun.source.util.JavacTask;

class ParseJava {
    public static void main(String[] args) throws Exception {
        var compiler = ToolProvider.getSystemJavaCompiler();
        var diagnostics = new DiagnosticCollector<JavaFileObject>();
        try (var files = compiler.getStandardFileManager(diagnostics, null, null)) {
            var units = files.getJavaFileObjectsFromStrings(Arrays.asList(args));
            ((JavacTask) compiler.getTask(null, files, diagnostics, List.of("-proc:none"), null, units)).parse();
        }
        for (var entry : diagnostics.getDiagnostics()) {
            if (entry.getKind() == Diagnostic.Kind.ERROR) throw new IllegalStateException(entry.toString());
        }
        System.out.println("OK: parsed " + args.length + " patched Java source files (syntax only)");
    }
}

