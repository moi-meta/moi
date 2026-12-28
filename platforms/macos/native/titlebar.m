#import <AppKit/AppKit.h>
#include <SDL3/SDL.h>
#include "windowing/titlebar.h"

// Keep a titled, resizable NSWindow. AppKit continues to own the traffic
// lights, accessibility, native zoom, Spaces and the resize border.
bool moi_cocoa_titlebar(SDL_Window *window, bool enabled) {
    @autoreleasepool {
        NSWindow *win = (__bridge NSWindow *)SDL_GetPointerProperty(
            SDL_GetWindowProperties(window), SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, NULL);
        if (!win || !(win.styleMask & NSWindowStyleMaskTitled)) return false;
        NSWindowStyleMask full = NSWindowStyleMaskFullSizeContentView;
        win.styleMask = enabled ? (win.styleMask | full) : (win.styleMask & ~full);
        win.titleVisibility = enabled ? NSWindowTitleHidden : NSWindowTitleVisible;
        win.titlebarAppearsTransparent = enabled;
        return true;
    }
}
