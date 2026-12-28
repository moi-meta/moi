#include "accessibility_internal.h"
#include <atk-bridge.h>

// Main-thread snapshots arrive in parent-first order. Index by stable
// semantic ID, not viewport position: AT clients retain nodes across edits.
static AtkObject *app, *frame;
static SDL_Window *window;
static GPtrArray *snapshot;
static bool tried, active;
static void component_init(AtkComponentIface *iface);
static void action_init(AtkActionIface *iface);
G_DEFINE_TYPE_WITH_CODE(Node, node, ATK_TYPE_OBJECT,
    G_IMPLEMENT_INTERFACE(ATK_TYPE_COMPONENT, component_init)
    G_IMPLEMENT_INTERFACE(ATK_TYPE_ACTION, action_init))

typedef Node MoiFrame;
typedef NodeClass MoiFrameClass;
G_DEFINE_TYPE_WITH_CODE(MoiFrame, moi_frame, node_get_type(),
    G_IMPLEMENT_INTERFACE(ATK_TYPE_WINDOW, NULL))
static void moi_frame_init(MoiFrame *obj) {}
static void moi_frame_class_init(MoiFrameClass *klass) {}
// Give ranges a real Value interface. A screen reader can query the step
// without having to infer it from the two actions or parse the label.
typedef Node MoiRange;
typedef NodeClass MoiRangeClass;
static void range_init(AtkValueIface *iface);
G_DEFINE_TYPE_WITH_CODE(MoiRange, moi_range, node_get_type(),
    G_IMPLEMENT_INTERFACE(ATK_TYPE_VALUE, range_init))
static void moi_range_init(MoiRange *obj) {}
static void moi_range_class_init(MoiRangeClass *klass) {}
static void number(AtkValue *obj, double *value, char **text) {
    *value = ((Node *)obj)->current;
    if (text) *text = NULL;
}
static AtkRange *limits(AtkValue *obj) {
    Node *node = (Node *)obj;
    return atk_range_new(node->minimum, node->maximum, NULL);
}
static double increment(AtkValue *obj) { return ((Node *)obj)->step; }
static void set_number(AtkValue *obj, double value) {
    Node *node = (Node *)obj;
    if (node->index >= 0 && node->base.role == ATK_ROLE_SLIDER && (node->flags & MOI_ENABLED) &&
        value >= node->minimum && value <= node->maximum)
        moi_access_progress(node->id, (float)value);
}
static void range_init(AtkValueIface *iface) {
    iface->get_value_and_text = number;
    iface->get_range = limits;
    iface->get_increment = increment;
    iface->set_value = set_number;
}

static bool frame_active;
static Uint64 fast_until;

static gint count(AtkObject *obj) {
    if (obj == app) return frame ? 1 : 0;
    GPtrArray *list = ((Node *)obj)->children;
    return list ? (int)list->len : 0;
}
static AtkObject *child(AtkObject *obj, gint i) {
    if (i < 0 || i >= count(obj)) return NULL;
    return g_object_ref(obj == app ? frame : (AtkObject *)((Node *)obj)->children->pdata[i]);
}
static gint position(AtkObject *obj) { return ((Node *)obj)->index; }
static AtkStateSet *states(AtkObject *obj) {
    Node *node = (Node *)obj;
    AtkStateSet *set = atk_state_set_new();
    if (node->index < 0) {
        atk_state_set_add_state(set, ATK_STATE_DEFUNCT);
        return set;
    }
    if (obj == frame && frame_active) atk_state_set_add_state(set, ATK_STATE_ACTIVE);
    atk_state_set_add_state(set, ATK_STATE_VISIBLE);
    atk_state_set_add_state(set, ATK_STATE_SHOWING);
    if (node->flags & MOI_ENABLED) {
        atk_state_set_add_state(set, ATK_STATE_ENABLED);
        atk_state_set_add_state(set, ATK_STATE_SENSITIVE);
    }
    if (node->id && obj->role != ATK_ROLE_LABEL && obj->role != ATK_ROLE_PROGRESS_BAR && obj->role != ATK_ROLE_PANEL)
        atk_state_set_add_state(set, ATK_STATE_FOCUSABLE);
    if (obj->role == ATK_ROLE_ENTRY || obj->role == ATK_ROLE_PASSWORD_TEXT) {
        if (node->flags & MOI_ENABLED) atk_state_set_add_state(set, ATK_STATE_EDITABLE);
        atk_state_set_add_state(set, (node->flags & MOI_MULTILINE) ? ATK_STATE_MULTI_LINE : ATK_STATE_SINGLE_LINE);
    }
    if (node->flags & MOI_FOCUSED) atk_state_set_add_state(set, ATK_STATE_FOCUSED);
    if (node->flags & MOI_CHECKED) atk_state_set_add_state(set, ATK_STATE_CHECKED);
    if (node->flags & MOI_SELECTED) atk_state_set_add_state(set, ATK_STATE_SELECTED);
    if (node->flags & MOI_INVALID) atk_state_set_add_state(set, ATK_STATE_INVALID_ENTRY);
    return set;
}
static void node_dispose(GObject *obj) {
    g_clear_pointer(&((Node *)obj)->children, g_ptr_array_unref);
    G_OBJECT_CLASS(node_parent_class)->finalize(obj);
}
static void node_class_init(NodeClass *klass) {
    G_OBJECT_CLASS(klass)->finalize = node_dispose;
    klass->get_n_children = count;
    klass->ref_child = child;
    klass->get_index_in_parent = position;
    klass->ref_state_set = states;
}
static void node_init(Node *node) { node->flags = MOI_ENABLED; }

