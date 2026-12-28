#include "bridge.h"
#include "runtime/integration.h"

int moi_system_action(int op, int id, const char *first, const char *second) {
    JNIEnv *env = moi_jni_begin(6);
    if (!env) return 0;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID send = moi_jni_method(env, activity, "systemAction", "(II[B[B)I");
    jbyteArray a = send ? moi_jni_bytes(env, first, SDL_strlen(first)) : NULL;
    jbyteArray b = a ? moi_jni_bytes(env, second, SDL_strlen(second)) : NULL;
    int result = b ? (*env)->CallIntMethod(env, activity, send, op, id, a, b) : 0;
    return moi_jni_end(env) ? result : 0;
}
