# Build-only runtime dependency narrowing

This diagnostics branch removes the unresolved Kopper-Zink AAR, GLXShim NDK module, and all four LWJGLX binary inputs. The touched classpath now rejects legacy LWJGL2, while MobileGlues is the only selected graphics renderer. The previously verified authentication and game-launch gate remains in effect.

CI assembles a real ARM64 debug APK, validates the debug signature, then checks ZIP paths, modern merged LWJGL3 JARs and common legacy class signatures within nested LWJGL JARs. It does not publish an APK. Even a green run would only prove build and inspected package content: it would not prove redistributability, playback, adequate GPU performance, sign-in or a complete dependency audit.

The remaining review includes exact source/licensing for all other opaque AAR/JAR/native files (including ANGLE, MobileGlues build inputs, Vulkan driver/layer, AWT helpers and audio dependencies), any GPL compliance obligations, a reproducible JRE 21 and approved Microsoft/Minecraft authorization.
