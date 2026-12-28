#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "runtime/integration.h"

@interface MoiMenu : NSObject
@end
@implementation MoiMenu
- (void)barItem:(NSMenuItem *)item { moi_post_action("(menu bar %d)", (int)item.tag); }
- (void)popupItem:(NSMenuItem *)item { moi_post_action("(menu context %d)", (int)item.tag); }
@end

bool moi_native_menu(int kind, const char *title, const MoiMenuItem *items, int count) {
    @autoreleasepool {
        static MoiMenu *target;
        static NSMenuItem *group;
        if (kind == MOI_BAR) {
            if (!NSApp.mainMenu) return false;
            if (group.menu) [group.menu removeItem:group];
            group = nil;
            if (!count) return true;
        }
        if (!target) target = [MoiMenu new];
        NSMenu *menu = [[NSMenu alloc] initWithTitle:@(title)];
        SEL action = kind == MOI_BAR ? @selector(barItem:) : @selector(popupItem:);
        for (int i = 0; i < count; ++i) {
            NSMenuItem *item = [menu addItemWithTitle:@(items[i].name) action:action keyEquivalent:@""];
            item.tag = items[i].id;
            item.target = target;
        }
        if (kind == MOI_CONTEXT) {
            if (![menu popUpMenuPositioningItem:nil atLocation:NSEvent.mouseLocation inView:nil])
                moi_post_action("(menu context cancelled)", 0);
        } else {
            group = [NSApp.mainMenu addItemWithTitle:@(title) action:NULL keyEquivalent:@""];
            group.submenu = menu;
        }
        return true;
    }
}
