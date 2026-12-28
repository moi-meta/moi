#include "bridge.h"
#include "services/system.h"

double moi_platform_preference(int kind) {
    JNIEnv *env = moi_jni_begin(4);
    if (!env) return 0;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID query = moi_jni_method(env, activity, "systemPreference", "(I)D");
    double value = query ? (*env)->CallDoubleMethod(env, activity, query, kind) : 0;
    return moi_jni_end(env) ? value : 0;
}

int moi_ui_reduced(void) {
    JNIEnv *env = (JNIEnv *)SDL_GetAndroidJNIEnv();
    if (!env) return 0;
    jclass cls = (*env)->FindClass(env, "android/animation/ValueAnimator");
    jmethodID method = cls ? (*env)->GetStaticMethodID(env, cls, "areAnimatorsEnabled", "()Z") : NULL;
    jboolean enabled = method ? (*env)->CallStaticBooleanMethod(env, cls, method) : JNI_TRUE;
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        enabled = JNI_TRUE;
    }
    if (cls) (*env)->DeleteLocalRef(env, cls);
    return !enabled;
}
