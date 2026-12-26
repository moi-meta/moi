#include "moi_plugin.h"
#include "moi_service.h"
const MoiPluginV2 moi_test_service_plugin = {0};

static void *start(Sint64 id) {
    Sint64 *p = SDL_malloc(sizeof *p);
    *p = id;
    return p;
}
static void update(void *p, const char *settings, bool rtl) {
    if (!rtl && !SDL_strcmp(settings, "hello"))
        moi_service_emit(*(Sint64 *)p, "ready", "a\"b\nc");
}
static void cancel(void *p, Sint64 id) {
    if (moi_service_reply(id, true, "late", 4)) SDL_TriggerBreakpoint();
}
static void command(void *p, Sint64 id, const char *name, const void *b, int n, int ms) {
    if (!SDL_strcmp(name, "echo")) moi_service_reply(id, true, b, n);
    if (!SDL_strcmp(name, "expire")) SDL_Delay(3);
}
const MoiDesktopService moi_service_test_echo = {start, update, command, cancel, NULL, SDL_free};
