// Only compiled in the disposable test SDK. Check serialization, ownership
// of string arguments and the response to a service that misses its deadline.
static int simulated(int op, int id, const char *title, const char *body) {
    static int visible;
    if (SDL_IsMainThread()) return 5;
    if (op == MOI_NOTICE_STATUS) return 1;
    if (op == MOI_CANCEL_NOTICE) return id == visible ? 1 : 0;
    if (id == 1) { SDL_Delay(350); return 2; }
    if (id == 2) return 0;
    if (id == 3) return 5;
    if (id == 4) return 2;
    if (id == 5 && (!SDL_strcmp(title, "Export") && !SDL_strcmp(body, "Done"))) {
        visible = 5;
        return 1;
    }
    return 5;
}
