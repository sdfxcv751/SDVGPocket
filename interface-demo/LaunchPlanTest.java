package io.sdvg.pocket.preview.lite;

public final class LaunchPlanTest {
    private static long mib(long v) { return v * LaunchPlan.MIB; }
    private static DeviceSnapshot d(long mem, long disk, String abi) {
        return new DeviceSnapshot(35, new String[]{abi}, mib(mem), mib(disk), 0x30002);
    }
    private static void eq(Object expected, Object actual) {
        if (!expected.equals(actual)) throw new AssertionError(expected + " != " + actual);
    }

    public static void main(String[] args) {
        DeviceSnapshot tablet = d(5647, 8192, "arm64-v8a");
        LaunchPlan plan = LaunchPlan.recommend(LaunchPlan.Mode.AUTO, tablet, false, mib(3200), false);
        eq(LaunchPlan.Mode.LITE, plan.suggested);
        eq(1536, plan.heapMiB);
        eq(70, plan.scalePercent);
        eq(30, plan.fps);
        eq(5, plan.renderChunks);
        eq(49, plan.pixelBudgetPercent());
        eq(false, plan.storageCaution);
        DeviceSnapshot large = d(8192, 8192, "arm64-v8a");
        plan = LaunchPlan.recommend(LaunchPlan.Mode.AUTO, large, false, mib(5240), false);
        eq(LaunchPlan.Mode.BALANCED, plan.suggested);
        eq(2048, plan.heapMiB);
        plan = LaunchPlan.recommend(LaunchPlan.Mode.BALANCED, tablet, false, mib(2816), false);
        eq(LaunchPlan.Mode.BALANCED, plan.suggested);
        eq(1280, plan.heapMiB);
        eq(true, plan.constrained);
        eq(0, LaunchPlan.recommend(LaunchPlan.Mode.AUTO, tablet, false, mib(2000), false).heapMiB);
        eq(0, LaunchPlan.recommend(LaunchPlan.Mode.AUTO, tablet, false, mib(5200), true).heapMiB);
        eq(0, LaunchPlan.recommend(LaunchPlan.Mode.AUTO, large, false, -1, false).heapMiB);
        eq(0, LaunchPlan.recommend(LaunchPlan.Mode.AUTO, d(8192, 2000, "x86_64"), false, mib(3500), false).heapMiB);
        eq(true, LaunchPlan.recommend(LaunchPlan.Mode.AUTO, d(8192, 2000, "x86_64"), false, mib(3500), false).storageCaution);
        eq(LaunchPlan.Mode.AUTO, LaunchPlan.parse("not a mode"));
        eq(LaunchPlan.Mode.LITE, LaunchPlan.parse("LITE"));
        System.out.println("LaunchPlan: 19 checks passed");
    }
}
