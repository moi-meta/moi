// Observe the exact notification sent to AppKit. Forward it unchanged.
#import <AppKit/AppKit.h>
#include <assert.h>

int announcements;
static void observe(id element, NSAccessibilityNotificationName name, NSDictionary *info) {
    if ([name isEqual:NSAccessibilityAnnouncementRequestedNotification]) {
        assert([element isKindOfClass:NSWindow.class]);
        assert([info[NSAccessibilityAnnouncementKey] isEqual:@"Saved"]);
        assert([info[NSAccessibilityPriorityKey] integerValue] == NSAccessibilityPriorityMedium);
        ++announcements;
    }
    NSAccessibilityPostNotificationWithUserInfo(element, name, info);
}
#define NSAccessibilityPostNotificationWithUserInfo observe
#include "../../platforms/macos/native/accessibility.m"
