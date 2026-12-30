#include "input/input.h"
#include "windowing/windows.h"
#include <scheme.h>

// One producer and reader, both on the SDL thread. No SDL event or Chez
// pointer survives a call. Wire layout is shared with (moi input).
enum { LIMIT = 256, BUTTONS = 32, HELD = 1, PRESSED = 2, RELEASED = 4 };
enum { INPUT_KEY_DOWN, INPUT_KEY_UP, INPUT_BUTTON_DOWN, INPUT_BUTTON_UP, INPUT_MOTION, INPUT_WHEEL,
       INPUT_FOCUS_LOST, INPUT_FOCUS_GAINED, INPUT_SUSPEND, INPUT_OVERFLOW };
typedef struct {
    Uint64 time;
    Uint32 kind, code, key, mods;
    Uint32 detail, device;
    float x, y, dx, dy;
} Sample;
typedef struct {
    Uint8 state[SDL_SCANCODE_COUNT + BUTTONS];
    float x, y;
    Uint32 dropped, focused;
} State;
SDL_COMPILE_TIME_ASSERT(input_record, sizeof(Sample) == 48);
SDL_COMPILE_TIME_ASSERT(input_state, sizeof(State) == 560);

typedef struct Watch {
    SDL_WindowID id;
    bool consume, notify, pending, captured, relative, hidden;
    State state;
    Sample events[LIMIT];
    int count;
    struct Watch *next;
} Watch;
static Watch *watches;
static bool paused;
static Watch *find_watch(SDL_WindowID id) {
    for (Watch *w = watches; w; w = w->next)
        if (w->id == id) return w;
    return NULL;
}
bool moi_input_watched(SDL_WindowID id) { return find_watch(id) != NULL; }

// X11 can queue a press with ID zero and stale coordinates when the mouse
// re-enters after capture ends outside a window. By dispatch time SDL has
// established mouse focus. Never guess from keyboard focus or the primary ID.
void moi_input_resolve_button(SDL_Event *e) {
    if (!watches || paused || e->button.windowID || e->button.which == SDL_TOUCH_MOUSEID) return;
    SDL_Window *window = SDL_GetMouseFocus();
    if (!window) return;
    SDL_WindowID id = SDL_GetWindowID(window);
    if (!find_watch(id)) return;
    e->button.windowID = id;
    SDL_GetMouseState(&e->button.x, &e->button.y);
}

static void release_pointer(Watch *w) {
#ifndef __ANDROID__
    if (w->captured) SDL_CaptureMouse(false);
    if (w->relative) {
        SDL_Window *window = SDL_GetWindowFromID(w->id);
        if (window) SDL_SetWindowRelativeMouseMode(window, false);
    }
    if (w->hidden) SDL_ShowCursor();
#endif
    w->captured = w->relative = w->hidden = false;
}

void moi_input_close(SDL_WindowID id) {
    Watch **link = &watches;
    while (*link && (*link)->id != id) link = &(*link)->next;
    if (*link) {
        Watch *w = *link;
        *link = w->next;
        release_pointer(w);
        SDL_free(w);
    }
}

static int moi_input_watch(SDL_WindowID id, int mode, int notify) {
    SDL_Window *window = moi_window_lookup(id);
    if (!window) return 0;
    if (!mode) {
        moi_input_close(id);
        return 1;
    }
    Watch *w = find_watch(id);
    if (!w) {
        w = SDL_calloc(1, sizeof(*w));
        if (!w) return 0;
        w->id = id;
        w->state.focused = !paused && SDL_GetKeyboardFocus() == window;
        if (SDL_GetMouseFocus() == window) {
            float x, y;
            SDL_GetMouseState(&x, &y);
            SDL_RenderCoordinatesFromWindow(SDL_GetRenderer(window), x, y, &w->state.x, &w->state.y);
        }
        w->next = watches;
        watches = w;
    }
    w->consume = mode == 2;
    w->notify = notify != 0;
    w->pending = w->notify && w->count;
    return 1;
}

