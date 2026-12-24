// Bytes no compiler wrote, one step from bytes it did: a program that compiles
// and runs, with one number in one instruction changed for another, or two.
// The verifier is asked about it, and what it takes is run by the checking
// machine under the sanitisers, where every piece of text, array and constant
// ends at its own last byte. So a report from them is a body the verifier
// should have refused. The verifier here also asks itself, after each step,
// whether what it says of tags and texts hangs together, and stops where it
// does not.
//
// `tools/fuzz.c`'s `chunks` does the same to ten examples. Here the programs
// are the ones in the directory `KEST_FORGE` names, which is where every
// program of this tree goes and the ones `tools/values.py` writes, whose
// numbers are large, so that one read as an address or a length is read far
// from anything.
//
// An input is which program, which body, which instruction, which of its
// numbers and what to make of it, so an input says the same thing wherever the
// directory holds the same files. `KEST_FORGE_SAY=1` says what that was.
#include <dirent.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

#include "build.h"
#include "mem.h"
#include "value.h"
#include "verify.h"

#define MOST_PROGRAMS 4096
// Every input proves the whole module and runs it, so a program is one to
// change where both are short: a long one is so many short ones not tried.
#define MOST_CODE 6000u
#define MOST_STEPS 20000

typedef struct {
    KestBuild *build;
    char *path;
    // The bodies of the program's own, by number: the library's are in every
    // one of them.
    uint32_t *own;
    uint32_t own_count;
} Program;

static Program programs[MOST_PROGRAMS];
static uint32_t program_count;
static KestHost *host;

static void written_nowhere(KestValue *frame, KestRuntime *runtime,
                            void *context) {
    (void)frame;
    (void)runtime;
    (void)context;
}

// Whether a program is one to change: it starts with no door but `Io.write`,
// and has something to enter.
static bool runs(KestBuild *build) {
    KestLimits bounded = {sizeof(KestLimits), 4096, 64, 4 * 1024 * 1024,
                          MOST_STEPS};
    KestRuntime *runtime =
        kest_start(build, host, KEST_START_OPTIONS(.limits = &bounded));
    if (runtime == NULL) {
        return false;
    }
    int32_t entry = -1;
    kest_entry(runtime, "main", &entry);
    if (entry >= 0) {
        KestValue frame[16];
        memset(frame, 0, sizeof frame);
        kest_call(runtime, entry, frame, sizeof frame / sizeof frame[0]);
    }
    kest_runtime_free(runtime);
    return entry >= 0;
}

static int by_name(const void *a, const void *b) {
    return strcmp(*(char *const *)a, *(char *const *)b);
}

static void take(const char *path) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = "lib/"));
    if (build == NULL) {
        return;
    }
    KestModule *module = &build->module;
    uint32_t code = 0;
    for (uint32_t i = 0; i < module->count; i++) {
        code += module->functions[i]->code_count;
    }
    if (code > MOST_CODE) {
        kest_build_free(build);
        return;
    }
    Program *program = &programs[program_count];
    program->own = malloc(sizeof(uint32_t) * (module->count + 1));
    program->path = malloc(strlen(path) + 1);
    if (program->own == NULL || program->path == NULL || !runs(build)) {
        free(program->own);
        free(program->path);
        kest_build_free(build);
        return;
    }
    strcpy(program->path, path);
    program->own_count = 0;
    for (uint32_t i = 0; i < module->count; i++) {
        if (strncmp(module->functions[i]->name, "std.", 4) != 0) {
            program->own[program->own_count++] = i;
        }
    }
    program->build = build;
    program_count += program->own_count > 0;
}

int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc;
    (void)argv;
    const char *from = getenv("KEST_FORGE");
    DIR *directory = from == NULL ? NULL : opendir(from);
    host = kest_host_new();
    if (directory == NULL || host == NULL ||
        !kest_host_bind(host, "Io.write", written_nowhere, NULL)) {
        fprintf(stderr, "fuzz-forge: KEST_FORGE names no directory\n");
        exit(1);
    }
    static char *names[MOST_PROGRAMS];
    size_t count = 0;
    for (struct dirent *one = readdir(directory);
         one != NULL && count < MOST_PROGRAMS; one = readdir(directory)) {
        size_t length = strlen(one->d_name);
        if (length < 5 || strcmp(one->d_name + length - 5, ".kest") != 0) {
            continue;
        }
        size_t room = strlen(from) + length + 2;
        names[count] = malloc(room);
        if (names[count] != NULL) {
            snprintf(names[count++], room, "%s/%s", from, one->d_name);
        }
    }
    closedir(directory);
    // In one order everywhere: an input names a program by its place.
    qsort(names, count, sizeof names[0], by_name);
    for (size_t i = 0; i < count; i++) {
        take(names[i]);
        free(names[i]);
    }
    if (program_count == 0) {
        fprintf(stderr, "fuzz-forge: `%s` holds no program that runs\n", from);
        exit(1);
    }
    printf("fuzz-forge: %u programs\n", program_count);
    return 0;
}

