#include <scheme.h>
#include <SDL3/SDL_timer.h>
#include "services/network/network.h"

int moi_net_fail(Transport *t, const char *reason) {
    snprintf(t->error, sizeof(t->error), "%s", reason);
    return -1;
}

static void moi_net_free(Transport *t) {
    moi_net_close(t);
    free(t->input);
    free(t->output);
    free(t->headers);
    free(t);
}

static Transport *moi_net_create(const char *method, const char *url, const char *fields,
                                 int timeout, int limit) {
    size_t m = strlen(method) + 1, n = strlen(url) + 1, k = strlen(fields) + 1;
    Transport *t = calloc(1, sizeof(*t) + m + n + k);
    if (!t) return NULL;
    t->timeout = timeout;
    t->limit = limit;
    t->method = memcpy(t + 1, method, m);
    t->url = memcpy(t->method + m, url, n);
    t->fields = memcpy(t->url + n, fields, k);
    return t;
}

static int moi_net_upload(Transport *t, const unsigned char *bytes, int length) {
    free(t->input);
    t->input = NULL;
    if (length) {
        t->input = malloc(length);
        if (!t->input) return moi_net_fail(t, "cannot allocate upload");
        memcpy(t->input, bytes, length);
    }
    t->length = length;
    return 0;
}

static const char *moi_net_error(Transport *t) { return t->error; }

// Incremental requests keep a single native buffer outside the moving
// Scheme heap. The caller owns the byte budget, including the EOF probe.
enum { BLOCK_SIZE = 32768 };
static int moi_net_stream(Transport *t) {
    t->streaming = 1;
    t->output = malloc(BLOCK_SIZE);
    if (!t->output) return moi_net_fail(t, "cannot allocate stream buffer");
    t->deadline = SDL_GetTicks() + t->timeout;
    return moi_net_execute(t);
}

static int moi_net_read(Transport *t, int capacity) {
    uint64_t now = SDL_GetTicks();
    if (!t->streaming || capacity <= 0 || capacity > BLOCK_SIZE)
        return moi_net_fail(t, "invalid stream read");
    if (now >= t->deadline) return moi_net_fail(t, "network timeout");
    t->timeout = (int)(t->deadline - now);
    int n = moi_net_next(t, capacity);
    if (n < 0) return n;
    if (n > capacity) return moi_net_fail(t, "invalid response chunk");
    if (SDL_GetTicks() >= t->deadline) return moi_net_fail(t, "network timeout");
    return t->size = n;
}
static int moi_net_size(Transport *t, int headers) { return headers ? t->header_size : t->size; }

static void moi_net_copy(Transport *t, int headers, unsigned char *out) {
    int length = moi_net_size(t, headers);
    if (length) memcpy(out, headers ? t->headers : t->output, length);
}

void moi_network_register(void) {
#define BIND(name) Sforeign_symbol(#name, (void *)name)
    BIND(moi_net_create); BIND(moi_net_upload); BIND(moi_net_execute); BIND(moi_net_free);
    BIND(moi_net_send); BIND(moi_net_receive);
    BIND(moi_net_stream); BIND(moi_net_read);
    BIND(moi_net_size); BIND(moi_net_copy); BIND(moi_net_error);
#undef BIND
}
