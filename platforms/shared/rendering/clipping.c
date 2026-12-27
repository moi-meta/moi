// Clip the existing SDL triangle stream. This keeps texture coordinates,
// gradient colors and opacity, without render targets, readback or shaders.
#include "rendering/geometry.h"
#include <math.h>

SDL_COMPILE_TIME_ASSERT(paint_header, sizeof(MoiPaint) == 96);
SDL_COMPILE_TIME_ASSERT(clip_record, sizeof(MoiClip) == 88);

enum { MaxClips = 8, MaxSteps = 32, MaxEdges = MaxClips * 4 * MaxSteps,
       MaxPoints = MaxEdges + 5, Batch = 1536 };

typedef struct { double x, y, offset; bool sharp; } Plane;
typedef struct {
    Plane planes[MaxEdges];
    SDL_Vertex polygon[2][MaxPoints], band[MaxPoints], batch[Batch];
    int edges, used;
    SDL_Renderer *renderer;
    SDL_Texture *texture;
} ClipWork;

// Each plane measures distance inside the outline in physical pixels.
// Transform the normals by the inverse transpose, including reflections.
// Support lines for a rounded box are those of its inset box plus radius.
static bool add_shape(ClipWork *w, const MoiClip *s, double sx, double sy) {
    double det = s->a*s->d - s->b*s->c;
    if (s->w <= 0 || s->h <= 0 || fabs(det) < 1e-14) return false;
    double x = s->w*.5, y = s->h*.5, r = SDL_min(s->radius, SDL_min(x,y));
    // A pixel-aligned rectangle already covers whole samples. Splitting
    // its boundary into a one-pixel alpha band also subdivides the texture
    // triangles, changing software UV interpolation far inside the crop.
    // Use exact axis normals so coincident edges survive reflections.
    if (r == 0 && s->b == 0 && s->c == 0) {
        double x0 = (s->a*s->x + s->tx)*sx, x1 = (s->a*(s->x+s->w) + s->tx)*sx;
        double y0 = (s->d*s->y + s->ty)*sy, y1 = (s->d*(s->y+s->h) + s->ty)*sy;
        double left = fmin(x0,x1), right = fmax(x0,x1);
        double top = fmin(y0,y1), bottom = fmax(y0,y1);
        w->planes[w->edges++] = (Plane){sx, 0, -left, left == floor(left)};
        w->planes[w->edges++] = (Plane){-sx, 0, right, right == floor(right)};
        w->planes[w->edges++] = (Plane){0, sy, -top, top == floor(top)};
        w->planes[w->edges++] = (Plane){0, -sy, bottom, bottom == floor(bottom)};
        return true;
    }
    double extent = r * (hypot(s->a*sx, s->b*sy) + hypot(s->c*sx, s->d*sy));
    int steps = r > 0 ? (int)SDL_clamp(ceil(sqrt(extent)), 3, MaxSteps) : 1;
    for (int i = 0; i < steps*4; ++i) {
        double angle = i * (SDL_PI_D * .5 / steps);
        double u = cos(angle), v = sin(angle);
        double a = (u*s->d - v*s->b)/det, b = (v*s->a - u*s->c)/det;
        double scale = 1.0 / hypot(a/sx, b/sy);
        double extent_local = fabs(u)*(x-r) + fabs(v)*(y-r) + r;
        double limit = u*(s->x+x) + v*(s->y+y) + extent_local + a*s->tx + b*s->ty;
        w->planes[w->edges++] = (Plane){-a*scale, -b*scale, limit*scale, false};
    }
    return true;
}

static double distance_to(Plane plane, SDL_Vertex v) {
    return plane.x*v.position.x + plane.y*v.position.y + plane.offset;
}

static SDL_Vertex between(SDL_Vertex a, SDL_Vertex b, double t) {
    SDL_Vertex result;
#define LERP(field) result.field = (float)(a.field + t*((double)b.field - a.field))
    LERP(position.x); LERP(position.y);
    LERP(tex_coord.x); LERP(tex_coord.y);
    LERP(color.r); LERP(color.g); LERP(color.b); LERP(color.a);
#undef LERP
    return result;
}

static bool flush(ClipWork *w) {
    int n = w->used;
    w->used = 0;
    return !n || SDL_RenderGeometry(w->renderer, w->texture, w->batch, n, NULL, 0);
}

