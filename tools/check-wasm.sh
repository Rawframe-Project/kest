#!/bin/sh
# The library and the command line built as WebAssembly, and every example run
# by it for the same words and the same status the machine built for this one
# answers. A fault in the machine built this way stays inside WebAssembly's own
# memory, which is what a host that runs it inside a WebAssembly runtime gets
# for what it costs; what is held here is that it is the same
# language there.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac
scratch=$(mktemp -d)
# And a day `examples/settlement.kest` left at the root of the machine, which a
# build that forgets where it was run writes as whoever may write there: this
# run's to take away, and only if this run put it there.
at_the_root=false
[ -e /kest-settlement-day.txt ] && at_the_root=true
trap 'rm -rf "$scratch"; [ "$at_the_root" = false ] && rm -f /kest-settlement-day.txt' EXIT
cd "$(dirname "$0")/.." || exit 1
here=$(pwd)

if [ ! -x $build_dir/kest ]; then
    echo "wasm: the compiler is not built"
    exit 1
fi
# What makes one: clang for the target, a WebAssembly linker, the C library
# WebAssembly's system interface has, and Node to run it. Each missing one is
# said, because a gate that passes for having found nothing to build has
# built nothing.
linker=$(command -v wasm-ld 2>/dev/null ||
         ls /usr/bin/wasm-ld-* 2>/dev/null | sort -V | tail -1)
if [ -z "$linker" ] || ! command -v clang >/dev/null 2>&1 ||
        ! command -v node >/dev/null 2>&1; then
    echo "wasm: clang, a WebAssembly linker and node are what this builds" \
         "and runs with, and one of them is not here"
    # Skipped rather than failed on a machine that was never given them, which
    # is a Mac or anybody's own: ctest reads 77 as skipped. A CI cell that
    # asks for this has them installed, so there it is a failure still.
    if [ -z "${CI:-}" ]; then
        exit 77
    fi
    exit 1
