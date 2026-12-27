#include "services/documents/documents.h"
#include "bridge.h"

MoiDocumentReply *moi_document_request(int op, const char *value, const void *input, int n) {
    JNIEnv *env = moi_jni_begin(12);
    if (!env) return NULL;
    MoiDocumentReply *r = NULL;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID method = moi_jni_method(env, activity, "documentRequest", "(I[B[BI)[B");
    jbyteArray path = method ? moi_jni_bytes(env, value, SDL_strlen(value)) : NULL;
    jbyteArray data = NULL;
    if (!path) goto done;
    if (op == MOI_DOC_WRITE_DOCUMENT) {
        data = moi_jni_bytes(env, input, n);
        if (!data) goto done;
    }
    jbyteArray result = (*env)->CallObjectMethod(env, activity, method, op, path, data, n);
    if (result && !(*env)->ExceptionCheck(env)) {
        int length = (*env)->GetArrayLength(env, result);
        r = moi_document_allocate(length);
        if (r && length) (*env)->GetByteArrayRegion(env, result, 0, length, (jbyte *)r->bytes);
    }
done:
    if (!moi_jni_end(env)) { SDL_free(r); return NULL; }
    return r;
}

void *moi_document_open(const char *uri, int writing) {
    JNIEnv *env = moi_jni_begin(8);
    if (!env) return NULL;
    jobject activity = SDL_GetAndroidActivity();
    jmethodID open = moi_jni_method(env, activity, "documentStream", "([BZ)Ljava/io/Closeable;");
    jbyteArray path = open ? moi_jni_bytes(env, uri, SDL_strlen(uri)) : NULL;
    jobject stream = path ? (*env)->CallObjectMethod(env, activity, open, path, (jboolean)writing) : NULL;
    jobject result = stream && !(*env)->ExceptionCheck(env) ? (*env)->NewGlobalRef(env, stream) : NULL;
    return moi_jni_end(env) ? result : NULL;
}

int moi_document_transfer(void *stream, void *memory, int size, int writing) {
    if (!stream || !memory || size <= 0 || size > 32768) return -1;
    JNIEnv *env = moi_jni_begin(8);
    if (!env) return -1;
    int n = -1;
    jmethodID method = writing ? moi_jni_method(env, stream, "write", "([B)V")
                               : moi_jni_method(env, stream, "read", "([B)I");
    if (method) {
        jbyteArray bytes = writing ? moi_jni_bytes(env, memory, size) : (*env)->NewByteArray(env, size);
        if (bytes && writing) {
            (*env)->CallVoidMethod(env, stream, method, bytes);
            n = size;
        } else if (bytes) {
            int count = (*env)->CallIntMethod(env, stream, method, bytes);
            if (count == -1) n = 0;
            if (count > 0 && count <= size && !(*env)->ExceptionCheck(env)) {
                (*env)->GetByteArrayRegion(env, bytes, 0, count, memory);
                n = count;
            }
        }
    }
    return moi_jni_end(env) ? n : -1;
}

int moi_document_finish(void *stream) {
    JNIEnv *env = moi_jni_begin(4);
    if (!env) return 0;
    jmethodID close = moi_jni_method(env, stream, "close", "()V");
    if (close) (*env)->CallVoidMethod(env, stream, close);
    (*env)->DeleteGlobalRef(env, stream);
    return moi_jni_end(env) && close;
}

// The activity owns pending Android picker requests.
void moi_documents_shutdown(void) {}