static void extents(AtkComponent *obj, gint *x, gint *y, gint *w, gint *h, AtkCoordType coord) {
    SDL_Rect rect = ((Node *)obj)->bounds;
    int left = 0, top = 0;
    if (window && coord == ATK_XY_SCREEN) SDL_GetWindowPosition(window, &left, &top);
    if (coord == ATK_XY_PARENT && ATK_OBJECT(obj)->accessible_parent) {
        Node *p = (Node *)ATK_OBJECT(obj)->accessible_parent;
        left = -p->bounds.x;
        top = -p->bounds.y;
    }
    *x = rect.x + left; *y = rect.y + top;
    *w = rect.w; *h = rect.h;
}
static gboolean focus(AtkComponent *obj) {
    Node *n = (Node *)obj;
    return n->index >= 0 && n->id > 0 && (n->flags & MOI_ENABLED) && moi_access_action(n->id, false);
}
static void component_init(AtkComponentIface *iface) {
    iface->get_extents = extents;
    iface->grab_focus = focus;
}
static gint actions(AtkAction *obj) {
    Node *n = (Node *)obj;
    if (n->index < 0 || !n->id) return 0;
    switch (n->base.role) {
    case ATK_ROLE_LABEL: case ATK_ROLE_PROGRESS_BAR: case ATK_ROLE_PANEL: return 0;
    case ATK_ROLE_SCROLL_PANE: return !!(n->flags & MOI_FORWARD) + !!(n->flags & MOI_BACKWARD);
    case ATK_ROLE_SLIDER: return 2;
    default: return 1;
    }
}
static const gchar *action_name(AtkAction *obj, gint i) {
    if (i < 0 || i >= actions(obj)) return NULL;
    Node *n = (Node *)obj;
    if (n->base.role == ATK_ROLE_SCROLL_PANE)
        return !i && (n->flags & MOI_FORWARD) ? "scroll forward" : "scroll backward";
    if (actions(obj) == 2) return i ? "decrement" : "increment";
    return "click";
}
static gboolean activate(AtkAction *obj, gint i) {
    Node *n = (Node *)obj;
    if (i < 0 || i >= actions(obj) || !(n->flags & MOI_ENABLED)) return FALSE;
    if (n->base.role == ATK_ROLE_SLIDER) {
        double step = n->step > 0 ? n->step : (n->maximum - n->minimum) / 20;
        return moi_access_progress(n->id, (float)CLAMP(n->current + (i ? -step : step), n->minimum, n->maximum));
    }
    if (n->base.role == ATK_ROLE_SCROLL_PANE)
        return moi_access_scroll(n->id, !i && (n->flags & MOI_FORWARD));
    return moi_access_action(n->id, n->base.role != ATK_ROLE_ENTRY && n->base.role != ATK_ROLE_PASSWORD_TEXT);
}
static void action_init(AtkActionIface *iface) {
    iface->get_n_actions = actions;
    iface->get_name = action_name;
    iface->do_action = activate;
}

