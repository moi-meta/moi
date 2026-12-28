#include <gio/gio.h>
#include "runtime/integration.h"

// GTK is optional. Only load it when an application requests a popup.
// SDL handles tray icons independently through the available desktop host.
#include <dlfcn.h>
static void *gtk;
static gpointer popup;
static gboolean chosen, done;
static void (*destroy_widget)(gpointer);

static void activated(gpointer item, gpointer data) {
    chosen = TRUE;
    moi_post_action("(menu context %d)", GPOINTER_TO_INT(data));
}
static void dismissed(gpointer menu, gpointer data) {
    if (!chosen) moi_post_action("(menu context cancelled)", 0);
    done = TRUE;
}

bool moi_menu_pump(void) {
    if (!popup) return false;
    for (int i = 0; i < 8 && !done && g_main_context_iteration(NULL, FALSE); ++i) {}
    if (done) {
        destroy_widget(popup);
        g_object_unref(popup);
        popup = NULL;
    }
    return popup != NULL;
}

bool moi_native_menu(int kind, const char *title, const MoiMenuItem *items, int count) {
    if (kind == MOI_BAR) {
        if (!count && popup) { done = TRUE; moi_menu_pump(); }
        return false;
    }
    if (popup) return false;
    if (!gtk) gtk = dlopen("libgtk-3.so.0", RTLD_LAZY | RTLD_LOCAL);
    if (!gtk) return false;
    gboolean (*init)(int *, char ***) = dlsym(gtk, "gtk_init_check");
    gpointer (*create)(void) = dlsym(gtk, "gtk_menu_new");
    gpointer (*button)(const char *) = dlsym(gtk, "gtk_menu_item_new_with_label");
    void (*append)(gpointer, gpointer) = dlsym(gtk, "gtk_menu_shell_append");
    void (*show)(gpointer) = dlsym(gtk, "gtk_widget_show_all");
    void (*open)(gpointer, gpointer, gpointer, gpointer, gpointer, guint, guint32) =
        dlsym(gtk, "gtk_menu_popup");
    destroy_widget = dlsym(gtk, "gtk_widget_destroy");
    if (!init || !create || !button || !append || !show || !open || !destroy_widget ||
        !init(NULL, NULL)) return false;
    popup = g_object_ref_sink(create());
    chosen = done = FALSE;
    for (int i = 0; i < count; ++i) {
        gpointer entry = button(items[i].name);
        g_signal_connect(entry, "activate", G_CALLBACK(activated), GINT_TO_POINTER(items[i].id));
        append(popup, entry);
    }
    g_signal_connect(popup, "selection-done", G_CALLBACK(dismissed), NULL);
    show(popup);
    open(popup, NULL, NULL, NULL, NULL, 0, 0);
    return true;
}
