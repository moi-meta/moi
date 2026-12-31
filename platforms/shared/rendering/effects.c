#include "rendering/effects.h"
#include "rendering/media.h"

typedef struct {
    char *name;
    Uint64 last;
    MoiProgram program;
} Custom;
struct MoiEffects {
    SDL_Renderer *renderer;
    SDL_GPUDevice *device;
    SDL_GPUShaderFormat format;
    Uint64 serial;
    Custom custom[16];
    MoiProgram panel;
    // SDL queues the render state by reference. Keep each panel's uniforms
    // stable until presentation, sharing a single compiled fragment shader.
    SDL_GPURenderState *extra_panels[15];
    int panel_count;
    SDL_Texture *backdrop;
    SDL_Texture *frost;
    SDL_Texture *overlay;
    bool overlay_valid;
    SDL_Texture *layers[4], *parents[4];
    int depth, peak;
    Uint64 capture_id;
    float frost_x, frost_y;
    bool reused;
    float captured_sx, captured_sy;
    bool capturing, ready, attempted;
};

static MoiEffects primary, *fx = &primary;

MoiEffects *moi_effects_create(void) { return SDL_calloc(1, sizeof(MoiEffects)); }
void moi_effects_select(MoiEffects *state) { fx = state ? state : &primary; }

static void discard_backdrop(void) {
    if (fx->overlay) SDL_DestroyTexture(fx->overlay);
    fx->overlay = NULL;
    fx->overlay_valid = false;
    if (fx->frost) SDL_DestroyTexture(fx->frost);
    fx->frost = NULL;
    fx->frost_x = fx->frost_y = 0;
    fx->reused = false;
    if (fx->backdrop) SDL_DestroyTexture(fx->backdrop);
    fx->backdrop = NULL;
    fx->capturing = fx->ready = false;
}

void moi_effects_init(SDL_Renderer *ren, SDL_GPUDevice *gpu) {
    fx->renderer = ren;
    fx->device = gpu;
    SDL_GPUShaderFormat formats = gpu ? SDL_GetGPUShaderFormats(gpu) : 0;
    fx->format = (formats & SDL_GPU_SHADERFORMAT_SPIRV) ? SDL_GPU_SHADERFORMAT_SPIRV :
             (formats & SDL_GPU_SHADERFORMAT_DXIL) ? SDL_GPU_SHADERFORMAT_DXIL :
             (formats & SDL_GPU_SHADERFORMAT_MSL) ? SDL_GPU_SHADERFORMAT_MSL : 0;
}

void moi_program_clear(MoiProgram *program) {
    if (program->state) SDL_DestroyGPURenderState(program->state);
    if (program->shader) SDL_ReleaseGPUShader(fx->device, program->shader);
    SDL_zerop(program);
}

static void trim_layers(int keep) {
    for (int i = keep; i < (int)SDL_arraysize(fx->layers); ++i) {
        if (fx->layers[i]) SDL_DestroyTexture(fx->layers[i]);
        fx->layers[i] = NULL;
    }
}

void moi_effects_clear(void) {
    trim_layers(0);
    fx->depth = fx->peak = 0;
    discard_backdrop();
    for (int i = 0; i < SDL_arraysize(fx->extra_panels); ++i) {
        if (fx->extra_panels[i]) SDL_DestroyGPURenderState(fx->extra_panels[i]);
        fx->extra_panels[i] = NULL;
    }
    fx->panel_count = 0;
    moi_program_clear(&fx->panel);
    fx->attempted = false;
    for (int i = 0; i < SDL_arraysize(fx->custom); ++i) {
        moi_program_clear(&fx->custom[i].program);
        SDL_free(fx->custom[i].name);
        SDL_zero(fx->custom[i]);
    }
}

