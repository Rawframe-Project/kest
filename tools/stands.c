/* A type that holds itself is found, however it came to. The checker refuses
 * one as it measures it, so a program cannot hand one to the question behind
 * that, which is `kest_types_stand`. Here a program is checked, one of its
 * types is made to hold another that holds it, and the question is asked. */

#include <stdio.h>
#include <string.h>

#include "build.h"
#include "types.h"

static const char WRITTEN[] = "module stands\n\n"
                              "struct Field {\n    at: Last\n}\n\n"
                              "enum Case {\n    None\n    Some(Last)\n}\n\n"
                              "struct Run {\n    at: [Last; 2]\n}\n\n"
                              "struct Maybe {\n    at: Last?\n}\n\n"
                              "struct Last {\n    n: i32\n}\n";

static KestType *named(KestBuild *build, const char *name) {
    return kest_find_type(build->program, name, strlen(name));
}

// Whether the type of that name is found out when `Last` holds it, and holds
// nothing afterwards.
// With `through`, it is what `name` holds that is put into `Last`, a run or an
// optional, and `Last` says it stands after that: then the run or the optional
// is what does not stand, and it has no name.
static bool found_out(const char *name, bool through) {
    char path[] = "stands.kest";
    char *paths[] = {path};
    KestFile over = {path, WRITTEN, sizeof WRITTEN - 1};
    KestBuild *build = kest_build_open_over("lib/", paths, 1, &over, 1);
    bool right = false;
    if (build == NULL || !kest_build_check(build)) {
        fprintf(stderr, "stands: the program itself is refused\n");
    } else if (!kest_types_stand(build->program)) {
        fprintf(stderr, "stands: refused before anything held itself\n");
    } else {
        KestType *holds = named(build, name);
        KestType *last = named(build, "stands.Last");
        if (through) {
            holds = holds->members[0].type;
            last->deep = (uint8_t)(holds->deep + 1);
        }
        last->members[0].type = holds;
        bool stood = kest_types_stand(build->program);
        const KestType *refused = through ? holds : last;
        right = !stood && refused->refused &&
                (through || last->members[0].type != holds) &&
                build->diags.error_count > 0;
        if (!right) {
            fprintf(stderr, "stands: `%s` holds itself%s and nothing says so\n",
                    name, through ? " through what has no name" : "");
        }
    }
    kest_build_free(build);
    return right;
}

int main(void) {
    static const char *const NAMES[] = {"stands.Field", "stands.Case",
                                        "stands.Run", "stands.Maybe"};
    int wrong = 0;
    for (size_t i = 0; i < sizeof NAMES / sizeof NAMES[0]; i++) {
        wrong += found_out(NAMES[i], false) ? 0 : 1;
    }
    wrong += found_out("stands.Run", true) ? 0 : 1;
    wrong += found_out("stands.Maybe", true) ? 0 : 1;
    printf("6 types that hold themselves, %d not found\n", wrong);
    return wrong == 0 ? 0 : 1;
}
