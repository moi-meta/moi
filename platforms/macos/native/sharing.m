#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "runtime/integration.h"

@interface MoiShare : NSObject <NSSharingServicePickerDelegate>
@property(strong) NSSharingServicePicker *picker;
@end
@implementation MoiShare
- (void)sharingServicePicker:(NSSharingServicePicker *)picker didChooseSharingService:(NSSharingService *)service {
    if (picker != self.picker) return;
    moi_post_action(service ? "(share selected)" : "(share cancelled)", 0);
    self.picker = nil;
}
@end

int moi_native_share(SDL_Window *window, const char *title, const char *body) {
    (void)window;
    (void)title;
    @autoreleasepool {
        static MoiShare *share;
        NSView *view = NSApp.keyWindow.contentView;
        if (!view) return 0;
        if (!share) share = [MoiShare new];
        if (share.picker) return 4;
        NSArray *items = @[@(body)];
        if (![NSSharingService sharingServicesForItems:items].count) return 0;
        share.picker = [[NSSharingServicePicker alloc] initWithItems:items];
        if (!share.picker) return 0;
        share.picker.delegate = share;
        [share.picker showRelativeToRect:NSMakeRect(NSMidX(view.bounds), NSMidY(view.bounds), 1, 1)
                                  ofView:view preferredEdge:NSRectEdgeMinY];
        return 1;
    }
}
