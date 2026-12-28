#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "services/system.h"
#include "runtime/integration.h"
#import <UserNotifications/UserNotifications.h>

int moi_native_notice(int op, int idNumber, const char *title, const char *body) {
    @autoreleasepool {
        if (!NSBundle.mainBundle.bundleIdentifier.length) return MOI_UNAVAILABLE;
        if (op == MOI_NOTICE_STATUS || op == MOI_NOTICE_REQUEST)
            return moi_notification_permission(op);
        UNUserNotificationCenter *center = UNUserNotificationCenter.currentNotificationCenter;
        NSString *key = [NSString stringWithFormat:@"moi.%d", idNumber];
        switch (op) {
        case MOI_NOTIFY: {
            UNMutableNotificationContent *content = [UNMutableNotificationContent new];
            content.title = @(title);
            content.body = @(body);
            [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:key
                                        content:content trigger:nil] withCompletionHandler:nil];
            return 1;
        }
        case MOI_CANCEL_NOTICE:
            [center removePendingNotificationRequestsWithIdentifiers:@[key]];
            [center removeDeliveredNotificationsWithIdentifiers:@[key]];
            return 1;
        default: return 0;
        }
    }
}
