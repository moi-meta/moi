#pragma once
#include "moi-title.h"
#ifdef MOI_LINK_SCHEME
#include "runtime/events.h"

// All transports deliver the original URI as data. The application still
// decides which routes, arguments and actions are permitted.
static inline bool moi_link_valid(const char *text) {
    if (!text || SDL_strlen(text) > MOI_LINK_LENGTH ||
        SDL_strncasecmp(text, MOI_LINK_SCHEME ":", sizeof(MOI_LINK_SCHEME))) return false;
    const unsigned char *p = (const unsigned char *)text + sizeof(MOI_LINK_SCHEME);
    if (!*p) return false;
    for (; *p; ++p) {
        if (*p < 33 || *p > 126 || SDL_strchr("\"\\<>", *p)) return false;
        if (*p == '%' && (!SDL_isxdigit(p[1]) || !SDL_isxdigit(p[2]))) return false;
    }
    return true;
}

int moi_register_links(bool enable);
// -1 continues normal startup. Other values finish a forwarded invocation.
int moi_links_start(const char *uri);
#ifdef MOI_MACOS
void moi_links_ready(void);
#else
void moi_links_pump(void);
#endif
void moi_links_close(void);
#endif
