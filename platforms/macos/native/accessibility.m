#import <AppKit/AppKit.h>
#include <limits.h>
#include <string.h>
#include "accessibility/access.h"

// AppKit callbacks only queue SDL events. Nodes outliving a snapshot are
// detached so a stale assistive action cannot activate a different item.
@interface MoiElement : NSAccessibilityElement
@property int itemID, kind, flags;
@property float low, high, current, step;
@property (strong) id snapshotValue;
@property NSRange selection;
@property SDL_Rect bounds;
@property (weak) NSView *host;
@end

@implementation MoiElement
- (BOOL)isAccessibilityEnabled { return self.itemID && (self.flags & MOI_ENABLED); }
- (BOOL)isAccessibilityFocused { return (self.flags & MOI_FOCUSED) != 0; }
- (BOOL)isAccessibilitySelected { return (self.flags & MOI_SELECTED) != 0; }
- (void)setAccessibilityFocused:(BOOL)focused {
    if (focused && self.isAccessibilityEnabled) moi_access_action(self.itemID, false);
}
- (NSRect)accessibilityFrame {
    NSView *view = self.host;
    SDL_Rect b = self.bounds;
    CGFloat y = view.isFlipped ? b.y : NSHeight(view.bounds) - b.y - b.h;
    NSRect rect = [view convertRect:NSMakeRect(b.x, y, b.w, b.h) toView:nil];
    return [view.window convertRectToScreen:rect];
}
- (BOOL)plainField {
    return self.itemID && self.kind == MOI_FIELD && !(self.flags & MOI_SECRET);
}
- (BOOL)canEdit { return self.isAccessibilityEnabled && self.plainField; }
- (BOOL)isAccessibilitySelectorAllowed:(SEL)selector {
    if (selector == @selector(setAccessibilitySelectedTextRange:) ||
        selector == @selector(setAccessibilitySelectedText:)) return self.canEdit;
    if (selector == @selector(setAccessibilityValue:))
        return self.canEdit || (self.isAccessibilityEnabled && self.kind == MOI_SLIDER);
    if (selector == @selector(accessibilityPerformIncrement) ||
        selector == @selector(accessibilityPerformDecrement)) {
        return self.isAccessibilityEnabled && (self.kind == MOI_SLIDER ||
            (self.kind == MOI_SCROLL && (self.flags &
                (selector == @selector(accessibilityPerformIncrement) ? MOI_FORWARD : MOI_BACKWARD))));
    }
    return [super isAccessibilitySelectorAllowed:selector];
}
- (id)accessibilityValue { return self.snapshotValue; }
- (void)setAccessibilityValue:(id)value {
    if (self.isAccessibilityEnabled && self.kind == MOI_SLIDER && [value isKindOfClass:NSNumber.class]) {
        float amount = [value floatValue];
        if (amount >= self.low && amount <= self.high) moi_access_progress(self.itemID, amount);
    } else if (self.canEdit && [value isKindOfClass:NSString.class]) {
        const char *s = [value UTF8String];
        if (s && strlen(s) == [value lengthOfBytesUsingEncoding:NSUTF8StringEncoding])
            moi_access_edit(self.itemID, s, -1, -1);
    }
}
- (NSInteger)accessibilityNumberOfCharacters {
    return self.plainField ? (NSInteger)[self.snapshotValue length] : 0;
}
- (BOOL)validRange:(NSRange)range {
    if (!self.plainField) return NO;
    NSString *s = self.snapshotValue;
    if (range.location > s.length || range.length > s.length - range.location) return NO;
    return (range.location == s.length || !CFStringIsSurrogateLowCharacter([s characterAtIndex:range.location])) &&
           (NSMaxRange(range) == s.length || !CFStringIsSurrogateLowCharacter([s characterAtIndex:NSMaxRange(range)]));
}
- (NSString *)accessibilityStringForRange:(NSRange)range {
    return [self validRange:range] ? [self.snapshotValue substringWithRange:range] : nil;
}
- (NSRange)accessibilitySelectedTextRange {
    return self.plainField ? self.selection : NSMakeRange(NSNotFound, 0);
}
- (NSString *)accessibilitySelectedText {
    return [self accessibilityStringForRange:self.accessibilitySelectedTextRange];
}
- (void)setAccessibilitySelectedTextRange:(NSRange)range {
    if (self.canEdit && [self validRange:range] && NSMaxRange(range) <= INT_MAX)
        moi_access_edit(self.itemID, [self.snapshotValue UTF8String], (int)range.location, (int)NSMaxRange(range));
}
- (void)setAccessibilitySelectedText:(NSString *)replacement {
    if (self.canEdit && [self validRange:self.selection] && [replacement isKindOfClass:NSString.class])
        [self setAccessibilityValue:[self.snapshotValue stringByReplacingCharactersInRange:self.selection
                                                                                withString:replacement]];
}
- (BOOL)accessibilityPerformPress {
    if (!self.isAccessibilityEnabled || self.kind == MOI_LABEL || self.kind == MOI_PROGRESS || self.kind == MOI_GROUP || self.kind == MOI_SCROLL || self.kind == MOI_SLIDER) return NO;
    return moi_access_action(self.itemID, self.kind != MOI_FIELD);
}
- (BOOL)adjust:(int)direction {
    if (!self.isAccessibilityEnabled) return NO;
    if (self.kind == MOI_SCROLL) {
        int flag = direction > 0 ? MOI_FORWARD : MOI_BACKWARD;
        return (self.flags & flag) && moi_access_scroll(self.itemID, direction > 0);
    }
    if (self.kind != MOI_SLIDER) return NO;
    float value = self.current + direction * (self.step > 0 ? self.step : (self.high - self.low) / 20);
    return moi_access_progress(self.itemID, SDL_clamp(value, self.low, self.high));
}
- (NSArray<NSAccessibilityCustomAction *> *)accessibilityCustomActions {
    if (!self.isAccessibilityEnabled || self.kind != MOI_SCROLL) return nil;
    __weak MoiElement *owner = self;
    NSMutableArray *actions = [NSMutableArray arrayWithCapacity:2];
    if (self.flags & MOI_FORWARD)
        [actions addObject:[[NSAccessibilityCustomAction alloc] initWithName:
            (self.flags & MOI_HORIZONTAL) ? @"Page right" : @"Page down"
            handler:^BOOL(void) { return [owner adjust:1]; }]];
    if (self.flags & MOI_BACKWARD)
        [actions addObject:[[NSAccessibilityCustomAction alloc] initWithName:
            (self.flags & MOI_HORIZONTAL) ? @"Page left" : @"Page up"
            handler:^BOOL(void) { return [owner adjust:-1]; }]];
    return actions;
}
- (BOOL)accessibilityPerformIncrement { return [self adjust:1]; }
- (BOOL)accessibilityPerformDecrement { return [self adjust:-1]; }
@end

