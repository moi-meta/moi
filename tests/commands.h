// Included only inside the disposable probe's poll function, after a real
// first frame. Feed one SDL event per poll without stealing system focus.
if (presented) {
#ifdef MOI_MACOS
    const SDL_Keymod primary = SDL_KMOD_GUI, other = SDL_KMOD_CTRL;
#else
    const SDL_Keymod primary = SDL_KMOD_CTRL, other = SDL_KMOD_GUI;
#endif
    static int step;
    SDL_zero(e);
    e.type = SDL_EVENT_KEY_DOWN;
    e.key.windowID = SDL_GetWindowID(window);
    e.key.key = SDLK_K;
    e.key.mod = primary;
    switch (step++) {
    case 0: ++e.key.windowID; break;
    case 1: e.key.key = SDLK_P; e.key.mod = SDL_KMOD_LCTRL | SDL_KMOD_RALT; break;
    case 2: e.key.key = SDLK_P; e.key.mod = SDL_KMOD_MODE | SDL_KMOD_RALT; break;
    case 3: e.key.mod = other; break;
    case 4: e.key.repeat = true; break;
    case 5: e.key.key = SDLK_F1; e.key.mod = 0; break;
    case 6: e.key.key = SDLK_RETURN; e.key.mod = 0; break;
    case 7: e.key.key = SDLK_1; e.key.mod |= SDL_KMOD_SHIFT; break;
    case 8: e.key.key = SDLK_P; e.key.mod = SDL_KMOD_LALT; break;
    case 9: e.key.key = SDLK_F2; e.key.repeat = true; e.key.mod = 0; break;
    case 10: break; // Primary+K opens the sheet.
    case 11: break; // Same chord in a field.
    case 12: e.type = SDL_EVENT_TEXT_EDITING; e.edit.text = "pr"; break;
    case 13: e.type = SDL_EVENT_TEXT_INPUT; e.text.text = "proj"; break;
    case 14: e.key.key = SDLK_A; break;
    case 15: e.type = SDL_EVENT_TEXT_INPUT; e.text.text = "ok"; break;
    case 16: e.key.key = SDLK_RETURN; e.key.mod = 0; break;
    default: e.type = 0; --step; break;
    }
    if (e.type) return moi_ui_event(&e);
}
