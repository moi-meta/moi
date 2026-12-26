#include "bridge.h"
#include "runtime/events.h"

// Byte arrays preserve standard UTF-8, including non-BMP characters, in both
// directions. No JNI reference or Scheme value crosses a thread boundary.
int moi_view_scene(const unsigned char *data, int length) {
    if (!data || length <= 0 || length > 262144) return 0;
    JNIEnv *env = moi_jni_begin(5);
    if (!env) return 0;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID send = moi_jni_method(env, activity, "publishViews", "([B)V");
    jbyteArray bytes = send ? (*env)->NewByteArray(env, length) : NULL;
    if (bytes) {
        (*env)->SetByteArrayRegion(env, bytes, 0, length, (const jbyte *)data);
        if (!(*env)->ExceptionCheck(env)) (*env)->CallVoidMethod(env, activity, send, bytes);
    }
    return moi_jni_end(env) && bytes != NULL;
}

JNIEXPORT jboolean JNICALL Java_org_moi_scheme_MoiViews_post(
    JNIEnv *env, jclass cls, jbyteArray bytes) {
    (void)cls;
    char text[MOI_VIEW_MESSAGE];
    int length = bytes ? (*env)->GetArrayLength(env, bytes) : 0;
    if (length <= 0 || length >= MOI_VIEW_MESSAGE) return JNI_FALSE;
    (*env)->GetByteArrayRegion(env, bytes, 0, length, (jbyte *)text);
    if ((*env)->ExceptionCheck(env)) return JNI_FALSE;
    text[length] = 0;
    return moi_post_view(text);
}

static int send_command(Sint64 mount, Sint64 id, const char *name, const void *data, int length, int timeout) {
    JNIEnv *env = moi_jni_begin(6);
    if (!env) return 0;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID send = moi_jni_method(env, activity, "serviceCommand", "(JJLjava/lang/String;[BI)Z");
    jstring method = send && name ? (*env)->NewStringUTF(env, name) : NULL;
    jbyteArray bytes = method ? moi_jni_bytes(env, data, length) : NULL;
    bool posted = send && (!name || bytes) && (*env)->CallBooleanMethod(
        env, activity, send, (jlong)mount, (jlong)id, method, bytes, timeout);
    return moi_jni_end(env) && posted;
}

Sint64 moi_service_command(Sint64 mount, const char *name, const void *bytes, int size, int timeout) {
    if (!name || !*name || size < 0 || size > MOI_SERVICE_LIMIT || timeout <= 0) return 0;
    Sint64 token = moi_service_reserve(mount);
    if (token && !send_command(mount, token, name, bytes, size, timeout)) {
        moi_service_finish(token, 0, NULL, 0);
        return 0;
    }
    return token;
}

int moi_service_cancel(Sint64 token) {
    if (!moi_service_mark_cancelled(token, true)) return 0;
    if (send_command(0, token, NULL, NULL, 0, 0)) return 1;
    moi_service_mark_cancelled(token, false);
    return 0;
}

JNIEXPORT jboolean JNICALL Java_org_moi_scheme_MoiViews_finishCommand(
    JNIEnv *env, jclass cls, jlong token, jint status, jbyteArray bytes) {
    (void)cls;
    int length = bytes ? (*env)->GetArrayLength(env, bytes) : 0;
    if (length > MOI_SERVICE_LIMIT) return JNI_FALSE;
    void *data = length ? SDL_malloc(length) : NULL;
    if (length && !data) return moi_service_finish(token, 2, NULL, 0);
    if (length) (*env)->GetByteArrayRegion(env, bytes, 0, length, (jbyte *)data);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        SDL_free(data);
        return moi_service_finish(token, 2, NULL, 0);
    }
    return moi_service_finish(token, status, data, length);
}