static AtkObject *root(void) { return app; }
static const char *toolkit(void) { return "moi"; }
static const char *version(void) { return SDL_GetRevision(); }
static AtkObject *create(AtkRole role, AtkObject *parent, const char *name) {
    AtkObject *obj = g_object_new(role == ATK_ROLE_ENTRY ? moi_field_get_type() :
                                  role == ATK_ROLE_FRAME ? moi_frame_get_type() :
                                  role == ATK_ROLE_SLIDER || role == ATK_ROLE_PROGRESS_BAR ?
                                  moi_range_get_type() : node_get_type(), NULL);
    atk_object_initialize(obj, NULL);
    atk_object_set_role(obj, role);
    atk_object_set_name(obj, name);
    if (parent) atk_object_set_parent(obj, parent);
    return obj;
}
static void start(SDL_Window *win) {
    tried = true;
    if (!g_getenv("DBUS_SESSION_BUS_ADDRESS") || g_strcmp0(g_getenv("NO_AT_BRIDGE"), "1") == 0) return;
    window = win;
    snapshot = g_ptr_array_new_with_free_func(g_object_unref);
    app = create(ATK_ROLE_APPLICATION, NULL, SDL_GetWindowTitle(win));
    frame = create(ATK_ROLE_FRAME, app, SDL_GetWindowTitle(win));
    AtkUtilClass *util = g_type_class_ref(ATK_TYPE_UTIL);
    util->get_root = root;
    util->get_toolkit_name = toolkit;
    util->get_toolkit_version = version;
    g_type_class_unref(util);
    active = atk_bridge_adaptor_init(NULL, NULL) == 0;
}

static void unlink_node(Node *n, bool retired) {
    AtkObject *old = ATK_OBJECT(n), *parent = old->accessible_parent;
    int index = n->index;
    n->index = -1;
    if (retired && n->base.role == ATK_ROLE_ENTRY) {
        moi_field_snapshot(n, NULL);
        atk_object_set_description(old, "");
    }
    if (parent) {
        g_ptr_array_remove_index(((Node *)parent)->children, index);
        g_signal_emit_by_name(parent, "children-changed::remove", index, old, NULL);
        atk_object_set_parent(old, NULL);
    }
    if (retired) {
        if (n->flags & MOI_FOCUSED) atk_object_notify_state_change(old, ATK_STATE_FOCUSED, FALSE);
        atk_object_notify_state_change(old, ATK_STATE_DEFUNCT, TRUE);
    }
}
static void announce(AtkObject *obj, const char *name) {
    if (g_signal_lookup("notification", ATK_TYPE_OBJECT)) {
#if ATK_CHECK_VERSION(2, 50, 0)
        g_signal_emit_by_name(obj, "notification", name, ATK_LIVE_POLITE);
        return;
#endif
    }
    if (g_signal_lookup("announcement", ATK_TYPE_OBJECT))
        g_signal_emit_by_name(obj, "announcement", name);
}

