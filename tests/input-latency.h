// Only included in the disposable SDK used by the input-latency suite.
// Both timestamps refer to SDL's clock. A present return isn't scanout.
static Uint64 sample_ns, first_swap, last_swap, paint_ns;
static double at_paint[512], at_present[512];
static int samples, swipes, moved;
static bool measuring, original_synthesis, fresh;

static int SDLCALL latency_compare(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return (x > y) - (x < y);
}

static void latency_paint(void) {
    if (sample_ns) paint_ns = SDL_GetTicksNS();
}

void latency_presented(void);
void latency_presented(void) {
    if (!sample_ns || !paint_ns) return;
    Uint64 now = SDL_GetTicksNS();
    if (samples < (int)SDL_arraysize(at_paint) && paint_ns >= sample_ns) {
        if (fresh) ++moved;
        if (!samples) first_swap = now;
        last_swap = now;
        at_paint[samples] = (paint_ns - sample_ns) / 1e6;
        at_present[samples++] = (now - sample_ns) / 1e6;
    }
    fresh = false;
    paint_ns = 0;
}

static void latency_read(void) {
    if (!SDL_strcmp(kind, "contact-down")) {
        if (!swipes) original_synthesis = SDL_GetHintBoolean(SDL_HINT_TOUCH_MOUSE_EVENTS, true);
        measuring = true;
        samples = moved = 0;
        sample_ns = paint_ns = 0;
    } else if (measuring && !SDL_strcmp(kind, "contact-move")) {
        sample_ns = input_timestamp;
        fresh = true;
        paint_ns = 0;
    } else if (measuring && !SDL_strcmp(kind, "contact-up")) {
        measuring = false;
        sample_ns = paint_ns = 0;
        if (samples < 2 || last_swap <= first_swap) {
            SDL_Log("FAIL drag samples %d", samples);
            return;
        }
        SDL_qsort(at_paint, samples, sizeof(double), latency_compare);
        SDL_qsort(at_present, samples, sizeof(double), latency_compare);
        int mid = samples / 2, high = (samples * 95 - 1) / 100;
        SDL_Log("DRAG run=%d renderer=%s synthesis=%d guard=%d moved=%d frames=%d fps=%.1f paint_ms=%.2f/%.2f present_ms=%.2f/%.2f",
                ++swipes, SDL_GetRendererName(renderer), SDL_GetHintBoolean(SDL_HINT_TOUCH_MOUSE_EVENTS, true),
                SDL_GetHintBoolean(SDL_HINT_POLL_SENTINEL, true), moved, samples, 1e9*(samples-1)/(last_swap-first_swap),
                at_paint[mid], at_paint[high], at_present[mid], at_present[high]);
        // Change only the disposable process, between gestures. Interleave
        // the shipped setting with forced on and off for each repetition.
        bool next = swipes % 3 == 0 ? original_synthesis : swipes % 3 == 1;
        if (!SDL_SetHintWithPriority(SDL_HINT_TOUCH_MOUSE_EVENTS, next ? "1" : "0", SDL_HINT_OVERRIDE))
            SDL_Log("FAIL drag hint");
    }
}
