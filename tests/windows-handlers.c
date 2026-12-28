#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shlobj.h>
#include <stdio.h>
#include <SDL3/SDL.h>
// Restrict the production registration code to a fresh isolated subtree.
static HKEY isolated;
static HKEY actual_user(void) { return HKEY_CURRENT_USER; }
#undef HKEY_CURRENT_USER
#define HKEY_CURRENT_USER isolated
#define SHChangeNotify(a,b,c,d) ((void)0)
#include "file-handlers.c"
#include "links.c"
bool moi_queue_link(const char *text) { return false; }
void moi_wake(void) {}

static bool check_protocol(void) {
    wchar_t cmd[32800];
    DWORD size = sizeof(cmd);
    if (moi_register_links(true) || moi_register_links(true) ||
        RegGetValueW(isolated, ROOT L"\\" OPEN, NULL, RRF_RT_REG_SZ, NULL, cmd, &size) ||
        !wcsstr(cmd, L"\" --open \"%1\"")) return false;
    bool ok = put(ROOT L"\\" OPEN, NULL, L"competing executable") &&
              moi_register_links(false) != 0 && moi_register_links(true) != 0 &&
              equal_value(isolated, ROOT L"\\" OPEN, NULL, L"competing executable") &&
              put(ROOT L"\\" OPEN, NULL, cmd) && put(ROOT, L"Other", L"Unrelated") &&
              !moi_register_links(false) && equal_value(isolated, ROOT, L"Other", L"Unrelated") &&
              !equal_value(isolated, ROOT, L"URL Protocol", L"") && moi_register_links(true) != 0;
    return ok;
}
int main(void) {
    wchar_t root[120], command[2048];
    DWORD disposition, size=sizeof(command);
    swprintf(root,120,L"Software\\moi-handlers-%lu",GetCurrentProcessId());
    if (RegCreateKeyExW(actual_user(),root,0,NULL,REG_OPTION_NON_VOLATILE,KEY_ALL_ACCESS,NULL,&isolated,&disposition)!=ERROR_SUCCESS || disposition!=REG_CREATED_NEW_KEY) return 2;
    bool protocol = check_protocol();
    int a=moi_register_files(true);
    // Seed a registration from the previous release and another app.
    const wchar_t *obsolete=L"Software\\Classes\\.old\\OpenWithProgids";
    int upgrade=put(CAPS L"\\FileAssociations", L".old", PROGID)
        && put(obsolete, PROGID, L"") && put(obsolete, L"Unrelated", L"");
    for (int i=0; i<20; ++i) upgrade &= moi_register_files(true)==0;
    upgrade &= RegGetValueW(isolated,obsolete,PROGID,RRF_RT_REG_SZ,NULL,NULL,NULL)==ERROR_FILE_NOT_FOUND;
    upgrade &= RegGetValueW(isolated,obsolete,L"Unrelated",RRF_RT_REG_SZ,NULL,NULL,NULL)==ERROR_SUCCESS;
    upgrade &= RegGetValueW(isolated,CAPS L"\\FileAssociations",L".old",RRF_RT_REG_SZ,NULL,NULL,NULL)==ERROR_FILE_NOT_FOUND;
    upgrade &= put(CLASS L"\\shell\\open\\command",NULL,L"another installation");
    upgrade &= moi_register_files(false)!=0;
    upgrade &= moi_register_files(true)==0;
    int b=RegGetValueW(isolated,CLASS L"\\shell\\open\\command",NULL,RRF_RT_REG_SZ,NULL,command,&size);
    int c=RegGetValueW(isolated,APPS,ID,RRF_RT_REG_SZ,NULL,NULL,NULL);
    int d=RegGetValueW(isolated,L"Software\\Classes\\.moitest\\OpenWithProgids",PROGID,RRF_RT_REG_SZ,NULL,NULL,NULL);
    int e=moi_register_files(false);
    int f=RegGetValueW(isolated,APPS,ID,RRF_RT_REG_SZ,NULL,NULL,NULL);
    int g=RegGetValueW(isolated,L"Software\\Classes\\.moitest\\OpenWithProgids",PROGID,RRF_RT_REG_SZ,NULL,NULL,NULL);
    RegCloseKey(isolated);
    int h=RegDeleteTreeW(actual_user(),root);
    printf("register=%d command=%d apps=%d openwith=%d unregister=%d missingApps=%d missingOpen=%d cleaned=%d\n",a,b,c,d,e,f,g,h);
    return !protocol||!upgrade||a||b||c||d||e||f!=ERROR_FILE_NOT_FOUND||g!=ERROR_FILE_NOT_FOUND||h||!wcsstr(command,L"\" --open-file \"%1\"");
}
