#include "services/system.h"
#include <gio/gio.h>

#define PORTAL "org.freedesktop.portal.Desktop"
#define OBJECT "/org/freedesktop/portal/desktop"
#define SETTINGS "org.freedesktop.portal.Settings"
#define APPEARANCE "org.freedesktop.appearance"

// Read once per portal owner, then follow SettingChanged. Discovery never
// blocks a frame on D-Bus. Owner changes invalidate values and pending reads.
static guint watch, subscription, generation, received;
static GDBusConnection *connection;
static int values[3];
static const char *keys[] = {"color-scheme", "reduced-motion", "contrast"};

static void setting(int index, GVariant *v) {
    guint n = v && g_variant_is_of_type(v, G_VARIANT_TYPE_UINT32) ? g_variant_get_uint32(v) : 0;
    values[index] = index == MOI_APPEARANCE ? (n == 1 ? 2 : n == 2 ? 1 : 0) : (n == 1);
    received |= 1u << index;
}

static void changed(GDBusConnection *bus, const char *sender, const char *path,
                    const char *interface, const char *signal, GVariant *args, gpointer epoch) {
    if (GPOINTER_TO_UINT(epoch) != generation || !g_variant_is_of_type(args, G_VARIANT_TYPE("(ssv)"))) return;
    const char *group, *name;
    g_autoptr(GVariant) value = NULL;
    g_variant_get(args, "(&s&sv)", &group, &name, &value);
    if (!g_str_equal(group, APPEARANCE)) return;
    for (int i = 0; i < 3; i++) if (g_str_equal(keys[i], name)) setting(i, value);
}

static void loaded(GObject *source, GAsyncResult *result, gpointer epoch) {
    g_autoptr(GVariant) reply = g_dbus_connection_call_finish(G_DBUS_CONNECTION(source), result, NULL);
    if (!reply || GPOINTER_TO_UINT(epoch) != generation) return;
    g_autoptr(GVariant) all = g_variant_get_child_value(reply, 0);
    g_autoptr(GVariant) group = g_variant_lookup_value(all, APPEARANCE, G_VARIANT_TYPE("a{sv}"));
    if (!group) return;
    for (int i = 0; i < 3; i++) if (!(received & (1u << i))) {
        g_autoptr(GVariant) v = g_variant_lookup_value(group, keys[i], NULL);
        setting(i, v);
    }
}

static void lost(GDBusConnection *bus, const char *name, gpointer data) {
    ++generation;
    received = 0;
    if (subscription) g_dbus_connection_signal_unsubscribe(connection, subscription);
    subscription = 0;
    g_clear_object(&connection);
}
static void appeared(GDBusConnection *bus, const char *name, const char *owner, gpointer data) {
    lost(NULL, NULL, NULL);
    connection = g_object_ref(bus);
    gpointer epoch = GUINT_TO_POINTER(generation);
    subscription = g_dbus_connection_signal_subscribe(bus, owner, SETTINGS, "SettingChanged",
        OBJECT, APPEARANCE, G_DBUS_SIGNAL_FLAGS_NONE, changed, epoch, NULL);
    const char *groups[] = {APPEARANCE, NULL};
    g_dbus_connection_call(bus, owner, OBJECT, SETTINGS, "ReadAll", g_variant_new("(^as)", groups),
        G_VARIANT_TYPE("(a{sa{sv}})"), G_DBUS_CALL_FLAGS_NONE, 1500, NULL, loaded, epoch);
}
void moi_preferences_close(void) {
    if (watch) g_bus_unwatch_name(watch);
    watch = 0;
    lost(NULL, NULL, NULL);
}

// An installed GNOME schema is not evidence that the user runs GNOME.
static gboolean desktop(const char *id) {
    const char *names = g_getenv("XDG_CURRENT_DESKTOP");
    if (!names) return FALSE;
    g_auto(GStrv) tokens = g_strsplit(names, ":", -1);
    for (char **s = tokens; *s; ++s) if (!g_ascii_strcasecmp(id, *s)) return TRUE;
    return FALSE;
}
static GVariant *read_setting(const char *schema_name, const char *key, const GVariantType *type) {
    GSettingsSchemaSource *source = g_settings_schema_source_get_default();
    if (!source) return NULL;
    g_autoptr(GSettingsSchema) schema = g_settings_schema_source_lookup(source, schema_name, TRUE);
    if (!schema || !g_settings_schema_has_key(schema, key)) return NULL;
    g_autoptr(GSettings) settings = g_settings_new_full(schema, NULL, NULL);
    GVariant *v = g_settings_get_value(settings, key);
    if (g_variant_is_of_type(v, type)) return v;
    g_variant_unref(v);
    return NULL;
}

double moi_platform_preference(int kind) {
    if (!watch) watch = g_bus_watch_name(G_BUS_TYPE_SESSION, PORTAL, G_BUS_NAME_WATCHER_FLAGS_NONE,
                                        appeared, lost, NULL, NULL);
    if (kind >= 0 && kind < 3 && (received & (1u << kind)) && values[kind]) return values[kind];
    const char *interface = desktop("X-Cinnamon") || desktop("Cinnamon") ? "org.cinnamon.desktop.interface" :
                            desktop("MATE") ? "org.mate.interface" :
                            desktop("GNOME") || desktop("Unity") ? "org.gnome.desktop.interface" : NULL;
    if (!interface) return MOI_NO_PREFERENCE;
    switch (kind) {
    case MOI_APPEARANCE: {
        g_autoptr(GVariant) value = read_setting(interface, "color-scheme", G_VARIANT_TYPE_STRING);
        if (!value) return 0;
        const char *s = g_variant_get_string(value, NULL);
        return g_str_equal(s, "prefer-dark") ? 2 : g_str_equal(s, "prefer-light") ? 1 : 0;
    }
    case MOI_REDUCE_MOTION: {
        g_autoptr(GVariant) value = read_setting(interface, "enable-animations", G_VARIANT_TYPE_BOOLEAN);
        return value ? !g_variant_get_boolean(value) : MOI_NO_PREFERENCE;
    }
    case MOI_HIGH_CONTRAST: {
        g_autoptr(GVariant) value = read_setting(desktop("Cinnamon") || desktop("X-Cinnamon") ? "org.cinnamon.desktop.a11y.interface" :
            desktop("MATE") ? "org.mate.interface" : "org.gnome.desktop.a11y.interface", "high-contrast", G_VARIANT_TYPE_BOOLEAN);
        return value ? g_variant_get_boolean(value) : MOI_NO_PREFERENCE;
    }
    case MOI_TEXT_SCALE: {
        g_autoptr(GVariant) value = read_setting(interface, "text-scaling-factor", G_VARIANT_TYPE_DOUBLE);
        return value ? g_variant_get_double(value) : MOI_NO_PREFERENCE;
    }
    default: return MOI_NO_PREFERENCE;
    }
}
