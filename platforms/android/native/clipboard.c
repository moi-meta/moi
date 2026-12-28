#include "bridge.h"
#include "input/clipboard.h"
#include "runtime/integration.h"

int moi_put_html(const char *plain, const char *html) { return moi_system_action(MOI_PUT_HTML, 0, plain, html); }
char *moi_read_html(void) {
    JNIEnv *env = moi_jni_begin(4);
    if (!env) return NULL;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID read = moi_jni_method(env, activity, "readHtml", "()[B");
    jbyteArray bytes = read ? (*env)->CallObjectMethod(env, activity, read) : NULL;
    char *result = NULL;
    if (bytes && !(*env)->ExceptionCheck(env)) {
        int n = (*env)->GetArrayLength(env, bytes);
        if (n <= 16777216 && (result = SDL_malloc(n+1))) {
            (*env)->GetByteArrayRegion(env, bytes, 0, n, (jbyte *)result);
            result[n] = 0;
        }
    }
    if (!moi_jni_end(env)) { SDL_free(result); return NULL; }
    return result;
}