SDL_WindowID moi_input_pending(bool take) {
    if (paused) return 0;
    for (Watch *w = watches; w; w = w->next) {
        if (w->pending) {
            if (take) w->pending = false;
            return w->id;
        }
    }
    return 0;
}

static int moi_input_snapshot(SDL_WindowID id, Uint8 *out, int size) {
    Watch *w = find_watch(id);
    if (!w || size < 0 || (size_t)size < sizeof(State) + w->count * sizeof(Sample)) return -1;
    SDL_memcpy(out, &w->state, sizeof(State));
    SDL_memcpy(out + sizeof(State), w->events, w->count * sizeof(Sample));
    int n = w->count;
    w->count = 0;
    w->state.dropped = 0;
    w->pending = false;
    for (size_t i = 0; i < SDL_arraysize(w->state.state); ++i) w->state.state[i] &= HELD;
    return n;
}

static int moi_input_pointer(SDL_WindowID id, int op, int enabled) {
#ifndef __ANDROID__
    Watch *w = find_watch(id);
    SDL_Window *window = SDL_GetWindowFromID(id);
    if (paused || !w || !window) return 0;
    if (op == 0) {
        if (!enabled && !w->captured) return 1;
        if (enabled && SDL_GetKeyboardFocus() != window) return 0;
        if (!SDL_CaptureMouse(enabled != 0)) return 0;
        w->captured = enabled != 0;
    } else if (op == 1) {
        if (enabled && SDL_GetKeyboardFocus() != window) return 0;
        if (!SDL_SetWindowRelativeMouseMode(window, enabled != 0)) return 0;
        w->relative = enabled != 0;
    } else {
        if (SDL_GetMouseFocus() != window && SDL_GetKeyboardFocus() != window) return 0;
        if (!(enabled ? SDL_ShowCursor() : SDL_HideCursor())) return 0;
        w->hidden = !enabled;
    }
    return 1;
#else
    (void)id; (void)op; (void)enabled;
    return 0;
#endif
}

static void reset(Watch *w, Uint32 reason, Uint64 time) {
    // Drop stale actions too. A click queued before a focus change must
    // never fire when the app resumes. Report loss of synchronization.
    if (reason == INPUT_OVERFLOW) w->state.dropped += w->count;
    else w->state.focused = false;
    SDL_zeroa(w->state.state);
    release_pointer(w);
    w->events[0] = (Sample){.time = time, .kind = reason};
    w->count = 1;
    w->pending = w->notify;
}

void moi_input_active(bool active) {
    paused = !active;
    for (Watch *w = watches; w; w = w->next) {
        if (paused) reset(w, INPUT_SUSPEND, SDL_GetTicksNS());
        else w->state.focused = SDL_GetKeyboardFocus() == SDL_GetWindowFromID(w->id);
    }
}

static void edge(Watch *w, unsigned index, bool down, bool repeat) {
    Uint8 *flags = &w->state.state[index];
    if (down) *flags |= HELD | (repeat ? 0 : PRESSED);
    else *flags = (*flags & ~HELD) | RELEASED;
}

