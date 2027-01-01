package io.sdvg.pocket.preview.check;

import java.util.Arrays;

final class DeviceSnapshot {
    enum Baseline { ANDROID_TOO_OLD, ABI_UNKNOWN, NEEDS_ARM64, GLES_UNKNOWN, NEEDS_GLES3, MATCHES }
    final int api;
    final String[] abis;
    final long totalMemoryBytes;
    final long freeSpaceBytes;
    final int glEsVersion;

    DeviceSnapshot(int api, String[] abis, long memory, long storage, int glEsVersion) {
        this.api = api;
        this.abis = abis == null ? new String[0] : Arrays.stream(abis)
            .filter(value -> value != null && !value.isEmpty()).distinct().toArray(String[]::new);
        this.totalMemoryBytes = memory > 0 ? memory : -1;
        this.freeSpaceBytes = storage >= 0 ? storage : -1;
        this.glEsVersion = Math.max(0, glEsVersion);
    }

    boolean supportsArm64() { return Arrays.asList(abis).contains("arm64-v8a"); }
    int glesMajor() { return glEsVersion >>> 16; }
    int glesMinor() { return glEsVersion & 0xFFFF; }
    Baseline baseline() {
        if (api < 26) return Baseline.ANDROID_TOO_OLD;
        if (abis.length == 0) return Baseline.ABI_UNKNOWN;
        if (!supportsArm64()) return Baseline.NEEDS_ARM64;
        if (glesMajor() == 0) return Baseline.GLES_UNKNOWN;
        if (glesMajor() < 3) return Baseline.NEEDS_GLES3;
        return Baseline.MATCHES;
    }
}