static bool load_program(MoiProgram *p, const Uint8 *code, size_t size, SDL_GPUShaderFormat type) {
    if (p->state) return true;
    SDL_GPUShaderCreateInfo info = {0};
    info.code = code;
    info.code_size = size;
    if (!info.code || !info.code_size) return false;
    info.format = type;
    info.stage = SDL_GPU_SHADERSTAGE_FRAGMENT;
    info.entrypoint = (type == SDL_GPU_SHADERFORMAT_MSL || type == SDL_GPU_SHADERFORMAT_METALLIB)
                    ? "main0" : "main";
    info.num_samplers = 1;
    info.num_uniform_buffers = 1;
    p->shader = SDL_CreateGPUShader(fx->device, &info);
    if (!p->shader) return false;
    SDL_GPURenderStateCreateInfo state = {0};
    state.fragment_shader = p->shader;
    p->state = SDL_CreateGPURenderState(fx->renderer, &state);
    if (!p->state) moi_program_clear(p);
    return p->state != NULL;
}

bool moi_program_bind(MoiProgram *p, const float *values, int count) {
    if (!p->state || (count != 4 && count != 8)) return false;
    size_t bytes = count * sizeof(float);
    if (count != p->count || SDL_memcmp(values, p->values, bytes)) {
        // The render queue can still reference this state from an earlier draw.
        if (p->count && !SDL_FlushRenderer(fx->renderer)) return false;
        if (!SDL_SetGPURenderStateFragmentUniforms(p->state, 0, values, (Uint32)bytes)) return false;
        SDL_memcpy(p->values, values, bytes);
        p->count = count;
    }
    return SDL_SetGPURenderState(fx->renderer, p->state);
}

bool moi_program_end(void) { return SDL_SetGPURenderState(fx->renderer, NULL); }

static bool load_custom(MoiProgram *program, const char *name) {
    char *file = NULL;
    if (SDL_asprintf(&file, "shaders/%s.%s", name,
                     fx->format == SDL_GPU_SHADERFORMAT_MSL ? "metallib" :
                     fx->format == SDL_GPU_SHADERFORMAT_SPIRV ? "spv" : "dxil") < 0) return false;
    char *path = moi_asset_path(file);
    SDL_free(file);
    if (!path) return false;
    SDL_IOStream *src = SDL_IOFromFile(path, "rb");
    SDL_free(path);
    if (!src) return false;
    Sint64 n = SDL_GetIOSize(src);
    if (n <= 0 || n > 1024*1024) {
        SDL_CloseIO(src);
        return false;
    }
    size_t size;
    Uint8 *code = SDL_LoadFile_IO(src, &size, true);
    if (!code) return false;
    SDL_GPUShaderFormat type = fx->format == SDL_GPU_SHADERFORMAT_MSL ? SDL_GPU_SHADERFORMAT_METALLIB : fx->format;
    bool ok = load_program(program, code, size, type);
    SDL_free(code);
    return ok;
}

#ifdef MOI_DEVELOPMENT
int moi_effects_reload(void) {
    if (!fx->format) return 1;
    MoiProgram next[SDL_arraysize(fx->custom)] = {0};
    bool ok = SDL_FlushRenderer(fx->renderer);
    for (int i = 0; ok && i < SDL_arraysize(fx->custom); ++i) {
        Custom *item = &fx->custom[i];
        if (item->name && !load_custom(&next[i], item->name) && item->program.state) ok = false;
    }
    for (int i = 0; i < SDL_arraysize(fx->custom); ++i) {
        if (ok) {
            moi_program_clear(&fx->custom[i].program);
            fx->custom[i].program = next[i];
        } else {
            moi_program_clear(&next[i]);
        }
    }
    return ok;
}
#endif

