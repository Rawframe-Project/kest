/* A host that keeps what it is handed and gives it back, which is the one way
   an array reaches a body that neither made it nor was handed it. It runs the
   programs of `tools/blocks.py` that ask for one: `keeper FILE` calls `main`.
 *
 * It keeps what is made before any block of working memory is open and never
 * what a block made, since a block's rule is the host's to keep. */

#include <stdio.h>
#include <string.h>

#include "kest.h"

typedef struct {
    KestValue words;
    KestValue rows;
} Shelf;

static void write_it(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    (void)context;
    fputs(frame[0].text, stdout);
}

static void keep(KestValue *frame, KestRuntime *runtime, void *context) {
    Shelf *shelf = context;
    shelf->words = frame[0];
    shelf->rows = frame[1];
    (void)kest_keeps(runtime, shelf->words);
    (void)kest_keeps(runtime, shelf->rows);
}

static void give_words(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    frame[0] = ((const Shelf *)context)->words;
}

static void give_rows(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    frame[0] = ((const Shelf *)context)->rows;
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: keeper FILE\n");
        return 2;
    }
    Shelf shelf = {{0}, {0}};
    KestBuild *build = kest_build(
        argv[1], KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestHost *host = kest_host_new();
    if (build == NULL || host == NULL ||
        !kest_host_bind(host, "Io.write", write_it, NULL) ||
        !kest_host_bind(host, "Shelf.keep", keep, &shelf) ||
        !kest_host_bind(host, "Shelf.words", give_words, &shelf) ||
        !kest_host_bind(host, "Shelf.rows", give_rows, &shelf)) {
        kest_host_free(host);
        kest_build_free(build);
        return 1;
    }
    KestRuntime *runtime = kest_start(build, host, NULL);
    int32_t entry = -1;
    KestValue frame[2] = {{0}, {0}};
    bool ran = kest_entry(runtime, "main", &entry) &&
               kest_call(runtime, entry, frame, 2);
    if (!ran && runtime != NULL) {
        kest_report(runtime, stderr, KEST_FORM_TEXT);
    }
    int answer = ran ? (int)frame[0].integer : 1;
    kest_runtime_free(runtime);
    kest_host_free(host);
    kest_build_free(build);
    return answer;
}
