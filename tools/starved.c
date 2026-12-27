/* A host that builds one program under many ceilings, each of which may end
   the build anywhere, for `tools/starved.py`:
 *
 *     starved FILE work|room COUNT SECONDS SEED
 *
 * A build has to be refused with something said, or be the one there is
 * without a ceiling. What may be said against the program is what is said
 * without a ceiling, and that the work or the room ran out: of one that builds,
 * that alone. And a mistake that is said under one ceiling is said under every
 * higher one, which gets at least as far. The ceiling it is under is written
 * to the standard error stream first, so that the last one there is where a
 * build that ends the process was.
 *
 * After SECONDS of the processor no other build is begun: a program that is
 * slow to build is under fewer ceilings on a slow machine, and what does not
 * end is one build. What it prints is how many ceilings the program was under
 * and the seconds the longest build took.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "kest.h"

// What is said of a build, a piece at a time: how much, and the codes of the
// mistakes in it that are not a ceiling's, each once. `error[` and the five
// letters of a code may come in two pieces, so the last eleven are kept.
#define MOST_CODES 64
typedef struct {
    size_t length;
    char last[11];
    uint32_t count;
    char codes[MOST_CODES][6];
} Said;

static bool says(const Said *said, const char *code) {
    for (uint32_t i = 0; i < said->count; i++) {
        if (memcmp(said->codes[i], code, 5) == 0) {
            return true;
        }
    }
    return false;
}

static void hear(void *own, const char *bytes, size_t length) {
    // No memory left, no room to begin in, and no work left.
    static const char *const CEILINGS[] = {"K0639", "K0658", "K0666"};
    Said *said = own;
    said->length += length;
    for (size_t i = 0; i < length; i++) {
        memmove(said->last, said->last + 1, sizeof said->last - 1);
        said->last[sizeof said->last - 1] = bytes[i];
        if (memcmp(said->last, "error[", 6) != 0) {
            continue;
        }
        bool ceiling = false;
        for (size_t c = 0; c < sizeof CEILINGS / sizeof CEILINGS[0]; c++) {
            ceiling = ceiling || memcmp(said->last + 6, CEILINGS[c], 5) == 0;
        }
        if (!ceiling && said->count < MOST_CODES &&
            !says(said, said->last + 6)) {
            memcpy(said->codes[said->count++], said->last + 6, 5);
        }
    }
}

static KestBuild *build_under(const char *path, uint64_t work, size_t room,
                              Said *said, clock_t *longest) {
    memset(said, 0, sizeof *said);
    clock_t before = clock();
    KestBuild *build =
        kest_build(path, KEST_BUILD_OPTIONS(.work = work, .room = room,
                                            .write = hear, .own = said));
    clock_t took = clock() - before;
    *longest = took > *longest ? took : *longest;
    return build;
}

// The next number of a sequence that one seed begins, below `below`.
static uint64_t drawn(uint64_t *state, uint64_t below) {
    *state ^= *state << 13;
    *state ^= *state >> 7;
    *state ^= *state << 17;
    return *state % below;
}

// Whether the process has had its seconds.
static bool over(unsigned long seconds) {
    return (double)clock() / CLOCKS_PER_SEC >= (double)seconds;
}

// The least memory the program builds in, as near as the seconds allow, or
// where to begin for one that is refused.
static uint64_t least_room(const char *path, bool builds, unsigned long seconds,
                           clock_t *longest) {
    if (!builds) {
        return 400000;
    }
    Said said;
    uint64_t under = 1000;
    uint64_t enough = 64u << 20;
    while (enough - under > 256 && !over(seconds)) {
        uint64_t middle = (under + enough) / 2;
        KestBuild *build = build_under(path, 0, (size_t)middle, &said, longest);
        if (build != NULL) {
            enough = middle;
        } else {
            under = middle;
        }
        kest_build_free(build);
    }
    return enough;
}

int main(int argc, char **argv) {
    if (argc != 6) {
        fprintf(stderr, "usage: starved FILE work|room COUNT SECONDS SEED\n");
        return 2;
    }
    const char *path = argv[1];
    bool rooms = strcmp(argv[2], "room") == 0;
    unsigned long count = strtoul(argv[3], NULL, 10);
    unsigned long seconds = strtoul(argv[4], NULL, 10);
    uint64_t state = strtoull(argv[5], NULL, 10) * 2 + 1;
    Said said;
    clock_t longest = 0;
    Said alone;
    KestBuild *whole = build_under(path, 0, 0, &alone, &longest);
    // The least ceiling so far that a mistake was said under, and the most
    // that none was.
    uint64_t least_said = UINT64_MAX;
    uint64_t most_unsaid = 0;
    uint64_t took = whole == NULL ? 0 : kest_build_work(whole);
    bool builds = whole != NULL;
    kest_build_free(whole);
    // Past what a program that is refused takes too, which nothing says.
    uint64_t most = rooms    ? least_room(path, builds, seconds, &longest)
                    : builds ? took
                             : 200000;
    unsigned long tried = 0;
    for (; tried < count && (tried == 0 || !over(seconds)); tried++) {
        uint64_t under = 1 + drawn(&state, most);
        fprintf(stderr, "%s %llu\n", argv[2], (unsigned long long)under);
        KestBuild *build =
            build_under(path, rooms ? 0 : under, rooms ? (size_t)under : 0,
                        &said, &longest);
        for (uint32_t c = 0; build == NULL && c < said.count; c++) {
            if (!says(&alone, said.codes[c])) {
                fprintf(stderr, "refused for a mistake it has not: %s\n",
                        said.codes[c]);
                return 1;
            }
        }
        if (said.count > 0 && under < least_said) {
            least_said = under;
        }
        if (said.count == 0 && under > most_unsaid) {
            most_unsaid = under;
        }
        if (most_unsaid > least_said) {
            fprintf(stderr,
                    "refused without its mistake, which %llu is enough for\n",
                    (unsigned long long)least_said);
            return 1;
        }
        if (build == NULL ? said.length == 0 : kest_build_work(build) != took) {
            fprintf(stderr, "%s\n",
                    build == NULL ? "refused without a word"
                                  : "built, and not the whole program");
            return 1;
        }
        if (build != NULL) {
            // Where the machine lays out what the build holds.
            kest_runtime_free(kest_start(build, NULL, NULL));
            kest_build_free(build);
        }
    }
    printf("%lu %.3f\n", tried, (double)longest / CLOCKS_PER_SEC);
    return 0;
}
