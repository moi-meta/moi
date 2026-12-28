#include "runtime/links.h"
#ifdef MOI_LINK_SCHEME
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shlobj.h>
#include <wchar.h>

#define URL_WIDE_(s) L##s
#define URL_WIDE(s) URL_WIDE_(s)
#define SCHEME URL_WIDE(MOI_LINK_SCHEME)
#define OWNER URL_WIDE(MOI_LINK_APP)
#define ROOT L"Software\\Classes\\" SCHEME
#define OPEN L"shell\\open\\command"
#define RECEIVER L"moi.links." OWNER L"." SCHEME

static bool equal_value(HKEY key, const wchar_t *path, const wchar_t *name, const wchar_t *expected) {
    wchar_t text[32800];
    DWORD size = sizeof(text);
    return RegGetValueW(key, path, name, RRF_RT_REG_SZ, NULL, text, &size) == ERROR_SUCCESS &&
           size == (wcslen(expected) + 1) * sizeof(wchar_t) && !wcscmp(expected, text);
}
static bool write_value(HKEY key, const wchar_t *path, const wchar_t *name, const wchar_t *text) {
    return RegSetKeyValueW(key, path, name, REG_SZ, text,
                          (DWORD)((wcslen(text) + 1) * sizeof(wchar_t))) == ERROR_SUCCESS;
}
static bool belongs(HKEY key, const wchar_t *cmd) {
    return equal_value(key, NULL, L"moi.owner", OWNER) &&
           equal_value(key, NULL, L"URL Protocol", L"") &&
           equal_value(key, NULL, NULL, L"URL:" SCHEME) &&
           equal_value(key, OPEN, NULL, cmd);
}
static void remove_empty(HKEY key, const wchar_t *path) {
    HKEY child;
    if (RegOpenKeyExW(key, path, 0, KEY_READ, &child)) return;
    DWORD subkeys, values;
    bool empty = RegQueryInfoKeyW(child, NULL, NULL, NULL, &subkeys, NULL, NULL, &values,
                                  NULL, NULL, NULL, NULL) == ERROR_SUCCESS && !subkeys && !values;
    RegCloseKey(child);
    if (empty) RegDeleteKeyW(key, path);
}

// Do not replace an existing handler or touch UserChoice. Uninstall only
// the exact command and values we wrote, preserving third-party additions.
int moi_register_links(bool enable) {
    wchar_t exe[32768], cmd[32800];
    DWORD length = GetModuleFileNameW(NULL, exe, ARRAYSIZE(exe));
    if (!length || length >= ARRAYSIZE(exe) || wcschr(exe, L'%') ||
        swprintf(cmd, ARRAYSIZE(cmd), L"\"%ls\" --open \"%%1\"", exe) < 0) return 1;
    HKEY key;
    LSTATUS result = RegOpenKeyExW(HKEY_CURRENT_USER, ROOT, 0, KEY_READ | KEY_WRITE, &key);
    if (result == ERROR_SUCCESS) {
        bool ok = belongs(key, cmd);
        if (!ok || enable) { RegCloseKey(key); return ok ? 0 : 1; }
        ok = !RegDeleteKeyValueW(key, OPEN, NULL) && !RegDeleteValueW(key, L"URL Protocol") &&
             !RegDeleteValueW(key, NULL) && !RegDeleteValueW(key, L"moi.owner");
        remove_empty(key, OPEN);
        remove_empty(key, L"shell\\open");
        remove_empty(key, L"shell");
        RegCloseKey(key);
        remove_empty(HKEY_CURRENT_USER, ROOT);
        if (!ok) return 1;
    } else {
        if (result != ERROR_FILE_NOT_FOUND && result != ERROR_PATH_NOT_FOUND) return 1;
        if (!enable) return 0;
        result = RegOpenKeyExW(HKEY_CLASSES_ROOT, SCHEME, 0, KEY_READ, &key);
        if (result == ERROR_SUCCESS) { RegCloseKey(key); return 1; }
        if (result != ERROR_FILE_NOT_FOUND && result != ERROR_PATH_NOT_FOUND) return 1;
        DWORD disposition;
        if (RegCreateKeyExW(HKEY_CURRENT_USER, ROOT, 0, NULL, 0, KEY_READ | KEY_WRITE, NULL,
                            &key, &disposition)) return 1;
        if (disposition != REG_CREATED_NEW_KEY) { RegCloseKey(key); return 1; }
        bool ok = write_value(key, NULL, L"moi.owner", OWNER) &&
                  write_value(key, NULL, NULL, L"URL:" SCHEME) &&
                  write_value(key, OPEN, NULL, cmd) &&
                  write_value(key, NULL, L"URL Protocol", L"");
        RegCloseKey(key);
        if (!ok) return 1;
    }
    SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, NULL, NULL);
    return 0;
}

static HWND receiver;
static LRESULT CALLBACK receive(HWND hwnd, UINT msg, WPARAM w, LPARAM l) {
    if (msg != WM_COPYDATA) return DefWindowProcW(hwnd, msg, w, l);
    const COPYDATASTRUCT *args = (const COPYDATASTRUCT *)l;
    if (!args || args->dwData != 0x4d4f49 || !args->lpData || !args->cbData ||
        args->cbData > MOI_LINK_LENGTH + 1) return FALSE;
    const char *s = args->lpData;
    if (s[args->cbData - 1] || SDL_strlen(s) + 1 != args->cbData ||
        !moi_link_valid(s) || !moi_queue_link(s)) return FALSE;
    moi_wake();
    return TRUE;
}
static bool same_program(HWND hwnd) {
    DWORD pid;
    if (!GetWindowThreadProcessId(hwnd, &pid)) return false;
    HANDLE peer = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!peer) return false;
    wchar_t exe[32768], other[32768];
    DWORD length = GetModuleFileNameW(NULL, exe, ARRAYSIZE(exe)), size = ARRAYSIZE(other);
    bool same = length && length < ARRAYSIZE(exe) && QueryFullProcessImageNameW(peer, 0, other, &size)
                && !_wcsicmp(exe, other);
    CloseHandle(peer);
    return same;
}
int moi_links_start(const char *uri) {
    if (uri) {
        HWND peer = NULL;
        while ((peer = FindWindowExW(HWND_MESSAGE, peer, RECEIVER, NULL))) {
            if (!same_program(peer)) continue;
            COPYDATASTRUCT data = {0x4d4f49, (DWORD)SDL_strlen(uri) + 1, (void *)uri};
            DWORD_PTR result = 0;
            return SendMessageTimeoutW(peer, WM_COPYDATA, 0, (LPARAM)&data, SMTO_ABORTIFHUNG | SMTO_BLOCK,
                                       2000, &result) && result ? 0 : 1;
        }
    }
    WNDCLASSW type = {0};
    type.lpfnWndProc = receive;
    type.hInstance = GetModuleHandleW(NULL);
    type.lpszClassName = RECEIVER;
    if (RegisterClassW(&type))
        receiver = CreateWindowExW(0, RECEIVER, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, NULL, type.hInstance, NULL);
    return -1;
}
void moi_links_pump(void) {
    // Sent messages are delivered by PeekMessage even on SDL's dummy driver.
    MSG message;
    if (receiver) PeekMessageW(&message, receiver, 0, 0, PM_NOREMOVE);
}
void moi_links_close(void) {
    if (receiver) DestroyWindow(receiver);
    receiver = NULL;
}
#endif
