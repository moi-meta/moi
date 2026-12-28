// Exercise private event bindings in this test executable only.
#include <assert.h>
#include "input/ui.c"

void check_input(SDL_Window *win, SDL_Renderer *ren) {
    moi_ui_init(win, ren);
    moi_ui_enable();
    moi_ui_keyboard(12, 14, 110, 30, 30, 0, 1);
    assert(SDL_TextInputActive(win));
    SDL_Event e = {0};
    e.type = SDL_EVENT_TEXT_EDITING;
    e.edit.text = "に";
    assert(moi_ui_event(&e) == 6 && !SDL_strcmp(moi_ui_kind(), "compose"));
    assert(!SDL_strcmp(moi_ui_text(), "に"));
    e.type = SDL_EVENT_TEXT_INPUT;
    e.text.text = "日本語";
    assert(moi_ui_event(&e) == 6 && !SDL_strcmp(moi_ui_kind(), "text"));
    assert(!SDL_strcmp(moi_ui_text(), "日本語"));
    SDL_zero(e);
    e.type = SDL_EVENT_KEY_DOWN;
    e.key.mod = SDL_KMOD_GUI;
    e.key.key = SDLK_C;
    assert(moi_ui_event(&e) == 6 && !SDL_strcmp(moi_ui_kind(), "copy"));
    e.key.mod |= SDL_KMOD_SHIFT;
    e.key.key = SDLK_Z;
    assert(moi_ui_event(&e) == 6 && !SDL_strcmp(moi_ui_kind(), "redo"));
    e.key.key = SDLK_LEFT;
    assert(moi_ui_event(&e) == 6 && !SDL_strcmp(moi_ui_kind(), "home"));
    moi_ui_suspend();
    assert(!SDL_TextInputActive(win));
}

void check_action(int id, const char *expected) {
    SDL_Event e;
    assert(SDL_PeepEvents(&e, 1, SDL_GETEVENT, action_event, action_event + 5) == 1);
    assert(moi_ui_event(&e) == 6 && !SDL_strcmp(moi_ui_kind(), expected));
    assert(moi_ui_target() == id);
}

void check_progress(double expected) { assert(moi_ui_progress() == expected); }
void check_edit(const char *text, int start, int end) {
    check_action(5, start < 0 ? "set-text" : "set-selection");
    assert(!SDL_strcmp(moi_ui_text(), text));
    assert(moi_ui_edit_start() == start && moi_ui_edit_length() == end - start);
}
void check_no_action(void) {
    SDL_Event e;
    assert(!SDL_PeepEvents(&e, 1, SDL_PEEKEVENT, action_event, action_event + 5));
}
