#pragma once
#include <SDL3/SDL.h>
#ifdef __cplusplus
extern "C" {
#endif

// The SDL thread owns these callbacks. Copy borrowed strings and bytes before
// returning. Perform blocking operations on a worker. close invalidates the
// mount and must stop all callbacks before unloading the application.
typedef struct {
    void *(*open)(Sint64 mount);
    void (*update)(void *state, const char *settings, bool rtl);
    void (*command)(void *state, Sint64 token, const char *name, const void *bytes, int size, int timeout_ms);
    void (*cancel)(void *state, Sint64 token);
    void (*active)(void *state, bool foreground);
    void (*close)(void *state);
} MoiDesktopService;

// Thread safe. Copies at most 1 MiB. False means invalid or no longer pending.
bool moi_service_reply(Sint64 token, bool success, const void *bytes, int size);
// Best effort UTF-8 notification. The escaped envelope must fit in 4096 bytes.
bool moi_service_emit(Sint64 mount, const char *kind, const char *data);
#ifdef __cplusplus
}
#endif
