#include "services/system.h"
#include <windows.h>

static double setting(const wchar_t *path, const wchar_t *name, double missing) {
    DWORD value, size = sizeof(value);
    if (RegGetValueW(HKEY_CURRENT_USER, path, name, RRF_RT_REG_DWORD, NULL, &value, &size) != ERROR_SUCCESS)
        return missing;
    return value;
}

double moi_platform_preference(int kind) {
    const wchar_t *theme = L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";
    switch (kind) {
    case MOI_APPEARANCE: {
        double light = setting(theme, L"AppsUseLightTheme", -1);
        return light == 1 ? 1 : light == 0 ? 2 : 0;
    }
    case MOI_REDUCE_MOTION: {
        BOOL enabled = TRUE;
        return SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &enabled, 0)
            ? !enabled : MOI_NO_PREFERENCE;
    }
    case MOI_HIGH_CONTRAST: {
        HIGHCONTRASTW contrast = {sizeof(contrast)};
        return SystemParametersInfoW(SPI_GETHIGHCONTRAST, sizeof(contrast), &contrast, 0)
            ? !!(contrast.dwFlags & HCF_HIGHCONTRASTON) : MOI_NO_PREFERENCE;
    }
    case MOI_REDUCE_TRANSPARENCY: {
        double enabled = setting(theme, L"EnableTransparency", MOI_NO_PREFERENCE);
        return enabled == 0 || enabled == 1 ? !enabled : MOI_NO_PREFERENCE;
    }
    case MOI_TEXT_SCALE: return setting(L"Software\\Microsoft\\Accessibility", L"TextScaleFactor", 0) / 100;
    default: return MOI_NO_PREFERENCE;
    }
}
