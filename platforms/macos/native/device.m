#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "services/system.h"

void moi_haptic(void) {
    [NSHapticFeedbackManager.defaultPerformer performFeedbackPattern:NSHapticFeedbackPatternGeneric
                                                     performanceTime:NSHapticFeedbackPerformanceTimeNow];
}
