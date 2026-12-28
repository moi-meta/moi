#include "window_handle.h"
#include <commctrl.h>
#include "runtime/integration.h"

static HMENU bar, commands;

static LRESULT CALLBACK menu_action(HWND window, UINT msg, WPARAM wp, LPARAM lp,
                                    UINT_PTR token, DWORD_PTR data) {
    if (msg == WM_MENUCOMMAND && commands && (HMENU)lp == commands) {
        UINT id = GetMenuItemID(commands, (int)wp);
        if (id > 0 && id <= 65535) moi_post_action("(menu bar %d)", (int)id);
        return 0;
    }
    return DefSubclassProc(window, msg, wp, lp);
}

static bool append_item(HMENU menu, UINT flags, UINT_PTR id, const char *name) {
    WCHAR *text = (WCHAR *)SDL_iconv_string("UTF-16LE", "UTF-8", name, SDL_strlen(name) + 1);
    bool ok = text && AppendMenuW(menu, flags, id, text);
    SDL_free(text);
    return ok;
}

bool moi_native_menu(int kind, const char *title, const MoiMenuItem *items, int count) {
    HWND window = moi_primary_handle();
    if (!window) return false;
    if (!count) {
        if (bar) {
            if (!SetMenu(window, NULL)) return false;
            RemoveWindowSubclass(window, menu_action, 1);
            DestroyMenu(bar);
            bar = commands = NULL;
            DrawMenuBar(window);
        }
        return true;
    }
    HMENU menu = CreatePopupMenu();
    if (!menu) return false;
    for (int i = 0; i < count; ++i) {
        if (!append_item(menu, MF_STRING, items[i].id, items[i].name)) {
            DestroyMenu(menu);
            return false;
        }
    }
    if (kind == MOI_CONTEXT) {
        POINT p;
        bool ok = GetCursorPos(&p);
        if (ok) {
            int id = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON,
                                    p.x, p.y, 0, window, NULL);
            moi_post_action(id ? "(menu context %d)" : "(menu context cancelled)", id);
        }
        DestroyMenu(menu);
        return ok;
    }
    MENUINFO info = {sizeof(info), MIM_STYLE, MNS_NOTIFYBYPOS};
    HMENU next = CreateMenu();
    if (!next || !SetMenuInfo(menu, &info) ||
        !append_item(next, MF_POPUP | MF_STRING, (UINT_PTR)menu, title)) {
        if (next) DestroyMenu(next);
        DestroyMenu(menu);
        return false;
    }
    if (!SetWindowSubclass(window, menu_action, 1, 0) || !SetMenu(window, next)) {
        DestroyMenu(next);
        return false;
    }
    if (bar) DestroyMenu(bar);
    bar = next;
    commands = menu;
    DrawMenuBar(window);
    return true;
}
