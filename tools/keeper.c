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
    // Whether the program has no blocks, so that what is held between two
    // calls is held by saying so.
    bool plain;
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

// Puts a text into what is kept, by a call of the program's own, as a host may
// that is handed one while a block is open.
static void note(KestValue *frame, KestRuntime *runtime, void *context) {
    int32_t noted = -1;
    KestValue in[3] = {((const Shelf *)context)->words, frame[0], frame[1]};
    if (!kest_entry(runtime, "noted", &noted) ||
        !kest_call(runtime, noted, in, 3)) {
        kest_native_failed(runtime, "a text was not noted");
    }
}

// Holds an array made here, with a text of what is kept in it, while so much
// else is put there that nothing but the array names that text, and has it
// said then.
static void hold(KestValue *frame, KestRuntime *runtime, void *context) {
    int32_t peeks = -1;
    int32_t told = -1;
    const Shelf *shelf = context;
    KestValue held[2] = {shelf->words, {0}};
    KestValue in[3] = {{0}, frame[0], frame[1]};
    // First with texts made here, since one the source wrote is never given
    // back.
    for (int turn = 0; turn < 3; turn++) {
        note(in + 1, runtime, context);
    }
    bool went = kest_entry(runtime, "peeks", &peeks) &&
                kest_entry(runtime, "told", &told) &&
                kest_call(runtime, peeks, held, 1);
    const KestValue mine = held[0];
    went = went && (!shelf->plain || kest_keeps(runtime, mine));
    for (int turn = 0; went && turn < 8; turn++) {
        note(in + 1, runtime, context);
    }
    if (!went || !kest_call(runtime, told, held, 1)) {
        kest_native_failed(runtime, "what was held was not said");
    }
    if (shelf->plain) {
        (void)kest_lets_go(runtime, mine);
    }
}

int main(int argc, char **argv) {
    const bool plain = argc == 3 && strcmp(argv[1], "--plain") == 0;
    if (argc != (plain ? 3 : 2)) {
        fprintf(stderr, "usage: keeper [--plain] FILE\n");
        return 2;
    }
    Shelf shelf = {{0}, {0}, plain};
    KestBuild *build =
        kest_build(argv[argc - 1],
                   KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestHost *host = kest_host_new();
    if (build == NULL || host == NULL ||
        !kest_host_bind(host, "Io.write", write_it, NULL) ||
        !kest_host_bind(host, "Shelf.keep", keep, &shelf) ||
        !kest_host_bind(host, "Shelf.words", give_words, &shelf) ||
        !kest_host_bind(host, "Shelf.note", note, &shelf) ||
        !kest_host_bind(host, "Shelf.hold", hold, &shelf) ||
        !kest_host_bind(host, "Shelf.rows", give_rows, &shelf)) {
        kest_host_free(host);
        kest_build_free(build);
        return 1;
    }
    // Calls back in stand on top of what the program needs of itself.
    const KestLimits roomy = {.size = sizeof roomy,
                              .stack_slots = 1 << 16,
                              .call_depth = 512,
                              .heap_bytes = 64 << 20};
    KestRuntime *runtime =
        kest_start(build, host, KEST_START_OPTIONS(.limits = &roomy));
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
