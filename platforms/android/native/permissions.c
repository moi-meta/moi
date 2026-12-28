#include "bridge.h"
#include "services/system.h"

enum { IDLE, REQUESTING, APPROVED, REJECTED, CAPTURE_PROMPT };
static SDL_AtomicInt permission;

#ifdef MOI_CAMERA
int moi_camera_permission_status(void) {
    if (SDL_GetAtomicInt(&permission) != IDLE) return MOI_BUSY;
    JNIEnv *env = moi_jni_begin(4);
    if (!env) return MOI_UNAVAILABLE;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID check = moi_jni_method(env, activity, "checkSelfPermission", "(Ljava/lang/String;)I");
    jstring name = check ? (*env)->NewStringUTF(env, "android.permission.CAMERA") : NULL;
    int status = MOI_UNAVAILABLE;
    if (name) status = (*env)->CallIntMethod(env, activity, check, name) == 0 ? MOI_GRANTED : MOI_DENIED;
    return moi_jni_end(env) ? status : MOI_UNAVAILABLE;
}

int moi_request_camera_permission(void) { return moi_request_permission("android.permission.CAMERA"); }

// Capture owns its own result, but shares the one OS prompt slot.
int moi_claim_camera_prompt(void) {
    return SDL_CompareAndSwapAtomicInt(&permission, IDLE, CAPTURE_PROMPT);
}
void moi_finish_camera_prompt(void) {
    SDL_CompareAndSwapAtomicInt(&permission, CAPTURE_PROMPT, IDLE);
}
#endif

// No callback crosses into Scheme. One outstanding request, including the
// window between receiving a result and consuming it on the SDL thread.
static void SDLCALL answered(void *data, const char *name, bool granted) {
    (void)data;
    (void)name;
    SDL_SetAtomicInt(&permission, granted ? APPROVED : REJECTED);
}

int moi_request_permission(const char *name) {
    if (!SDL_CompareAndSwapAtomicInt(&permission, IDLE, REQUESTING)) return -1;
    if (SDL_RequestAndroidPermission(name, answered, NULL)) return 1;
    SDL_SetAtomicInt(&permission, IDLE);
    return 0;
}

int moi_permission_result(void) {
    int result = SDL_GetAtomicInt(&permission);
    if (result != APPROVED && result != REJECTED) return 0;
    SDL_SetAtomicInt(&permission, IDLE);
    return result == APPROVED ? 1 : -1;
}
