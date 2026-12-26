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

static void start(SDL_Window *window) {
    window_id = SDL_GetWindowID(window);
    moi_plugin_bind("contacts_inject", inject);
}

const MoiPluginV2 moi_contacts_plugin = { .init = start };
