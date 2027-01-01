#!/bin/sh
# What a world costs when it is worked on for a long time: the same memory after
# five thousand rounds as after fifty thousand, whichever way it is written.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac
cd "$(dirname "$0")/.." || exit 1

if [ ! -x "$build_dir/kest" ]; then
    echo "memory: kest is not built in $build_dir"
    exit 1
fi

failed=0
complain() {
    printf '%s: %s\n' "$1" "$2"
    failed=1
}

# What a world costs when it is worked on rather than grown, which is the
# question a persistent-world language has to answer. `examples/churn.kest` is
# one round written six ways over a world whose live set never changes: a new
# piece of text and a new run of numbers for every thing; the same round
# written into what the thing already holds; a name built in a block of working
# memory and copied into what the thing holds; a run of things that each hold
# text, replaced whole at a size that differs every round; half the world taken
# out at once and made again; and identities going and coming back.
#
# What is held here is that every one of them settles. Not that the first is
# cheaper than the second -- it is not, and it never will be -- but that a
# world with two hundred things in it costs what two hundred things cost
# however long it is driven, which is what a program that abandons memory it
# replaced cannot do.
#
# Read as the most the machine ever held at once rather than as what it is
# holding at the end: what it is holding at the end is wherever the last walk
# left it, and the most is the number a host has to make room for. Five
# thousand rounds and fifty thousand have to answer the same figure, under a
# room tight enough that nothing can hide in it. Five thousand rather than two:
# the most is reached when the walks fall where they do, and an empty array
# that takes no place moved them, so `turn` reached it after two thousand
# rounds and before five.
memory_most() {
    $build_dir/kest profile --room 2M examples/churn.kest -- "$2" "$1" 2>&1 >/dev/null |
        sed -n '1s/.*heap and \([0-9]*\) at most.*/\1/p'
}
for shape in replace reuse keep turn nest burst; do
    ten=$(memory_most "$shape" 5000)
    hundred=$(memory_most "$shape" 50000)
    if [ -z "$ten" ] || [ -z "$hundred" ]; then
        complain "memory" "\`$shape\` would not run in two megabytes at five \
thousand or fifty thousand rounds"
        continue
    fi
    if [ "$ten" != "$hundred" ]; then
        # A number rather than a fraction: two figures that differ at all are
        # two figures, and what a reader wants is both of them.
        grew=$((hundred - ten))
        if [ "$grew" -lt 0 ]; then
            grew=$((0 - grew))
        fi
        if [ $((grew * 20)) -gt "$ten" ]; then
            complain "memory" "\`$shape\` held $ten bytes at most over five \
thousand rounds and $hundred over fifty thousand"
        fi
    fi
done
# And the same thing said as a ceiling, because a ceiling is what a host gives
# a machine and `--room` is where a program meets it: a shape that settles runs
# in the same room however many rounds it is given. Said of the one that used
# to be the counter-example, in a room a tenth of the one it ran out of.
for turns in 100 1000 10000; do
    if ! $build_dir/kest run --room 4M examples/churn.kest -- "$turns" replace \
            >/dev/null 2>&1; then
        complain "memory" "$turns rounds of \`replace\` would not run in four \
megabytes"
    fi
done

# A heap that is nearly all handles is the dearest there is to walk, so its next
# walk waits for more than it holds. Under a ceiling it is still walked before
# anything is refused: one of 400,000 handles, 3,200,000 bytes, makes a million
# small arrays with 700,000 to spare. And a machine that holds little sees
# nothing of it: one of 20,000 is walked at the floor, 4 MB, like any other.
handles=$(mktemp "${TMPDIR:-/tmp}/handles.XXXXXX") || exit 1
trap 'rm -f "$handles" "$handles.kest"' EXIT
cat >"$handles.kest" <<'KEST'
module handles

import std.os
import std.text

fn main() -> i32 {
    let many: i32 = 0
    if let written = os.arg(0) {
        if let said = text.number(written) {
            many = said
        }
    }
    let crowd: [[i32]] = array(many, [1])
    let sum = 0
    for i in 0..1000000 {
        sum += len([i])
    }
    return if sum == 1000000 && len(crowd) == many -> 0 else -> 1
}
KEST
if ! $build_dir/kest run --room 3900000 "$handles.kest" -- 400000 \
        >/dev/null 2>&1; then
    complain "memory" "400,000 handles and a million small arrays would not \
run in 3,900,000 bytes"
fi
most=$($build_dir/kest profile "$handles.kest" -- 20000 2>&1 >/dev/null |
    sed -n '1s/.*heap and \([0-9]*\) at most.*/\1/p')
if [ "${most:-0}" -eq 0 ] || [ "$most" -gt 4500000 ]; then
    complain "memory" "20,000 handles and a million small arrays held \
${most:-nothing it said} bytes at most, of 4,500,000"
fi

if [ $failed -eq 0 ]; then
    echo "six rounds over a world whose live set never changes -- text replaced," \
         "runs replaced, a name built in working memory, a run of things that" \
         "each hold text, half the world taken out at once, and identities" \
         "going and coming back -- each hold the same memory at five thousand" \
         "rounds and at fifty thousand, and the round that replaces what a" \
         "thing holds runs ten thousand times in four megabytes; a heap of" \
         "handles is walked before its ceiling refuses anything"
fi
exit $failed
