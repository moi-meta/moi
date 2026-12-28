// Out-of-process AX probe. Never request trust or change accessibility settings.
// Inspect only the PID of the disposable Contact app from the integration suite.
#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#include <unistd.h>

static id attribute(id element, CFStringRef name) {
    CFTypeRef value = NULL;
    if (!element || AXUIElementCopyAttributeValue((__bridge AXUIElementRef)element, name, &value) != kAXErrorSuccess)
        return nil;
    return CFBridgingRelease(value);
}
static id find(id node, NSString *label, int depth) {
    if (!depth || !node) return nil;
    if ([attribute(node, kAXDescriptionAttribute) isEqual:label] ||
        [attribute(node, kAXTitleAttribute) isEqual:label] ||
        [attribute(node, kAXValueAttribute) isEqual:label]) return node;
    for (id child in attribute(node, kAXChildrenAttribute)) {
        id hit = find(child, label, depth - 1);
        if (hit) return hit;
    }
    return nil;
}
static BOOL act(id node, CFStringRef name) {
    return node && AXUIElementPerformAction((__bridge AXUIElementRef)node, name) == kAXErrorSuccess;
}
static BOOL set(id node, CFStringRef name, id value) {
    return node && AXUIElementSetAttributeValue((__bridge AXUIElementRef)node, name,
                                                (__bridge CFTypeRef)value) == kAXErrorSuccess;
}
#define CHECK(expr) do { if (!(expr)) { fprintf(stderr, "AX check failed: %s\n", #expr); return 1; } } while (0)
#define AWAIT(expr) do { int i = 0; while (!(expr)) { \
    if (++i >= 100) { fprintf(stderr, "AX timed out: %s\n", #expr); return 1; } \
    usleep(50000); } } while (0)

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 1) {
            puts(AXIsProcessTrusted() ? "trusted" : "No external AX permission");
            return 0;
        }
        CHECK(argc == 2 && AXIsProcessTrusted() && atoi(argv[1]) > 1);
        id app = CFBridgingRelease(AXUIElementCreateApplication(atoi(argv[1])));
        id field = nil;
        AWAIT((field = find(attribute(app, kAXMainWindowAttribute), @"Email", 10)));
        id group = attribute(field, kAXParentAttribute);
        CHECK([attribute(group, kAXRoleAttribute) isEqual:NSAccessibilityGroupRole]);
        id pin = find(group, @"PIN", 3);
        CHECK(pin && ![attribute(pin, kAXValueAttribute) isEqual:@"secret"]);
        // A successful AX call may only mean the void setter was dispatched.
        // The form latches any attempted PIN change. Wait for a later edit
        // to be processed before inspecting the result.
        set(pin, kAXValueAttribute, @"ignored");
        CHECK(set(field, kAXValueAttribute, @"A🎵אב@x"));
        AWAIT([attribute(field, kAXValueAttribute) isEqual:@"A🎵אב@x"]);
        CHECK(find(group, @"PIN", 3) && !find(group, @"PIN edited", 3));
        CHECK(![attribute(pin, kAXValueAttribute) isEqual:@"ignored"]);
        CFRange range = CFRangeMake(1, 4);
        id selection = CFBridgingRelease(AXValueCreate(kAXValueCFRangeType, &range));
        CHECK(set(field, kAXSelectedTextRangeAttribute, selection));
        AWAIT([attribute(field, kAXSelectedTextAttribute) isEqual:@"🎵אב"]);
        id slider = find(group, @"Level", 2);
        CHECK(act(slider, kAXIncrementAction));
        AWAIT([attribute(slider, kAXValueAttribute) doubleValue] == 4);
        id win = attribute(app, kAXMainWindowAttribute);
        id list = find(win, @"Records", 9);
        CHECK(list && act(find(list, @"Row 0", 3), kAXPressAction));
        AWAIT(find(group, @"Selected 0", 3));
        CHECK(act(list, kAXIncrementAction));
        AWAIT(!find(list, @"Row 0", 3));
        CHECK(act(list, kAXDecrementAction));
        AWAIT(find(list, @"Row 0", 3));
        CHECK(act(find(group, @"Save", 3), kAXPressAction));
        AWAIT(find(win, @"Close", 9));
        CHECK(!find(win, @"Email", 9));
        set(field, kAXValueAttribute, @"retired");
        CHECK(act(find(win, @"Close", 9), kAXPressAction));
        id restored = nil;
        AWAIT((restored = find(win, @"Email", 9)));
        CHECK([attribute(restored, kAXValueAttribute) isEqual:@"A🎵אב@x"]);
        // Once the same semantic ID is mounted again the old AX reference
        // must still be inert. A subsequent slider update drains the queue.
        set(field, kAXValueAttribute, @"retired");
        id nextLevel = find(win, @"Level", 9);
        CHECK(act(nextLevel, kAXDecrementAction));
        AWAIT([attribute(nextLevel, kAXValueAttribute) doubleValue] == 3);
        CHECK([attribute(restored, kAXValueAttribute) isEqual:@"A🎵אב@x"]);
        puts("PASS independent macOS AX process");
        return 0;
    }
}
