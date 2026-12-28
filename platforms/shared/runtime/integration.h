#pragma once
#include <SDL3/SDL.h>
#ifdef __cplusplus
extern "C" {
#endif

enum MoiAction { MOI_PUT_HTML, MOI_NOTICE_STATUS, MOI_NOTICE_REQUEST, MOI_NOTIFY, MOI_CANCEL_NOTICE, MOI_SHARE };
// Only internal constant formats and integer IDs enter the event reader.
void moi_post_action(const char *format, int id);

enum MoiMenuKind { MOI_BAR, MOI_CONTEXT, MOI_TRAY };
typedef struct { int id; char *name; } MoiMenuItem;
bool moi_native_menu(int kind, const char *title, const MoiMenuItem *items, int count);
#ifdef MOI_LINUX
bool moi_menu_pump(void);
#endif
#ifndef __ANDROID__
int moi_native_notice(int op, int id, const char *title, const char *body);
#if defined(_WIN32) || defined(MOI_MACOS)
int moi_native_share(SDL_Window *window, const char *title, const char *body);
#endif
#ifdef MOI_MACOS
int moi_notification_permission(int op);
#endif
#endif
#ifdef _WIN32
bool moi_prepare_notice(void);
void moi_share_close(void);
#endif
Sint64 moi_notice_start(int op, int id, const char *title, const char *body);
int moi_notice_take(Sint64 token, int cancel);
void moi_notices_shutdown(void);
void moi_menus_register(void);
void moi_menus_shutdown(void);
int moi_system_action(int op, int id, const char *first, const char *second);
#ifdef __cplusplus
}
#endif
