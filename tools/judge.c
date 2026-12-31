/* Runs many programs in one start of the checking build, for the scripts that
 * ask about thousands. `tools/judge.py` is the other end, for `tools/twice.py`,
 * `tools/blocks.py` and `tools/nearly.py`.
 *
 * It reads a line for each program, `WAY PATH`, and answers on the standard
 * error what `kest run PATH` says there. A WAY that is a number is
 * `KEST_LESS`; `-` is without it; `kept` runs it with the room that a program
 * needs whose host calls it again while it runs, and `plain` does that for one
 * that has no blocks. `small` gives it little room and few steps, for a
 * program that nobody vouches for. What the program printed comes after what
 * was said: a line `printed N`, where N is how many bytes, and then its lines,
 * each behind a `|`. A line `judged N` ends each answer, where N is what `kest
 * run` ends with. A program that stops the build stops this with it, after
 * what the sanitizers say of it, so the script knows which one it was and
 * starts this again for those after it.
 *
 * It is also a host that keeps what it is handed and gives it back, which is
 * the one way an array reaches a body that neither made it nor was handed it.
 * It keeps what is made before any block of working memory is open and never
 * what a block made, since a block's rule is the host's to keep. */

#define _POSIX_C_SOURCE 200112L

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

typedef struct {
    KestValue words;
    KestValue rows;
    // Whether the program has no blocks, so that what is held between two
    // calls is held by saying so.
    bool plain;
    // What the program printed, for the end of the answer.
    char *printed;
    size_t length;
    size_t room;
} Shelf;

static void write_it(KestValue *frame, KestRuntime *runtime, void *context) {
    Shelf *shelf = context;
    size_t length = strlen(frame[0].text);
    if (shelf->room - shelf->length < length) {
        size_t room = (shelf->length + length) * 2;
        char *more = realloc(shelf->printed, room);
        if (more == NULL) {
            kest_native_failed(runtime, "there is no room for what is printed");
            return;
        }
        shelf->printed = more;
        shelf->room = room;
    }
    if (length > 0) {
        memcpy(shelf->printed + shelf->length, frame[0].text, length);
        shelf->length += length;
    }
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

static void say_printed(const Shelf *shelf) {
    fprintf(stderr, "printed %zu\n", shelf->length);
    for (size_t at = 0; at < shelf->length;) {
        const char *from = shelf->printed + at;
        const char *end = memchr(from, '\n', shelf->length - at);
        size_t length = end == NULL ? shelf->length - at : (size_t)(end - from);
        fprintf(stderr, "|%.*s\n", (int)length, from);
        at += length + 1;
    }
}

static int answered(const char *path, bool kept, bool plain, bool small) {
    Shelf shelf = {.plain = plain};
    KestBuild *build = kest_build(
        path, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr,
                                 .room = small ? (size_t)64 << 20 : 0,
                                 .work = small ? 20000000 : 0));
    KestHost *host = kest_host_new();
    bool bound = host != NULL &&
                 kest_host_bind(host, "Io.write", write_it, &shelf) &&
                 kest_host_bind(host, "Shelf.keep", keep, &shelf) &&
                 kest_host_bind(host, "Shelf.words", give_words, &shelf) &&
                 kest_host_bind(host, "Shelf.note", note, &shelf) &&
                 kest_host_bind(host, "Shelf.hold", hold, &shelf) &&
                 kest_host_bind(host, "Shelf.rows", give_rows, &shelf);
    // Calls back in stand on top of what the program needs of itself.
    const KestLimits roomy = {.size = sizeof roomy,
                              .stack_slots = 1 << 16,
                              .call_depth = 512,
                              .heap_bytes = 64 << 20};
    const KestLimits tight = {.size = sizeof tight,
                              .stack_slots = 4096,
                              .call_depth = 64,
                              .heap_bytes = 8 << 20,
                              .fuel = 200000};
    const KestLimits *limits = kept ? &roomy : small ? &tight : NULL;
    KestRuntime *runtime = NULL;
    if (build != NULL && bound) {
        runtime = kest_start(build, host, KEST_START_OPTIONS(.limits = limits));
        if (runtime == NULL) {
            kest_build_report(build, stderr, KEST_FORM_TEXT);
        }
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
    say_printed(&shelf);
    free(shelf.printed);
    return answer;
}

int main(void) {
    char line[4096];
    while (fgets(line, sizeof line, stdin) != NULL) {
        line[strcspn(line, "\r\n")] = '\0';
        char *path = strchr(line, ' ');
        if (path == NULL) {
            fprintf(stderr, "judge: `%s` is not `WAY PATH`\n", line);
            return 2;
        }
        *path++ = '\0';
        bool plain = strcmp(line, "plain") == 0;
        bool kept = plain || strcmp(line, "kept") == 0;
        bool small = strcmp(line, "small") == 0;
        if (kept || small || strcmp(line, "-") == 0) {
            unsetenv("KEST_LESS");
        } else {
            setenv("KEST_LESS", line, 1);
        }
        int answer = answered(path, kept, plain, small);
        fprintf(stderr, "judged %d\n", answer);
        fflush(stderr);
    }
    return 0;
}
