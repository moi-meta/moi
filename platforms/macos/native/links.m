#include "runtime/links.h"
#ifdef MOI_LINK_SCHEME
#import <AppKit/AppKit.h>
#import <CoreServices/CoreServices.h>

// Capture launch URLs before SDL calls finishLaunching. SDL 3.4 then
// installs its URL-to-file-drop handler, so reclaim just the URL event
// after video initialization. Finder document events stay with SDL.
@interface MoiURLHandler : NSObject
@end
@implementation MoiURLHandler
- (void)install {
    [NSAppleEventManager.sharedAppleEventManager setEventHandler:self
        andSelector:@selector(openURL:reply:) forEventClass:kInternetEventClass andEventID:kAEGetURL];
}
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
        [handler install];
    }
    return -1;
}
void moi_links_ready(void) {
    @autoreleasepool { [handler install]; }
}
void moi_links_close(void) {
    @autoreleasepool {
        [NSAppleEventManager.sharedAppleEventManager removeEventHandlerForEventClass:kInternetEventClass
            andEventID:kAEGetURL];
        handler = nil;
    }
}
#endif
