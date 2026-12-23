/*
 * Play Machine — v0.2 Offline Launcher Payload (MIT)
 * Author: @ThePajaXD
 *
 * Inspired by the offline tile/server UX of Edigax/PS5-LiteJB (no code or
 * exploits copied). Runs on PS5 FW 13.60 via elfldr / Payload Manager:
 *   1. Shows a native PS5 notification popup.
 *   2. Serves the Play Machine dark UI from /data/play-machine/PPSA99100/
 *      on TCP port 18282 (distinct from PS5-LiteJB's 18182).
 *   3. Exposes /api/status (JSON) and /api/stop (clean shutdown).
 */

#include <arpa/inet.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <unistd.h>

#define PM_VERSION   "0.2.0"
#define PM_TITLE_ID  "PPSA99100"
#define PM_PORT      18282
#define PM_BASE_DIR  "/data/play-machine/PPSA99100"
#define PM_BUF_SIZE  16384

typedef struct notify_request {
    char pad[45];
    char message[3075];
} notify_request_t;

extern int sceKernelSendNotificationRequest(int unk, notify_request_t *req, size_t size, int unk2);

static volatile sig_atomic_t g_running = 1;

static void pm_notify(const char *fmt, ...) {
    notify_request_t req;
    va_list args;
    memset(&req, 0, sizeof(req));
    va_start(args, fmt);
    vsnprintf(req.message, sizeof(req.message), fmt, args);
    va_end(args);
    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);
}

static void handle_sig(int sig) {
    (void)sig;
    g_running = 0;
}

static void send_all(int fd, const char *buf, size_t len) {
    size_t sent = 0;
    while (sent < len) {
        ssize_t n = send(fd, buf + sent, len - sent, 0);
        if (n <= 0) break;
        sent += (size_t)n;
    }
}

static void send_response(int fd, const char *status, const char *ctype,
                          const char *body, size_t body_len) {
    char hdr[512];
    int hlen = snprintf(
        hdr, sizeof(hdr),
        "HTTP/1.1 %s\r\n"
        "Content-Type: %s\r\n"
        "Content-Length: %zu\r\n"
        "Cache-Control: no-store\r\n"
        "Connection: close\r\n\r\n",
        status, ctype, body_len);
    if (hlen > 0) send_all(fd, hdr, (size_t)hlen);
    if (body && body_len > 0) send_all(fd, body, body_len);
}

static void send_file(int fd, const char *full_path, const char *ctype) {
    int f = open(full_path, O_RDONLY);
    if (f < 0) {
        const char *msg = "Not Found\n";
        send_response(fd, "404 Not Found", "text/plain; charset=utf-8", msg, strlen(msg));
        return;
    }
    struct stat st;
    if (fstat(f, &st) < 0 || st.st_size < 0) {
        close(f);
        const char *msg = "Stat Error\n";
        send_response(fd, "500 Internal Server Error", "text/plain; charset=utf-8", msg, strlen(msg));
        return;
    }

    char hdr[512];
    int hlen = snprintf(
        hdr, sizeof(hdr),
        "HTTP/1.1 200 OK\r\n"
        "Content-Type: %s\r\n"
        "Content-Length: %lld\r\n"
        "Cache-Control: no-store\r\n"
        "Connection: close\r\n\r\n",
        ctype, (long long)st.st_size);
    if (hlen > 0) send_all(fd, hdr, (size_t)hlen);

    char buf[PM_BUF_SIZE];
    ssize_t n;
    while ((n = read(f, buf, sizeof(buf))) > 0) {
        send_all(fd, buf, (size_t)n);
    }
    close(f);
}

