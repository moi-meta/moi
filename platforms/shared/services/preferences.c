#include <SDL3/SDL.h>
#include "services/system.h"

// Keep the public view setting boolean, even if the native query failed.
int moi_ui_reduced(void) {
    return moi_platform_preference(MOI_REDUCE_MOTION) > 0;
}

double moi_system_preference(int kind) {
    double value = moi_platform_preference(kind);
    if (kind == MOI_APPEARANCE && value <= 0) {
        switch (SDL_GetSystemTheme()) {
        case SDL_SYSTEM_THEME_LIGHT: return 1;
        case SDL_SYSTEM_THEME_DARK: return 2;
        default: return MOI_NO_PREFERENCE;
        }
    }
    return value;
}
