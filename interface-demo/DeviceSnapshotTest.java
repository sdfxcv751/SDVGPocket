package io.sdvg.pocket.preview.check;

public final class DeviceSnapshotTest {
    private static void equal(Object expected, Object actual) {
        if (!expected.equals(actual)) throw new AssertionError(expected + " != " + actual);
    }

    public static void main(String[] args) {
        DeviceSnapshot supported = new DeviceSnapshot(35, new String[]{"x86", "arm64-v8a", "arm64-v8a", null}, 1024, 0, 0x30002);
        equal(DeviceSnapshot.Baseline.MATCHES, supported.baseline());
        equal(2, supported.abis.length);
        equal(3, supported.glesMajor());
        equal(2, supported.glesMinor());
        equal(0L, supported.freeSpaceBytes);
        equal(DeviceSnapshot.Baseline.NEEDS_ARM64, new DeviceSnapshot(35, new String[]{"x86_64"}, 0, -5, 0x30002).baseline());
        equal(DeviceSnapshot.Baseline.ABI_UNKNOWN, new DeviceSnapshot(35, null, 0, 0, 0).baseline());
        equal(DeviceSnapshot.Baseline.GLES_UNKNOWN, new DeviceSnapshot(35, new String[]{"arm64-v8a"}, 0, 0, 0).baseline());
        equal(DeviceSnapshot.Baseline.NEEDS_GLES3, new DeviceSnapshot(35, new String[]{"arm64-v8a"}, 0, 0, 0x20000).baseline());
        equal(DeviceSnapshot.Baseline.ANDROID_TOO_OLD, new DeviceSnapshot(25, new String[]{"arm64-v8a"}, 0, 0, 0x30002).baseline());
        equal(-1L, new DeviceSnapshot(35, null, 0, -2, 0).freeSpaceBytes);
        System.out.println("DeviceSnapshot: 11 checks passed");
    }
}
