/* Runs many programs in one start of the checking build, for the scripts that
 * ask about thousands: `tools/twice.py`.
 *
 * It reads a line for each program, `LESS PATH`, and answers on the standard
 * error what `kest run PATH` says there, under `KEST_LESS=LESS` where that is a
 * number and without it where it is `-`. A line `judged N` ends each answer,
 * where N is what `kest run` ends with. A program that stops the build stops
 * this with it, after what the sanitizers say of it, so the script knows which
 * one it was and starts this again for those after it. */

#define _POSIX_C_SOURCE 200112L

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

static int answered(const char *path) {
    KestBuild *build = kest_build(
        path, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *runtime =
        build == NULL || host == NULL ? NULL : kest_start(build, host, NULL);
    if (build != NULL && runtime == NULL) {
        kest_build_report(build, stderr, KEST_FORM_TEXT);
    }
    int32_t entry = -1;
    KestValue frame[2] = {{0}, {0}};
    bool ran = runtime != NULL && kest_entry(runtime, KEST_MAIN, &entry) &&
               kest_call(runtime, entry, frame, 2);
    if (runtime != NULL && !ran) {
        kest_report(runtime, stderr, KEST_FORM_TEXT);
    }
    int answer = ran ? (int)frame[0].integer : 1;
    kest_runtime_free(runtime);
    kest_host_free(host);
    kest_build_free(build);
    return answer;
}

int main(void) {
    char line[4096];
    while (fgets(line, sizeof line, stdin) != NULL) {
        line[strcspn(line, "\r\n")] = '\0';
        char *path = strchr(line, ' ');
        if (path == NULL) {
            fprintf(stderr, "judge: `%s` is not `LESS PATH`\n", line);
            return 2;
        }
        *path++ = '\0';
        if (strcmp(line, "-") == 0) {
            unsetenv("KEST_LESS");
        } else {
            setenv("KEST_LESS", line, 1);
        }
        int answer = answered(path);
        fprintf(stderr, "judged %d\n", answer);
        fflush(stderr);
    }
    return 0;
}
