// This client sees public AppKit objects only. It never imports moi headers
// or reaches into the adapter's ID table, snapshot or queue.
#import <AppKit/AppKit.h>
#include <assert.h>

void check_action(int, const char *);
void check_progress(double);
void check_edit(const char *, int, int);
void check_no_action(void);

void exercise_form(NSView *view) {
    id<NSAccessibility> group = view.accessibilityChildren.firstObject;
    assert([group.accessibilityRole isEqual:NSAccessibilityGroupRole]);
    assert(group.accessibilityChildren.count == 4 && group.accessibilityParent == view);
    id<NSAccessibility> field = group.accessibilityChildren[0];
    id<NSAccessibility> pin = group.accessibilityChildren[1];
    id<NSAccessibility> pane = group.accessibilityChildren[2];
    id<NSAccessibility> level = group.accessibilityChildren[3];
    assert(field.accessibilityParent == group && field.isAccessibilityFocused);
    assert([field isAccessibilitySelectorAllowed:@selector(setAccessibilityValue:)]);
    assert(field.accessibilityNumberOfCharacters == 7);
    assert([field.accessibilitySelectedText isEqual:@"🎵אב"]);
    assert(![field accessibilityStringForRange:NSMakeRange(2, 1)]);
    field.accessibilitySelectedTextRange = NSMakeRange(2, 1);
    field.accessibilitySelectedTextRange = NSMakeRange(1, NSUIntegerMax);
    assert(!pin.accessibilityValue && !pin.accessibilitySelectedText);
    assert(![pin isAccessibilitySelectorAllowed:@selector(setAccessibilityValue:)]);
    pin.accessibilityValue = @"ignored";
    pin.accessibilitySelectedTextRange = NSMakeRange(0, 0);
    check_no_action();
    field.accessibilitySelectedTextRange = NSMakeRange(1, 4);
    check_edit("A🎵אב@x", 1, 4);
    field.accessibilitySelectedText = @"é";
    check_edit("Aé@x", -1, -1);
    field.accessibilityValue = @"جدید";
    check_edit("جدید", -1, -1);
    assert([level accessibilityPerformIncrement]);
    check_action(3, "set-progress"); check_progress(57);
    assert([level accessibilityPerformDecrement]);
    check_action(3, "set-progress"); check_progress(43);
    assert(pane.accessibilityChildren.count == 1);
    assert(pane.accessibilityCustomActions.count == 2);
    assert([pane accessibilityPerformIncrement]); check_action(6, "page-forward");
    assert([pane accessibilityPerformDecrement]); check_action(6, "page-backward");
    check_no_action();
}