bool moi_custom_bind(const char *name, const double *values) {
    if (!fx->format) return false;
    Custom *slot = &fx->custom[0];
    for (int i = 0; i < SDL_arraysize(fx->custom); ++i) {
        Custom *item = &fx->custom[i];
        if (item->name && SDL_strcmp(item->name, name) == 0) {
            slot = item;
            break;
        }
        if (item->last < slot->last) slot = item;
    }
    if (!slot->name || SDL_strcmp(slot->name, name)) {
        if (slot->name && !SDL_FlushRenderer(fx->renderer)) return false;
        moi_program_clear(&slot->program);
        SDL_free(slot->name);
        slot->name = SDL_strdup(name);
        if (!slot->name) return false;
        // Remember unavailable variants too. Do not retry I/O every frame.
        load_custom(&slot->program, name);
    }
    slot->last = ++fx->serial;
    float v[] = {(float)values[0], (float)values[1], (float)values[2], (float)values[3]};
    return moi_program_bind(&slot->program, v, 4);
}

static bool have_panel(void) {
    if (!fx->format) return false;
    if (fx->attempted) return fx->panel.state != NULL;
    fx->attempted = true;
#ifdef MOI_HAS_spv
#include "panel.spv.h"
    if (fx->format == SDL_GPU_SHADERFORMAT_SPIRV) return load_program(&fx->panel, panel_spv, sizeof(panel_spv), fx->format);
#endif
#ifdef MOI_HAS_dxil
#include "panel.dxil.h"
    if (fx->format == SDL_GPU_SHADERFORMAT_DXIL) return load_program(&fx->panel, panel_dxil, sizeof(panel_dxil), fx->format);
#endif
#ifdef MOI_HAS_msl
#include "panel.msl.h"
    if (fx->format == SDL_GPU_SHADERFORMAT_MSL) return load_program(&fx->panel, panel_msl, sizeof(panel_msl) - 1, fx->format);
#endif
    return false;
}

static bool capture_target(bool keyed) {
    SDL_RendererLogicalPresentation mode;
    int w, h;
    float sx, sy;
    if ((!keyed && !have_panel()) || SDL_GetRenderTarget(fx->renderer) ||
        !SDL_GetRenderLogicalPresentation(fx->renderer, NULL, NULL, &mode) ||
        mode != SDL_LOGICAL_PRESENTATION_DISABLED ||
        !SDL_GetRenderOutputSize(fx->renderer, &w, &h) || w <= 0 || h <= 0 ||
        w > (4 * 1024 * 1024) / h || !SDL_GetRenderScale(fx->renderer, &sx, &sy)) return false;
    if (fx->backdrop && (w != fx->backdrop->w || h != fx->backdrop->h)) discard_backdrop();
    if (!fx->backdrop) {
        fx->backdrop = SDL_CreateTexture(fx->renderer, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_TARGET, w, h);
        if (!fx->backdrop || !SDL_SetTextureBlendMode(fx->backdrop, SDL_BLENDMODE_BLEND) ||
            !SDL_SetTextureScaleMode(fx->backdrop, SDL_SCALEMODE_LINEAR)) {
            discard_backdrop();
            return false;
        }
    }
    if (!SDL_SetRenderTarget(fx->renderer, fx->backdrop)) return false;
    if (SDL_SetRenderScale(fx->renderer, sx, sy)) {
        fx->captured_sx = sx;
        fx->captured_sy = sy;
        return true;
    }
    SDL_SetRenderTarget(fx->renderer, NULL);
    return false;
}

