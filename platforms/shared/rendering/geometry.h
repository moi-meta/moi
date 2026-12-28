#pragma once
#include <SDL3/SDL.h>

// Same native-endian layout as pack-state in (moi canvas). Valid for
// the duration of a synchronous FFI call only.
typedef struct {
    double a, b, c, d, tx, ty, alpha;
    double left, top, right, bottom;
    Uint32 blend, clip_count; // followed by clip_count MoiClip records
} MoiPaint;
typedef struct {
    double a, b, c, d, tx, ty, x, y, w, h, radius;
} MoiClip;

bool moi_clip_geometry(SDL_Renderer *, const MoiPaint *, SDL_Texture *,
                       const SDL_Vertex *, const int *, int);

void moi_geometry_init(SDL_Renderer *renderer);
void moi_geometry_register(void);
void moi_vector_scale(float *sx, float *sy);
int moi_fringe(const MoiPaint *, SDL_Vertex *, int, const int *, int *, int, float, float, float);
int moi_vector_finish(const MoiPaint *, SDL_Vertex *, int, const int *, int *, int,
                      float, int, int, int, const double *);
int moi_stroke(const MoiPaint *, const double *, int, int, int, int, const double *);
bool moi_blit_path(const MoiPaint *, SDL_Texture *, int tint, const double *data, int count);
bool moi_blit_region(const MoiPaint *paint, SDL_Texture *texture, float x, float y,
                     float width, float height, int tint, float u, float v, float right, float bottom);
bool moi_blit(const MoiPaint *paint, SDL_Texture *texture, float x, float y,
              float width, float height, int tint);
