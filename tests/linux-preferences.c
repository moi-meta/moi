// An isolated D-Bus service that can change settings and disappear.
#include <assert.h>
#include <stdio.h>
#include "../platforms/linux/native/preferences.c"

static void read_all(GDBusConnection *bus, const char *sender, const char *path,
                     const char *interface, const char *method, GVariant *args,
                     GDBusMethodInvocation *request, gpointer data) {
    assert(!strcmp(method, "ReadAll"));
    GVariantBuilder group;
    g_variant_builder_init(&group, G_VARIANT_TYPE("a{sv}"));
    g_variant_builder_add(&group, "{sv}", "color-scheme", g_variant_new_uint32(1));
    g_variant_builder_add(&group, "{sv}", "reduced-motion", g_variant_new_uint32(1));
    g_variant_builder_add(&group, "{sv}", "contrast", g_variant_new_uint32(0));
    GVariantBuilder all;
    g_variant_builder_init(&all, G_VARIANT_TYPE("a{sa{sv}}"));
    g_variant_builder_add(&all, "{s@a{sv}}", APPEARANCE, g_variant_builder_end(&group));
    g_dbus_method_invocation_return_value(request, g_variant_new("(a{sa{sv}})", &all));
}
static void wait_value(int kind, int expected) {
    gint64 until = g_get_monotonic_time() + 3000000;
    while (moi_platform_preference(kind) != expected) {
        assert(g_get_monotonic_time() < until);
        g_main_context_iteration(NULL, FALSE);
        g_usleep(1000);
    }
}
int main(void) {
    g_setenv("GSETTINGS_BACKEND", "memory", TRUE);
    g_setenv("XDG_CURRENT_DESKTOP", "Example:KDE", TRUE);
    assert(moi_platform_preference(MOI_REDUCE_MOTION) == MOI_NO_PREFERENCE);
    assert(moi_platform_preference(MOI_TEXT_SCALE) == MOI_NO_PREFERENCE);
    g_autoptr(GDBusConnection) bus = g_bus_get_sync(G_BUS_TYPE_SESSION, NULL, NULL);
    assert(bus);
    g_autoptr(GDBusNodeInfo) node = g_dbus_node_info_new_for_xml(
        "<node><interface name='" SETTINGS "'><method name='ReadAll'>"
        "<arg type='as' direction='in'/><arg type='a{sa{sv}}' direction='out'/>"
        "</method></interface></node>", NULL);
    const GDBusInterfaceVTable table = {.method_call = read_all};
    assert(g_dbus_connection_register_object(bus, OBJECT, node->interfaces[0], &table, NULL, NULL, NULL));
    guint owner = g_bus_own_name_on_connection(bus, PORTAL, G_BUS_NAME_OWNER_FLAGS_NONE, NULL, NULL, NULL, NULL);
    wait_value(MOI_REDUCE_MOTION, 1);
    assert(moi_platform_preference(MOI_APPEARANCE) == 2);
    assert(moi_platform_preference(MOI_HIGH_CONTRAST) == MOI_NO_PREFERENCE);
    assert(g_dbus_connection_emit_signal(bus, NULL, OBJECT, SETTINGS, "SettingChanged",
        g_variant_new("(ssv)", APPEARANCE, "contrast", g_variant_new_uint32(1)), NULL));
    wait_value(MOI_HIGH_CONTRAST, 1);
    gint64 start = g_get_monotonic_time();
    for (int i = 0; i < 100000; ++i) assert(moi_platform_preference(MOI_HIGH_CONTRAST) == 1);
    printf("PREFERENCE portal %.2f ns/read (100000 cached)\n", (g_get_monotonic_time() - start) / 100.);
    g_bus_unown_name(owner);
    wait_value(MOI_HIGH_CONTRAST, MOI_NO_PREFERENCE);
    assert(moi_platform_preference(MOI_REDUCE_MOTION) == MOI_NO_PREFERENCE);
    // The restarted service has no contrast preference. The previous
    // owner's positive reading must stay gone after the new snapshot.
    owner = g_bus_own_name_on_connection(bus, PORTAL, G_BUS_NAME_OWNER_FLAGS_NONE, NULL, NULL, NULL, NULL);
    wait_value(MOI_REDUCE_MOTION, 1);
    assert(moi_platform_preference(MOI_HIGH_CONTRAST) == MOI_NO_PREFERENCE);
    g_bus_unown_name(owner);
    moi_preferences_close();
    puts("PASS portal settings change, service loss and recovery");
}