/* Explicit route allowlist — prevents path traversal completely. */
static void handle_client(int cfd) {
    char req[2048];
    ssize_t n = recv(cfd, req, sizeof(req) - 1, 0);
    if (n <= 0) return;
    req[n] = '\0';

    char method[16] = {0};
    char path[256] = {0};
    if (sscanf(req, "%15s %255s", method, path) != 2) {
        const char *msg = "Bad Request\n";
        send_response(cfd, "400 Bad Request", "text/plain; charset=utf-8", msg, strlen(msg));
        return;
    }

    /* Strip query string if present */
    char *q = strchr(path, '?');
    if (q) *q = '\0';

    if (strcmp(path, "/api/status") == 0) {
        char json[256];
        int jlen = snprintf(
            json, sizeof(json),
            "{\"project\":\"Play Machine\",\"version\":\"%s\",\"titleId\":\"%s\","
            "\"port\":%d,\"author\":\"@ThePajaXD\",\"status\":\"ok\"}\n",
            PM_VERSION, PM_TITLE_ID, PM_PORT);
        send_response(cfd, "200 OK", "application/json; charset=utf-8", json, (size_t)jlen);
        return;
    }

    if (strcmp(path, "/api/stop") == 0) {
        const char *json = "{\"status\":\"stopping\"}\n";
        send_response(cfd, "200 OK", "application/json; charset=utf-8", json, strlen(json));
        g_running = 0;
        return;
    }

    if (strcmp(path, "/") == 0 || strcmp(path, "/index.html") == 0) {
        send_file(cfd, PM_BASE_DIR "/web-launcher/index.html", "text/html; charset=utf-8");
    } else if (strcmp(path, "/style.css") == 0) {
        send_file(cfd, PM_BASE_DIR "/web-launcher/style.css", "text/css; charset=utf-8");
    } else if (strcmp(path, "/app.js") == 0) {
        send_file(cfd, PM_BASE_DIR "/web-launcher/app.js", "application/javascript; charset=utf-8");
    } else if (strcmp(path, "/upstream/manifest.json") == 0) {
        send_file(cfd, PM_BASE_DIR "/web-launcher/upstream/manifest.json", "application/json; charset=utf-8");
    } else if (strcmp(path, "/assets/icon.svg") == 0) {
        send_file(cfd, PM_BASE_DIR "/assets/icon.svg", "image/svg+xml");
    } else if (strcmp(path, "/assets/icon-dark.svg") == 0) {
        send_file(cfd, PM_BASE_DIR "/assets/icon-dark.svg", "image/svg+xml");
    } else if (strcmp(path, "/assets/icon.png") == 0) {
        send_file(cfd, PM_BASE_DIR "/assets/icon.png", "image/png");
    } else {
        const char *msg = "Not Found\n";
        send_response(cfd, "404 Not Found", "text/plain; charset=utf-8", msg, strlen(msg));
    }
}

int main(void) {
    signal(SIGINT, handle_sig);
    signal(SIGTERM, handle_sig);

    int srv = socket(AF_INET, SOCK_STREAM, 0);
    if (srv < 0) {
        pm_notify("Play Machine: socket() failed");
        return 1;
    }

    int opt = 1;
    setsockopt(srv, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_ANY);
    addr.sin_port = htons(PM_PORT);

    if (bind(srv, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        pm_notify("Play Machine: port %d busy", PM_PORT);
        close(srv);
        return 1;
    }

    if (listen(srv, 8) < 0) {
        pm_notify("Play Machine: listen() failed");
        close(srv);
        return 1;
    }

    pm_notify("Play Machine v%s ready\nOpen http://127.0.0.1:%d", PM_VERSION, PM_PORT);
    printf("[Play Machine] v%s serving %s on port %d\n", PM_VERSION, PM_BASE_DIR, PM_PORT);

    while (g_running) {
        struct sockaddr_in caddr;
        socklen_t clen = sizeof(caddr);
        int cfd = accept(srv, (struct sockaddr *)&caddr, &clen);
        if (cfd < 0) continue;
        handle_client(cfd);
        close(cfd);
    }

    close(srv);
    pm_notify("Play Machine stopped");
    return 0;
}
