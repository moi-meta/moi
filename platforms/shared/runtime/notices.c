// One serial worker preserves replacement / withdrawal order. A slot belongs
// to the app until it consumes a result. The worker holds its own payload,
// never a Scheme pointer, so a timed out slot can be reused immediately.
#include "runtime/integration.h"

#ifndef MOI_NOTICE_TIMEOUT
#define MOI_NOTICE_TIMEOUT 3000
#endif
typedef struct {
    Sint64 token;
    Uint64 deadline;
    int op, id, result;
    char *title, *body;
} Notice;

typedef struct {
    SDL_Mutex *lock;
    SDL_Condition *ready;
    SDL_Thread *thread;
    Notice slots[16];
    bool closed, abandoned, finished;
} Mailbox;

static Mailbox *box;  // App thread only.
static Sint64 last_token;

static void clear(Notice *job) {
    SDL_free(job->title);
    SDL_free(job->body);
    SDL_zerop(job);
}
static void dispose(Mailbox *m) {
    SDL_DestroyCondition(m->ready);
    SDL_DestroyMutex(m->lock);
    SDL_free(m);
}

static int SDLCALL dispatch_notices(void *data) {
    Mailbox *m = data;
    SDL_LockMutex(m->lock);
    while (!m->closed) {
        Notice *next = NULL;
        for (int i = 0; i < 16; ++i) {
            Notice *n = m->slots + i;
            if (n->token && !n->result && (!next || n->token < next->token)) next = n;
        }
        if (!next) {
            SDL_WaitCondition(m->ready, m->lock);
            continue;
        }
        Notice work = *next;
        next->title = next->body = NULL;
        SDL_UnlockMutex(m->lock);
        int answer = 6;
        if (SDL_GetTicks() < work.deadline) {
            answer = moi_system_action(work.op, work.id, work.title, work.body);
            if (SDL_GetTicks() >= work.deadline) answer = 6;
        }
        SDL_free(work.title);
        SDL_free(work.body);
        SDL_LockMutex(m->lock);
        if (next->token == work.token && !next->result) next->result = answer + 1;
    }
    bool abandoned = m->abandoned;
    m->finished = true;
    SDL_SignalCondition(m->ready);
    SDL_UnlockMutex(m->lock);
    if (abandoned) dispose(m);
    return 0;
}

Sint64 moi_notice_start(int op, int id, const char *title, const char *body) {
    if ((op != MOI_NOTICE_STATUS && op != MOI_NOTIFY && op != MOI_CANCEL_NOTICE) ||
        !title || !body || SDL_strlen(title) > 480 || SDL_strlen(body) > 16384 ||
        last_token == SDL_MAX_SINT64) return 0;
#if defined(_WIN32) && !defined(MOI_NOTICE_TEST)
    if (op != MOI_NOTICE_STATUS && !moi_prepare_notice()) return 0;
#endif
    if (!box) {
        Mailbox *m = SDL_calloc(1, sizeof(Mailbox));
        if (!m) return 0;
        m->lock = SDL_CreateMutex();
        m->ready = SDL_CreateCondition();
        if (!m->lock || !m->ready ||
            !(m->thread = SDL_CreateThread(dispatch_notices, "moi-notices", m))) {
            dispose(m);
            return 0;
        }
        box = m;
    }
    char *a = SDL_strdup(title), *b = SDL_strdup(body);
    if (!a || !b) { SDL_free(a); SDL_free(b); return 0; }
    SDL_LockMutex(box->lock);
    for (int i = 0; i < 16; ++i) {
        Notice *n = box->slots + i;
        if (n->token) continue;
        *n = (Notice){++last_token, SDL_GetTicks() + MOI_NOTICE_TIMEOUT, op, id, 0, a, b};
        SDL_SignalCondition(box->ready);
        SDL_UnlockMutex(box->lock);
        return last_token;
    }
    SDL_UnlockMutex(box->lock);
    SDL_free(a);
    SDL_free(b);
    return -1;
}

// 0 pending, 1..8 terminal. Consume before invoking the callback.
int moi_notice_take(Sint64 token, int cancel) {
    if (!box || token <= 0) return 0;
    SDL_LockMutex(box->lock);
    int result = 0;
    for (int i = 0; i < 16; ++i) {
        Notice *n = box->slots + i;
        if (n->token != token) continue;
        result = cancel ? 8 : n->result;
        if (!result && SDL_GetTicks() >= n->deadline) result = 7;
        if (result) clear(n);
        break;
    }
    SDL_UnlockMutex(box->lock);
    return result;
}

void moi_notices_shutdown(void) {
    Mailbox *m = box;
    if (!m) return;
    box = NULL;
    SDL_LockMutex(m->lock);
    m->closed = true;
    for (int i = 0; i < 16; ++i) clear(m->slots + i);
    SDL_SignalCondition(m->ready);
    if (!m->finished) SDL_WaitConditionTimeout(m->ready, m->lock, 100);
    bool finished = m->finished;
    m->abandoned = !finished;
    SDL_Thread *thread = m->thread;
    SDL_UnlockMutex(m->lock);
    if (!finished) { SDL_DetachThread(thread); return; }
    SDL_WaitThread(thread, NULL);
    dispose(m);
}
