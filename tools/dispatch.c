/* The machine hands over from one instruction to the next in the way the
 * compiler that built it allows. Where that is a table of label addresses and
 * the build takes the `switch` instead, every program answers the same and runs
 * up to twice as long, so nothing else would say so. What is expected comes
 * from the build system, which knows the compiler by its name, and not from
 * what the compiler defines. */

#include <stdio.h>
#include <string.h>

#include "vm.h"

int main(int argc, char **argv) {
    const char *takes = KEST_THREADED ? "table" : "switch";
    printf("dispatch: %s\n", takes);
    if (argc != 2 || strcmp(argv[1], takes) != 0) {
        fprintf(stderr, "dispatch: this compiler has to give the %s\n",
                argc == 2 ? argv[1] : "word that was not handed over");
        return 1;
    }
    return 0;
}
