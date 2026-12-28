// Register the actual unpacked executable for this user, without changing defaults.
#include "moi-title.h"
#if defined(MOI_FILE_APP) || defined(MOI_LINK_APP)
#include <SDL3/SDL.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>

static int install_handler(bool enable, const char *id, const char *mimes, const char *arguments) {
    const char *base = SDL_getenv("XDG_DATA_HOME");
    const char *home = SDL_getenv("HOME");
    bool xdg = base && *base == '/';
    if (!xdg && (!home || *home != '/')) return 1;
    char dir[PATH_MAX], path[PATH_MAX], tmp[PATH_MAX], exe[PATH_MAX];
    if (snprintf(dir, sizeof(dir), "%s%s/applications", xdg ? base : home,
                 xdg ? "" : "/.local/share") >= (int)sizeof(dir) ||
        snprintf(path, sizeof(path), "%s/%s.desktop", dir, id) >= (int)sizeof(path) ||
        snprintf(tmp, sizeof(tmp), "%s.XXXXXX", path) >= (int)sizeof(tmp)) return 1;
    // Compare the exact encoded launch command before uninstalling. A
    // relocated copy may already have registered this application ID.
    ssize_t size = readlink("/proc/self/exe", exe, sizeof(exe));
    if (size <= 0 || size >= (ssize_t)sizeof(exe)) return 1;
    exe[size] = 0;
    if (strpbrk(exe, "\r\n")) return 1;
    char encoded[4 * PATH_MAX + 1], *outp = encoded;
    for (const char *p = exe; *p; ++p) {
        if (*p == '%') *outp++ = '%';
        if (strchr("\"$\x60\\", *p)) { *outp++ = '\\'; *outp++ = '\\'; }
        if (*p == '\\') *outp++ = '\\';
        *outp++ = *p;
    }
    *outp = 0;
    char command[sizeof(encoded) + 32];
    snprintf(command, sizeof(command), "Exec=\"%s\" %s\n", encoded, arguments);
    char marker[1024];
    int length = snprintf(marker, sizeof(marker), "[Desktop Entry]\nX-moi-Handler=%s\n", id);
    if (length <= 0 || length >= (int)sizeof(marker)) return 1;
    int previous = open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
    if (previous >= 0) {
        struct stat info;
        if (fstat(previous, &info) || !S_ISREG(info.st_mode)) { close(previous); return 1; }
        FILE *old = fdopen(previous, "r");
        if (!old) { close(previous); return 1; }
        char header[sizeof(marker)];
        bool ours = fread(header, 1, (size_t)length, old) == (size_t)length &&
                    !memcmp(header, marker, (size_t)length);
        // A protocol handler belongs to this installation, even on a
        // repeated registration. Keep the existing file-handler update rule.
        if (ours && (!enable || !strcmp(arguments, "--open %u"))) {
            char line[sizeof(command)];
            ours = false;
            while (fgets(line, sizeof(line), old))
                if (!strcmp(line, command)) { ours = true; break; }
        }
        fclose(old);
        if (!ours) return 1;
    } else if (errno != ENOENT) return 1;
    if (!enable) {
        if (unlink(path) && errno != ENOENT) return 1;
    } else {
        if (!SDL_CreateDirectory(dir)) return 1;
        int fd = mkstemp(tmp);
        if (fd < 0) return 1;
        FILE *out = fdopen(fd, "w");
        if (!out) { close(fd); unlink(tmp); return 1; }
        fprintf(out, "%sType=Application\nName=", marker);
        for (const char *p = MOI_TITLE; *p; ++p) {
            if (*p == '\\') fputc('\\', out);
            fputc(*p, out);
        }
        fprintf(out, "\nMimeType=%s\n", mimes);
        fputs(command, out);
        fputs("Terminal=false\n", out);
        bool failed = ferror(out);
        if (fclose(out) || failed || rename(tmp, path)) { unlink(tmp); return 1; }
    }
    const char *args[] = {"update-desktop-database", dir, NULL};
    SDL_Process *process = SDL_CreateProcess(args, false);
    if (process) {
        SDL_WaitProcess(process, true, NULL);
        SDL_DestroyProcess(process);
    }
    return 0;
}
#endif
#ifdef MOI_FILE_APP
int moi_register_files(bool enable) {
    return install_handler(enable, MOI_FILE_APP, MOI_FILE_MIMES, "--open-file %f");
}
#endif
#ifdef MOI_LINK_APP
int moi_register_links(bool enable) {
    return install_handler(enable, MOI_LINK_APP ".links." MOI_LINK_SCHEME,
                           "x-scheme-handler/" MOI_LINK_SCHEME ";", "--open %u");
}
#endif
