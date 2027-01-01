/* The first slots of a machine's stack and the loops of its program do not lie
 * the same way into a page. A processor that meets such a pair takes a read of
 * the code for one of the slot just written, and the loop ran a quarter slower;
 * see `kest_module_apart`. Where code lies follows from how long the program's
 * text is, so one program is built behind comments of 64 lengths, which go once
 * round a page, and a door it calls says where the stack is. */

#include <stdio.h>
#include <string.h>

#include "build.h"
#include "value.h"

#define PART (KEST_PAGE / KEST_PAGE_PARTS)

static const char PROGRAM[] = "\nmodule apart\n\n"
                              "extern fn Host.here()\n\n"
                              "fn main() -> i32 {\n"
                              "    Host.here()\n"
                              "    let sum = 0\n"
                              "    for i in 0..10 {\n"
                              "        for k in 0..10 {\n"
                              "            sum += i * k % 7\n"
                              "        }\n"
                              "    }\n"
                              "    return sum\n"
                              "}\n";

static void here(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    *(const KestValue **)context = frame;
}

int main(void) {
    static char text[KEST_PAGE + sizeof PROGRAM];
    int wrong = 0;
    int held = 0;
    for (uint32_t before = PART; before <= KEST_PAGE; before += PART) {
        memset(text, '/', before);
        memcpy(text + before, PROGRAM, sizeof PROGRAM);
        const KestFile file = {"apart.kest", text, before + sizeof PROGRAM - 1};
        const KestValue *stack = NULL;
        KestHost *host = kest_host_new();
        KestBuild *build = kest_build_from(
            &file, 1, KEST_BUILD_OPTIONS(.library = "lib/", .errors = stderr));
        KestRuntime *runtime = NULL;
        int32_t entry = -1;
        KestValue frame[2] = {{0}};
        if (host != NULL && build != NULL &&
            kest_host_bind(host, "Host.here", here, &stack)) {
            runtime = kest_start(build, host, NULL);
        }
        if (runtime == NULL || !kest_entry(runtime, "main", &entry) ||
            !kest_call(runtime, entry, frame, 2) || stack == NULL) {
            fprintf(stderr, "apart: the program did not run\n");
            return 1;
        }
        int met = 0;
        for (uint32_t part = 0; part < KEST_PAGE_PARTS; part++) {
            held += build->module.loops_in[part] != 0;
        }
        for (uint32_t k = 0; k < 4; k++) {
            met +=
                build->module
                    .loops_in[((uintptr_t)stack / PART + k) % KEST_PAGE_PARTS];
        }
        if (met != 0) {
            fprintf(stderr,
                    "apart: behind %u bytes the loop lies where the stack "
                    "does in its page\n",
                    before);
            wrong++;
        }
        kest_runtime_free(runtime);
        kest_build_free(build);
        kest_host_free(host);
    }
    /* One length after another and no loop written down is a map of nothing. */
    if (held < (int)KEST_PAGE_PARTS) {
        fprintf(stderr, "apart: the loops were written down %d times\n", held);
        wrong++;
    }
    printf("64 places in a page, %d where stack and loop meet\n", wrong);
    return wrong == 0 ? 0 : 1;
}