bool moi_input_event(const SDL_Event *e) {
    if (paused || !watches) return false;
    SDL_Window *window = SDL_GetWindowFromEvent(e);
    Watch *w = window ? find_watch(SDL_GetWindowID(window)) : NULL;
    if (!w) return false;
    Sample s = {.time = e->common.timestamp, .mods = SDL_GetModState(),
                .x = w->state.x, .y = w->state.y};
    bool consume = w->consume;
    switch (e->type) {
    case SDL_EVENT_WINDOW_FOCUS_LOST:
    case SDL_EVENT_WINDOW_HIDDEN:
    case SDL_EVENT_WINDOW_MINIMIZED:
        reset(w, INPUT_FOCUS_LOST, s.time);
        return false;
    case SDL_EVENT_WINDOW_FOCUS_GAINED:
        s.kind = INPUT_FOCUS_GAINED;
        w->state.focused = true;
        consume = false;
        break;
    case SDL_EVENT_KEY_DOWN:
    case SDL_EVENT_KEY_UP:
        if (e->key.key == SDLK_AC_BACK) return false;
        s.kind = e->type == SDL_EVENT_KEY_DOWN ? INPUT_KEY_DOWN : INPUT_KEY_UP;
        s.code = e->key.scancode;
        s.key = e->key.key;
        s.mods = e->key.mod;
        s.detail = e->key.repeat;
        s.device = e->key.which;
        break;
    case SDL_EVENT_MOUSE_BUTTON_DOWN:
    case SDL_EVENT_MOUSE_BUTTON_UP:
        if (e->button.which == SDL_TOUCH_MOUSEID || !e->button.button || e->button.button > BUTTONS) return false;
        s.kind = e->type == SDL_EVENT_MOUSE_BUTTON_DOWN ? INPUT_BUTTON_DOWN : INPUT_BUTTON_UP;
        s.code = e->button.button;
        s.detail = e->button.clicks;
        s.device = e->button.which;
        if (!SDL_RenderCoordinatesFromWindow(SDL_GetRenderer(window), e->button.x, e->button.y, &s.x, &s.y))
            return false;
        break;
    case SDL_EVENT_MOUSE_MOTION: {
        if (e->motion.which == SDL_TOUCH_MOUSEID) return false;
        SDL_Event local = *e;
        if (!SDL_ConvertEventToRenderCoordinates(SDL_GetRenderer(window), &local)) return false;
        s.kind = INPUT_MOTION;
        s.device = local.motion.which;
        s.x = local.motion.x;
        s.y = local.motion.y;
        s.dx = local.motion.xrel;
        s.dy = local.motion.yrel;
        break;
    }
    case SDL_EVENT_MOUSE_WHEEL: {
        if (e->wheel.which == SDL_TOUCH_MOUSEID) return false;
        s.kind = INPUT_WHEEL;
        s.device = e->wheel.which;
        float dir = e->wheel.direction == SDL_MOUSEWHEEL_FLIPPED ? -1 : 1;
        s.dx = dir * e->wheel.x;
        s.dy = dir * e->wheel.y;
        if (!SDL_RenderCoordinatesFromWindow(SDL_GetRenderer(window), e->wheel.mouse_x, e->wheel.mouse_y,
                                             &s.x, &s.y)) return false;
        break;
    }
    default: return false;
    }
    w->state.x = s.x;
    w->state.y = s.y;
    w->pending = w->notify;
    if (s.kind == INPUT_MOTION && w->count) {
        Sample *last = &w->events[w->count - 1];
        if (last->kind == INPUT_MOTION && last->device == s.device && last->mods == s.mods) {
            s.dx += last->dx;
            s.dy += last->dy;
            *last = s;
            return consume;
        }
    }
    if (w->count == LIMIT) reset(w, INPUT_OVERFLOW, s.time);
    if (s.kind <= INPUT_KEY_UP && s.code && s.code < SDL_SCANCODE_COUNT)
        edge(w, s.code, s.kind == INPUT_KEY_DOWN, s.detail != 0);
    if (s.kind == INPUT_BUTTON_DOWN || s.kind == INPUT_BUTTON_UP)
        edge(w, SDL_SCANCODE_COUNT + s.code - 1, s.kind == INPUT_BUTTON_DOWN, false);
    w->events[w->count++] = s;
    return consume;
}

static int moi_input_key(const char *name) { return SDL_GetScancodeFromName(name); }
void moi_input_register(void) {
#define BIND(name) Sforeign_symbol(#name, (void *)name)
    BIND(moi_input_watch); BIND(moi_input_snapshot); BIND(moi_input_pointer); BIND(moi_input_key);
#undef BIND
}