// Two bytes of the input, or nought past its end.
static uint32_t next(const uint8_t **data, size_t *size) {
    if (*size < 2) {
        *size = 0;
        return 0;
    }
    uint32_t both = (uint32_t)(*data)[0] | (uint32_t)(*data)[1] << 8;
    *data += 2;
    *size -= 2;
    return both;
}

// Whether an instruction moves slots of the frame, or writes them: what a
// changed number can put over a tag, or take a tag away from.
static bool moves(uint8_t op) {
    static const uint8_t MOVING[] = {
        KEST_OP_STORE, KEST_OP_STOREN, KEST_OP_STORE_K,     KEST_OP_MOVE,
        KEST_OP_LOAD,  KEST_OP_LOADN,  KEST_OP_LOAD2,       KEST_OP_LOADK,
        KEST_OP_FIELD, KEST_OP_ROTATE, KEST_OP_STORE_SLOTS, KEST_OP_LOAD_SLOTS,
    };
    for (size_t i = 0; i < sizeof MOVING; i++) {
        if (MOVING[i] == op) {
            return true;
        }
    }
    return false;
}

// The place of one instruction of a body: of those that move where there are
// any and `moving` asks for one.
static uint32_t chosen(const KestChunk *chunk, uint32_t which, bool moving) {
    for (;;) {
        uint32_t many = 0;
        for (uint32_t at = 0; at < chunk->code_count;
             at += kest_op_wide(chunk->code[at])) {
            many += !moving || moves(chunk->code[at]);
        }
        if (many == 0) {
            moving = false;
            continue;
        }
        which %= many;
        for (uint32_t at = 0;; at += kest_op_wide(chunk->code[at])) {
            if ((!moving || moves(chunk->code[at])) && which-- == 0) {
                return at;
            }
        }
    }
}

static uint32_t number_of(const KestChunk *chunk, uint32_t at, uint32_t k) {
    return (uint32_t)chunk->code[at + 1 + 2 * k] |
           (uint32_t)chunk->code[at + 2 + 2 * k] << 8;
}

static void number_is(KestChunk *chunk, uint32_t at, uint32_t k, uint32_t is) {
    chunk->code[at + 1 + 2 * k] = (uint8_t)is;
    chunk->code[at + 2 + 2 * k] = (uint8_t)(is >> 8);
}

// Cuts a value that is loaded and stored whole: both move fewer slots of it,
// from its front or from further in, so that the rest of what it lands on is
// still another's. Answers whether there was one to cut.
static bool cut(KestChunk *chunk, uint32_t which, uint32_t value) {
    for (uint32_t pass = 0, many = 0; pass < 2; pass++) {
        if (pass == 1 && many == 0) {
            return false;
        }
        uint32_t left = pass == 1 ? which % many : 0;
        for (uint32_t at = 0; at < chunk->code_count;
             at += kest_op_wide(chunk->code[at])) {
            uint32_t then = at + kest_op_wide(chunk->code[at]);
            if (chunk->code[at] != KEST_OP_LOADN || then >= chunk->code_count ||
                chunk->code[then] != KEST_OP_STOREN ||
                number_of(chunk, at, 1) != number_of(chunk, then, 1) ||
                number_of(chunk, at, 1) < 2) {
                continue;
            }
            if (pass == 0) {
                many++;
                continue;
            }
            if (left-- > 0) {
                continue;
            }
            uint32_t count = number_of(chunk, at, 1);
            uint32_t skips = value / 8 % 3 % count;
            uint32_t moved = 1 + value % 8 % (count - skips);
            number_is(chunk, at, 0, number_of(chunk, at, 0) + skips);
            number_is(chunk, then, 0, number_of(chunk, then, 0) + skips);
            number_is(chunk, at, 1, moved);
            number_is(chunk, then, 1, moved);
            if (getenv("KEST_FORGE_SAY") != NULL) {
                printf("`load.n` at %u in `%s`: now `cut`, number %u is %u\n",
                       at, chunk->name, skips, moved);
                fflush(stdout);
            }
            return true;
        }
    }
    return false;
}

