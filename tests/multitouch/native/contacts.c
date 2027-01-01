#include "moi_plugin.h"

static SDL_WindowID window_id;

static bool finger(Uint32 type, SDL_FingerID id, float x) {
    SDL_Event event = {0};
    event.tfinger.type = type;
    event.tfinger.windowID = window_id;
    event.tfinger.fingerID = id;
    event.tfinger.touchID = 0x100000005ULL;
    event.tfinger.x = x;
    event.tfinger.y = .5f;
    return SDL_PushEvent(&event);
}

static bool mouse(Uint32 type, SDL_MouseID which) {
    SDL_Event event = {0};
    int w, h;
    if (!SDL_GetWindowSize(SDL_GetWindowFromID(window_id), &w, &h)) return false;
    event.button.type = type;
    event.button.windowID = window_id;
    event.button.which = which;
    event.button.button = SDL_BUTTON_LEFT;
    event.button.x = w * .5f;
    event.button.y = h * .5f;
    return SDL_PushEvent(&event);
}

static int inject(void) {
    // The low 32 bits of these two fingers are identical. Release and
    // reuse the first ID to check normal button activation after a pinch.
    return finger(SDL_EVENT_FINGER_DOWN, 3, .25f) &&
           finger(SDL_EVENT_FINGER_DOWN, 0x100000003ULL, .5f) &&
           finger(SDL_EVENT_FINGER_MOTION, 0x100000003ULL, .75f) &&
           finger(SDL_EVENT_FINGER_CANCELED, 3, .25f) &&
           finger(SDL_EVENT_FINGER_UP, 0x100000003ULL, .75f) &&
           finger(SDL_EVENT_FINGER_DOWN, 3, .5f) &&
           finger(SDL_EVENT_FINGER_UP, 3, .5f) &&
           mouse(SDL_EVENT_MOUSE_BUTTON_DOWN, SDL_TOUCH_MOUSEID) &&
           mouse(SDL_EVENT_MOUSE_BUTTON_UP, SDL_TOUCH_MOUSEID) &&
           mouse(SDL_EVENT_MOUSE_BUTTON_DOWN, 42) &&
           mouse(SDL_EVENT_MOUSE_BUTTON_UP, 42);
}

// Submit a single ordered batch so a platform event can't split the
// samples. Encode the sequence in the timestamp to test which move and
// time the real slider received, independent of display scale.
static int inject_drags(void) {
    // Each run ends at the indicated sample, inclusive. See expected in
    // tests/multitouch.ss. The key release is an unrelated queue barrier.
    static const struct { int last; Uint32 type; Uint64 device; SDL_FingerID finger; } runs[] = {
        {1, SDL_EVENT_FINGER_DOWN, 1, 1},
        {3, SDL_EVENT_FINGER_MOTION, 1, 1},
        {4, SDL_EVENT_MOUSE_MOTION, SDL_TOUCH_MOUSEID, 0},
        {6, SDL_EVENT_FINGER_MOTION, 1, 1},
        {7, SDL_EVENT_FINGER_DOWN, 1, 2},
        {10, SDL_EVENT_FINGER_MOTION, 1, 1},
        {11, SDL_EVENT_FINGER_CANCELED, 1, 2},
        {14, SDL_EVENT_FINGER_MOTION, 1, 1},
        {15, SDL_EVENT_KEY_UP, 0, 0},
        {80, SDL_EVENT_FINGER_MOTION, 1, 1},
        {81, SDL_EVENT_FINGER_UP, 1, 1},
        {82, SDL_EVENT_FINGER_DOWN, 1, 1},
        {86, SDL_EVENT_FINGER_MOTION, 1, 1},
        {87, SDL_EVENT_FINGER_CANCELED, 1, 1},
        {88, SDL_EVENT_FINGER_DOWN, SDL_PEN_TOUCHID, 1},
        {92, SDL_EVENT_FINGER_MOTION, SDL_PEN_TOUCHID, 1},
        {93, SDL_EVENT_FINGER_UP, SDL_PEN_TOUCHID, 1},
        {94, SDL_EVENT_MOUSE_BUTTON_DOWN, 42, 0},
        {97, SDL_EVENT_MOUSE_MOTION, 42, 0},
        {98, SDL_EVENT_MOUSE_MOTION, 43, 0},
        {100, SDL_EVENT_MOUSE_MOTION, 42, 0},
        {101, SDL_EVENT_MOUSE_BUTTON_UP, 42, 0},
        {102, SDL_EVENT_MOUSE_BUTTON_DOWN, SDL_PEN_MOUSEID, 0},
        {107, SDL_EVENT_MOUSE_MOTION, SDL_PEN_MOUSEID, 0},
        {108, SDL_EVENT_MOUSE_BUTTON_UP, SDL_PEN_MOUSEID, 0}
    };
    SDL_Event events[108] = {0};
    int w, h;
    if (!SDL_GetWindowSize(SDL_GetWindowFromID(window_id), &w, &h)) return 0;
    int count = runs[SDL_arraysize(runs)-1].last;
    if (count != (int)SDL_arraysize(events)) return 0;
    for (int i = 1, run = 0; i <= count; ++i) {
        while (i > runs[run].last) ++run;
        SDL_Event *e = &events[i-1];
        e->type = runs[run].type;
        e->common.timestamp = SDL_MS_TO_NS(1000 + i);
        float x = i % 2 ? .2f : .8f;
        if (e->type == SDL_EVENT_KEY_UP) {
            e->key.windowID = window_id;
            e->key.key = SDLK_A;
        } else if (e->type == SDL_EVENT_MOUSE_MOTION) {
            e->motion.which = (SDL_MouseID)runs[run].device;
            e->motion.windowID = window_id;
            e->motion.x = w*x;
            e->motion.y = h*.5f;
        } else if (runs[run].finger) {
            e->tfinger.touchID = runs[run].device;
            e->tfinger.fingerID = runs[run].finger;
            e->tfinger.windowID = window_id;
            e->tfinger.x = x;
            e->tfinger.y = .5f;
        } else {
            e->button.which = (SDL_MouseID)runs[run].device;
            e->button.windowID = window_id;
            e->button.button = SDL_BUTTON_LEFT;
            e->button.x = w*x;
            e->button.y = h*.5f;
        }
    }
    return SDL_PeepEvents(events, count, SDL_ADDEVENT, 0, 0) == count;
}

