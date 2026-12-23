/*
 * Play Machine WebKit Installer (PMCH00001) - Main Entry Point
 *
 * Native PS5 ELF that starts a temporary HTTP server on port 18183, launches
 * the PS5 browser to populate the offline AppCache, installs the Play Machine
 * homescreen tile (PMCH00001) once caching completes, and exits cleanly.
 *
 * Based on Edigax/PS5-LiteJB and itsPLK/ps5-webkit-remote-loader.
 */

#include <microhttpd.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <sys/sysctl.h>
#include <unistd.h>

#include "playmachine.h"
#include "http_server.h"
#include "ps5_launcher.h"

static pid_t find_pid(const char *name) {
    int mib[4] = {1, 14, 8, 0};
    pid_t mypid = getpid();
    pid_t pid = -1;
    size_t buf_size = 0;
    uint8_t *buf;

    if (sysctl(mib, 4, 0, &buf_size, 0, 0) || buf_size == 0) {
        installer_log("[PMCH] sysctl size query failed\n");
        return -1;
    }

    if (!(buf = malloc(buf_size))) {
        installer_log("[PMCH] malloc failed\n");
        return -1;
    }

    if (sysctl(mib, 4, buf, &buf_size, 0, 0)) {
        installer_log("[PMCH] sysctl read failed\n");
        free(buf);
        return -1;
    }

    /* KERN_PROC_ALL scan matching FreeBSD 12 / PS5 kinfo_proc offsets
     * (ki_pid @ 72, ki_tdname @ 447). */
    for (uint8_t *ptr = buf; ptr + 448 < (buf + buf_size);) {
        int ki_structsize = *(int *)ptr;
        if (ki_structsize <= 0)
            break;
        pid_t ki_pid = *(pid_t *)&ptr[72];
        char *ki_tdname = (char *)&ptr[447];

        ptr += ki_structsize;
        if (!strcmp(name, ki_tdname) && ki_pid != mypid) {
            pid = ki_pid;
        }
    }

    free(buf);
    return pid;
}

/* PS5 System Calls */
extern int sceNetCtlInit(void);
extern int sceUserServiceInitialize(void *);
extern int sceUserServiceGetForegroundUser(int *);

__attribute__((used)) volatile const char pmch_version_sig[] =
    "PMCH_VER:" PMCH_FULL_VERSION;

int main(void) {
    struct MHD_Daemon *daemon;
    pid_t pid;

    syscall(SYS_thr_set_name, -1, PMCH_THREAD_NAME);

    /* Stop any previous Play Machine installer instance only (never touches
     * WKAL00001 / LITE00001 or other background services). */
    while ((pid = find_pid(PMCH_THREAD_NAME)) > 0) {
        if (kill(pid, SIGKILL)) {
            installer_log("[PMCH] kill failed\n");
            return EXIT_FAILURE;
        }
        sleep(1);
    }

    installer_log("[PMCH] Play Machine WebKit Installer v%s (built %s) on port %d...\n",
                  PMCH_FULL_VERSION, PMCH_BUILD_TIME, PMCH_PORT);

    int err;
    if ((err = sceNetCtlInit()) == 0) {
        installer_log("[PMCH] Network Controller initialized.\n");
    } else {
        installer_log("[PMCH] sceNetCtlInit failed: 0x%08X\n", err);
    }

    int user_prio = 256;
    if ((err = sceUserServiceInitialize(&user_prio)) == 0) {
        installer_log("[PMCH] User Service initialized.\n");
    } else {
        installer_log("[PMCH] sceUserServiceInitialize failed: 0x%08X\n", err);
    }

    signal(SIGPIPE, SIG_IGN);
    signal(SIGHUP, SIG_IGN);
    signal(SIGTERM, SIG_IGN);

    daemon = MHD_start_daemon(MHD_USE_INTERNAL_POLLING_THREAD | MHD_USE_DEBUG,
                              PMCH_PORT, NULL, NULL, &http_on_request,
                              NULL,
                              MHD_OPTION_THREAD_POOL_SIZE, (unsigned int)8,
                              MHD_OPTION_END);

    if (NULL == daemon) {
        installer_log("[PMCH] Failed to start HTTP daemon on port %d!\n", PMCH_PORT);
        installer_notify("Play Machine Installer: Error\nHTTP server failed on :18183");
        return 1;
    }

    installer_log("[PMCH] Server listening on 127.0.0.1:%d. Launching browser...\n", PMCH_PORT);

    int uid = -1;
    char uid_param[32] = "";
    if (sceUserServiceGetForegroundUser(&uid) == 0 && uid > 0) {
        snprintf(uid_param, sizeof(uid_param), "&uid=%08x", (unsigned int)uid);
    }

    char browser_url[256];
    snprintf(browser_url, sizeof(browser_url),
             "http://127.0.0.1:%d/?v=%s%s", PMCH_PORT, PMCH_FULL_VERSION, uid_param);
    ps5_launch_browser(browser_url);

    int webkit_clear_attempts = 0;

    while (atomic_load(&http_keep_running)) {
        if (atomic_load(&webkit_data_cleared)) {
            atomic_store(&webkit_data_cleared, 0);
            webkit_clear_attempts++;

            if (webkit_clear_attempts <= 1) {
                usleep(500000);
                installer_log("[PMCH] Re-launching browser after WebKit data clear...\n");
                char retry_url[256];
                snprintf(retry_url, sizeof(retry_url),
                         "http://127.0.0.1:%d/?v=%s%s&retry=1",
                         PMCH_PORT, PMCH_FULL_VERSION, uid_param);
                ps5_launch_browser(retry_url);
            } else {
                installer_log("[PMCH] WebKit clear already attempted, not re-launching.\n");
            }
        }
        usleep(100000);
    }

    if (atomic_load(&install_completed)) {
        installer_notify("Play Machine v%s (PMCH00001)\nInstalled & cached on :18183!", PMCH_FULL_VERSION);
    }
    installer_log_wakeup();

    usleep(500000);

    if (daemon)
        MHD_stop_daemon(daemon);

    sleep(1);

    return 0;
}