// Draw the background once, without reading any pixels back to the CPU.
// The fallback path renders the very same commands directly to the window.
int moi_backdrop_begin(int rgb, Uint64 id) {
    fx->overlay_valid = false;
    fx->frost_x = fx->frost_y = 0;
    fx->reused = false;
    fx->ready = false;
    fx->capture_id = id;
    fx->capturing = capture_target(id != 0);
    if (!SDL_SetRenderDrawColor(fx->renderer, (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255, 255) ||
        !SDL_RenderClear(fx->renderer)) {
        if (fx->capturing) SDL_SetRenderTarget(fx->renderer, NULL);
        fx->capturing = false;
        return 0;
    }
    return fx->capturing ? (have_panel() ? 2 : 3) : 1;
}

int moi_backdrop_end(void) {
    if (!fx->capturing) return 1;
    fx->capturing = false;
    fx->ready = SDL_SetRenderTarget(fx->renderer, NULL) && SDL_RenderTexture(fx->renderer, fx->backdrop, NULL, NULL);
    return fx->ready;
}

int moi_backdrop_reuse(Uint64 id) {
    if (!id || id != fx->capture_id) return 0;
    int w, h;
    float sx, sy;
    SDL_RendererLogicalPresentation mode;
    if (!fx->backdrop || fx->capturing || SDL_GetRenderTarget(fx->renderer) ||
        !SDL_GetRenderLogicalPresentation(fx->renderer, NULL, NULL, &mode) ||
        mode != SDL_LOGICAL_PRESENTATION_DISABLED ||
        !SDL_GetRenderOutputSize(fx->renderer, &w, &h) || w != fx->backdrop->w || h != fx->backdrop->h ||
        !SDL_GetRenderScale(fx->renderer, &sx, &sy) || sx != fx->captured_sx || sy != fx->captured_sy) return 0;
    fx->ready = SDL_RenderTexture(fx->renderer, fx->backdrop, NULL, NULL);
    fx->reused = fx->ready;
    return fx->ready ? (have_panel() ? 2 : 3) : 0;
}

void moi_effects_end_frame(bool presented) {
    if (presented) {
        fx->panel_count = 0;
        moi_media_presented();
    }
    trim_layers(fx->peak);
    fx->peak = 0;
    if (!fx->ready && fx->backdrop && !fx->capturing) discard_backdrop();
    fx->ready = false;
}

// Each group stores premultiplied color and coverage. Limit the whole
// stack to 32 MiB and trim unused levels after one idle frame.
int moi_dialog_begin(double opacity) {
    SDL_Renderer *r = fx->renderer;
    SDL_RendererLogicalPresentation mode;
    int w, h, i = fx->depth;
    float sx, sy;
    if (i >= (int)SDL_arraysize(fx->layers) ||
        !SDL_GetRenderLogicalPresentation(r, NULL, NULL, &mode) ||
        mode != SDL_LOGICAL_PRESENTATION_DISABLED ||
        !SDL_GetRenderOutputSize(r, &w, &h) || w <= 0 || h <= 0 ||
        w > (8 * 1024 * 1024) / h / (i + 1) || !SDL_GetRenderScale(r, &sx, &sy)) return 1;
    SDL_Texture *t = fx->layers[i];
    if (t && (t->w != w || t->h != h)) {
        trim_layers(i);
        t = NULL;
    }
    if (!t) t = fx->layers[i] = SDL_CreateTexture(r, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_TARGET, w, h);
    fx->parents[i] = SDL_GetRenderTarget(r);
    Uint8 a = (Uint8)(opacity * 255.0 + 0.5);
    if (!t || !SDL_SetTextureBlendMode(t, SDL_BLENDMODE_BLEND_PREMULTIPLIED) ||
        !SDL_SetTextureColorMod(t, a, a, a) || !SDL_SetTextureAlphaMod(t, a) ||
        !SDL_SetRenderTarget(r, t)) return 1;
    if (!SDL_SetRenderScale(r, sx, sy) || !SDL_SetRenderDrawColor(r, 0, 0, 0, 0) || !SDL_RenderClear(r))
        return SDL_SetRenderTarget(r, fx->parents[i]) ? 1 : 0;
    ++fx->depth;
    fx->peak = SDL_max(fx->peak, fx->depth);
    return 2;
}

static SDL_Texture *pop_layer(void) {
    if (!fx->depth) return NULL;
    int i = --fx->depth;
    return SDL_SetRenderTarget(fx->renderer, fx->parents[i]) ? fx->layers[i] : NULL;
}

int moi_dialog_end(void) {
    SDL_Texture *layer = pop_layer();
    return layer && SDL_RenderTexture(fx->renderer, layer, NULL, NULL);
}

// Clip in the parent's coordinate space, after projecting the child.
int moi_panel_end(double scale, double radians, double x, double y,
                  double left, double top, double right, double bottom) {
    SDL_Renderer *r = fx->renderer;
    SDL_Texture *layer = pop_layer();
    float sx, sy;
    if (!layer || !SDL_GetRenderScale(r, &sx, &sy) || sx <= 0 || sy <= 0) return 0;
    bool clipped = right >= left, previous = SDL_RenderClipEnabled(r);
    SDL_Rect old;
    if (clipped) {
        SDL_Rect rect = {(int)SDL_floor(left), (int)SDL_floor(top), 0, 0};
        rect.w = (int)SDL_ceil(right) - rect.x;
        rect.h = (int)SDL_ceil(bottom) - rect.y;
        if (previous) {
            if (!SDL_GetRenderClipRect(r, &old)) return 0;
            if (!SDL_GetRectIntersection(&old, &rect, &rect)) return 1;
        }
        if (!SDL_SetRenderClipRect(r, &rect)) return 0;
    }
    SDL_FPoint pivot = {(float)(x * scale), (float)(y * scale)};
    SDL_FRect dst = {(float)x - pivot.x, (float)y - pivot.y,
                     (float)(layer->w * scale / sx), (float)(layer->h * scale / sy)};
    bool ok = SDL_RenderTextureRotated(r, layer, NULL, &dst, radians * 57.29577951308232, &pivot, SDL_FLIP_NONE);
    return (!clipped || SDL_SetRenderClipRect(r, previous ? &old : NULL)) && ok;
}

// RGB is already multiplied by alpha, including at rounded panel edges.
// 1 draws directly, 2 captures, 3 replayed an existing layer.
int moi_overlay_begin(int replay, int show) {
    if (!fx->ready || !fx->backdrop || !have_panel() || SDL_GetRenderTarget(fx->renderer)) return 1;
    if (replay && fx->overlay_valid && (!show || SDL_RenderTexture(fx->renderer, fx->overlay, NULL, NULL))) return 3;
    fx->overlay_valid = false;
    if (!fx->overlay) {
        fx->overlay = SDL_CreateTexture(fx->renderer, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_TARGET,
                                    fx->backdrop->w, fx->backdrop->h);
        if (!fx->overlay) return 1;
        if (!SDL_SetTextureBlendMode(fx->overlay, SDL_BLENDMODE_BLEND_PREMULTIPLIED)) {
            SDL_DestroyTexture(fx->overlay);
            fx->overlay = NULL;
            return 1;
        }
    }
    if (!SDL_SetRenderTarget(fx->renderer, fx->overlay)) return 1;
    if (SDL_SetRenderScale(fx->renderer, fx->captured_sx, fx->captured_sy) &&
        SDL_SetRenderDrawColor(fx->renderer, 0, 0, 0, 0) && SDL_RenderClear(fx->renderer)) return 2;
    return SDL_SetRenderTarget(fx->renderer, NULL) ? 1 : 0;
}

int moi_overlay_end(int show) {
    if (!SDL_SetRenderTarget(fx->renderer, NULL)) return 0;
    if (show) fx->overlay_valid = SDL_RenderTexture(fx->renderer, fx->overlay, NULL, NULL);
    else {
        // Preparing the texture alone still leaves the first premultiplied
        // blend pipeline to be created on the animation's last frame.
        // Prime that path with transparent black, a source-over no-op.
        const SDL_FColor clear = {0, 0, 0, 0};
        const SDL_Vertex v[] = {
            {{0, 0}, clear, {0, 0}}, {{1, 0}, clear, {1, 0}}, {{0, 1}, clear, {0, 1}}
        };
        fx->overlay_valid = SDL_RenderGeometry(fx->renderer, fx->overlay, v, 3, NULL, 0);
    }
    return fx->overlay_valid;
}

static bool bind_panel(const float values[8]) {
    if (fx->panel_count == 1 + SDL_arraysize(fx->extra_panels)) {
        if (!SDL_FlushRenderer(fx->renderer)) return false;
        fx->panel_count = 0;
    }
    SDL_GPURenderState **slot = fx->panel_count ? &fx->extra_panels[fx->panel_count - 1] : &fx->panel.state;
    ++fx->panel_count;
    if (!*slot) {
        SDL_GPURenderStateCreateInfo info = {0};
        info.fragment_shader = fx->panel.shader;
        *slot = SDL_CreateGPURenderState(fx->renderer, &info);
    }
    return *slot && SDL_SetGPURenderStateFragmentUniforms(*slot, 0, values, sizeof(float) * 8) &&
           SDL_SetGPURenderState(fx->renderer, *slot);
}

// A large blur of an unchanged background is independent of panel location.
// Filter it once, at quarter resolution, then apply each panel's own mask
// at full resolution. Other radii use the original direct sampling path.
static int filter_backdrop(float rx, float ry) {
    if (fx->frost_x > 0) return fx->frost_x == rx && fx->frost_y == ry;
    if (!fx->reused || rx < 16 || ry < 16) return 0;
    if (!fx->frost) {
        fx->frost = SDL_CreateTexture(fx->renderer, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_TARGET,
                                  (fx->backdrop->w + 3) / 4, (fx->backdrop->h + 3) / 4);
        if (!fx->frost) return 0;
    }
    SDL_Texture *previous = SDL_GetRenderTarget(fx->renderer);
    if (!SDL_SetRenderTarget(fx->renderer, fx->frost)) return 0;
    float values[8] = {fx->backdrop->w / rx, fx->backdrop->h / ry, -1, 1, 0, 0, 1, 1};
    bool ok = bind_panel(values);
    if (ok) {
        ok = SDL_RenderTexture(fx->renderer, fx->backdrop, NULL, NULL);
        ok = moi_program_end() && ok;
    }
    if (!SDL_SetRenderTarget(fx->renderer, previous)) return -1;
    if (!ok) return 0;
    fx->frost_x = rx;
    fx->frost_y = ry;
    return 1;
}

int moi_panel(const MoiPaint *p, const double *box, int tint) {
    float x = (float)box[0], y = (float)box[1], w = (float)box[2], h = (float)box[3];
    float corner = SDL_min((float)box[4], SDL_min(w, h) * .5f), spread = (float)box[5];
    if (w <= 0 || h <= 0 || !have_panel()) return 1;
    float values[8] = {w, h, corner, spread};
    SDL_Texture *texture;
    if (spread > 0) {
        // Only sample the matching portion of this frame's backdrop.
        if (!fx->ready || p->b != 0 || p->c != 0) return 1;
        float sx, sy;
        if (!SDL_GetRenderScale(fx->renderer, &sx, &sy)) return 1;
        int filtered = filter_backdrop(SDL_fabsf((float)p->a * sx * spread),
                                       SDL_fabsf((float)p->d * sy * spread));
        if (filtered < 0) return 0;
        if (filtered) values[3] = 0;
        sx /= fx->backdrop->w;
        sy /= fx->backdrop->h;
        values[4] = (float)(p->a*x + p->tx) * sx;
        values[5] = (float)(p->d*y + p->ty) * sy;
        values[6] = (float)(p->a*w) * sx;
        values[7] = (float)(p->d*h) * sy;
        texture = filtered ? fx->frost : fx->backdrop;
    } else {
        x += spread;
        y += spread;
        values[0] = w -= 2 * spread;
        values[1] = h -= 2 * spread;
        texture = moi_white_texture();
    }
    if (!texture || !bind_panel(values)) return 1;
    bool ok = moi_blit(p, texture, x, y, w, h, tint);
    return moi_program_end() && ok ? 2 : 0;
}