static NSDictionary<NSNumber *, MoiElement *> *nodes;
static __weak NSView *host;

static NSString *role_for(const MoiItem *item) {
    switch (item->role) {
        case MOI_BUTTON: return NSAccessibilityButtonRole;
        case MOI_CHECKBOX: case MOI_SWITCH: return NSAccessibilityCheckBoxRole;
        case MOI_RADIO: return NSAccessibilityRadioButtonRole;
        case MOI_FIELD: return (item->flags & MOI_MULTILINE) ? NSAccessibilityTextAreaRole : NSAccessibilityTextFieldRole;
        case MOI_SCROLL: return NSAccessibilityScrollAreaRole;
        case MOI_SLIDER: return NSAccessibilitySliderRole;
        case MOI_PROGRESS: return NSAccessibilityProgressIndicatorRole;
        case MOI_CHOICE: return NSAccessibilityPopUpButtonRole;
        case MOI_GROUP: return NSAccessibilityGroupRole;
        default: return NSAccessibilityStaticTextRole;
    }
}

static void detach(MoiElement *node) {
    node.itemID = node.flags = 0;
    node.snapshotValue = nil;
    node.accessibilityHelp = nil;
    node.accessibilityChildren = nil;
    node.accessibilityParent = nil;
    node.host = nil;
    NSAccessibilityPostNotification(node, NSAccessibilityUIElementDestroyedNotification);
}

void moi_access_close(void) {
    for (MoiElement *node in nodes.allValues) detach(node);
    host.accessibilityChildren = nil;
    nodes = nil;
    host = nil;
}