void moi_access_publish(SDL_Window *win, const MoiItem *items, int size) {
    static const AtkRole roles[] = {
        ATK_ROLE_LABEL, ATK_ROLE_PUSH_BUTTON, ATK_ROLE_CHECK_BOX, ATK_ROLE_ENTRY, ATK_ROLE_SCROLL_PANE,
        ATK_ROLE_TOGGLE_BUTTON, ATK_ROLE_RADIO_BUTTON, ATK_ROLE_SLIDER, ATK_ROLE_PROGRESS_BAR, ATK_ROLE_COMBO_BOX,
        ATK_ROLE_PANEL
    };
    if (!tried) start(win);
    if (!active) return;
    SDL_Rect *bounds = &((Node *)frame)->bounds;
    SDL_GetWindowSize(win, &bounds->w, &bounds->h);
    GHashTable *ids = g_hash_table_new(g_direct_hash, g_direct_equal);
    GPtrArray *next = g_ptr_array_new_with_free_func(g_object_unref);
    ((Node *)frame)->next_count = 0;
    for (guint i = 0; i < snapshot->len; ++i) {
        Node *node = snapshot->pdata[i];
        node->next_parent = NULL;
        node->next_count = 0;
        node->next_index = -1;
        g_hash_table_insert(ids, GINT_TO_POINTER(node->id), node);
    }
    for (int i = 0; i < size; ++i) {
        const MoiItem *item = &items[i];
        AtkRole role = item->flags & MOI_SECRET ? ATK_ROLE_PASSWORD_TEXT :
            ((unsigned)item->role < G_N_ELEMENTS(roles) ? roles[item->role] : ATK_ROLE_UNKNOWN);
        Node *p = g_hash_table_lookup(ids, GINT_TO_POINTER(item->parent));
        if (!p || !p->next_parent) p = (Node *)frame;
        Node *n = g_hash_table_lookup(ids, GINT_TO_POINTER(item->id));
        if (!n || n->base.role != role) {
            n = (Node *)create(role, NULL, item->name);
            n->id = item->id;
            n->index = -1;
            g_hash_table_insert(ids, GINT_TO_POINTER(n->id), n);
        } else g_object_ref(n);
        n->next_parent = ATK_OBJECT(p);
        n->next_index = p->next_count++;
        g_ptr_array_add(next, n);
    }
    g_hash_table_unref(ids);
    // Remove in reverse order so all old sibling indices remain valid.
    for (int i = (int)snapshot->len - 1; i >= 0; --i) {
        Node *n = snapshot->pdata[i];
        if (n->next_parent != n->base.accessible_parent || n->index != n->next_index)
            unlink_node(n, !n->next_parent);
    }
    for (int i = 0; i < size; ++i) {
        Node *n = next->pdata[i];
        const MoiItem *item = &items[i];
        AtkObject *obj = ATK_OBJECT(n);
        bool mount = n->index < 0;
        bool speak = n->base.role == ATK_ROLE_LABEL && (n->flags & item->flags & MOI_LIVE) &&
                     *item->name && g_strcmp0(obj->name, item->name);
        n->step = item->step;
        int changes = n->flags ^ item->flags;
        n->flags = item->flags;
        n->bounds = item->bounds;
        n->minimum = item->minimum;
        n->maximum = item->maximum;
        bool value_change = n->current != item->current && ATK_IS_VALUE(n);
        n->current = item->current;
        if (g_strcmp0(obj->name, item->name)) atk_object_set_name(obj, item->name);
        const char *value = item->flags & MOI_SECRET ? "" : item->value;
        const char *description = item->error && *item->error ? item->error :
                                  item->description && *item->description ? item->description : value;
        if (g_strcmp0(obj->description, description)) atk_object_set_description(obj, description);
        if (n->base.role == ATK_ROLE_ENTRY) moi_field_snapshot(n, item);
        if (mount) {
            Node *p = (Node *)n->next_parent;
            if (!p->children) p->children = g_ptr_array_new();
            n->index = n->next_index;
            g_ptr_array_insert(p->children, n->index, obj);
            atk_object_set_parent(obj, n->next_parent);
            g_signal_emit_by_name(n->next_parent, "children-changed::add", n->index, obj, NULL);
        }
        if (value_change && !mount) g_signal_emit_by_name(n, "value-changed", n->current, NULL);
        if (speak) announce(obj, item->name);
        if (changes & MOI_ENABLED) atk_object_notify_state_change(obj, ATK_STATE_ENABLED, !!(n->flags & MOI_ENABLED));
        if (changes & MOI_CHECKED) atk_object_notify_state_change(obj, ATK_STATE_CHECKED, !!(n->flags & MOI_CHECKED));
        if (changes & MOI_SELECTED) atk_object_notify_state_change(obj, ATK_STATE_SELECTED, !!(n->flags & MOI_SELECTED));
        if (changes & MOI_FOCUSED) atk_object_notify_state_change(obj, ATK_STATE_FOCUSED, !!(n->flags & MOI_FOCUSED));
    }
    g_ptr_array_unref(snapshot);
    snapshot = next;
}

// A reader typically makes several synchronous D-Bus calls in sequence.
// Shorten the wait only during a burst, then return to the idle interval.
int moi_access_pump(void) {
    if (!active) {
        // The settings portal also uses the default GLib context.
        for (int i = 0; i < 8 && g_main_context_iteration(NULL, FALSE); ++i) {}
        return 0;
    }
    bool focused = (SDL_GetWindowFlags(window) & SDL_WINDOW_INPUT_FOCUS) != 0;
    if (focused != frame_active) {
        frame_active = focused;
        atk_object_notify_state_change(frame, ATK_STATE_ACTIVE, focused);
        g_signal_emit_by_name(frame, focused ? "activate" : "deactivate");
    }
    for (int i = 0; i < 8 && g_main_context_iteration(NULL, FALSE); ++i)
        fast_until = SDL_GetTicks() + 80;
    return SDL_GetTicks() < fast_until ? 2 : 40;
}
void moi_access_close(void) {
    if (snapshot) for (int i = (int)snapshot->len - 1; i >= 0; --i) unlink_node(snapshot->pdata[i], true);
    if (active) atk_bridge_adaptor_cleanup();
    active = tried = frame_active = false;
    fast_until = 0;
    window = NULL;
    g_clear_pointer(&snapshot, g_ptr_array_unref);
    g_clear_object(&frame);
    g_clear_object(&app);
}
