#include "runtime/links.h"
#ifdef MOI_LINK_SCHEME
#import <AppKit/AppKit.h>
#import <CoreServices/CoreServices.h>

// Install before SDL starts NSApplication so the very first URL Apple
// event takes the same path as an event for an already open application.
// Leave the application's delegate and Finder document events to SDL.
@interface MoiURLHandler : NSObject
@end
@implementation MoiURLHandler
- (void)openURL:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply {
    NSString *url = [event paramDescriptorForKeyword:keyDirectObject].stringValue;
    const char *text = url.UTF8String;
    if (text && SDL_strlen(text) == url.length && moi_link_valid(text) && moi_queue_link(text))
        moi_wake();
}
@end

static MoiURLHandler *handler;
int moi_links_start(const char *uri) {
    @autoreleasepool {
        handler = [MoiURLHandler new];
        [NSAppleEventManager.sharedAppleEventManager setEventHandler:handler
            andSelector:@selector(openURL:reply:) forEventClass:kInternetEventClass andEventID:kAEGetURL];
    }
    return -1;
}
void moi_links_close(void) {
    @autoreleasepool {
        [NSAppleEventManager.sharedAppleEventManager removeEventHandlerForEventClass:kInternetEventClass
            andEventID:kAEGetURL];
        handler = nil;
    }
}
#endif