static bool emit(ClipWork *w, const SDL_Vertex *v, int n) {
    for (int i = 2; i < n; ++i) {
        if (w->used == Batch && !flush(w)) return false;
        w->batch[w->used++] = v[0];
        w->batch[w->used++] = v[i-1];
        w->batch[w->used++] = v[i];
    }
    return true;
}

// Keep the inner half and optionally return the split-off edge strip.
// A line can add at most one vertex to a convex polygon.
static int split(const SDL_Vertex *src, int n, Plane edge, double inset,
                 SDL_Vertex *inside, SDL_Vertex *outside, int *removed) {
    int keep = 0, drop = 0;
    SDL_Vertex a = src[n-1];
    double da = distance_to(edge, a) - inset;
    for (int i = 0; i < n; ++i) {
        SDL_Vertex b = src[i];
        double db = distance_to(edge, b) - inset;
        if ((da < 0 && db > 0) || (da > 0 && db < 0)) {
            SDL_Vertex p = between(a, b, da/(da-db));
            if (keep == MaxPoints || drop == MaxPoints) return -1;
            inside[keep++] = p;
            if (outside) outside[drop++] = p;
        }
        if (keep == MaxPoints || drop == MaxPoints) return -1;
        if (db >= 0) inside[keep++] = b;
        if (outside && db <= 0) outside[drop++] = b;
        da = db;
        a = b;
    }
    *removed = drop;
    return keep;
}

static bool triangle(ClipWork *w, const SDL_Vertex *v, const int *idx, bool smooth) {
    int active[MaxEdges], edges = 0, n = 3, side = 0;
    for (int i = 0; i < 3; ++i) w->polygon[0][i] = v[idx[i]];
    // Ignore planes that cannot intersect this triangle or its fringe.
    for (int i = 0; i < w->edges; ++i) {
        Plane plane = w->planes[i];
        double a = distance_to(plane, w->polygon[0][0]);
        double b = distance_to(plane, w->polygon[0][1]);
        double c = distance_to(plane, w->polygon[0][2]);
        if (a <= 0 && b <= 0 && c <= 0) return true;
        double fringe = plane.sharp ? 0 : 1;
        if (a < fringe || b < fringe || c < fringe) active[edges++] = i;
    }
    // Intersect first, then partition the visible polygon into disjoint
    // one-pixel strips and a core. Copy must replace even transparent pixels.
    for (int pass = 0; pass <= (int)smooth; ++pass) {
        for (int i = 0; i < edges; ++i) {
            Plane edge = w->planes[active[i]];
            if (pass && edge.sharp) continue;
            int removed;
            n = split(w->polygon[side], n, edge, pass, w->polygon[1-side],
                      pass ? w->band : NULL, &removed);
            if (n < 0) return SDL_SetError("Canvas clip vertex limit");
            side = 1-side;
            if (removed >= 3) {
                for (int j = 0; j < removed; ++j) {
                    double opacity = 1;
                    for (int k = i; k < edges; ++k) {
                        if (w->planes[active[k]].sharp) continue;
                        double d = distance_to(w->planes[active[k]], w->band[j]);
                        opacity = SDL_min(opacity, d);
                    }
                    w->band[j].color.a *= (float)SDL_max(0, opacity);
                }
                if (!emit(w, w->band, removed)) return false;
            }
            if (n < 3) return true;
        }
    }
    return emit(w, w->polygon[side], n);
}

bool moi_clip_geometry(SDL_Renderer *renderer, const MoiPaint *paint, SDL_Texture *texture,
                       const SDL_Vertex *vertices, const int *indices, int count) {
    if (paint->clip_count > MaxClips) return SDL_SetError("Canvas clip depth limit");
    float sx, sy;
    if (!SDL_GetRenderScale(renderer, &sx, &sy) || sx <= 0 || sy <= 0) return false;
    // The render thread owns this bounded scratch space. It holds no
    // resource across calls, including a change of window or bitmap target.
    static ClipWork work;
    work.renderer = renderer;
    work.texture = texture;
    work.edges = work.used = 0;
    const MoiClip *shapes = (const MoiClip *)(paint+1);
    for (unsigned i = 0; i < paint->clip_count; ++i)
        if (!add_shape(&work, &shapes[i], sx, sy)) return true;
    for (int i = 0; i < count; i += 3)
        if (!triangle(&work, vertices, indices+i, paint->blend != 3)) return false;
    return flush(&work);
}
