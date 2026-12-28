#pragma once
#include "accessibility/access.h"
#include <atk/atk.h>

// The flat snapshot owns the references. Edges are borrowed, cleared before
// retiring their targets. A defunct node can still be held by the AT bridge.
typedef struct {
    AtkObject base;
    int index, id, flags;
    SDL_Rect bounds;
    double minimum, maximum, current, step;
    GPtrArray *children;
    AtkObject *next_parent;
    int next_index, next_count;
} Node;
typedef AtkObjectClass NodeClass;

GType node_get_type(void);
GType moi_field_get_type(void);
void moi_field_snapshot(Node *node, const MoiItem *item);
