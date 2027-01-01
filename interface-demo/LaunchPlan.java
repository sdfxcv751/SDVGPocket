package io.sdvg.pocket.preview.lite;

import java.util.Locale;

/** Proposed Java settings only. No process, download or graphics changes. */
final class LaunchPlan {
    static final long MIB = 1024L * 1024L;
    static final int LOW_RAM_MIB = 4096;
    enum Mode { AUTO, LITE, BALANCED }
    final Mode suggested;
    final int scalePercent, fps, renderChunks, simulationChunks, heapMiB;
    final boolean constrained, storageCaution;

    private LaunchPlan(Mode suggested, boolean constrained, boolean storageCaution, int scalePercent,
                       int fps, int renderChunks, int simulationChunks, int heapMiB) {
        this.suggested = suggested;
        this.constrained = constrained;
        this.storageCaution = storageCaution;
        this.scalePercent = scalePercent;
        this.fps = fps;
        this.renderChunks = renderChunks;
        this.simulationChunks = simulationChunks;
        this.heapMiB = heapMiB;
    }

    static Mode parse(String value) {
        if (value != null) {
            for (Mode mode : Mode.values()) if (mode.name().equals(value)) return mode;
        }
        return Mode.AUTO;
    }

    static LaunchPlan recommend(Mode chosen, DeviceSnapshot device, boolean lowRam, long availableBytes, boolean memoryPressure) {
        long totalMiB = device.totalMemoryBytes < 0 ? 0 : device.totalMemoryBytes / MIB;
        long availableMiB = availableBytes < 0 ? 0 : availableBytes / MIB;
        boolean constrained = lowRam || memoryPressure || totalMiB < 6144 || availableMiB < 3072 ||
                    device.baseline() != DeviceSnapshot.Baseline.MATCHES;
        boolean storageCaution = device.freeSpaceBytes < 0 || device.freeSpaceBytes < 4096 * MIB;
        Mode suggested = chosen == Mode.AUTO ? (constrained ? Mode.LITE : Mode.BALANCED) : chosen;
        // A live memory cap is a recommendation, not guaranteed memory availability.
        // Leave >= 1.5 GiB from reported availability and >= half of physical RAM for Android.
        long headroom = Math.min(availableMiB - 1536, totalMiB / 2);
        int requested = suggested == Mode.LITE ? 1536 : 2048;
        int heapMiB = (int) Math.max(0, Math.min(requested, (headroom / 256) * 256));
        if (heapMiB < 1024 || memoryPressure || totalMiB < LOW_RAM_MIB ||
                device.baseline() != DeviceSnapshot.Baseline.MATCHES) heapMiB = 0;
        return suggested == Mode.LITE
                ? new LaunchPlan(suggested, constrained, storageCaution, 70, 30, 5, 5, heapMiB)
                : new LaunchPlan(suggested, constrained, storageCaution, 85, 45, 8, 5, heapMiB);
    }

    // Workload proxy only; interpolation, GPU/CPU bottlenecks and frame time are not measured.
    int pixelBudgetPercent() { return Math.round(scalePercent * scalePercent / 100f); }

    String values() {
        return String.format(Locale.ROOT, "%d%% рендер • %d FPS • %d чанков обзора • %d чанков симуляции",
                      scalePercent, fps, renderChunks, simulationChunks);
    }
}
