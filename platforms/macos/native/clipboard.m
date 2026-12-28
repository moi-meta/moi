#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "input/clipboard.h"

int moi_put_html(const char *plain, const char *html) {
    @autoreleasepool {
        NSPasteboardItem *item = [NSPasteboardItem new];
        if (![item setString:@(plain) forType:NSPasteboardTypeString] ||
            ![item setString:@(html) forType:NSPasteboardTypeHTML]) return 0;
        NSPasteboard *board = NSPasteboard.generalPasteboard;
        [board clearContents];
        return [board writeObjects:@[item]];
    }
}
char *moi_read_html(void) {
    @autoreleasepool {
        NSString *s = [NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeHTML];
        return s ? SDL_strdup(s.UTF8String) : NULL;
    }
}
