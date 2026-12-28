#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include "runtime/links.h"
#ifdef MOI_LINK_SCHEME
#include <errno.h>
#include <poll.h>
#include <stddef.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

// Abstract sockets disappear with the process. Scope a receiver to the
// current user and executable, and check peer credentials in both directions.
static int listener = -1;
static struct { int fd; Uint64 until; } clients[8];

static bool local(int fd) {
    struct ucred info;
    socklen_t len = sizeof(info);
    return !getsockopt(fd, SOL_SOCKET, SO_PEERCRED, &info, &len) && info.uid == geteuid();
}
static int forward(int fd, const char *uri) {
    size_t n = SDL_strlen(uri);
    if (!local(fd) || send(fd, uri, n, MSG_NOSIGNAL) != (ssize_t)n) return 1;
    struct pollfd result = {fd, POLLIN, 0};
    char status = 0;
    return !(poll(&result, 1, 2000) > 0 && recv(fd, &status, 1, MSG_DONTWAIT) == 1 && status == 1);
}
int moi_links_start(const char *uri) {
    struct stat identity;
    if (stat("/proc/self/exe", &identity)) return -1;
    struct sockaddr_un address = {.sun_family = AF_UNIX};
    int len = SDL_snprintf(address.sun_path + 1, sizeof(address.sun_path) - 1, "moi.%u.%llu.%llu",
        (unsigned)geteuid(), (unsigned long long)identity.st_dev, (unsigned long long)identity.st_ino);
    socklen_t size = offsetof(struct sockaddr_un, sun_path) + 1 + len;
    int fd = socket(AF_UNIX, SOCK_SEQPACKET | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0) return -1;
    if (!bind(fd, (struct sockaddr *)&address, size)) {
        if (!listen(fd, 8)) listener = fd;
        else close(fd);
        return -1;
    }
    int result = -1;
    if (uri && errno == EADDRINUSE)
        result = connect(fd, (struct sockaddr *)&address, size) ? 1 : forward(fd, uri);
    close(fd);
    return result;
}

void moi_links_pump(void) {
    if (listener < 0) return;
    bool accept_more = true;
    for (unsigned i = 0; i < SDL_arraysize(clients); ++i) {
        if (!clients[i].until) {
            if (!accept_more) continue;
            int fd = accept4(listener, NULL, NULL, SOCK_CLOEXEC | SOCK_NONBLOCK);
            if (fd < 0) { accept_more = false; continue; }
            if (!local(fd)) { close(fd); continue; }
            clients[i].fd = fd;
            clients[i].until = SDL_GetTicks() + 1500;
        }
        int fd = clients[i].fd;
        char text[MOI_LINK_LENGTH + 1];
        ssize_t n = recv(fd, text, MOI_LINK_LENGTH, MSG_TRUNC);
        if (n < 0 && errno == EAGAIN && SDL_GetTicks() < clients[i].until) continue;
        char accepted = 0;
        if (n > 0 && n <= MOI_LINK_LENGTH) {
            text[n] = 0;
            accepted = SDL_strlen(text) == (size_t)n && moi_link_valid(text) && moi_queue_link(text);
        }
        send(fd, &accepted, 1, MSG_NOSIGNAL);
        close(fd);
        clients[i].until = 0;
    }
}
void moi_links_close(void) {
    if (listener >= 0) close(listener);
    listener = -1;
    for (unsigned i = 0; i < SDL_arraysize(clients); ++i) {
        if (clients[i].until) close(clients[i].fd);
        clients[i].until = 0;
    }
}
#endif
