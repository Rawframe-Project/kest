#!/bin/sh
# Whole numbers at their edges, in C and in the machine: every way one
# overflows, what a body did before it stops, and what the range walk proves
# cannot happen. Each program is built from the C it was written as and run
# beside the machine, for the same answer in the same words.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac
cc=${CC:-cc}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ ! -x $build_dir/kest ] || [ ! -f $build_dir/libkest.a ]; then
    echo "the compiler and the library are not built"
    exit 1
fi

wrong=0
# What is wrong, kept rather than printed as it is found: what reads a check
# that refuses reads the first line, so the sentence saying how much is wrong
# comes before the list of it.
said="$work"/said
: >"$said"

# Every way a whole number overflows, in a body compiled to C, with the
# fusions on, with them off and with the optimiser off: each stops where the
# arithmetic is written, in the machine's words, and the words name the type
# and not the instruction, so they cannot change with what was fused. The
# whole of what is said is compared, the calls under the stop included: most
# of these bodies are small enough for the machine to carry into `main`, and
# a stop inside a carried body still says the call it stands for, in C too.
# The last stops two calls deep, inside a body carried into the one between.
overflow_said="no overflow was refused in C"
overflow_ways=0
overflow_cases=0
while IFS='@' read -r overflow_says overflow_body; do
    [ -n "$overflow_says" ] || continue
    overflow_cases=$((overflow_cases + 1))
    printf 'module overflow\n\n%b\n' "$overflow_body" >"$work"/overflow.kest
    if ! $build_dir/kest emit --c "$work"/overflow.kest \
            >"$work"/overflow.c 2>"$work"/why ||
            ! $cc -O1 -Iinclude -o "$work"/overflow "$work"/overflow.c \
                $build_dir/libkest.a -lm 2>>"$work"/why; then
        {
            echo "    an overflow that says \`$overflow_says\` will not build \
against the C this wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    overflow_compiled=$(KEST_LIB=lib/ "$work"/overflow "$work"/overflow.kest \
                            2>&1 >/dev/null </dev/null)
    overflow_alike=1
    for overflow_switch in KEST_UNSET KEST_PLAIN KEST_NOOPT; do
        overflow_machine=$(env "$overflow_switch=1" KEST_LIB=lib/ \
                               $build_dir/kest run "$work"/overflow.kest \
                               2>&1 >/dev/null </dev/null)
        if [ "$overflow_compiled" != "$overflow_machine" ]; then
            echo "    an overflow was said \`$overflow_compiled\` in C and \
\`$overflow_machine\` by the machine under $overflow_switch" >>"$said"
            overflow_alike=0
        fi
    done
    case "$overflow_compiled" in
    *"$overflow_says"*)
        if [ "$overflow_alike" -eq 1 ]; then
            overflow_ways=$((overflow_ways + 1))
        else
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    an overflow that says \`$overflow_says\` said \
\`${overflow_compiled:-nothing}\` in C" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
done <<'CASES'
K0671]: this does not fit in `i8`@fn f(a: i8, b: i8) -> i8 {\n    return a + b\n}\n\nfn main() -> i32 {\n    return i32(f(100, 28))\n}
K0671]: this does not fit in `i32`@fn f(x: i32) -> i32 {\n    let y = x\n    y += 1\n    return y\n}\n\nfn main() -> i32 {\n    return f(2147483647)\n}
K0671]: this does not fit in `u8`@fn f(x: u8) -> u8 {\n    let y = x\n    y -= 1\n    return y\n}\n\nfn main() -> i32 {\n    return i32(f(0))\n}
K0671]: this does not fit in `i16`@fn f(x: i16) -> i16 {\n    return x * 300\n}\n\nfn main() -> i32 {\n    return i32(f(200))\n}
K0671]: this does not fit in `u32`@fn f(a: u32, b: u32) -> u32 {\n    return a - b\n}\n\nfn main() -> i32 {\n    return i32(f(3, 5))\n}
K0671]: this does not fit in `i64`@fn f(a: i64, b: i64) -> i64 {\n    return a * b\n}\n\nfn main() -> i32 {\n    return i32(f(3037000500, 3037000500) % 7)\n}
K0671]: this does not fit in `u64`@fn f(a: u64, b: u64) -> u64 {\n    return a + b\n}\n\nfn main() -> i32 {\n    return i32(f(18446744073709551615, 1) % u64(7))\n}
K0671]: this does not fit in `i64`@fn f(a: i64) -> i64 {\n    return -a\n}\n\nfn main() -> i32 {\n    return i32(f(-9223372036854775807 - 1) % 7)\n}
K0671]: this does not fit in `i64`@fn f(a: i64, b: i64) -> i64 {\n    return a / b\n}\n\nfn main() -> i32 {\n    return i32(f(-9223372036854775807 - 1, -1) % 7)\n}
K0671]: this does not fit in `i64`@fn f(a: i64, b: i64) -> i64 {\n    let r = a % b\n    return r - 2\n}\n\nfn main() -> i32 {\n    let least: i64 = -9223372036854775807 - 1\n    return i32(f(least + 1, least))\n}
K0671]: this does not fit in `i64`@fn f(a: i64, b: i64) -> i64 {\n    let r = a % b\n    return r + 1\n}\n\nfn main() -> i32 {\n    let least: i64 = -9223372036854775807 - 1\n    let most: i64 = 9223372036854775807\n    return i32(f(most, least))\n}
K0671]: this does not fit in `i32`@fn f(a: i32, b: i32) -> i32 {\n    return a / b\n}\n\nfn main() -> i32 {\n    return f(-2147483647 - 1, -1)\n}
K0671]: this does not fit in `i32`@fn f(a: i32, b: i32) -> i32 {\n    let s = a\n    s /= b\n    return s\n}\n\nfn main() -> i32 {\n    return f(-2147483647 - 1, -1)\n}
K0671]: this does not fit in `i8`@fn f(a: i8, b: i8) -> i8 {\n    let s = a\n    s /= b\n    return s\n}\n\nfn main() -> i32 {\n    return i32(f(i8(-127) - 1, i8(-1)))\n}
K0671]: this does not fit in `i32`@fn f(a: u64) -> i32 {\n    return i32(a)\n}\n\nfn main() -> i32 {\n    return f(18446744073709551615)\n}
K0671]: this does not fit in `u64`@fn f(a: i64) -> u64 {\n    return u64(a)\n}\n\nfn main() -> i32 {\n    return i32(f(-1) % u64(7))\n}
K0671]: this does not fit in `i64`@fn f(a: u64) -> i64 {\n    return i64(a)\n}\n\nfn main() -> i32 {\n    return i32(f(9223372036854775808) % 7)\n}
K0671]: this does not fit in `i32`@fn plus(kind: i32) -> i32 {\n    return 1000 + kind\n}\n\nfn outer(x: i32) -> i32 {\n    return plus(x) + 1\n}\n\nfn main() -> i32 {\n    return outer(2147483000)\n}
K0604]: a shift of 32 is past the width of `i32`@fn f(x: i32, by: i32) -> i32 {\n    return x << by\n}\n\nfn main() -> i32 {\n    return f(1, 32)\n}
K0604]: a shift of 64 is past the width of `u64`@fn f(x: u64, by: u64) -> u64 {\n    return x >> by\n}\n\nfn main() -> i32 {\n    return i32(f(1, 64))\n}
CASES
if [ "$overflow_ways" -eq "$overflow_cases" ] && [ "$overflow_cases" -gt 0 ]; then
    overflow_said="$overflow_ways overflows and shifts past the width refused \
in C with the machine's line, fused, plain and unoptimised"
fi

# And a body that does something before it stops: writes through a door, writes
# an element, adds to an array, sets one of a store, or only works out where in
# a loop it is. In C a small body that changes nothing is run a second time to
# say why it stopped, and each of these would show it here: the door writes
# twice, or the index named is one further on. Everything said and written is
# compared.
twice_said="no body that stops after doing something was run in C"
twice_ways=0
twice_cases=0
while IFS='@' read -r twice_says twice_body; do
    [ -n "$twice_says" ] || continue
    twice_cases=$((twice_cases + 1))
    printf 'module twice\n\n%b\n' "$twice_body" >"$work"/twice.kest
    if ! $build_dir/kest emit --c "$work"/twice.kest \
            >"$work"/twice.c 2>"$work"/why ||
            ! $cc -O1 -Iinclude -o "$work"/twice "$work"/twice.c \
                $build_dir/libkest.a -lm 2>>"$work"/why; then
        {
            echo "    a body that says \`$twice_says\` will not build \
against the C this wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    twice_compiled=$(KEST_LIB=lib/ "$work"/twice "$work"/twice.kest \
                         2>&1 </dev/null)
    twice_machine=$(KEST_LIB=lib/ $build_dir/kest run "$work"/twice.kest \
                        2>&1 </dev/null)
    case "$twice_compiled" in
    "$twice_machine")
        case "$twice_compiled" in
        *"$twice_says"*) twice_ways=$((twice_ways + 1)); continue ;;
        esac
        ;;
    esac
    echo "    a body that stops after doing something said \
\`$twice_compiled\` in C and \`$twice_machine\` by the machine" >>"$said"
    wrong=$((wrong + 1))
done <<'CASES'
once@import std.io\n\nfn f(a: i32) -> i32 {\n    io.print("once")\n    return a + 1\n}\n\nfn main() -> i32 {\n    return f(2147483647)\n}
index 9 is outside@fn f(xs: [i32]) -> i32 {\n    xs[0] += 1\n    return xs[xs[0]]\n}\n\nfn main() -> i32 {\n    return f(array(3, 8))\n}
index 5 is outside@fn f(xs: [i32]) -> i32 {\n    push(xs, 1)\n    return xs[len(xs) + 1]\n}\n\nfn main() -> i32 {\n    return f(array(3, 8))\n}
index 9 is outside@struct Dot {\n    n: i32\n}\n\nfn f(s: store<Dot>, who: ref<Dot>, xs: [i32]) -> i32 {\n    if let dot = get(s, who) {\n        dot.n += 1\n        let _ = set(s, who, dot)\n    }\n    if let dot = get(s, who) {\n        return xs[dot.n]\n    }\n    return 0\n}\n\nfn main() -> i32 {\n    let s: store<Dot> = store()\n    let who = add(s, Dot(8))\n    return f(s, who, array(3, 8))\n}
6@import std.io\n\nfn f(a: i32, n: i32) -> i32 {\n    return a * n\n}\n\nfn main() -> i32 {\n    let a = 100000\n    for n in 0..9 {\n        a = f(a, n + 1)\n        io.print("{n}")\n    }\n    return 0\n}
CASES
if [ "$twice_ways" -eq "$twice_cases" ] && [ "$twice_cases" -gt 0 ]; then
    twice_said="$twice_ways bodies that stop after doing something doing it \
once in C"
fi

# And what the range walk proves, near the edge of each thing it learns from:
# a walk's count, a comparison on the way, a remainder, a mask, a shift, what
# a function compiled before gives back, a length, a divisor, a shift's count,
# a negation and a conversion. Each comes twice, once proved and once just
# not, with the inputs that reach the edge: the first answers where the edge
# is exactly met and the second stops one past it. Built to C with the walk
# and without it, under `KEST_NOOPT`, and both held to what the machine -- which
# asks every question -- writes and answers, word for word. A wrong proof is
# a check C left out, and here it is an answer where the machine stopped.
# `KEST_IRSAY` says how many of `f`'s questions were proved, so a walk that
# grew weaker is caught as well as one that grew wrong. One more count: a
# `u64` one from under the top of an `i64` to a limit the walk cannot bound,
# which steps past it on the third turn, where `i + i` once came out proved.
edges_said="no proof of the range walk was held to the machine"
edges_ways=0
edges_cases=0
while IFS='@' read -r edges_proved edges_kind edges_body; do
    [ -n "$edges_proved" ] || continue
    edges_cases=$((edges_cases + 1))
    printf 'module edge\n\nimport std.io\n\n%b\n' "$edges_body" \
        >"$work"/edge.kest
    edges_counted=$(KEST_IRSAY=1 $build_dir/kest emit --c "$work"/edge.kest \
                        2>&1 >/dev/null </dev/null |
                        sed -n 's/^ir edge\.f[# ].* proved \([0-9]*\/[0-9]*\)$/\1/p')
    if [ "$edges_counted" != "$edges_proved" ]; then
        echo "    the range walk proved ${edges_counted:-nothing} of \
\`f\`'s questions about a $edges_kind and not $edges_proved" >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    edges_machine=$(KEST_LIB=lib/ $build_dir/kest run "$work"/edge.kest \
                        2>&1 </dev/null; echo "answered $?")
    edges_alike=1
    for edges_switch in KEST_UNSET KEST_NOOPT; do
        if ! env "$edges_switch=1" $build_dir/kest emit --c "$work"/edge.kest \
                >"$work"/edge.c 2>"$work"/why ||
                ! $cc -O1 -Iinclude -o "$work"/edge "$work"/edge.c \
                    $build_dir/libkest.a -lm 2>>"$work"/why; then
            {
                echo "    a $edges_kind at its edge will not build against \
the C this wrote under $edges_switch:"
                sed 's/^/        /' "$work"/why | head -5
            } >>"$said"
            edges_alike=0
            continue
        fi
        edges_compiled=$(env "$edges_switch=1" KEST_LIB=lib/ \
                             "$work"/edge "$work"/edge.kest 2>&1 </dev/null; echo "answered $?")
        if [ "$edges_compiled" != "$edges_machine" ]; then
            echo "    a $edges_kind at its edge, $edges_proved proved, said \
\`$(printf '%s' "$edges_compiled" | tr '\n' ' ')\` in C under \
$edges_switch and \`$(printf '%s' "$edges_machine" | tr '\n' ' ')\` by \
the machine" >>"$said"
            edges_alike=0
        fi
    done
    if [ "$edges_alike" -eq 1 ]; then
        edges_ways=$((edges_ways + 1))
    else
        wrong=$((wrong + 1))
    fi
done <<'EDGES'
1/2@counter@fn f(b: u64) -> u64 {\n    let t: u64 = 0\n    for i in ((b & 0) + 9223372036854775806)..b {\n        t = i + i\n    }\n    return t\n}\n\nfn main() -> i32 {\n    io.print("{f(9223372036854775809)}")\n    return 0\n}
1/1@counter@fn f(a: i32, b: i32) -> i32 {\n    let t: i32 = 0\n    for i in a..b {\n        t = i + 1\n    }\n    return t\n}\n\nfn main() -> i32 {\n    io.print("{f(2147483645, 2147483647)}")\n    return 0\n}
0/1@counter@fn f(a: i32, b: i32) -> i32 {\n    let t: i32 = 0\n    for i in a..b {\n        t = i + 2\n    }\n    return t\n}\n\nfn main() -> i32 {\n    io.print("{f(2147483645, 2147483647)}")\n    return 0\n}
1/1@comparison@fn f(x: i64) -> i64 {\n    let i = x\n    while i < 100 {\n        i = i + 1\n    }\n    return i\n}\n\nfn main() -> i32 {\n    io.print("{f(97)}")\n    return 0\n}
1/1@comparison@fn f(x: i64) -> i64 {\n    let i = x\n    while i < 9223372036854775807 {\n        i = i + 1\n    }\n    return i\n}\n\nfn main() -> i32 {\n    io.print("{f(9223372036854775805)}")\n    return 0\n}
0/1@comparison@fn f(x: i64) -> i64 {\n    let i = x\n    while i <= 9223372036854775807 {\n        i = i + 1\n    }\n    return i\n}\n\nfn main() -> i32 {\n    io.print("{f(9223372036854775805)}")\n    return 0\n}
2/2@remainder@fn f(x: i32) -> i32 {\n    return x % 7 + 2147483641\n}\n\nfn main() -> i32 {\n    io.print("{f(6)} {f(-6)} {f(2147483647)}")\n    return 0\n}
1/2@remainder@fn f(x: i32) -> i32 {\n    return x % 7 + 2147483642\n}\n\nfn main() -> i32 {\n    io.print("{f(5)}")\n    io.print("{f(6)}")\n    return 0\n}
1/1@mask@fn f(x: i32) -> i32 {\n    return (x & 255) + 2147483392\n}\n\nfn main() -> i32 {\n    io.print("{f(255)} {f(-1)}")\n    return 0\n}
0/1@mask@fn f(x: i32) -> i32 {\n    return (x & 255) + 2147483393\n}\n\nfn main() -> i32 {\n    io.print("{f(254)}")\n    io.print("{f(-1)}")\n    return 0\n}
2/2@shift@fn f(x: u32) -> u32 {\n    return (x >> 1) + 2147483648\n}\n\nfn main() -> i32 {\n    io.print("{f(4294967295)}")\n    return 0\n}
1/2@shift@fn f(x: u32) -> u32 {\n    return (x >> 1) + 2147483649\n}\n\nfn main() -> i32 {\n    io.print("{f(4294967293)}")\n    io.print("{f(4294967295)}")\n    return 0\n}
1/1@callee@fn small(x: i32) -> i32 {\n    return x % 10\n}\n\nfn f(x: i32) -> i32 {\n    return small(x) + 2147483638\n}\n\nfn main() -> i32 {\n    io.print("{f(9)} {f(-9)}")\n    return 0\n}
0/1@callee@fn small(x: i32) -> i32 {\n    return x % 10\n}\n\nfn f(x: i32) -> i32 {\n    return small(x) + 2147483639\n}\n\nfn main() -> i32 {\n    io.print("{f(8)}")\n    io.print("{f(9)}")\n    return 0\n}
1/1@length@fn f(a: [i32]) -> i32 {\n    return len(a) - 1\n}\n\nfn main() -> i32 {\n    let a: [i32] = array()\n    io.print("{f(a)}")\n    return 0\n}
1/1@length@fn f(a: [i32]) -> i64 {\n    return i64(len(a)) * 4294967298\n}\n\nfn main() -> i32 {\n    let a: [i32] = array()\n    push(a, 1)\n    io.print("{f(a)}")\n    return 0\n}
0/1@length@fn f(a: [i32]) -> i64 {\n    return i64(len(a)) * 4294967299\n}\n\nfn main() -> i32 {\n    let a: [i32] = array()\n    push(a, 1)\n    io.print("{f(a)}")\n    return 0\n}
2/2@guard@fn f(x: i64) -> i64 {\n    if x > -9223372036854775807 {\n        return x - 1\n    }\n    return 0\n}\n\nfn main() -> i32 {\n    io.print("{f(-9223372036854775806)}")\n    return 0\n}
1/2@guard@fn f(x: i64) -> i64 {\n    if x > -9223372036854775807 {\n        return x - 3\n    }\n    return 0\n}\n\nfn main() -> i32 {\n    io.print("{f(-9223372036854775805)}")\n    io.print("{f(-9223372036854775806)}")\n    return 0\n}
4/4@divisor@fn f(x: i32, y: i32) -> i32 {\n    return x / (y % 5 + 5)\n}\n\nfn main() -> i32 {\n    io.print("{f(7, -4)} {f(-2147483647 - 1, 4)}")\n    return 0\n}
2/4@divisor@fn f(x: i32, y: i32) -> i32 {\n    return x / (y % 5 + 1)\n}\n\nfn main() -> i32 {\n    io.print("{f(7, 0)}")\n    io.print("{f(7, -1)}")\n    return 0\n}
1/1@count@fn f(x: i32, y: i32) -> i32 {\n    return x << (y & 31)\n}\n\nfn main() -> i32 {\n    io.print("{f(1, 31)} {f(3, 30)}")\n    return 0\n}
0/1@count@fn f(x: i32, y: i32) -> i32 {\n    return x << (y & 63)\n}\n\nfn main() -> i32 {\n    io.print("{f(1, 31)}")\n    io.print("{f(1, 32)}")\n    return 0\n}
2/2@negation@fn f(x: i64) -> i64 {\n    return -(x % 9223372036854775807)\n}\n\nfn main() -> i32 {\n    io.print("{f(-9223372036854775807 - 1)} {f(9223372036854775806)}")\n    return 0\n}
1/2@negation@fn f(x: i64) -> i64 {\n    return -(x & -1)\n}\n\nfn main() -> i32 {\n    io.print("{f(-9223372036854775807)}")\n    io.print("{f(-9223372036854775807 - 1)}")\n    return 0\n}
2/2@conversion@fn f(x: i64) -> i32 {\n    return i32(x % 2147483648)\n}\n\nfn main() -> i32 {\n    io.print("{f(2147483647)} {f(-2147483647)}")\n    return 0\n}
1/2@conversion@fn f(x: i64) -> i32 {\n    return i32(x % 2147483649)\n}\n\nfn main() -> i32 {\n    io.print("{f(2147483647)}")\n    io.print("{f(2147483648)}")\n    return 0\n}
EDGES
if [ "$edges_ways" -eq "$edges_cases" ] && [ "$edges_cases" -gt 0 ]; then
    edges_said="$edges_ways programs at the edge of what the range walk \
proves answering and stopping in C as the machine does, with the walk and \
without"
fi

# And programs nobody wrote about the same edges: the fuzzer's `edges` target
# writes them from a seed, each a function of two numbers of one width, built
# out of the shapes the walk learns from, called at the edges of the width.
# Each is held the same three ways as the ones above. `KEST_EDGE_PROGRAMS` says
# how many, thirty-two unless it is set, and `KEST_EDGE_SEED` where they start,
# which is how a long campaign runs the same thing further; what a finding is
# is the seed and the program's number.
fuzzer=$build_dir/tools/fuzz
edge_seed=${KEST_EDGE_SEED:-1}
edge_programs=${KEST_EDGE_PROGRAMS:-32}
fuzzed_said="no program the fuzzer wrote about an edge was held to the machine"
fuzzed_ways=0
fuzzed_proved=0
fuzzed_stopped=0
mkdir -p "$work"/edges
if ! "$fuzzer" "$edge_seed" "$edge_programs" "$work"/edges/ edges \
        >"$work"/why 2>&1 </dev/null; then
    {
        echo "    the fuzzer wrote no programs about edges:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
fi
for fuzzed in "$work"/edges/edge-*.kest; do
    [ -f "$fuzzed" ] || continue
    fuzzed_machine=$(KEST_LIB=lib/ $build_dir/kest run "$fuzzed" \
                         2>&1 </dev/null; echo "answered $?")
    case "$fuzzed_machine" in
    *"error[K03"*) continue ;;
    *"error["*) fuzzed_stopped=$((fuzzed_stopped + 1)) ;;
    esac
    fuzzed_alike=1
    for fuzzed_switch in KEST_UNSET KEST_NOOPT; do
        if ! env "$fuzzed_switch=1" KEST_IRSAY=1 $build_dir/kest emit --c \
                "$fuzzed" >"$work"/fuzzed.c 2>"$work"/irsaid ||
                ! $cc -O1 -Iinclude -o "$work"/fuzzed "$work"/fuzzed.c \
                    $build_dir/libkest.a -lm 2>"$work"/why; then
            {
                echo "    edge program $(basename "$fuzzed" .kest) of seed \
$edge_seed will not build against the C this wrote under $fuzzed_switch:"
                sed 's/^/        /' "$work"/why | head -5
            } >>"$said"
            fuzzed_alike=0
            continue
        fi
        if [ "$fuzzed_switch" = KEST_UNSET ]; then
            fuzzed_here=$(sed -n \
                's/^ir edges\.f[# ].* proved \([0-9]*\)\/[0-9]*$/\1/p' \
                "$work"/irsaid | head -1)
            fuzzed_proved=$((fuzzed_proved + ${fuzzed_here:-0}))
        fi
        fuzzed_compiled=$(env "$fuzzed_switch=1" KEST_LIB=lib/ \
                              "$work"/fuzzed "$fuzzed" 2>&1 </dev/null; echo "answered $?")
        if [ "$fuzzed_compiled" != "$fuzzed_machine" ]; then
            echo "    edge program $(basename "$fuzzed" .kest) of seed \
$edge_seed said \`$(printf '%s' "$fuzzed_compiled" | tr '\n' ' ')\` in C \
under $fuzzed_switch and \`$(printf '%s' "$fuzzed_machine" | tr '\n' ' ')\` \
by the machine" >>"$said"
            fuzzed_alike=0
        fi
    done
    if [ "$fuzzed_alike" -eq 1 ]; then
        fuzzed_ways=$((fuzzed_ways + 1))
    else
        wrong=$((wrong + 1))
    fi
done
if [ "$fuzzed_ways" -gt 0 ] && [ "$fuzzed_proved" -gt 0 ]; then
    fuzzed_said="$fuzzed_ways programs the fuzzer wrote about edges, \
$fuzzed_stopped of them stopping, answering in C as the machine does with \
the $fuzzed_proved questions the walk proved in them and without"
else
    echo "    the programs the fuzzer wrote about edges held no question the \
walk proved, or none of them compiled" >>"$said"
    wrong=$((wrong + 1))
fi

if [ "$wrong" -ne 0 ]; then
    echo "$wrong thing(s) wrong with whole numbers in the C this backend wrote"
    cat "$said"
    exit 1
fi
echo "$overflow_said, $twice_said, $edges_said, $fuzzed_said"