void moi_access_publish(SDL_Window *window, const MoiItem *items, int count) {
    @autoreleasepool {
        NSWindow *win = (__bridge NSWindow *)SDL_GetPointerProperty(SDL_GetWindowProperties(window),
            SDL_PROP_WINDOW_COCOA_WINDOW_POINTER, NULL);
        NSView *view = win.contentView;
        if (!view) { moi_access_close(); return; }
        if (host != view) {
            moi_access_close();
            host = view;
            [view setAccessibilityElement:YES];
            view.accessibilityRole = NSAccessibilityGroupRole;
        }
        NSMutableDictionary *next = [NSMutableDictionary dictionaryWithCapacity:count];
        NSMutableDictionary<NSNumber *, NSMutableArray *> *groups = [NSMutableDictionary dictionary];
        groups[@0] = [NSMutableArray array];
        NSMutableArray *values = [NSMutableArray array], *selections = [NSMutableArray array];
        NSMutableArray *announcements = [NSMutableArray array];
        MoiElement *focus = nil;
        for (int i = 0; i < count; ++i) {
            const MoiItem *item = items + i;
            NSNumber *key = @(item->id);
            MoiElement *old = nodes[key];
            if (old && (old.kind != item->role || ((old.flags ^ item->flags) & MOI_SECRET))) old = nil;
            MoiElement *node = old ?: [MoiElement new];
            NSString *label = [NSString stringWithUTF8String:item->name];
            if (item->role == MOI_LABEL && (old.flags & item->flags & MOI_LIVE) &&
                !(item->flags & MOI_SECRET) && label.length && ![label isEqual:old.accessibilityLabel])
                [announcements addObject:label];
            if ((item->flags & MOI_FOCUSED) && !node.isAccessibilityFocused) focus = node;
            node.itemID = item->id;
            node.kind = item->role;
            node.flags = item->flags;
            node.bounds = item->bounds;
            node.host = view;
            // Groups and scroll containers precede their descendants.
            NSNumber *parent = groups[@(item->parent)] ? @(item->parent) : @0;
            node.accessibilityParent = (id)next[parent] ?: view;
            [groups[parent] addObject:node];
            if (item->role == MOI_GROUP || item->role == MOI_SCROLL) groups[key] = [NSMutableArray array];
            node.accessibilityRole = role_for(item);
            node.accessibilitySubrole = (item->flags & MOI_SECRET) ? NSAccessibilitySecureTextFieldSubrole : nil;
            node.accessibilityLabel = label;
            const char *info = item->error && *item->error ? item->error : item->description;
            node.accessibilityHelp = info && *info ? [NSString stringWithUTF8String:info] : nil;
            id value = nil;
            if (!(item->flags & MOI_SECRET)) {
                if (item->role == MOI_CHECKBOX || item->role == MOI_RADIO || item->role == MOI_SWITCH)
                    value = @((item->flags & MOI_CHECKED) != 0);
                else if (item->role == MOI_SLIDER || item->role == MOI_PROGRESS) {
                    node.step = item->step;
                    node.low = item->minimum;
                    node.high = item->maximum;
                    node.current = item->current;
                    node.accessibilityMinValue = @(node.low);
                    node.accessibilityMaxValue = @(node.high);
                    value = @(node.current);
                } else value = [NSString stringWithUTF8String:item->value];
            }
            if (old && ![value isEqual:node.snapshotValue] && (value || node.snapshotValue))
                [values addObject:node];
            node.snapshotValue = value;
            NSRange range = NSMakeRange(NSNotFound, 0);
            if (node.plainField && item->start >= 0 && item->end >= item->start) {
                NSRange r = NSMakeRange(item->start, item->end - item->start);
                if ([node validRange:r]) range = r;
            }
            if (old && !NSEqualRanges(range, node.selection) && range.location != NSNotFound)
                [selections addObject:node];
            node.selection = range;
            next[key] = node;
        }
        for (NSNumber *key in nodes) if (next[key] != nodes[key]) detach(nodes[key]);
        nodes = next;
        BOOL layout = NO;
        for (NSNumber *key in groups) {
            id<NSAccessibility> parent = (id)nodes[key] ?: view;
            if (![parent.accessibilityChildren isEqualToArray:groups[key]]) {
                parent.accessibilityChildren = groups[key];
                layout = YES;
            }
        }
        if (layout) NSAccessibilityPostNotification(view, NSAccessibilityLayoutChangedNotification);
        for (MoiElement *node in values) NSAccessibilityPostNotification(node, NSAccessibilityValueChangedNotification);
        for (MoiElement *node in selections)
            NSAccessibilityPostNotification(node, NSAccessibilitySelectedTextChangedNotification);
        if (focus) NSAccessibilityPostNotification(focus, NSAccessibilityFocusedUIElementChangedNotification);
        for (NSString *text in announcements)
            NSAccessibilityPostNotificationWithUserInfo(win, NSAccessibilityAnnouncementRequestedNotification,
                @{NSAccessibilityAnnouncementKey: text, NSAccessibilityPriorityKey: @(NSAccessibilityPriorityMedium)});
    }
}
