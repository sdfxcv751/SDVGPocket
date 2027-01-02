#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES3/gl3.h>
#include <dlfcn.h>
#include <jni.h>
#include <stdio.h>
#include <stdlib.h>

#ifndef __aarch64__
#error The renderer probe must be Android ARM64 only.
#endif

#define TEXT(s) ((*env)->NewStringUTF(env, s))
#define FIND(type, name) type name = (type) dlsym(lib, #name); if (!(name)) { return TEXT("Missing MobileGlues EGL entry point: " #name); }

JNIEXPORT jstring JNICALL
Java_net_kdt_pojavlaunch_pockettest_BridgeSmoke_loadRenderer(JNIEnv *env, jclass type, jstring directory) {
    (void) type;
    const char *path = (*env)->GetStringUTFChars(env, directory, 0);
    if (!path) return 0;
    int changed = setenv("MG_DIR_PATH", path, 1);
    (*env)->ReleaseStringUTFChars(env, directory, path);
    if (changed != 0) return TEXT("Renderer directory unavailable");
    void *lib = dlopen("libmobileglues.so", RTLD_NOW | RTLD_LOCAL);
    if (!lib) { const char *e = dlerror(); return TEXT(e ? e : "MobileGlues dlopen failed"); }

    FIND(PFNEGLGETPROCADDRESSPROC, eglGetProcAddress)
    FIND(PFNEGLGETDISPLAYPROC, eglGetDisplay)
    FIND(PFNEGLINITIALIZEPROC, eglInitialize)
    FIND(PFNEGLBINDAPIPROC, eglBindAPI)
    FIND(PFNEGLCHOOSECONFIGPROC, eglChooseConfig)
    FIND(PFNEGLCREATEPBUFFERSURFACEPROC, eglCreatePbufferSurface)
    FIND(PFNEGLCREATECONTEXTPROC, eglCreateContext)
    FIND(PFNEGLMAKECURRENTPROC, eglMakeCurrent)
    FIND(PFNEGLDESTROYCONTEXTPROC, eglDestroyContext)
    FIND(PFNEGLDESTROYSURFACEPROC, eglDestroySurface)

    EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    if (display == EGL_NO_DISPLAY || !eglInitialize(display, 0, 0)) return TEXT("No EGL display");
    if (!eglBindAPI(EGL_OPENGL_ES_API)) return TEXT("No OpenGL ES API");
    const EGLint request[] = {
        EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT_KHR,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE
    };
    EGLConfig match = 0;
    EGLint found = 0;
    if (!eglChooseConfig(display, request, &match, 1, &found) || found < 1)
        return TEXT("No EGL ES3 pbuffer configuration");
    const EGLint pbuffer[] = { EGL_WIDTH, 8, EGL_HEIGHT, 8, EGL_NONE };
    const EGLint es3[] = { EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE };
    EGLSurface surface = eglCreatePbufferSurface(display, match, pbuffer);
    if (surface == EGL_NO_SURFACE) return TEXT("No EGL pbuffer");
    EGLContext context = eglCreateContext(display, match, EGL_NO_CONTEXT, es3);
    if (context == EGL_NO_CONTEXT || !eglMakeCurrent(display, surface, surface, context))
        return TEXT("No live EGL ES3 context");

    PFNGLCLEARCOLORPROC clear_colour = (PFNGLCLEARCOLORPROC) eglGetProcAddress("glClearColor");
    PFNGLCLEARPROC clear = (PFNGLCLEARPROC) eglGetProcAddress("glClear");
    PFNGLREADPIXELSPROC read = (PFNGLREADPIXELSPROC) eglGetProcAddress("glReadPixels");
    PFNGLGETERRORPROC error = (PFNGLGETERRORPROC) eglGetProcAddress("glGetError");
    if (!clear_colour || !clear || !read || !error) return TEXT("OpenGL ES entry point not found");

    unsigned char rgba[4] = {0, 0, 0, 0};
    clear_colour(0.75f, 0.125f, 0.25f, 1.0f);
    clear(GL_COLOR_BUFFER_BIT);
    read(3, 3, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
    GLenum gl_error = error();
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroyContext(display, context);
    eglDestroySurface(display, surface);
    if (gl_error != GL_NO_ERROR || abs((int)rgba[0]-191)>2 ||
        abs((int)rgba[1]-32)>2 || abs((int)rgba[2]-64)>2 || rgba[3] < 253) {
        char error_msg[90];
        snprintf(error_msg, sizeof(error_msg), "Unexpected pixel %u,%u,%u,%u GL error %u",
                 rgba[0], rgba[1], rgba[2], rgba[3], gl_error);
        return TEXT(error_msg);
    }
    char result[110];
    snprintf(result, sizeof(result), "AARCH64_MOBILEGLUES_LOADED\nMG_FRAME_RGBA_OK %u,%u,%u,%u",
             rgba[0], rgba[1], rgba[2], rgba[3]);
    return TEXT(result);
}
