#include "desktop_services.h"
#include "events.h"
#include "moi_service.h"
#include "desktop-services.inc"

// The old and new scenes can briefly coexist. A mount ID is never reused.
// Only the SDL thread manipulates providers. Workers race solely to claim
// request IDs, never dereference a provider or call into Scheme.
typedef struct {
    Sint64 id;
    const MoiDesktopService *api;
    void *state;
    bool seen;
} Mount;
typedef struct { Sint64 id, token; Uint64 deadline; } Pending;
static Mount mounts[128];
static Pending pending[16];
static SDL_SpinLock guard;
static bool foreground = true;

static bool claim(Sint64 token, Sint64 *id) {
    bool found = false;
    SDL_LockSpinlock(&guard);
    for (unsigned i = 0; token > 0 && i < SDL_arraysize(pending); i++) {
        if (pending[i].token == token) {
            if (id) *id = pending[i].id;
            SDL_zero(pending[i]);
            found = true;
            break;
        }
    }
    SDL_UnlockSpinlock(&guard);
    return found;
}

bool moi_service_reply(Sint64 token, bool success, const void *bytes, int size) {
    if (size < 0 || size > MOI_SERVICE_LIMIT || (size && !bytes) || !claim(token, NULL)) return false;
    void *copy = size ? SDL_malloc(size) : NULL;
    if (size && !copy) return moi_service_finish(token, 2, NULL, 0);
    if (size) SDL_memcpy(copy, bytes, size);
    return moi_service_finish(token, success ? 1 : 2, copy, size);
}

static char *quote(char *p, char *end, const char *s) {
    if (p >= end || !s) return NULL;
    *p++ = '"';
    for (const unsigned char *c = (const unsigned char *)s; *c; ++c) {
        if (*c < 32) {
            if (end - p < 7) return NULL;
            p += SDL_snprintf(p, 7, "\\u%04x", (unsigned)*c);
        } else {
            if (*c == '\\' || *c == '"') {
                if (p >= end) return NULL;
                *p++ = '\\';
            }
            if (p >= end) return NULL;
            *p++ = *c;
        }
    }
    if (p >= end) return NULL;
    *p++ = '"';
    return p;
}

bool moi_service_emit(Sint64 mount, const char *kind, const char *data) {
    char text[MOI_VIEW_MESSAGE], *end = text + sizeof text;
    char *p = text + SDL_snprintf(text, sizeof text, "[%lld,", (long long)mount);
    p = quote(p, end, kind);
    if (!p || p >= end) return false;
    *p++ = ',';
    p = quote(p, end, data);
    if (!p || end - p < 2) return false;
    *p++ = ']';
    *p = 0;
    return moi_post_view(text);
}

static Mount *lookup(Sint64 id) {
    for (unsigned i = 0; i < SDL_arraysize(mounts); ++i)
        if (mounts[i].id == id) return mounts + i;
    return NULL;
}

void moi_desktop_service(Sint64 id, const char *type, const char *settings, int rtl) {
    Mount *m = lookup(id);
    if (!m) {
        const MoiDesktopService *api = NULL;
        for (unsigned i = 0; i < SDL_arraysize(providers); ++i)
            if (!SDL_strcmp(providers[i].name, type)) api = providers[i].api;
        if (!api || !api->open || !api->command || !api->close || !(m = lookup(0))) {
            moi_service_emit(id, "error", "unsupported");
            return;
        }
        m->state = api->open(id);
        if (!m->state) {
            moi_service_emit(id, "error", "open-failed");
            return;
        }
        m->id = id;
        m->api = api;
        if (!foreground && api->active) api->active(m->state, false);
    }
    m->seen = true;
    if (m->api->update) m->api->update(m->state, settings, rtl != 0);
}

Sint64 moi_service_command(Sint64 id, const char *name, const void *bytes, int size, int timeout) {
    Mount *m = lookup(id);
    if (!m || !id || size < 0 || size > MOI_SERVICE_LIMIT || timeout <= 0) return 0;
    Sint64 token = moi_service_reserve(id);
    if (!token) return 0;
    Uint64 deadline = SDL_GetTicks() + timeout;
    SDL_LockSpinlock(&guard);
    // Each pending command owns a reserved terminal slot.
    for (unsigned i = 0; i < SDL_arraysize(pending); ++i) {
        if (!pending[i].token) {
            pending[i].id = id;
            pending[i].token = token;
            pending[i].deadline = deadline;
            break;
        }
    }
    SDL_UnlockSpinlock(&guard);
    m->api->command(m->state, token, name, bytes, size, timeout);
    return token;
}

static int abort_request(Sint64 token, int status) {
    Sint64 id;
    if (!claim(token, &id)) return 0;
    Mount *m = lookup(id);
    if (m && m->api->cancel) m->api->cancel(m->state, token);
    return moi_service_finish(token, status, NULL, 0);
}

int moi_service_cancel(Sint64 token) { return abort_request(token, 3); }

static int sweep(Sint64 detached, int ms) {
    Uint64 now = SDL_GetTicks();
    Sint64 tokens[SDL_arraysize(pending)];
    int count = 0;
    SDL_LockSpinlock(&guard);
    for (unsigned i = 0; i < SDL_arraysize(pending); ++i) {
        Pending p = pending[i];
        if (!p.token) continue;
        if (detached ? p.id == detached : p.deadline <= now) tokens[count++] = p.token;
        else if (!detached && ms > 0) ms = SDL_min(ms, (int)(p.deadline - now));
    }
    SDL_UnlockSpinlock(&guard);
    for (int i = 0; i < count; ++i) abort_request(tokens[i], detached ? 3 : 4);
    return ms;
}

int moi_desktop_poll(int ms) { return sweep(0, ms); }

void moi_desktop_commit(void) {
    for (unsigned i = 0; i < SDL_arraysize(mounts); ++i) {
        Mount *m = mounts + i;
        if (m->seen) m->seen = false;
        else if (m->id) {
            sweep(m->id, 0);
            m->api->close(m->state);
            SDL_zero(*m);
        }
    }
}

void moi_desktop_active(bool active) {
    foreground = active;
    for (unsigned i = 0; i < SDL_arraysize(mounts); ++i) {
        Mount *m = mounts + i;
        if (m->id && m->api->active) m->api->active(m->state, active);
    }
}
