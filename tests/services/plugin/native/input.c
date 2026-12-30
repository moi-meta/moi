// Exercise production routing with queued SDL events, without OS input injection.
#include "moi_plugin.h"

static bool key(SDL_WindowID id, SDL_Scancode code, bool down, bool repeat) {
    SDL_Event e = {0};
    e.type = down ? SDL_EVENT_KEY_DOWN : SDL_EVENT_KEY_UP;
    e.key.windowID = id;
    e.key.scancode = code;
    e.key.key = SDLK_Z; // Logical key deliberately differs from the physical key.
    e.key.mod = SDL_KMOD_LSHIFT | SDL_KMOD_RCTRL;
    e.key.down = down;
    e.key.repeat = repeat;
    return SDL_PushEvent(&e);
}

static bool button(SDL_WindowID id, int code, bool down) {
    SDL_Event e = {0};
    e.type = down ? SDL_EVENT_MOUSE_BUTTON_DOWN : SDL_EVENT_MOUSE_BUTTON_UP;
    e.button.windowID = id;
    e.button.button = code;
    e.button.clicks = 2;
    e.button.down = down;
    return SDL_RenderCoordinatesToWindow(SDL_GetRenderer(SDL_GetWindowFromID(id)),
             down ? 40 : -25, 30, &e.button.x, &e.button.y) && SDL_PushEvent(&e);
}

int test_input_sequence(SDL_WindowID id, int sequence) {
    SDL_Event e = {0};
    switch (sequence) {
    case 1:
        if (!key(id, SDL_SCANCODE_W, true, false) || !key(id, SDL_SCANCODE_F8, true, false) ||
            !key(id, SDL_SCANCODE_A, true, false) || !key(id, SDL_SCANCODE_A, true, true) ||
            !key(id, SDL_SCANCODE_W, false, false) || !button(id, SDL_BUTTON_RIGHT, true)) return 0;
        e.type = SDL_EVENT_MOUSE_MOTION;
        e.motion.windowID = id;
        e.motion.xrel = 7;
        if (!SDL_PushEvent(&e) || !SDL_PushEvent(&e)) return 0;
        SDL_zero(e);
        e.type = SDL_EVENT_MOUSE_WHEEL;
        e.wheel.windowID = id;
        e.wheel.direction = SDL_MOUSEWHEEL_FLIPPED;
        e.wheel.x = .5f;
        e.wheel.y = -2;
        return SDL_PushEvent(&e) && button(id, SDL_BUTTON_RIGHT, false);
    case 2:
        e.type = SDL_EVENT_WINDOW_FOCUS_LOST;
        e.window.windowID = id;
        return SDL_PushEvent(&e);
    case 3:
        for (int i = 0; i < 258; ++i)
            if (!key(id, SDL_SCANCODE_W, !(i % 2), false)) return 0;
        return 1;
    case 4:
        return button(id, SDL_BUTTON_LEFT, true);
    case 5:
        e.type = SDL_EVENT_KEY_DOWN;
        e.key.windowID = id;
        e.key.scancode = SDL_SCANCODE_F2;
        e.key.key = SDLK_F2;
        e.key.down = true;
        return SDL_PushEvent(&e);
    case 6:
        e.type = SDL_EVENT_TEXT_EDITING;
        e.edit.windowID = id;
        e.edit.text = "draft";
        return SDL_PushEvent(&e);
    case 7:
        e.type = SDL_EVENT_WILL_ENTER_BACKGROUND;
        return SDL_PushEvent(&e);
    case 8:
        e.type = SDL_EVENT_WINDOW_FOCUS_GAINED;
        e.window.windowID = id;
        return SDL_PushEvent(&e);
    case 9:
        e.type = SDL_EVENT_DID_ENTER_FOREGROUND;
        return SDL_PushEvent(&e);
    case 10: {
        // A hidden smoke window must never steal a windowless click.
        bool focused = SDL_GetMouseFocus() == SDL_GetWindowFromID(id);
        e.type = SDL_EVENT_MOUSE_BUTTON_DOWN;
        e.button.button = SDL_BUTTON_RIGHT;
        e.button.down = true;
        e.button.x = -12345;
        if (!SDL_PushEvent(&e)) return 0;
        e.type = SDL_EVENT_MOUSE_BUTTON_UP;
        e.button.down = false;
        if (!SDL_PushEvent(&e)) return 0;
        return focused ? 2 : 1;
    }
    default: return 0;
    }
}
