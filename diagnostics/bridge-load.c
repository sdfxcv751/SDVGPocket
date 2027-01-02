#include <jni.h>
#include <dlfcn.h>
#include <stdlib.h>

#ifndef __aarch64__
#error The renderer probe must be built for Android ARM64 only.
#endif

JNIEXPORT jstring JNICALL
Java_net_kdt_pojavlaunch_pockettest_BridgeSmoke_loadRenderer(JNIEnv *env, jclass type, jstring directory) {
    (void) type;
    const char *path = (*env)->GetStringUTFChars(env, directory, 0);
    if (!path) return 0;
    int changed = setenv("MG_DIR_PATH", path, 1);
    (*env)->ReleaseStringUTFChars(env, directory, path);
    if (changed != 0) return (*env)->NewStringUTF(env, "Renderer directory unavailable");
    void *lib = dlopen("libmobileglues.so", RTLD_NOW | RTLD_LOCAL);
    if (!lib) { const char *e = dlerror(); return (*env)->NewStringUTF(env, e ? e : "MobileGlues dlopen failed"); }
    // Prove the loader can resolve the ARM64 renderer's public EGL entry point.
    // No context is created here, so this is not a GPU or game test.
    if (!dlsym(lib, "eglGetProcAddress")) return (*env)->NewStringUTF(env, "MobileGlues lacks eglGetProcAddress");
    return (*env)->NewStringUTF(env, "AARCH64_MOBILEGLUES_LOADED");
}
