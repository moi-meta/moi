#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "services/system.h"
#include "runtime/integration.h"
#import <UserNotifications/UserNotifications.h>

static SDL_AtomicInt permission;
#ifdef MOI_CAMERA
#import <AVFoundation/AVFoundation.h>
#include "services/camera/camera.h"

int moi_camera_permission_status(void) {
    if (SDL_GetAtomicInt(&permission) || moi_capture_status() == PENDING) return MOI_BUSY;
    @autoreleasepool {
        // A missing usage description can cause macOS to terminate the process.
        NSString *usage = [NSBundle.mainBundle objectForInfoDictionaryKey:@"NSCameraUsageDescription"];
        if (![usage isKindOfClass:NSString.class] || !usage.length) return MOI_UNAVAILABLE;
        switch ([AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo]) {
        case AVAuthorizationStatusAuthorized: return MOI_GRANTED;
        case AVAuthorizationStatusNotDetermined: return MOI_PROMPT;
        default: return MOI_DENIED;
        }
    }
}

int moi_request_camera_permission(void) {
    int status = moi_camera_permission_status();
    if (status == MOI_BUSY) return -1;
    if (status == MOI_UNAVAILABLE) return 0;
    SDL_SetAtomicInt(&permission, status);
    if (status == MOI_PROMPT) {
        [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL granted) {
            SDL_SetAtomicInt(&permission, granted ? MOI_GRANTED : MOI_DENIED);
        }];
    }
    return 1;
}

#endif

int moi_permission_result(void) {
    int result = SDL_GetAtomicInt(&permission);
    if (result != MOI_GRANTED && result != MOI_DENIED) return 0;
    SDL_SetAtomicInt(&permission, 0);
    return result == MOI_GRANTED ? 1 : -1;
}

int moi_notification_permission(int op) {
    UNUserNotificationCenter *center = UNUserNotificationCenter.currentNotificationCenter;
    switch (op) {
    case MOI_NOTICE_STATUS: {
        if (SDL_GetAtomicInt(&permission)) return MOI_BUSY;
        dispatch_semaphore_t ready = dispatch_semaphore_create(0);
        __block int result = MOI_UNAVAILABLE;
        [center getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
            switch (settings.authorizationStatus) {
            case UNAuthorizationStatusNotDetermined: result = MOI_PROMPT; break;
            case UNAuthorizationStatusDenied: result = MOI_DENIED; break;
            default: result = MOI_GRANTED; break;
            }
            dispatch_semaphore_signal(ready);
        }];
        if (dispatch_semaphore_wait(ready, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)))
            return 6; // Timed out on the notice worker.
        return result;
    }
    case MOI_NOTICE_REQUEST:
        if (!SDL_CompareAndSwapAtomicInt(&permission, 0, MOI_PROMPT)) return -1;
        [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound
                              completionHandler:^(BOOL granted, NSError *error) {
            SDL_SetAtomicInt(&permission, granted && !error ? MOI_GRANTED : MOI_DENIED);
        }];
        return 1;
    default: return MOI_UNAVAILABLE;
    }
}
