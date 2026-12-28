// An independent AT-SPI client. Run each assertion in a fresh process so
// a missing event cannot be hidden by an earlier client's local cache.
#include <atspi/atspi.h>
#include <stdio.h>
#include <assert.h>
#include <string.h>

static AtspiAccessible *find(AtspiAccessible *parent, const char *name, int depth) {
    if (!parent || !depth) return NULL;
    int count = atspi_accessible_get_child_count(parent, NULL);
    for (int i = 0; i < count; ++i) {
        AtspiAccessible *child = atspi_accessible_get_child_at_index(parent, i, NULL);
        if (!child) continue;
        char *title = atspi_accessible_get_name(child, NULL);
        int matches = title && !strcmp(title, name);
        g_free(title);
        if (matches) return child;
        AtspiAccessible *result = find(child, name, depth - 1);
        g_object_unref(child);
        if (result) return result;
    }
    return NULL;
}
static void pump(void) {
    for (int i = 0; i < 32 && g_main_context_iteration(NULL, FALSE); ++i) {}
    g_usleep(10000);
}
#define WAIT_FOR(expr) do { \
    gint64 deadline = g_get_monotonic_time() + 5000000; \
    while (!(expr)) { if (g_get_monotonic_time() >= deadline) { \
        fprintf(stderr, "Timed out: %s\n", #expr); return 0; } pump(); } \
} while (0)
static int announcements;
static void announced(AtspiEvent *event, void *data) {
    if (G_VALUE_HOLDS_STRING(&event->any_data) &&
        !g_strcmp0(g_value_get_string(&event->any_data), "Selected 0")) ++announcements;
    g_boxed_free(ATSPI_TYPE_EVENT, event);
}
static int perform(AtspiAccessible *obj, const char *name) {
    AtspiAction *a = atspi_accessible_get_action_iface(obj);
    if (!a) return 0;
    int success = 0;
    for (int i = 0; i < atspi_action_get_n_actions(a, NULL); ++i) {
        char *label = atspi_action_get_action_name(a, i, NULL);
        int matches = !g_strcmp0(label, name);
        g_free(label);
        if (matches) { success = atspi_action_do_action(a, i, NULL); break; }
    }
    g_object_unref(a);
    return success;
}
static int description(AtspiAccessible *item, const char *value) {
    char *s = atspi_accessible_get_description(item, NULL);
    int ok = !g_strcmp0(s, value);
    g_free(s);
    return ok;
}
static int focused(AtspiAccessible *item) {
    AtspiStateSet *states = atspi_accessible_get_state_set(item);
    int result = atspi_state_set_contains(states, ATSPI_STATE_FOCUSED);
    g_object_unref(states);
    return result;
}
static int selection(AtspiText *text) {
    AtspiRange *r = atspi_text_get_selection(text, 0, NULL);
    int result = r && r->start_offset == 1 && r->end_offset == 4;
    g_free(r);
    return result;
}
static int form(AtspiAccessible *desktop, AtspiAccessible *field) {
    AtspiAccessible *group = atspi_accessible_get_parent(field, NULL);
    assert(group && atspi_accessible_get_role(group, NULL) == ATSPI_ROLE_PANEL);
    assert(atspi_accessible_get_index_in_parent(field, NULL) == 0);
    AtspiAccessible *pin = find(group, "PIN", 1), *slider = find(group, "Level", 1);
    AtspiAccessible *save = find(group, "Save", 1), *pane = find(desktop, "Records", 9);
    assert(pin && slider && save && pane);
    assert(atspi_accessible_get_role(pin, NULL) == ATSPI_ROLE_PASSWORD_TEXT);
    assert(!atspi_accessible_get_text_iface(pin) && !atspi_accessible_get_editable_text_iface(pin));
    assert(!description(pin, "secret"));
    AtspiText *text = atspi_accessible_get_text_iface(field);
    AtspiEditableText *edit = atspi_accessible_get_editable_text_iface(field);
    assert(text && edit && description(field, "For receipts"));
    AtspiAccessible *toggle = find(group, "Alerts", 1);
    assert(toggle && perform(toggle, "click"));
    WAIT_FOR(atspi_accessible_get_index_in_parent(field, NULL) == 1);
    AtspiAccessible *same = atspi_accessible_get_child_at_index(group, 1, NULL);
    assert(same == field && perform(toggle, "click"));
    WAIT_FOR(atspi_accessible_get_index_in_parent(field, NULL) == 0);
    g_object_unref(toggle); g_object_unref(same);
    AtspiEventListener *listener = atspi_event_listener_new(announced, NULL, NULL);
    assert(atspi_event_listener_register(listener, "object:announcement", NULL));
    AtspiAccessible *row = find(pane, "Row 0", 1);
    assert(row && perform(row, "click"));
    WAIT_FOR(announcements == 1);
    assert(perform(row, "click"));
    AtspiValue *level = atspi_accessible_get_value_iface(slider);
    assert(level && atspi_value_get_minimum_increment(level, NULL) == 1);
    assert(perform(slider, "increment"));
    WAIT_FOR(description(slider, "4") && atspi_value_get_current_value(level, NULL) == 4);
    assert(perform(slider, "decrement"));
    WAIT_FOR(description(slider, "3"));
    const char *sample = "A🎵אב@x";
    assert(atspi_editable_text_set_text_contents(edit, sample, NULL));
    WAIT_FOR(atspi_text_get_character_count(text, NULL) == 6 && focused(field));
    char *value = atspi_text_get_text(text, 0, -1, NULL);
    assert(value && !strcmp(value, sample));
    g_free(value);
    AtspiTextRange *line = atspi_text_get_string_at_offset(text, 3, ATSPI_TEXT_GRANULARITY_LINE, NULL);
    assert(line && line->start_offset == 0 && line->end_offset == 6 && !strcmp(line->content, sample));
    g_boxed_free(ATSPI_TYPE_TEXT_RANGE, line);
    assert(!atspi_text_set_caret_offset(text, 9, NULL));
    assert(atspi_text_set_caret_offset(text, 2, NULL));
    WAIT_FOR(atspi_text_get_caret_offset(text, NULL) == 2);
    assert(atspi_text_add_selection(text, 1, 4, NULL));
    WAIT_FOR(selection(text));
    gint64 start = g_get_monotonic_time();
    for (int i = 0; i < 50; ++i) assert(atspi_text_get_character_count(text, NULL) == 6);
    printf("ACCESS AT-SPI character count %.1f us/op (50 bus calls)\n", (g_get_monotonic_time() - start) / 50.0);
    assert(perform(pane, "scroll forward"));
    WAIT_FOR(atspi_accessible_get_index_in_parent(row, NULL) < 0);
    assert(!perform(row, "click"));
    WAIT_FOR(perform(pane, "scroll backward"));
    AtspiAccessible *restored = NULL;
    WAIT_FOR((restored = find(pane, "Row 0", 1)));
    assert(restored != row && !perform(row, "click"));
    assert(announcements == 1);
    assert(perform(save, "click"));
    AtspiAccessible *close = NULL;
    WAIT_FOR((close = find(desktop, "Close", 9)));
    assert(!perform(save, "click") && !atspi_text_set_caret_offset(text, 0, NULL));
    assert(perform(close, "click"));
    AtspiAccessible *fresh = NULL;
    WAIT_FOR((fresh = find(desktop, "Email", 9)));
    assert(fresh != field && !perform(save, "click"));
    atspi_event_listener_deregister(listener, "object:announcement", NULL);
    g_object_unref(listener);
    g_object_unref(level);
    g_object_unref(edit); g_object_unref(text); g_object_unref(group); g_object_unref(pin);
    g_object_unref(pane); g_object_unref(row); g_object_unref(restored); g_object_unref(slider);
    g_object_unref(close); g_object_unref(save); g_object_unref(fresh);
    puts("PASS independent AT-SPI form, live event, text, step, scroll and retirement");
    return 1;
}
int main(int argc, char **argv) {
    if (argc != 3 || atspi_init()) return 1;
    AtspiAccessible *desktop = atspi_get_desktop(0);
    AtspiAccessible *item = find(desktop, argv[2], 9);
    fprintf(stderr, "looking for %s\n", argv[2]);
    int ok = 0;
    if (item && !strcmp(argv[1], "form")) ok = form(desktop, item);
    if (item && !strcmp(argv[1], "read")) ok = 1;
    if (item && !strcmp(argv[1], "click")) {
        AtspiAction *action = atspi_accessible_get_action_iface(item);
        ok = action && atspi_action_do_action(action, 0, NULL);
        if (action) g_object_unref(action);
    }
    if (item && !strcmp(argv[1], "center")) {
        AtspiComponent *c = atspi_accessible_get_component_iface(item);
        AtspiRect *r = c ? atspi_component_get_extents(c, ATSPI_COORD_TYPE_WINDOW, NULL) : NULL;
        if (r && r->width > 0 && r->height > 0) {
            printf("%d %d\n", r->x + r->width / 2, r->y + r->height / 2);
            ok = 1;
        }
        g_free(r);
        if (c) g_object_unref(c);
    }
    if (item) g_object_unref(item);
    if (desktop) g_object_unref(desktop);
    atspi_exit();
    return ok ? 0 : 1;
}