// Changes what a body says it makes somewhere: as what, most often as a struct
// or as something else as wide, or where. Answers whether it says anything.
static bool claims(const KestModule *module, KestChunk *chunk, uint32_t which,
                   uint32_t how, uint32_t value) {
    if (chunk->made_count == 0) {
        return false;
    }
    KestMadeCase *one = &chunk->made[which % chunk->made_count];
    uint32_t many = module->layout_count;
    if (how % 8 == 7) {
        one->at = chosen(chunk, value, false);
    } else if (how % 8 == 6) {
        one->layout = (uint16_t)(value % many);
    } else {
        uint32_t was = one->layout;
        for (uint32_t i = 0; i < many; i++) {
            uint32_t now = (value + i) % many;
            const KestType *type = module->layout_types[now];
            if (now != was && type != NULL &&
                module->layouts[now].slots == module->layouts[was].slots &&
                (how % 8 > 3 || type->tag == KEST_T_STRUCT)) {
                one->layout = (uint16_t)now;
                break;
            }
        }
    }
    if (getenv("KEST_FORGE_SAY") != NULL) {
        printf("claim at %u in `%s`: now `made`, layout %u\n", one->at,
               chunk->name, one->layout);
        fflush(stdout);
    }
    return true;
}

// Changes one number of one instruction, or the instruction for one as wide,
// or cuts a value that is moved.
// Three of four times it is an instruction that moves slots, and its number
// is made a slot of the frame or one or two off what it was.
static void change(const KestModule *module, KestChunk *chunk,
                   const uint8_t **data, size_t *size) {
    uint32_t which = next(data, size);
    uint32_t how = next(data, size);
    uint32_t value = next(data, size);
    bool aimed = how % 4 != 0;
    how /= 4;
    if (aimed && how % 8 == 7 && cut(chunk, which, value)) {
        return;
    }
    if (aimed && how % 8 > 4 && claims(module, chunk, which, how / 8, value)) {
        return;
    }
    uint32_t at = chosen(chunk, which, aimed);
    uint32_t numbers = (kest_op_wide(chunk->code[at]) - 1u) / 2u;
    uint32_t was_op = chunk->code[at];
    uint32_t number = numbers == 0 ? 0 : how / 8 % numbers;
    if (numbers == 0 || (!aimed && how % 8 == 0)) {
        uint8_t op = (uint8_t)(value % KEST_OP_COUNT);
        if (kest_op_wide(op) == kest_op_wide(chunk->code[at])) {
            chunk->code[at] = op;
        }
    } else {
        uint8_t *bytes = chunk->code + at + 1 + 2 * number;
        uint32_t was = (uint32_t)bytes[0] | (uint32_t)bytes[1] << 8;
        uint32_t is = how % 8 < 4            ? value % (chunk->slot_count + 1u)
                      : aimed || how % 8 < 7 ? was + value % 5 - 2
                                             : value;
        bytes[0] = (uint8_t)is;
        bytes[1] = (uint8_t)(is >> 8);
        value = is & 0xFFFF;
    }
    if (getenv("KEST_FORGE_SAY") != NULL) {
        printf("`%s` at %u in `%s`: now `%s`, number %u is %u\n",
               kest_op_name((uint8_t)was_op), at, chunk->name,
               kest_op_name(chunk->code[at]), number, value);
        fflush(stdout);
    }
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size < 10) {
        return 0;
    }
    Program *program = &programs[next(&data, &size) % program_count];
    KestModule *module = &program->build->module;
    KestChunk *chunk =
        module
            ->functions[program->own[next(&data, &size) % program->own_count]];
    uint8_t *kept = malloc(chunk->code_count);
    KestArena *scratch = kest_arena_new();
    if (kept == NULL || scratch == NULL) {
        abort();
    }
    memcpy(kept, chunk->code, chunk->code_count);
    size_t said_bytes = sizeof(KestMadeCase) * chunk->made_count;
    KestMadeCase *said_made = malloc(said_bytes + 1);
    if (said_made == NULL) {
        abort();
    }
    memcpy(said_made, chunk->made_count == 0 ? (void *)kept : chunk->made,
           chunk->made_count == 0 ? 0 : said_bytes);
    if (getenv("KEST_FORGE_SAY") != NULL) {
        printf("%s: ", program->path);
    }
    change(module, chunk, &data, &size);
    if (size >= 6) {
        change(module, chunk, &data, &size);
    }
    KestDiags said;
    kest_diags_init(&said, scratch);
    if (kest_module_prove(module, scratch, &said)) {
        runs(program->build);
    }
    memcpy(chunk->code, kept, chunk->code_count);
    if (chunk->made_count > 0) {
        memcpy(chunk->made, said_made, said_bytes);
    }
    free(said_made);
    free(kept);
    kest_arena_free(scratch);
    return 0;
}
