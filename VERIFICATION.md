# Verification — SDVG Pocket source preview

- Base source: Amethyst Android b0c24f8b7646aeda6dba23bdbb1c71d778ef904f.
- Every changed upstream file was checked against its Git blob from the pinned tree.
- The complete patch applied cleanly to the verified files.
- The clean source-only bootstrap also fetched the pinned Git tree and independently checked every fetched file against its blob before applying the patch.
- Static tests passed: separate application ID, ARM64 build selection, checked color contrast, portrait and landscape controls, English/Russian device diagnostics, no baked foreign OAuth client, no auth token logging, and launch fails closed.
- JDK 21 parsed all four changed Java files without syntax errors.
- Not verified: Gradle/NDK build, install on an ARM64 Android device, auth, graphics, or game launch. No APK is included.