static int expected_gestures, seen_gestures;

static bool observe(const SDL_Event *e) {
#if SDL_VERSION_ATLEAST(3, 4, 0)
    if (e->type == SDL_EVENT_PINCH_BEGIN || e->type == SDL_EVENT_PINCH_UPDATE ||
        e->type == SDL_EVENT_PINCH_END) {
        if (e->pinch.timestamp == SDL_MS_TO_NS(3000 + seen_gestures)) ++seen_gestures;
    }
#endif
    return false;
}

static int gestures_seen(void) { return seen_gestures == expected_gestures; }

// Two thumbs alternate for more than two full dispatch budgets. A release
// separates the last sample for the first thumb from the other thumb's move.
static int inject_pair(void) {
    SDL_Event events[70 + 33] = {0};
    int count = 0;
    expected_gestures = seen_gestures = 0;
    for (int i = 0; i < 70; ++i) {
#if SDL_VERSION_ATLEAST(3, 4, 0)
        // Android's scale detector runs alongside raw multi-finger movement.
        if (i >= 2 && i <= 66 && !(i % 2)) {
            SDL_PinchFingerEvent *p = &events[count++].pinch;
            p->type = i == 2 ? SDL_EVENT_PINCH_BEGIN :
                      i == 66 ? SDL_EVENT_PINCH_END : SDL_EVENT_PINCH_UPDATE;
            p->timestamp = SDL_MS_TO_NS(3000 + expected_gestures);
            p->windowID = expected_gestures++ % 2 ? window_id : 0;
            p->scale = 1.01f;
        }
#endif
        SDL_TouchFingerEvent *f = &events[count++].tfinger;
        f->type = i < 2 ? SDL_EVENT_FINGER_DOWN : i == 67 ? SDL_EVENT_FINGER_UP :
                  i == 69 ? SDL_EVENT_FINGER_CANCELED : SDL_EVENT_FINGER_MOTION;
        f->timestamp = SDL_MS_TO_NS(2000 + i);
        f->windowID = window_id;
        f->touchID = 2;
        f->fingerID = i == 67 ? 1 : i >= 68 ? 2 : 1 + (i % 2);
        f->x = f->fingerID == 1 ? .35f : .65f;
        f->y = .5f;
    }
    return SDL_PeepEvents(events, count, SDL_ADDEVENT, 0, 0) == count;
}

static void start(SDL_Window *window) {
    window_id = SDL_GetWindowID(window);
    moi_plugin_bind("contacts_inject", inject);
    moi_plugin_bind("contacts_drags", inject_drags);
    moi_plugin_bind("contacts_pair", inject_pair);
    moi_plugin_bind("contacts_gestures_seen", gestures_seen);
}

const MoiPluginV2 moi_contacts_plugin = { .init = start, .event = observe };
