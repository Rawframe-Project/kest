/* Runs many programs in one start of the checking build, for the scripts that
 * ask about thousands. `tools/judge.py` is the other end, for `tools/twice.py`,
 * `tools/blocks.py`, `tools/nearly.py` and `tools/halted.py`.
 *
 * It reads a line for each program, `WAY PATH`, and answers on the standard
 * error what `kest run PATH` says there. A WAY that is a number is
 * `KEST_LESS`; `-` is without it; `kept` runs it with the room that a program
 * needs whose host calls it again while it runs, and `plain` does that for one
 * that has no blocks. `small` gives it little room and few steps, for a
 * program that nobody vouches for. `halted` runs it to its end and then again
 * and again, out of steps one further on each time, and asks the same machine
 * for the whole of it after each. `places` says where it ends under ceilings on
 * its heap and budgets. `tells` holds that the steps a run is said to have
 * taken are those it takes, however it ends. What the program printed comes
 * after what was said: a line `printed N`, where N is how many bytes, and then
 * its lines, each behind a `|`. A line `judged N` ends each answer, where N is
 * what `kest run` ends with. A program that stops the build stops this with it,
 * after what the sanitizers say of it, so the script knows which one it was and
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
#include <time.h>

#include "kest.h"

#include "value.h"
#include "vm.h"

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

// The same, into the shelf that is being written into now.
static void write_to(KestValue *frame, KestRuntime *runtime, void *context) {
    write_it(frame, runtime, *(Shelf **)context);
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

// What a machine says of a run that stopped: how much, and whether the code
// that is looked for was in it. The five letters may come in two pieces.
typedef struct {
    const char *code;
    size_t length;
    char last[5];
    bool heard;
} Heard;

static void listens(void *own, const char *bytes, size_t length) {
    Heard *heard = own;
    heard->length += length;
    for (size_t i = 0; i < length; i++) {
        memmove(heard->last, heard->last + 1, sizeof heard->last - 1);
        heard->last[sizeof heard->last - 1] = bytes[i];
        heard->heard = heard->heard || memcmp(heard->last, heard->code, 5) == 0;
    }
}

// Runs the program from its beginning, with so many steps.
static bool runs(KestRuntime *runtime, int32_t entry, Shelf *shelf,
                 uint64_t fuel, int64_t *answer) {
    KestValue frame[2] = {{0}, {0}};
    shelf->length = 0;
    kest_fuel_set(runtime, fuel);
    bool ran = kest_call(runtime, entry, frame, 2);
    *answer = frame[0].integer;
    return ran;
}

// Whether what was printed is how `whole` begins, and all of it where the run
// came to its end.
static bool prints(const Shelf *shelf, const Shelf *whole, bool all) {
    return shelf->length <= whole->length &&
           (!all || shelf->length == whole->length) &&
           (shelf->length == 0 ||
            memcmp(shelf->printed, whole->printed, shelf->length) == 0);
}

// What is wrong with a machine whose run is ended at each of its steps, or
// NULL. `MOST_STOPS` of them at the most, over the whole of the run, and fewer
// where that many runs would be more than `MOST_STEPS`. A program of more than
// `LONG_STEPS` is not stopped at all: it takes a build that is not optimized
// half a minute, and a shorter one says as much.
#define MOST_STOPS 400
#define MOST_STEPS 40000
#define LONG_STEPS 500000
static const char *halted(KestRuntime *runtime, int32_t entry, Shelf *shelf,
                          Shelf *whole, Shelf **into, uint64_t *steps,
                          uint64_t *at) {
    const uint64_t plenty = (uint64_t)1 << 40;
    int64_t want = 0;
    if (!runs(runtime, entry, whole, plenty, &want)) {
        return "it does not end by itself";
    }
    *steps = plenty - kest_fuel_left(runtime);
    if (*steps > LONG_STEPS) {
        return "it is too long to be stopped";
    }
    *into = shelf;
    (void)kest_collect(runtime);
    size_t holds = kest_heap_used(runtime);
    uint64_t stops = *steps == 0 ? 1 : MOST_STEPS / *steps + 3;
    stops = stops > MOST_STOPS ? MOST_STOPS : stops;
    uint64_t stride = *steps / stops + 1;
    // None at all would be no budget.
    for (*at = 1; *at < *steps; *at += stride) {
        int64_t answer = 0;
        Heard heard = {.code = "K0659"};
        if (runs(runtime, entry, shelf, *at, &answer)) {
            // An instruction runs to its end, so the last work of a run may be
            // more than what was left.
            return *steps - *at < 1024 && answer == want &&
                           prints(shelf, whole, true)
                       ? NULL
                       : "it came to its end with fewer steps than it takes";
        }
        kest_report_to(runtime, listens, &heard, KEST_FORM_TEXT);
        if (!heard.heard) {
            return "it stopped and did not say that its steps were over";
        }
        if (!prints(shelf, whole, false)) {
            return "it printed something else before it stopped";
        }
        // What a stopped run made is nobody's. Every other time it is left for
        // the next run to find.
        if (*at / stride % 2 == 0) {
            (void)kest_collect(runtime);
            if (kest_heap_used(runtime) != holds) {
                return "what it made is still held";
            }
        }
        if (!runs(runtime, entry, shelf, plenty, &answer) || answer != want ||
            !prints(shelf, whole, true)) {
            return "the same machine ran it otherwise afterwards";
        }
        if (plenty - kest_fuel_left(runtime) != *steps) {
            return "it took another number of steps afterwards";
        }
    }
    int64_t answer = 0;
    if (!runs(runtime, entry, shelf, *steps, &answer) || answer != want) {
        return "the steps it takes are not enough";
    }
    Heard heard = {.code = "K0660"};
    kest_fuel_set(runtime, KEST_FUEL_UNLIMITED);
    kest_cancel(runtime);
    KestValue frame[2] = {{0}, {0}};
    if (*steps > 0 && kest_call(runtime, entry, frame, 2)) {
        return "it was asked to stop and went on";
    }
    kest_report_to(runtime, listens, &heard, KEST_FORM_TEXT);
    return *steps == 0 || heard.heard ? NULL
                                      : "it did not say who asked it to stop";
}

static int halted_at_each(const char *path) {
    Shelf shelf = {.plain = false};
    Shelf whole = {.plain = false};
    KestBuild *build = kest_build(
        path, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *runtime = NULL;
    Shelf *into = &whole;
    if (build != NULL && host != NULL &&
        kest_host_bind(host, "Io.write", write_to, &into)) {
        runtime = kest_start(build, host, KEST_START_OPTIONS(.limits = NULL));
        if (runtime == NULL) {
            kest_build_report(build, stderr, KEST_FORM_TEXT);
        }
    }
    int32_t entry = -1;
    uint64_t steps = 0;
    uint64_t at = 0;
    const char *wrong = "it does not start";
    if (runtime != NULL && kest_entry(runtime, KEST_MAIN, &entry)) {
        wrong = halted(runtime, entry, &shelf, &whole, &into, &steps, &at);
    }
    if (wrong != NULL) {
        fprintf(stderr, "at step %llu of %llu: %s\n", (unsigned long long)at,
                (unsigned long long)steps, wrong);
        if (runtime != NULL) {
            kest_report(runtime, stderr, KEST_FORM_TEXT);
        }
    } else {
        fprintf(stderr, "steps %llu\n", (unsigned long long)steps);
    }
    kest_runtime_free(runtime);
    kest_host_free(host);
    kest_build_free(build);
    free(shelf.printed);
    free(whole.printed);
    return wrong == NULL ? 0 : 1;
}

// Says where the program ends under one ceiling: with all the steps it wants,
// and with a part of them each time.
static void places_under(KestBuild *build, const KestHost *host,
                         size_t ceiling) {
    const KestLimits limits = {.size = sizeof limits, .heap_bytes = ceiling};
    KestRuntime *runtime =
        kest_start(build, host,
                   KEST_START_OPTIONS(.limits = ceiling == 0 ? NULL : &limits,
                                      .walk_floor = KEST_LEAST_WALK_FLOOR));
    int32_t entry = -1;
    if (runtime == NULL || !kest_entry(runtime, KEST_MAIN, &entry)) {
        fprintf(stderr, "under %zu it does not start\n", ceiling);
        kest_runtime_free(runtime);
        return;
    }
    const uint64_t plenty = (uint64_t)1 << 40;
    uint64_t steps = plenty;
    for (uint64_t part = 0; part <= 16; part++) {
        uint64_t fuel = part == 0 ? plenty : steps * part / 17 + 1;
        KestValue frame[2] = {{0}, {0}};
        kest_fuel_set(runtime, fuel);
        bool ran = kest_call(runtime, entry, frame, 2);
        uint64_t took = fuel - kest_fuel_left(runtime);
        steps = part == 0 ? took : steps;
        fprintf(stderr, "under %zu with %llu: %s %lld after %llu, %zu held\n",
                ceiling, (unsigned long long)fuel, ran ? "ended" : "stopped",
                (long long)frame[0].integer, (unsigned long long)took,
                kest_heap_used(runtime));
        if (!ran) {
            kest_report(runtime, stderr, KEST_FORM_TEXT);
        }
        // Each run from the same heap.
        (void)kest_collect(runtime);
    }
    kest_runtime_free(runtime);
}

static int places(const char *path) {
    Shelf shelf = {.plain = false};
    KestBuild *build = kest_build(
        path, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *runtime = NULL;
    int32_t entry = -1;
    KestValue frame[2] = {{0}, {0}};
    if (build != NULL && host != NULL &&
        kest_host_bind(host, "Io.write", write_it, &shelf)) {
        runtime =
            kest_start(build, host,
                       KEST_START_OPTIONS(.walk_floor = KEST_LEAST_WALK_FLOOR));
    }
    bool ran = runtime != NULL && kest_entry(runtime, KEST_MAIN, &entry) &&
               kest_call(runtime, entry, frame, 2);
    size_t most = runtime == NULL ? 0 : kest_heap_most(runtime);
    kest_runtime_free(runtime);
    for (size_t part = 0; ran && part <= 8; part++) {
        places_under(build, host, most / 8 * part);
    }
    kest_host_free(host);
    kest_build_free(build);
    free(shelf.printed);
    return ran ? 0 : 1;
}

static void fails(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)frame;
    (void)context;
    kest_native_failed(runtime, "a door that fails");
}

static void stops(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)frame;
    (void)context;
    kest_cancel(runtime);
}

// Calls back into the program, and fails where that call does. Before it, it
// gives the machine the budget in `context`, once, where there is one.
static void calls(KestValue *frame, KestRuntime *runtime, void *context) {
    uint64_t *gives = context;
    if (*gives != 0) {
        kest_fuel_set(runtime, *gives);
        *gives = 0;
    }
    int32_t inner = -1;
    KestValue in[2] = {frame[0], {0}};
    if (!kest_entry(runtime, "inner", &inner) ||
        !kest_call(runtime, inner, in, 1)) {
        kest_native_failed(runtime, "what it called did not end");
    }
}

// How often `through` has called a body that asks for no step and whose work is
// charged all the same.
static int rounds;

// `through` of the program, as the C of `kest emit --c` stands in for a body:
// it calls two that the machine runs, each in the frame above its own, and then
// another many times.
static bool through(KestRuntime *runtime, KestValue *frame, uint16_t *gave) {
    static const char *const called[] = {"work", "small", "first"};
    // The ledger is the first thing in a machine, for C like this.
    const KestLedger led = *(const KestLedger *)(const void *)runtime;
    int32_t mine = -1;
    bool went = kest_entry(runtime, "through", &mine);
    KestValue *base = frame + kest_frame_slots(runtime, mine);
    for (int i = 0; went && i < 62; i++) {
        int32_t which = -1;
        base[0] = frame[i < 2 ? 0 : 1];
        went = kest_entry(runtime, called[i < 2 ? i : 2], &which);
        if (went) {
            uint32_t at = (*led.many)++;
            led.calls[at] =
                (KestCall){.chunk = led.chunks[which], .base = base};
            went = kest_call_body(runtime, (uint32_t)which, base, 1, gave);
            *led.many = at;
            rounds += went && i >= 2;
        }
    }
    frame[0] = base[0];
    *gave = 1;
    return went;
}

// How one run ended: whether it gave its answer, whether `code` is in what was
// said, and what it says it took of what was there.
typedef struct {
    bool ran;
    bool said;
    uint64_t took;
} End;

static End ends(KestRuntime *runtime, int32_t entry, const char *code) {
    KestValue frame[2] = {{0}, {0}};
    Heard heard = {.code = code};
    // Each from the same heap, which says when it is full.
    (void)kest_collect(runtime);
    uint64_t had = kest_fuel_left(runtime);
    End end = {.ran = kest_call(runtime, entry, frame, 2)};
    end.took = had - kest_fuel_left(runtime);
    kest_report_to(runtime, listens, &heard, KEST_FORM_TEXT);
    end.said = heard.heard;
    return end;
}

// What is wrong with the steps that a run says it took, or NULL. `code` is what
// the program ends with, or nothing.
static const char *tells(KestRuntime *runtime, int32_t entry, const char *code,
                         uint64_t *took, uint64_t *gives) {
    bool well = code[0] == '\0';
    const char *expected = well ? "K0659" : code;
    const uint64_t plenty = (uint64_t)1 << 40;
    kest_fuel_set(runtime, plenty);
    rounds = 0;
    End first = ends(runtime, entry, expected);
    int all = rounds;
    *took = first.took;
    if (first.ran != well || first.said == well) {
        return "it does not end as it should";
    }
    // And again with what the first left, unless it was cancelled, which only
    // a new budget takes back.
    if (strcmp(code, "K0660") != 0) {
        End again = ends(runtime, entry, expected);
        if (again.ran != well || again.took != first.took) {
            return "a second run took another number of steps";
        }
    }
    // And stopped on the way, at the beginning of a body it calls.
    int32_t work = -1;
    uint32_t many = 0;
    uint8_t *into = kest_entry(runtime, "work", &work)
                        ? kest_code_of(runtime, work, &many)
                        : NULL;
    if (into == NULL || many == 0) {
        return "there is nothing to stop in";
    }
    kest_fuel_set(runtime, plenty);
    uint8_t was = into[0];
    into[0] = kest_break_byte();
    (void)ends(runtime, entry, expected);
    into[0] = was;
    KestValue frame[2] = {{0}, {0}};
    if (!kest_stopped(runtime, NULL) ||
        kest_resume(runtime, frame, 2) != well ||
        plenty - kest_fuel_left(runtime) != first.took) {
        return "stopped on the way, it took another number of steps";
    }
    // And with a budget that a door gives it, to a machine with one and to a
    // machine with none.
    uint64_t left[2] = {0, 0};
    for (int i = 0; i < 2; i++) {
        kest_fuel_set(runtime, i == 0 ? plenty : KEST_FUEL_UNLIMITED);
        *gives = plenty;
        (void)ends(runtime, entry, expected);
        left[i] = *gives == 0 ? kest_fuel_left(runtime) : 0;
    }
    *gives = 0;
    if (left[0] != left[1]) {
        return "what a door gave it is not what it had";
    }
    kest_fuel_set(runtime, first.took);
    End exact = ends(runtime, entry, expected);
    if (exact.ran != well || exact.said == well) {
        return "it ends otherwise with the steps that it took";
    }
    if (kest_fuel_left(runtime) != 0) {
        return "something is left of exactly the steps that it took";
    }
    kest_fuel_set(runtime, first.took + 1);
    (void)ends(runtime, entry, expected);
    if (kest_fuel_left(runtime) != 1) {
        return "what it did not take is not left";
    }
    kest_fuel_set(runtime, first.took - 1);
    End fewer = ends(runtime, entry, "K0659");
    if (kest_fuel_left(runtime) != 0) {
        return "something is left of fewer steps than it took";
    }
    // What is called again and again is given credit once.
    rounds = 0;
    kest_fuel_set(runtime, first.took / 2);
    (void)ends(runtime, entry, "K0659");
    if (all > 0 && rounds == all) {
        return "half of the steps did all of the work";
    }
    // The last thing a full heap asks for is done on credit.
    return fewer.said || strcmp(code, "K0617") == 0
               ? NULL
               : "it ends with fewer steps than it took";
}

// The first line of the program is a comment that says the code it ends with.
static int told(const char *path) {
    char line[64] = "";
    FILE *file = fopen(path, "r");
    if (file == NULL || fgets(line, sizeof line, file) == NULL) {
        line[0] = '\0';
    }
    if (file != NULL) {
        fclose(file);
    }
    line[strcspn(line, "\r\n")] = '\0';
    const char *code = strncmp(line, "// ", 3) == 0 ? line + 3 : "";
    KestBuild *build = kest_build(
        path, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *runtime = NULL;
    const KestLimits limits = {.size = sizeof limits, .heap_bytes = 1 << 20};
    uint64_t gives = 0;
    if (build != NULL && host != NULL &&
        kest_host_bind(host, "Ends.fails", fails, NULL) &&
        kest_host_bind(host, "Ends.stops", stops, NULL) &&
        kest_host_bind(host, "Ends.calls", calls, &gives)) {
        runtime =
            kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
        if (runtime == NULL) {
            kest_build_report(build, stderr, KEST_FORM_TEXT);
        }
    }
    int32_t entry = -1;
    uint64_t took = 0;
    const char *wrong = "it does not start";
    int32_t compiled = -1;
    if (runtime != NULL && kest_entry(runtime, "through", &compiled) &&
        kest_native_at(runtime, KEST_NATIVE_SHAPES, (uint32_t)compiled,
                       kest_entry_name(runtime, compiled), through) &&
        kest_entry(runtime, KEST_MAIN, &entry)) {
        wrong = tells(runtime, entry, code, &took, &gives);
    }
    if (wrong != NULL) {
        fprintf(stderr, "after %llu steps: %s\n", (unsigned long long)took,
                wrong);
        if (runtime != NULL) {
            kest_report(runtime, stderr, KEST_FORM_TEXT);
        }
    } else {
        fprintf(stderr, "steps %llu\n", (unsigned long long)took);
    }
    kest_runtime_free(runtime);
    kest_host_free(host);
    kest_build_free(build);
    return wrong == NULL ? 0 : 1;
}

// What a host asks a machine by name, and how long each takes at the least, in
// nanoseconds: a lend, a lend of a type with an enum in it, one of a type that
// is not there, a function, one compiled for a type, one that is not there.
static int names(const char *path) {
    static const char *const asked[] = {"Row",  "Cased", "Absent",
                                        "goes", "kept",  "absent"};
    static long long block[8];
    KestBuild *build = kest_build(
        path, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
    KestRuntime *runtime =
        build == NULL ? NULL : kest_start(build, NULL, KEST_START_OPTIONS(0));
    bool well = runtime != NULL;
    for (size_t i = 0; well && i < sizeof asked / sizeof *asked; i++) {
        const KestLayout *layout = NULL;
        bool there = asked[i][0] != 'A' && asked[i][0] != 'a';
        bool lends = i < 3;
        if (lends) {
            (void)kest_build_layout(build, asked[i], &layout);
        }
        double least = 0;
        for (int round = 0; well && round < 8; round++) {
            clock_t from = clock();
            for (int turn = 0; well && turn < 500; turn++) {
                int32_t entry = -1;
                if (!lends) {
                    well = kest_entry(runtime, asked[i], &entry) == there;
                    continue;
                }
                KestValue lent = kest_borrow(runtime, block, 1, asked[i],
                                             layout == NULL ? 4 : layout->size);
                well = (lent.object != NULL) == there;
                if (lent.object != NULL) {
                    well = kest_lend_ends(runtime, lent);
                }
            }
            double took = (double)(clock() - from) / CLOCKS_PER_SEC / 500 * 1e9;
            least = round == 0 || took < least ? took : least;
            kest_report_to(runtime, NULL, NULL, KEST_FORM_TEXT);
        }
        if (well) {
            fprintf(stderr, "%s %.0f\n", asked[i], least);
        } else {
            fprintf(stderr, "`%s` is answered wrongly\n", asked[i]);
        }
    }
    kest_runtime_free(runtime);
    kest_build_free(build);
    return well ? 0 : 1;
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
        bool halting = strcmp(line, "halted") == 0;
        bool placing = strcmp(line, "places") == 0;
        bool telling = strcmp(line, "tells") == 0;
        bool naming = strcmp(line, "names") == 0;
        if (kept || small || halting || placing || telling || naming ||
            strcmp(line, "-") == 0) {
            unsetenv("KEST_LESS");
        } else {
            setenv("KEST_LESS", line, 1);
        }
        int answer = halting   ? halted_at_each(path)
                     : placing ? places(path)
                     : telling ? told(path)
                     : naming  ? names(path)
                               : answered(path, kept, plain, small);
        fprintf(stderr, "judged %d\n", answer);
        fflush(stderr);
    }
    return 0;
}
