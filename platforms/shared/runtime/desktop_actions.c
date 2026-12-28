#include "runtime/integration.h"
#include "windowing/windows.h"

int moi_system_action(int op, int id, const char *title, const char *body) {
    switch (op) {
    case MOI_NOTICE_STATUS: case MOI_NOTICE_REQUEST: case MOI_NOTIFY: case MOI_CANCEL_NOTICE:
        return moi_native_notice(op, id, title, body);
#if defined(_WIN32) || defined(MOI_MACOS)
    case MOI_SHARE:
        return moi_native_share(moi_primary_window(), title, body);
#endif
    default: return 0;
    }
}
