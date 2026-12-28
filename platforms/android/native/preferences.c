#include "bridge.h"
#include "services/system.h"

double moi_platform_preference(int kind) {
    JNIEnv *env = moi_jni_begin(4);
    if (!env) return MOI_NO_PREFERENCE;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID query = moi_jni_method(env, activity, "systemPreference", "(I)D");
    double value = query ? (*env)->CallDoubleMethod(env, activity, query, kind) : MOI_NO_PREFERENCE;
    return moi_jni_end(env) ? value : MOI_NO_PREFERENCE;
}
