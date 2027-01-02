#include <jni.h>
#include <dlfcn.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
typedef jint (*create_vm)(JavaVM **, void **, void *);
JNIEXPORT jint JNICALL Java_io_sdvg_pocket_jvmprobe_VmService_runVm(
    JNIEnv *art, jclass type, jstring home, jstring jar, jstring work) {
    (void) type;
    const char *h=(*art)->GetStringUTFChars(art,home,NULL);
    const char *j=(*art)->GetStringUTFChars(art,jar,NULL);
    const char *w=(*art)->GetStringUTFChars(art,work,NULL);
    if(!h||!j||!w) return 1;
    char lib[PATH_MAX], homeArg[PATH_MAX+20], jarArg[PATH_MAX+25];
    if(snprintf(lib,sizeof lib,"%s/lib/server/libjvm.so",h)>=(int)sizeof lib||
       snprintf(homeArg,sizeof homeArg,"-Djava.home=%s",h)>=(int)sizeof homeArg||
       snprintf(jarArg,sizeof jarArg,"-Djava.class.path=%s",j)>=(int)sizeof jarArg) return 2;
    (void) setenv("JAVA_HOME",h,1);
    void *module=dlopen(lib,RTLD_NOW|RTLD_GLOBAL);
    if(!module)return 3;
    create_vm create=(create_vm)dlsym(module,"JNI_CreateJavaVM");
    if(!create)return 4;
    JavaVM *vm=NULL;
    JNIEnv *hot=NULL;
    JavaVMOption options[]={{homeArg,NULL},{jarArg,NULL},{"-Xms24m",NULL},{"-Xmx192m",NULL},{"-Djava.awt.headless=true",NULL}};
    JavaVMInitArgs args={JNI_VERSION_1_8,5,options,JNI_FALSE};
    if(create(&vm,(void**)&hot,&args)!=JNI_OK||!hot)return 5;
    jclass probe=(*hot)->FindClass(hot,"io/sdvg/fixture/OriginalProbe");
    if(!probe)return 6;
    jmethodID result=(*hot)->GetStaticMethodID(hot,probe,"result","(Ljava/lang/String;)Z");
    if(!result)return 7;
    jstring arg=(*hot)->NewStringUTF(hot,w);
    if(!arg)return 8;
    jboolean ok=(*hot)->CallStaticBooleanMethod(hot,probe,result,arg);
    if((*hot)->ExceptionCheck(hot))return 9;
    (*art)->ReleaseStringUTFChars(art,home,h);
    (*art)->ReleaseStringUTFChars(art,jar,j);
    (*art)->ReleaseStringUTFChars(art,work,w);
    return ok==JNI_TRUE?0:10;
}
