#pragma once
#include <SDL3/SDL.h>
void moi_desktop_service(Sint64 id, const char *type, const char *settings, int rtl);
void moi_desktop_commit(void);
void moi_desktop_active(bool active);
int moi_desktop_poll(int ms);
