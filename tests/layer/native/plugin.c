#include "moi_plugin.h"

static SDL_Texture *texture;
static Uint64 handle, token;

static void release(void) {
    if (handle) moi_canvas_unregister_layer(handle);
    if (texture) SDL_DestroyTexture(texture);
    texture = NULL;
    handle = token = 0;
}

static Uint64 layer(int size) {
    SDL_Renderer *renderer = moi_canvas_gpu_renderer();
    SDL_GPUDevice *device = moi_canvas_gpu_device();
    if (!device || !renderer) return 0;
    if (texture && texture->w == size) return handle;
    release();
    texture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_TARGET, size, size);
    if (!texture || !SDL_FlushRenderer(renderer)) return 0;
    SDL_GPUColorTargetInfo target = {0};
    target.texture = SDL_GetPointerProperty(SDL_GetTextureProperties(texture), SDL_PROP_TEXTURE_GPU_TEXTURE_POINTER, NULL);
    target.load_op = SDL_GPU_LOADOP_CLEAR;
    target.store_op = SDL_GPU_STOREOP_STORE;
    target.clear_color.r = target.clear_color.a = 1;
    SDL_GPUCommandBuffer *cmd = SDL_AcquireGPUCommandBuffer(device);
    if (!cmd || !target.texture) return 0;
    SDL_GPURenderPass *pass = SDL_BeginGPURenderPass(cmd, &target, 1, NULL);
    if (!pass) { SDL_CancelGPUCommandBuffer(cmd); return 0; }
    SDL_EndGPURenderPass(pass);
    if (!SDL_SubmitGPUCommandBuffer(cmd)) return 0;
    handle = moi_canvas_register_layer(texture);
    token = moi_canvas_sample_token();
    if (moi_canvas_register_layer(texture) || !token ||
        !moi_canvas_layer_stats(handle, 1, 200, 4096, 2, size * size * 4 + 4096)) return 0;
    return handle;
}

// Synthetic delayed sample. Exercise rejection after restarting the sampler.
static int elapsed(void) { return moi_canvas_gpu_elapsed(handle, token, 125000); }

static void reset(void) {
    SDL_Event e = {0};
    e.type = SDL_EVENT_RENDER_TARGETS_RESET;
    SDL_PushEvent(&e);
}

static void overlay(SDL_Renderer *renderer) {
    SDL_FRect r = { 100, 100, 20, 20 };
    SDL_SetRenderDrawColor(renderer, 255, 255, 0, 255);
    SDL_RenderFillRect(renderer, &r);
}

static void start(SDL_Window *window) {
    moi_plugin_bind("test_layer", (void *)layer);
    moi_plugin_bind("test_elapsed", (void *)elapsed);
    moi_plugin_bind("test_reset", (void *)reset);
}

const MoiPluginV2 moi_test_layer_plugin = { .init = start, .draw = overlay, .reset = release, .close = release };
