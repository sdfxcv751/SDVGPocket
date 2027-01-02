package net.kdt.pojavlaunch.prefs;

/** Edition defaults are fallbacks; explicitly saved user values take priority. */
public final class PocketEditionDefaults {
    @FunctionalInterface
    public interface Integers { int get(String key, int fallback); }

    private PocketEditionDefaults() {}

    public static int allocation(Integers values, boolean lite, int deviceDefaultMb) {
        return values.get("allocation", lite ? Math.min(deviceDefaultMb, 1152) : deviceDefaultMb);
    }

    public static int resolution(Integers values, boolean lite, boolean powerful,
                                 int shortSide, int minimum, int increment) {
        int target = lite ? 540 : (powerful ? 1080 : 720);
        int fallback = 100;
        if (shortSide > target) {
            int step = Math.max(1, increment);
            long scaled = 100L * target;
            long divisor = (long) shortSide * step;
            long rounded = ((scaled + divisor - 1) / divisor) * step;
            fallback = (int) Math.max(minimum, Math.min(100L, rounded));
        }
        return values.get("resolutionRatio", fallback);
    }
}
