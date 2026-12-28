package org.moi.scheme;

import android.app.UiModeManager;
import android.content.Context;
import android.os.Build;
import android.view.accessibility.AccessibilityManager;

final class MoiContrast {
    private MoiContrast() {}

    static int read(Context context) {
        int api = Build.VERSION.SDK_INT;
        if (api < 34) return -1;
        float contrast = Float.NaN;
        try {
            UiModeManager ui = context.getSystemService(UiModeManager.class);
            if (ui != null) contrast = ui.getContrast();
        } catch (RuntimeException unavailable) { /* Service restarting. */ }
        if (contrast > 0) return 1;
        if (api >= 36) {
            // Public from API 36. Keep compileSdk 35 usable, and never query
            // this method as a hidden API on older Android releases.
            try {
                AccessibilityManager manager = context.getSystemService(AccessibilityManager.class);
                if (manager == null) return -1;
                if ((Boolean)AccessibilityManager.class.getMethod("isHighContrastTextEnabled")
                        .invoke(manager)) return 1;
            } catch (ReflectiveOperationException | RuntimeException unavailable) { return -1; }
        }
        return Float.isNaN(contrast) ? -1 : 0;
    }
}
