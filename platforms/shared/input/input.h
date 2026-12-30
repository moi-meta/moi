#pragma once
#include <SDL3/SDL.h>

#ifdef MOI_INPUT
void moi_input_register(void);
void moi_input_close(SDL_WindowID id);
void moi_input_active(bool active);
bool moi_input_watched(SDL_WindowID id);
void moi_input_resolve_button(SDL_Event *event);
bool moi_input_event(const SDL_Event *event);
SDL_WindowID moi_input_pending(bool take);
#endif
