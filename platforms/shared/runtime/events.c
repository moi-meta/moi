#include "runtime/events.h"
#include "runtime/integration.h"
#ifdef MOI_SERVICE_PROBE
#include "../../../tests/native-events.h"
#endif

// Callbacks can arrive before surface creation or while paused. Only
// the app thread reads the delivered strings. Preserve per-kind limits.
typedef struct {
    unsigned head, count, capacity, stride;
    char *data;
} Queue;

static char links[8][8193], current_link[sizeof(links[0])];
static int intent_codes[SDL_arraysize(links)];
static char actions[32][MOI_ACTION_SIZE];
#define QUEUE(storage) {0, 0, SDL_arraysize(storage), sizeof(storage[0]), (char *)storage}
static Queue intents = QUEUE(links), commands = QUEUE(actions);
#if defined(MOI_EMBEDDED_VIEWS) || defined(MOI_DESKTOP_SERVICES)
static char messages[32][MOI_VIEW_MESSAGE], current_view[MOI_VIEW_MESSAGE];
static Queue views = QUEUE(messages);
// Reserve terminal capacity at admission. A flood of view notifications
// cannot strand a command. Only the SDL thread consumes delivered bytes.
typedef struct {
    Sint64 mount, token;
    void *data;
    int status, length;
    bool cancelling;
} Reply;
static Reply requests[16], delivered;
static unsigned completed[SDL_arraysize(requests)], ready_count, ready_head;
static Sint64 serial;
#endif
static SDL_SpinLock lock;
static bool running;
static Uint32 wake_type;
#ifdef __ANDROID__
static SDL_Semaphore *input_ready;
static SDL_AtomicInt waiting;
#endif

static bool put(Queue *q, const char *text) {
    if (q->count == q->capacity) return false;
    unsigned tail = (q->head + q->count) % q->capacity;
    SDL_strlcpy(q->data + tail * q->stride, text, q->stride);
    ++q->count;
    return true;
}

static bool take(Queue *q, char *out) {
    if (!q->count) return false;
    SDL_strlcpy(out, q->data + q->head * q->stride, q->stride);
    q->head = (q->head + 1) % q->capacity;
    --q->count;
    return true;
}

void moi_events_start(void) {
#ifdef __ANDROID__
    SDL_Semaphore *ready = SDL_CreateSemaphore(0);
#endif
    wake_type = SDL_RegisterEvents(1);
    SDL_LockSpinlock(&lock);
#ifdef __ANDROID__
    input_ready = ready;
#endif
    running = true;
    SDL_UnlockSpinlock(&lock);
}

void moi_events_stop(void) {
    // Remove the SDL lifecycle watch before releasing its semaphore.
    SDL_LockSpinlock(&lock);
    running = false;
    intents.head = intents.count = commands.head = commands.count = 0;
#if defined(MOI_EMBEDDED_VIEWS) || defined(MOI_DESKTOP_SERVICES)
    views.head = views.count = 0;
    for (unsigned i = 0; i < SDL_arraysize(requests); i++) SDL_free(requests[i].data);
    SDL_zeroa(requests);
    SDL_free(delivered.data);
    SDL_zero(delivered);
    ready_count = ready_head = 0;
#endif
    current_link[0] = 0;
#ifdef __ANDROID__
    SDL_Semaphore *ready = input_ready;
    SDL_SetAtomicInt(&waiting, 0);
    input_ready = NULL;
#endif
    SDL_UnlockSpinlock(&lock);
#ifdef __ANDROID__
    if (ready) SDL_DestroySemaphore(ready);
#endif
}

#ifdef __ANDROID__
void moi_notify_input(void) {
    if (SDL_CompareAndSwapAtomicInt(&waiting, 1, 0)) SDL_SignalSemaphore(input_ready);
}

// Arm first, then check both queues. A racing producer either wakes
// the waiter or leaves a pending item visible before it sleeps.
bool moi_arm_wait(void) {
    if (!input_ready) return false;
    SDL_SetAtomicInt(&waiting, 1);
    return true;
}
void moi_finish_wait(int ms) {
    if (ms) SDL_WaitSemaphoreTimeout(input_ready, ms);
    SDL_SetAtomicInt(&waiting, 0);
}
#endif

// Cold intents can arrive before SDL_Init. Keep their type beside the
// string so Unicode document paths never pass through the Scheme reader.
static bool queue_intent(const char *text, int code) {
    SDL_LockSpinlock(&lock);
    unsigned tail = (intents.head + intents.count) % intents.capacity;
    bool accepted = put(&intents, text);
    if (accepted) {
        intent_codes[tail] = code;
#ifdef __ANDROID__
        if (running) moi_notify_input();
#endif
    }
    SDL_UnlockSpinlock(&lock);
    return accepted;
}
bool moi_queue_link(const char *uri) {
    if (!uri || !*uri || SDL_strlen(uri) > MOI_LINK_LENGTH) return false;
    for (const unsigned char *p = (const unsigned char *)uri; *p; ++p)
        if (*p < 33 || *p > 126) return false;
    return queue_intent(uri, 7);
}
void moi_queue_document(const char *locator) {
    if (locator && *locator && SDL_strlen(locator) < sizeof(current_link)) queue_intent(locator, 11);
}
const char *moi_link(void) { return current_link; }