fi
mkdir -p "$scratch"/objects
for source in src/*.c; do
    if ! clang --target=wasm32-wasi -std=c11 -O2 -Wall -Wextra -Wshadow \
            -Werror -Iinclude -DKEST_LIB_DIR='"/lib/kest/"' \
            -c -o "$scratch/objects/$(basename "$source" .c).o" "$source" \
            2>"$scratch"/why; then
        echo "wasm: \`$source\` does not compile for WebAssembly:"
        sed 's/^/    /' "$scratch"/why | head -4
        exit 1
    fi
done
if ! clang --target=wasm32-wasi -O2 -fuse-ld="$linker" \
        -Wl,-z,stack-size=1048576 -Wl,--stack-first \
        -o "$scratch"/kest.wasm "$scratch"/objects/*.o -lm \
        2>"$scratch"/why; then
    echo "wasm: the command line does not link for WebAssembly:"
    sed 's/^/    /' "$scratch"/why | head -4
    exit 1
fi

failed=0
same=0
# A machine of as many frames or slots as a 32-bit number can say is refused in
# words: what is asked for beyond that goes round here, where a size has 32 bits.
cat >"$scratch"/top.c <<'HOST'
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "kest.h"

int main(void) {
    const char *text = "fn main() -> i32 {\n    return 0\n}\n";
    KestFile file = {.path = "top.kest", .text = text, .length = strlen(text)};
    KestBuild *build = kest_build_from(&file, 1, NULL);
    for (uint32_t which = 0; which < 3; which++) {
        KestLimits limits = {.size = sizeof limits,
                             .stack_slots = which < 2 ? UINT32_MAX - which : 16,
                             .call_depth = which < 2 ? 4 : UINT32_MAX};
        KestStartOptions options = kest_start_options();
        options.limits = &limits;
        if (kest_start(build, NULL, &options) != NULL) {
            puts("started");
        }
    }
    kest_build_report(build, stdout, KEST_FORM_TEXT);
    return 0;
}
HOST
rm -f "$scratch"/objects/main.o
if ! clang --target=wasm32-wasi -std=c11 -O2 -Iinclude -fuse-ld="$linker" \
        -o "$scratch"/top.wasm "$scratch"/top.c "$scratch"/objects/*.o -lm \
        2>"$scratch"/why ||
        ! node tools/wasi-run.mjs "$scratch"/top.wasm >"$scratch"/why 2>&1 ||
        [ "$(grep -c K0638 "$scratch"/why)" -ne 3 ] ||
        grep -q started "$scratch"/why; then
    echo "wasm: a machine of more than there can be was not refused:"
    sed 's/^/    /' "$scratch"/why | head -4
    failed=1
fi

# A program that writes a file where it was run from, which a module there
# does from `/` unless it is told otherwise: here that was the root of the
# machine, written as whoever ran it and refused where that is nobody's to
# write, so the one run that could tell the two apart is the file being where
# it was run.
rm -f kest-settlement-day.txt
KEST_LIB="$here"/lib/ node tools/wasi-run.mjs "$scratch"/kest.wasm run \
    examples/settlement.kest >/dev/null 2>&1 </dev/null
if [ ! -f kest-settlement-day.txt ]; then
    echo "wasm: \`examples/settlement.kest\` wrote its day somewhere other than" \
         "where it was run"
    failed=1
fi
rm -f kest-settlement-day.txt
# Each run in a room of this check's own: a program that writes a file where it
# was run writes it there, and two checks running the colony in the tree at
# once read each other's day half written -- `status 12` from the one here and
# nought from the page, which has no disk to share.
mkdir -p "$scratch"/runs
for program in examples/*.kest; do
    grep -q '^fn main(' "$program" || continue
    native=$(cd "$scratch"/runs && KEST_LIB="$here"/lib/ $build_dir/kest run \
                 "$here/$program" 2>/dev/null </dev/null; echo "status $?")
    inside=$(cd "$scratch"/runs && KEST_LIB="$here"/lib/ node \
                 "$here"/tools/wasi-run.mjs "$scratch"/kest.wasm run \
                 "$here/$program" 2>/dev/null </dev/null; echo "status $?")
    if [ "$native" != "$inside" ]; then
        echo "wasm: \`$program\` answered" \
             "\`$(printf '%s' "$inside" | tail -1)\` as WebAssembly and" \
             "\`$(printf '%s' "$native" | tail -1)\` here"
        failed=1
    else
        same=$((same + 1))
    fi
done
if [ $same -eq 0 ]; then
    echo "wasm: no example was run both ways"
    failed=1
fi
# A size is thirty-two bits here. Each of these asks for some bytes more than
# four thousand million, an array and a store by their room, and a joined text
# and a value written as one by holding four million and some bytes a thousand
# and twenty-four times over: what comes back is a refusal, and never room for
# the few bytes the sum wraps round to.
pieces=$(awk 'BEGIN { for (i = 0; i < 1024; i++) printf "{a}" }')
run=$(awk 'BEGIN { for (i = 0; i < 1024; i++) printf "%sa", i ? ", " : "" }')
for what in array store text value; do
    case $what in
    array) code=K0605
        body="    let xs: [Cell] = array()\n    room(xs, 67108865)\n" ;;
    store) code=K0605
        body="    let xs: store<Cell> = store()\n    room(xs, 67108865)\n" ;;
    text) code=K0630
        body="    let a = text(array(4194305, u8(65)))\n    let b = \"$pieces\"\n"
        body="$body    if len(b) < 0 {\n        return 1\n    }\n" ;;
    value) code=K0630
        body="    let a = text(array(4194305, u8(65)))\n    let xs: [text; 1024] = [$run]\n"
        body="$body    let b = \"{xs}\"\n"
        body="$body    if len(b) < 0 {\n        return 1\n    }\n" ;;
    esac
    printf "struct Cell {\n    at: [i64; 8]\n}\n\nfn main() -> i32 {\n$body%s" \
        "    return 0
}
" >"$scratch"/runs/wide.kest
    said=$(KEST_LIB="$here"/lib/ node tools/wasi-run.mjs \
               "$scratch"/kest.wasm run "$scratch"/runs/wide.kest 2>&1 \
               </dev/null | grep -m1 '^error')
    case $said in
    "error[$code]"*) ;;
    *)
        echo "wasm: more $what than a size can say answered \`$said\`"
        failed=1
        ;;
    esac
done
# And the same value asked for by a host, which the command line is: the count
# given up part way is no length, and nothing is said to have come back.
printf 'fn all() -> [text; 1024] {\n    let a = text(array(4194305, u8(65)))\n    return [%s]\n}\n\nfn main() -> i32 {\n    return 0\n}\n' \
    "$run" >"$scratch"/runs/wide.kest
said=$(KEST_LIB="$here"/lib/ node tools/wasi-run.mjs "$scratch"/kest.wasm \
           call "$scratch"/runs/wide.kest all 2>&1 </dev/null |
           grep -m1 "^error\|came back")
case $said in
"error[K0630]"*) ;;
*)
    echo "wasm: a value given to a host answered \`$said\`"
    failed=1
    ;;
esac
# And as deep as a program may be, on the stack the module has.
{
    printf 'fn one(x: i32) -> i32 {\n    return x\n}\n\n'
    printf 'fn main() -> i32 {\n    return 0'
    printf '%0126d' 0 | sed 's/0/.one()/g'
    printf '\n}\n'
} >"$scratch"/runs/deep.kest
if ! said=$(KEST_LIB="$here"/lib/ node tools/wasi-run.mjs \
        "$scratch"/kest.wasm run "$scratch"/runs/deep.kest 2>&1 </dev/null); then
    echo "wasm: 126 calls in a chain said" \
         "\`$(printf '%s' "$said" | grep -m 1 '^error\|Error:')\`"
    failed=1
fi

# And the page: the same module under the system interface the playground
# gives it in a browser, which is not Node's, over every example that is one
# file -- what somebody types into the page is one file.
paged=0
for program in examples/*.kest; do
    grep -q '^fn main(' "$program" || continue
    grep -q '^import examples\.' "$program" && continue
    native=$(cd "$scratch"/runs && KEST_LIB="$here"/lib/ $build_dir/kest run \
                 "$here/$program" 2>/dev/null </dev/null; echo "status $?")
    page=$(node tools/page-run.mjs "$scratch"/kest.wasm "$program" \
               2>/dev/null </dev/null; echo "status $?")
    if [ "$native" != "$page" ]; then
        echo "wasm: \`$program\` answered" \
             "\`$(printf '%s' "$page" | tail -1)\` in the playground and" \
             "\`$(printf '%s' "$native" | tail -1)\` here"
        failed=1
    else
        paged=$((paged + 1))
    fi
done
if [ $paged -eq 0 ]; then
    echo "wasm: no example was run in the playground"
    failed=1
fi
if [ $failed -eq 0 ]; then
    echo "the library and the command line build as WebAssembly with no" \
         "warning, and $same example(s) run by it say the same words and" \
         "come back the same as here, $paged of them in the playground too"
fi
exit $failed
