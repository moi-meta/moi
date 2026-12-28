#include "accessibility_internal.h"
#include <pango/pango.h>

// Only ordinary fields implement Text and EditableText. A password has
// neither interface, even if a cached AT client retained an earlier field.
typedef struct {
    Node node;
    char *value;
    int length, start, end;
} MoiField;
typedef NodeClass MoiFieldClass;
static void text_init(AtkTextIface *iface);
static void edit_init(AtkEditableTextIface *iface);
G_DEFINE_TYPE_WITH_CODE(MoiField, moi_field, node_get_type(),
    G_IMPLEMENT_INTERFACE(ATK_TYPE_TEXT, text_init)
    G_IMPLEMENT_INTERFACE(ATK_TYPE_EDITABLE_TEXT, edit_init))

static void dispose_text(GObject *obj) {
    g_free(((MoiField *)obj)->value);
    G_OBJECT_CLASS(moi_field_parent_class)->finalize(obj);
}
static void moi_field_class_init(MoiFieldClass *klass) { G_OBJECT_CLASS(klass)->finalize = dispose_text; }
static void moi_field_init(MoiField *field) { field->start = field->end = -1; }

// AT-SPI indexes scalars, the shared native queue uses UTF-16. Never round
// a surrogate boundary, and never convert an invalid range into replacement.
static int offset(const char *text, int index, bool utf16) {
    if (index < 0) return -1;
    int chars = 0, units = 0;
    while (*text && (utf16 ? chars : units) < index) {
        units += g_utf8_get_char(text) > 0xffff ? 2 : 1;
        ++chars;
        text = g_utf8_next_char(text);
    }
    return (utf16 ? chars : units) == index ? (utf16 ? units : chars) : -1;
}

void moi_field_snapshot(Node *node, const MoiItem *item) {
    MoiField *f = (MoiField *)node;
    int old = f->length, a = f->start, b = f->end;
    bool initial = !f->value;
    const char *text = item ? item->value : "";
    bool changed = g_strcmp0(text, f->value) != 0;
    if (changed) {
        g_free(f->value);
        f->value = g_strdup(text);
        f->length = g_utf8_strlen(text, -1);
    }
    f->start = item ? offset(text, item->start, false) : -1;
    f->end = item ? offset(text, item->end, false) : -1;
    if (!item || initial) return;
    if (changed && old) g_signal_emit_by_name(f, "text-changed::delete", 0, old);
    if (changed && f->length) g_signal_emit_by_name(f, "text-changed::insert", 0, f->length);
    if (b != f->end && f->end >= 0) g_signal_emit_by_name(f, "text-caret-moved", f->end);
    if ((a != f->start || b != f->end) && (a != b || f->start != f->end))
        g_signal_emit_by_name(f, "text-selection-changed");
}

static gint length(AtkText *obj) { return ((MoiField *)obj)->length; }
static gint caret(AtkText *obj) { return ((MoiField *)obj)->end; }
static gchar *slice(AtkText *obj, gint a, gint b) {
    MoiField *f = (MoiField *)obj;
    if (b == -1) b = f->length;
    if (!f->value || a < 0 || a > b || b > f->length) return g_strdup("");
    return g_utf8_substring(f->value, a, b);
}
static gunichar character(AtkText *obj, gint i) {
    MoiField *f = (MoiField *)obj;
    if (i < 0 || i >= f->length) return 0;
    return g_utf8_get_char(g_utf8_offset_to_pointer(f->value, i));
}
// Logical lines follow the stored newlines. Soft wraps and glyph bounds
// are deliberately outside the snapshot contract.
static gchar *at_offset(AtkText *obj, gint i, AtkTextGranularity granularity, gint *start, gint *end) {
    MoiField *f = (MoiField *)obj;
    *start = *end = -1;
    if (i < 0 || i >= f->length) return NULL;
    int a = i, b = i + 1;
    if (granularity == ATK_TEXT_GRANULARITY_WORD || granularity == ATK_TEXT_GRANULARITY_SENTENCE) {
        bool word = granularity == ATK_TEXT_GRANULARITY_WORD;
        PangoLogAttr *attrs = g_new0(PangoLogAttr, f->length + 1);
        pango_get_log_attrs(f->value, -1, -1, NULL, attrs, f->length + 1);
        while (a > 0 && !(word ? attrs[a].is_word_start : attrs[a].is_sentence_start)) --a;
        while (b < f->length && !(word ? attrs[b].is_word_start : attrs[b].is_sentence_start)) ++b;
        g_free(attrs);
    } else if (granularity == ATK_TEXT_GRANULARITY_LINE || granularity == ATK_TEXT_GRANULARITY_PARAGRAPH) {
        const char *p = g_utf8_offset_to_pointer(f->value, i), *q = p;
        while (a > 0 && p[-1] != '\n') { p = g_utf8_prev_char(p); --a; }
        while (b < f->length && *q != '\n') { q = g_utf8_next_char(q); ++b; }
    }
    *start = a;
    *end = b;
    return slice(obj, a, b);
}
static gint selections(AtkText *obj) {
    MoiField *f = (MoiField *)obj;
    return f->start >= 0 && f->start < f->end;
}
static gchar *selected(AtkText *obj, gint i, gint *start, gint *end) {
    MoiField *f = (MoiField *)obj;
    if (i || !selections(obj)) return NULL;
    *start = f->start;
    *end = f->end;
    return slice(obj, *start, *end);
}
static bool writable(MoiField *f) {
    return f->node.index >= 0 && (f->node.flags & MOI_ENABLED) && f->value;
}
static gboolean select_range(AtkText *obj, gint a, gint b) {
    MoiField *f = (MoiField *)obj;
    return writable(f) && a >= 0 && a <= b && b <= f->length &&
        moi_access_edit(f->node.id, f->value, offset(f->value, a, true), offset(f->value, b, true));
}
static gboolean set_caret(AtkText *obj, gint i) { return select_range(obj, i, i); }
static gboolean add(AtkText *obj, gint a, gint b) {
    return !selections(obj) && select_range(obj, a, b);
}
static gboolean change(AtkText *obj, gint i, gint a, gint b) {
    return !i && select_range(obj, a, b);
}
static gboolean clear(AtkText *obj, gint i) {
    return !i && selections(obj) && set_caret(obj, caret(obj));
}
static void replace(AtkEditableText *obj, const gchar *text) {
    MoiField *f = (MoiField *)obj;
    if (writable(f) && text && g_utf8_validate(text, -1, NULL))
        moi_access_edit(f->node.id, text, -1, -1);
}
static void text_init(AtkTextIface *iface) {
    iface->get_text = slice;
    iface->get_character_count = length;
    iface->get_string_at_offset = at_offset;
    iface->get_character_at_offset = character;
    iface->get_caret_offset = caret;
    iface->set_caret_offset = set_caret;
    iface->get_n_selections = selections;
    iface->get_selection = selected;
    iface->set_selection = change;
    iface->add_selection = add;
    iface->remove_selection = clear;
}
static void edit_init(AtkEditableTextIface *iface) { iface->set_text_contents = replace; }
