#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "services/system.h"

double moi_platform_preference(int kind) {
    @autoreleasepool {
        switch (kind) {
        case MOI_APPEARANCE: {
            NSString *match = [NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:
                               @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
            return !match ? 0 : [match isEqualToString:NSAppearanceNameDarkAqua] ? 2 : 1;
        }
        case MOI_REDUCE_MOTION: return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
        case MOI_HIGH_CONTRAST: return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldIncreaseContrast;
        case MOI_REDUCE_TRANSPARENCY: return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency;
        default: return MOI_NO_PREFERENCE;
        }
    }
}
