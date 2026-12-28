#include "bridge.h"
#include "services/system.h"

void moi_haptic(void) {
    JNIEnv *env = moi_jni_begin(4);
    if (!env) return;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID tap = moi_jni_method(env, activity, "tapFeedback", "()V");
    if (tap) (*env)->CallVoidMethod(env, activity, tap);
    if (!moi_jni_end(env)) SDL_LogWarn(SDL_LOG_CATEGORY_APPLICATION, "moi: haptics unavailable");
}