// Notifications carry no Scheme values. Push outside the queue lock
// because SDL invokes event watches synchronously, including on Android.
void moi_wake(void) {
    if (wake_type) {
        SDL_Event event = {0};
        event.type = wake_type;
        event.user.data1 = &commands;
        SDL_PushEvent(&event);
    }
}

void moi_post_action(const char *format, int id) {
    char text[MOI_ACTION_SIZE];
    int length = SDL_snprintf(text, sizeof(text), format, id);
    if (length <= 0 || length >= (int)sizeof(text)) return;
    SDL_LockSpinlock(&lock);
    bool queued = running && put(&commands, text);
    bool wake = queued && commands.count == 1;
#ifdef __ANDROID__
    if (wake) moi_notify_input();
#endif
    SDL_UnlockSpinlock(&lock);
#ifndef __ANDROID__
    if (wake) moi_wake();
#endif
}

bool moi_events_wake(const SDL_Event *event) {
    return event->type == wake_type && event->user.data1 == &commands;
}

#if defined(MOI_EMBEDDED_VIEWS) || defined(MOI_DESKTOP_SERVICES)
bool moi_post_view(const char *text) {
    SDL_LockSpinlock(&lock);
    bool queued = running && put(&views, text);
    bool wake = queued && views.count == 1;
#ifdef __ANDROID__
    if (wake) moi_notify_input();
#endif
    SDL_UnlockSpinlock(&lock);
#ifndef __ANDROID__
    if (wake) moi_wake();
#endif
    return queued;
}
const char *moi_view_event(void) { return current_view; }

Sint64 moi_service_reserve(Sint64 mount) {
    Sint64 id = 0;
    SDL_LockSpinlock(&lock);
    for (unsigned i = 0; running && i < SDL_arraysize(requests); ++i) {
        if (requests[i].token) continue;
        requests[i].mount = mount;
        requests[i].token = id = ++serial;
        break;
    }
    SDL_UnlockSpinlock(&lock);
    return id;
}

bool moi_service_finish(Sint64 token, int status, void *owned, int length) {
    bool accepted = false;
    SDL_LockSpinlock(&lock);
    for (unsigned i = 0; token > 0 && i < SDL_arraysize(requests); ++i) {
        Reply *r = requests + i;
        if (r->token != token || r->status) continue;
        if (!status) { // JNI submission failed before the host accepted it.
            SDL_zero(*r);
            break;
        }
        r->status = status;
        r->data = owned;
        r->length = length;
        completed[(ready_head + ready_count++) % SDL_arraysize(completed)] = i;
        accepted = true;
#ifdef __ANDROID__
        moi_notify_input();
#endif
        break;
    }
    SDL_UnlockSpinlock(&lock);
    if (!accepted) SDL_free(owned);
#ifndef __ANDROID__
    if (accepted) moi_wake();
#endif
    return accepted;
}

bool moi_service_mark_cancelled(Sint64 token, bool value) {
    bool changed = false;
    SDL_LockSpinlock(&lock);
    for (unsigned i = 0; token > 0 && i < SDL_arraysize(requests); ++i) {
        Reply *r = requests + i;
        if (r->token == token && !r->status && r->cancelling != value) {
            r->cancelling = value;
            changed = true;
            break;
        }
    }
    SDL_UnlockSpinlock(&lock);
    return changed;
}

int moi_service_bytes(void *out, int length) {
    if (length != delivered.length || length < 0 || (length && !out)) return 0;
    if (length) SDL_memcpy(out, delivered.data, length);
    SDL_free(delivered.data);
    SDL_zero(delivered);
    return 1;
}
#endif

bool moi_events_pending(void) {
    SDL_LockSpinlock(&lock);
    bool pending = intents.count || commands.count;
#if defined(MOI_EMBEDDED_VIEWS) || defined(MOI_DESKTOP_SERVICES)
    pending = pending || views.count || ready_count;
#endif
    SDL_UnlockSpinlock(&lock);
    return pending;
}

int moi_events_next(char *action) {
    SDL_LockSpinlock(&lock);
    int kind = intent_codes[intents.head];
    int code = take(&intents, current_link) ? kind : take(&commands, action) ? 8 : 0;
#if defined(MOI_EMBEDDED_VIEWS) || defined(MOI_DESKTOP_SERVICES)
    if (!code && ready_count) {
        Reply *r = &requests[completed[ready_head]];
        ready_head = (ready_head + 1) % SDL_arraysize(completed);
        --ready_count;
        SDL_free(delivered.data);
        delivered = *r;
        SDL_zero(*r);
        SDL_snprintf(current_view, sizeof current_view, "[%lld,%lld,%d,%d]",
                     (long long)delivered.mount, (long long)delivered.token,
                     delivered.status, delivered.length);
        code = 10;
    } else if (!code && take(&views, current_view)) code = 10;
#endif
    SDL_UnlockSpinlock(&lock);
    return code;
}
