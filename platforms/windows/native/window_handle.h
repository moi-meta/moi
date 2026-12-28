#pragma once
#include <windows.h>
#include "windowing/windows.h"

static inline HWND moi_primary_handle(void) {
    return SDL_GetPointerProperty(SDL_GetWindowProperties(moi_primary_window()),
                                  SDL_PROP_WINDOW_WIN32_HWND_POINTER, NULL);
}
