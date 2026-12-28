#!/bin/sh
# What a program can be told it has stops at 2147483647, because `len` gives
# back an `i32`. Two of the three refusals that says take a minute and four
# gigabytes to reach, and the third -- a store's -- wants thirty-two gigabytes,
# since a slot is sixteen bytes before the three arrays beside it. So they are
# messages nobody has seen, which is the same as no message: the one that
# crashed instead of saying anything was found by running it, not by reading
# it.
#
# Here the ceiling is lowered in a copy of the tree and the three are reached
# in a hundred lines of work each. What is being held is that every one of
# them is a message with the number in it, at the line that asked, rather than
# a wrap, a truncation, or a machine that stops.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac

# A scratch of this run's own. Two of these run at once when the backstops put
# one out of order while another is being asked, and fixed names in `/tmp` are
# two runs writing to one file.
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$(dirname "$0")/.." || exit 1

if [ ! -x $build_dir/kest ] || [ ! -f $build_dir/libkest.a ]; then
    echo "ceilings: the tree is not built in $build_dir"
    exit 1
fi

# Whether `ulimit -v` cuts what a process may map here, asked of the machine
# rather than of its name: a hundred megabytes written into under a limit of
# forty has to fail. Linux enforces it; macOS takes the number and enforces
# nothing, so every rung of the memory ladders below ran there and the summary
# built on them was a sentence about nothing. In a subshell, so the limit ends
# with the probe, and every byte written, so the pages are really asked for.
if (ulimit -v 40000 2>/dev/null
    exec awk 'BEGIN { s = sprintf("%100000000s", ""); exit length(s) != 100000000 }'
   ) >/dev/null 2>&1; then
    echo "ceilings: \`ulimit -v\` is not enforced here: a hundred megabytes" \
         "were written under a limit of forty, so the memory ladders and the" \
         "summary built on them cannot be measured"
    # Skipped on a machine nobody set up for it, and a failure where CI asks
    # for it: a CI cell that runs this has to be one that can.
    if [ -z "${CI:-}" ]; then
        exit 77
    fi
    exit 1
fi

# Inside this run's own scratch rather than beside it: a second `trap ... EXIT`
# replaces the first rather than adding to it, so a check with two of them
# takes one of its two rooms away and leaves the other on the machine it ran
# on. This one left nine hundred of them.
work="$scratch"/work
mkdir "$work"
# What nothing writes into is the same bytes under another name where the
# machine allows a name to be that, and a copy where it does not. What a build
# writes into is copied whatever the machine allows, because a compiler opens
# its output and cuts it short. The number below is lowered into a new file
# moved over the old name rather than written into that name, so the tree's
# own is left as it is either way.
for what in src include lib examples tools bench cmake CMakeLists.txt; do
    cp -al "$what" "$work" 2>/dev/null || cp -a "$what" "$work" || exit 1
done

# Every ceiling this lowers goes through one door. Three of them were three
# copies of four lines with a sentence each, and a sentence per copy is three
# things to watch where there is one thing to know: which number moved. What is
# read is the line as it is written, so a number written another way -- the same
# number in brackets -- is a ceiling that quietly stops being lowered and a
# refusal nothing reaches, which is what this says rather than passes over.
lower() {
    if ! grep -q "$2" "$work/$1"; then
        echo "ceilings: \`$2\` is not in $1, so the ceiling this lowers has" \
             "moved and the refusal under it is one nothing reaches"
        exit 1
    fi
    # Not `sed -i`: GNU's takes no suffix and BSD's insists on one, so on
    # macOS the script became the suffix and no ceiling was lowered at all.
    sed "s/$2/$3/" "$work/$1" >"$work/$1.lowered" &&
        mv "$work/$1.lowered" "$work/$1"
}

lower src/vm.c '#define MAX_COUNTED INT32_MAX' '#define MAX_COUNTED 100'

# And every host this writes goes through one door of its own, for the same
# reason: three copies of one compile said three things about one thing, which
# is that a host written against the public header stopped compiling. What it
# is for says which host it was.
builds() {
    if ${CC:-cc} -std=c11 -Wall -Wextra -Werror -Iinclude -o "$work/$1" \
            "$work/$1.c" $build_dir/libkest.a -lm 2>"$scratch"/ceilings-why; then
        return 0
    fi
    echo "ceilings: the host that $2 does not build"
    sed 's/^/    /' "$scratch"/ceilings-why | head -5
    return 1
}

# And the other number a machine runs out of: how many places in stores it can
# tell apart. A reference carries the stamp its slot was handed out with, and
# after four thousand million of them a stamp handed out again would make a
# reference from the first occupant read as the newest one. Lowered here for
# the same reason the other is: nobody is adding four thousand million things
# to a store to watch it.
lower src/vm.c '#define MOST_STAMPS 1099511627775ull' \
    '#define MOST_STAMPS 1000ull'

# And how many names a program may ask a host for. An extern is named in the
# instruction that calls it in two bytes, so the one past the last is called as
# whichever one it wraps to -- the host's own function, with somebody else's
# arguments. Lowered here for the same reason as the two above: a program with
# sixty-five thousand externs in it takes longer to write down than anybody
# will wait for, and what is being watched is the refusal rather than the size.
lower src/compile.c '#define MAX_EXTERNS 65536' '#define MAX_EXTERNS 4'
# And the functions of a program and the types of its values, named the same way
# and lowered for the same reason.
lower src/compile.c '#define MOST_FUNCTIONS 65536' '#define MOST_FUNCTIONS 200'
lower src/compile.c '#define MOST_LAYOUTS 65536' '#define MOST_LAYOUTS 200'
# Only `kest` is built in the copy: it is a release build, and the checking
# build is something nothing here asks for.
if ! { cmake -S "$work" -B "$work/out" -DKEST_CHECKED=OFF &&
       cmake --build "$work/out" --target kest -j 4; } \
        >"$scratch"/ceilings-why 2>&1; then
    echo "ceilings: the tree with a lower ceiling does not build"
    sed 's/^/    /' "$scratch"/ceilings-why | head -5
    exit 1
fi

cat > "$work/counting.kest" <<'KEST'
fn main() -> i32 {
    let xs: [i8] = array()
    let i = 0
    while i < 200 {
        push(xs, i8(1))
        i += 1
    }
    return 0
}
KEST

cat > "$work/holding.kest" <<'KEST'
struct Npc {
    n: i32
}

fn main() -> i32 {
    let world: store<Npc> = store()
    let i = 0
    while i < 200 {
        add(world, Npc(i))
        i += 1
    }
    return 0
}
KEST

cat > "$work/joining.kest" <<'KEST'
fn main() -> i32 {
    let t = "01234567"
    let i = 0
    while i < 8 {
        t = "{t}{t}"
        i += 1
    }
    return 0
}
KEST

# And the numbers a program runs into while it is being compiled, which are the
# other half of the same table: every row of "What there is a most of" in the
# reference is a message somebody meets the day they write one too many, and
# not one of them had ever been met here. The list is held to the table -- a row
# nothing runs into is a message nobody has seen -- and each message has to say
# the number the table prints, which keeps the define, the table and the words
# in step.
python3 - "$PWD" "$build_dir" "$scratch" > "$scratch/limits" 2>&1 <<'LIMITS'
import os
import re
import subprocess
import sys

WHERE = sys.argv[1]
BUILD_DIR = sys.argv[2]
SCRATCH = sys.argv[3]


def defers():
    return "fn note(n: i32) {\n}\n\nfn main() -> i32 {\n%s\n    return 0\n}\n" % (
        "\n".join("    defer note(%d)" % i for i in range(33)))


def blocks():
    # Nine blocks one inside another, which is one more than a body holds. The
    # nesting is lexical, so this is refused where it is written.
    return ("fn main() -> i32 {\n    let n = 0\n%s\n%s    n += 1\n%s\n"
            "    return n - 1\n}\n"
            % ("\n".join("    " * (i + 1) + "scratch {" for i in range(9)),
               "    " * 10,
               "\n".join("    " * (9 - i) + "}" for i in range(9))))


def held():
    # And the ones a machine holds open at once, which nesting in one body
    # cannot reach: a body with a block in it that calls itself opens one a
    # call deep. Met while running, so this is a program that runs.
    return ("fn deeper(n: i32) -> i32 {\n    scratch {\n"
            "        if n <= 0 {\n            return 0\n        }\n"
            "        return deeper(n - 1) + 1\n    }\n}\n\n"
            "fn main() -> i32 {\n    return deeper(200)\n}\n")


def names():
    return "fn main() -> i32 {\n%s\n    return 0\n}\n" % (
        "\n".join("    let n%d = %d" % (i, i) for i in range(300)))


def binding():
    # The other place a name is taken: a `match` arm names what the case it
    # answered was carrying, and that name is the two hundred and fifty
    # seventh. Every one before it is a `let`, so what refuses is the arm
    # rather than the run of them.
    return ("enum D {\n    Shut\n    Open(i32)\n}\n\nfn main() -> i32 {\n"
            "    let d = D.Open(1)\n%s\n    return match d {\n"
            "        Shut -> 0\n        Open(w) -> w\n    }\n}\n"
            % "\n".join("    let a%d = %d" % (i, i) for i in range(255)))


def walking():
    # And the other place a loop reaches back from: a walk over an array emits
    # its own loop with its own copy of the same guard, and a `while` never
    # goes through it.
    body = "\n".join("        n += %d" % (i % 7) for i in range(20000))
    return ("fn main() -> i32 {\n    let n = 0\n    let xs = [1, 2]\n"
            "    for x in xs {\n%s\n    }\n    return n\n}\n" % body)


def nesting():
    # Parentheses, because they are the one thing that nests with nothing else
    # in it: what this asks about is the depth and not what is at the bottom.
    return ("fn main() -> i32 {\n    return %s1%s\n}\n"
            % ("(" * 129, ")" * 129))


# As deep as it is long, though nothing in it nests where it is read.
def summed():
    return ("fn main() -> i32 {\n    return 1%s\n}\n" % (" + 1" * 256))


# And past it only with the function that takes the block written in.
def written_in():
    return ("fn each(body: block(i32) -> i32) -> i32 {\n    return body(1)%s\n"
            "}\n\nfn main() -> i32 {\n    return each(|x| x)%s\n}\n"
            % (" + 1" * 130, " + 1" * 130))


def held_values():
    shapes = "".join("struct S%d {\n    v: S%d\n}\n\n" % (i, i + 1)
                     for i in range(128))
    return (shapes + "struct S128 {\n    v: i32\n}\n\n"
            "fn main() -> i32 {\n    return 0\n}\n")


def nested_types():
    return ("fn main() -> i32 {\n    let a: i32%s = none\n    return 0\n}\n"
            % ("?" * 128))


# And one nobody writes, worked out from what each name holds.
def worked_types():
    return ("fn main() -> i32 {\n    let a0 = 1\n%s    return len(a128) - 1\n"
            "}\n" % "".join("    let a%d = [a%d]\n" % (i + 1, i)
                            for i in range(128)))


def loops():
    out = ""
    for i in range(17):
        out += "    " * (i + 1) + "while true {\n"
    out += "    " * 18 + "break\n"
    for i in range(17, 0, -1):
        out += "    " * i + "}\n"
    return "fn main() -> i32 {\n%s    return 0\n}\n" % out


def breaks():
    return ("fn main() -> i32 {\n    let n = 0\n    while true {\n%s\n"
            "        break\n    }\n    return 0\n}\n"
            % "\n".join("        if n == %d { break }" % i for i in range(33)))


def continues():
    return ("fn main() -> i32 {\n    let n = 0\n    while n < 100 {\n%s\n"
            "        n += 1\n    }\n    return 0\n}\n"
            % "\n".join("        if n == %d {\n            n += 1\n"
                        "            continue\n        }" % i
                        for i in range(33)))


def reaches():
    body = "\n".join("        n += %d" % (i % 7) for i in range(20000))
    return ("fn main() -> i32 {\n    let n = 0\n    while n < 1 {\n%s\n"
            "        n += 1\n    }\n    return 0\n}\n" % body)


def jumps():
    body = "\n".join("        n += %d" % (i % 7) for i in range(20000))
    return ("fn main() -> i32 {\n    let n = 0\n    if n == 0 {\n%s\n"
            "    }\n    return 0\n}\n" % body)


# A generic that calls itself over a bigger type: one copy asks for the next,
# each one deeper, so only the ceiling ends it.
def deeper():
    return ("fn boom<T>(x: T) -> i32 {\n    return boom([x])\n}\n\n"
            "fn main() -> i32 {\n    return boom(1)\n}\n")


# And a struct that holds a copy of itself over a bigger type, which asks for
# copies even when nothing is made of it.
def holds_deeper():
    return ("struct Box<T> {\n    inner: Box<Box<T>>\n}\n\n"
            "fn main() -> i32 {\n    return 0\n}\n")


# And a struct that holds a copy of itself over a pair of what it was given,
# which stays within the depth and doubles what each copy is written with.
def holds_wider():
    return ("struct P<A, B> {\n    a: A\n    b: B\n}\n\n"
            "struct Boom<T> {\n    next: Boom<P<T, T>>\n}\n\n"
            "fn main() -> i32 {\n    return 0\n}\n")


# The same through a function that calls another over a pair of what it was
# given.
def wider():
    return ("struct P<A, B> {\n    a: A\n    b: B\n}\n\n"
            "fn a<T>(x: T) -> i32 {\n    return b(P(x, x))\n}\n\n"
            "fn b<T>(x: T) -> i32 {\n    return a(x)\n}\n\n"
            "fn main() -> i32 {\n    return a(1)\n}\n")


# And one that asks for two bigger copies of itself, each within the depth:
# two to the thirty-second of them, so what ends it is how many there may be.
def again():
    return ("fn boom<T>(x: T) -> i32 {\n    let o: T? = x\n"
            "    return boom([x]) + boom(o)\n}\n\n"
            "fn main() -> i32 {\n    return boom(1)\n}\n")


# Each function asks for two bigger copies of the next and none of itself, so
# that the copies of all of them together are what ends it.
def copies():
    return ("".join("fn step%d<T>(x: T) -> i32 {\n    let o: T? = x\n"
                    "    return step%d([x]) + step%d(o)\n}\n\n"
                    % (at, at + 1, at + 1) for at in range(15))
            + "fn step15<T>(x: T) -> i32 {\n    return 1\n}\n\n"
            + "fn main() -> i32 {\n    return step0(1)\n}\n")


# The same through a struct: each copy of a function makes more copies of
# the struct than of the next one, so the one past the ceiling is a struct's.
def struct_copies():
    return ("struct Two<A, B> {\n    a: A\n    b: B\n}\n\n"
            + "".join("fn step%d<T>(x: T) -> i32 {\n"
                      "    let left = Two([x], 1)\n"
                      "    let right = Two(1, [x])\n"
                      "    return len(left.a) + len(right.b) + "
                      "step%d(Two(x, 1)) + step%d(Two(1, x))\n}\n\n"
                      % (at, at + 1, at + 1) for at in range(14))
            + "fn step14<T>(x: T) -> i32 {\n    return 1\n}\n\n"
            + "fn main() -> i32 {\n    return step0(1)\n}\n")


def subjects():
    return ("fn main() -> i32 {\n    let a = true\n    return match %s {\n"
            "        %s -> 0\n    }\n}\n"
            % (", ".join("a" for _ in range(9)),
               ", ".join("_" for _ in range(9))))


def combinations():
    return ("enum Four {\n%s\n}\n\nfn main() -> i32 {\n    let a = Four.C0\n"
            "    return match %s {\n        %s -> 0\n    }\n}\n"
            % ("\n".join("    C%d" % i for i in range(4)),
               ", ".join("a" for _ in range(5)),
               ", ".join("_" for _ in range(5))))


# As many fields of the most bytes a value may be as add up past what thirty-two
# bits hold, so that a sum kept in them comes out small enough to be let
# through.
def fields():
    return ("struct Big {\n    cells: [u8; 65535]\n}\n\nstruct Bigger {\n"
            + "".join("    f%d: Big\n" % at for at in range(65538))
            + "}\n\nfn main() -> i32 {\n    return 0\n}\n")


# Each enum holds the one before it twice, so each is twice as many values as
# that and one slot more.
def doubling():
    return ("enum E0 {\n    a\n}\n\n"
            + "".join("enum E%d {\n    a(E%d)\n    b(E%d)\n}\n\n"
                      % (at, at - 1, at - 1) for at in range(1, 41))
            + "fn main() -> i32 {\n    let all: [E40] = array()\n"
              "    return len(all)\n}\n")


def elements():
    return ("struct Big {\n    cells: [i32; 65536]\n}\n\nfn main() -> i32 {\n"
            "    let b: Big = Big(array(4, 0))\n    return 0\n}\n")


# Each value is held to 65535 slots on its own, so what goes past it in a body
# is two values at once: a parameter of 32768 slots and a name holding another
# copy, or the two of them side by side in an array being made.
CUBE = "[[[bool; 32]; 32]; 32]"


def named_slots():
    return ("fn f(c: %s) -> bool {\n    let a = c\n    return a[0][0][0]\n}\n\n"
            "fn main() -> i32 {\n    return 0\n}\n" % CUBE)


def worked_slots():
    return ("fn f(c: %s) -> i32 {\n    let both = [c, c]\n"
            "    return len(both)\n}\n\nfn main() -> i32 {\n    return 0\n}\n"
            % CUBE)
# Two tables of 32768 values each, read in one function, and a number after
# them: every element of a table read where it is written is a value the body
# holds, and an instruction names one in two bytes.
def constants():
    tables = ""
    for name, value in (("X", "true"), ("Y", "false")):
        tables += ("const %sA: [bool; 32] = [%s]\n"
                   "const %sB: [[bool; 32]; 32] = [%s]\n"
                   "const %sC: [[[bool; 32]; 32]; 32] = [%s]\n"
                   % (name, ", ".join([value] * 32),
                      name, ", ".join([name + "A"] * 32),
                      name, ", ".join([name + "B"] * 32)))
    return (tables + "\nfn pick(i: i32) -> i32 {\n"
            "    if XC[i][0][0] && YC[i][1][2] {\n        return 11\n    }\n"
            "    return 7\n}\n\nfn main() -> i32 {\n    return pick(1) - 7\n}\n")


# And more values than one instruction reads: the holes of one piece of text
# are read by one join, which counts what it reads in two bytes. Past that the
# body is past what it works on as well, and was refused twice more, as the
# compiler's mistake and as a build that ran out of memory.
def holes():
    return ("fn main() -> i32 {\n    let n = 1\n    let s = \"%s\"\n"
            "    return len(s)\n}\n" % ("{n}" * 65537))


# A case carries a number in the slot where another has a text, so what is there
# has to be read by the enum that it is of.
def enums():
    return ("".join("enum K%d {\n    a(i32)\n    b(text)\n}\n\n" % at
                    for at in range(300))
            + "fn main() -> i32 {\n    let all = 0\n"
            + "".join("    match K%d.b(\"x\") {\n        a(m) {\n"
                      "            all += m\n        }\n        b(t) {\n"
                      "            all += len(t)\n        }\n    }\n" % at
                      for at in range(300))
            + "    return all - 300\n}\n")


# As many in as many functions, small enough to be written where they are
# called: past the ceiling they are called instead, and the program runs.
def enums_apart():
    return ("".join("enum K%d {\n    a(i32)\n    b(text)\n}\n\n"
                    "fn k%d(n: i32) -> i32 {\n"
                    "    let one = if n > 0 -> K%d.a(n) else -> K%d.b(\"x\")\n"
                    "    return match one {\n        a(m) -> m\n"
                    "        b(_) -> 0\n    }\n}\n\n" % (at, at, at, at)
                    for at in range(300))
            # And handed on, which makes a copy of `twice` while bodies are read.
            + "fn twice(f: fn(i32) -> i32, n: i32) -> i32 {\n"
              "    let all = 0\n    for i in 0..2 {\n        all += f(n)\n"
              "    }\n    return all\n}\n\n"
            + "".join("fn both%d() -> i32 {\n    return twice(k%d, 1)\n}\n\n"
                      % (at, at) for at in range(80))
            + "fn main() -> i32 {\n    let all = 0\n"
            + "".join("    all += k%d(1)\n" % at for at in range(300))
            + "".join("    all += both%d()\n" % at for at in range(80))
            + "    return all - 460\n}\n")


# One a row of the table, found by a phrase out of the row itself, so a row
# nobody has written a program for is a row this names.
# The number is not written here. It is the table's, read out of the row the
# phrase finds, because a number written twice is two places to keep right and
# this list was the one nobody was keeping: the table could say 48 `defer`s
# while the compiler refused at 32, and the comment above said the two were
# held in step.
# The fourth of each row is which command meets it: all but one are refused
# where a program is written, and the blocks a machine holds open at once is met
# by a program that runs.
PROBES = [
    ("names in a function", names, "K0502", "emit"),
    ("names in a function", binding, "K0502", "emit"),
    ("loops one inside another", loops, "K0502", "emit"),
    # Two sentences under one row, one for each.
    ("deep in one body or constant", nesting, "K0215", "emit"),
    ("deep in one body or constant", summed, "K0215", "emit"),
    ("deep in one body or constant", written_in, "K0215", "emit"),
    ("types one inside another, written", nested_types, "K0215", "emit"),
    ("types one inside another, written", worked_types, "K0215", "emit"),
    ("types one inside another, written", held_values, "K0215", "emit"),
    # The other row with two sentences in it: what a loop holds of each.
    ("`break`s in one loop", breaks, "K0502", "emit"),
    ("`break`s in one loop", continues, "K0502", "emit"),
    ("`defer`s in a function", defers, "K0502", "emit"),
    # Two sentences under one row: what a loop reaches back over, and what a
    # jump reaches forward over. Meeting one of them is not meeting the other.
    ("bytes of code a jump reaches", reaches, "K0503", "emit"),
    ("bytes of code a jump reaches", jumps, "K0503", "emit"),
    ("bytes of code a jump reaches", walking, "K0503", "emit"),
    ("`scratch { }` blocks one inside another", blocks, "K0502", "emit"),
    ("`scratch { }` blocks one machine holds open", held, "K0656", "run"),
    ("things one `match` chooses between", subjects, "K0339", "emit"),
    ("types one inside another in a type a generic", deeper, "K0375", "emit"),
    ("types one inside another in a type a generic", holds_deeper, "K0375",
     "emit"),
    ("types a type a generic is copied over", holds_wider, "K0377", "emit"),
    ("types a type a generic is copied over", wider, "K0377", "emit"),
    ("copies of itself a generic function asks for", again, "K0378", "emit"),
    ("copies of generics one program makes", copies, "K0376", "emit"),
    ("copies of generics one program makes", struct_copies, "K0376", "emit"),
    ("combinations one `match` answers", combinations, "K0333", "emit"),
    ("elements a `[T; N]` holds", elements, "K0326", "emit"),
    ("bytes, and slots, in one value", fields, "K0327", "emit"),
    ("values and cases the types of a program are", doubling, "K0327", "emit"),
    ("slots a function's names hold", named_slots, "K0502", "emit"),
    ("slots of values it works on", worked_slots, "K0502", "emit"),
    ("slots of values it works on", holes, "K0502", "emit"),
    ("constant values in one function", constants, "K0502", "emit"),
    ("enum types whose values one function", enums, "K0502", "emit"),
]

# The rows that are not met here: what `len` counts to is a refusal the machine
# makes, and how many names a program asks a host for is one nobody will wait
# for a program to have. Both are met further down this file, in a tree with the
# ceiling lowered.
LOWERED = ("elements an array or a store holds",
           "times a process hands out a place, counting the ones taken back",
           "places in one store",
           "names a program asks the host for",
           "functions in a program", "types a program holds values of")

# The limits a program can run into, each the number a message says and what
# it counts. The compiler's and the machine's own defines are held to the
# numbers below, and every row is met by a program.
rows = [
    ("256", "names in a function, counting its parameters"),
    ("16", "loops one inside another"),
    ("256", "deep in one body or constant"),
    ("128", "types one inside another, written or worked out, and values one "
            "inside another by value"),
    ("32", "`break`s in one loop, and 32 `continue`s"),
    ("32", "`defer`s in a function"),
    ("65535", "bytes of code a jump reaches, or a loop reaches back"),
    ("8", "`scratch { }` blocks one inside another in one body"),
    ("64", "`scratch { }` blocks one machine holds open at once"),
    ("8", "things one `match` chooses between at once"),
    ("256", "combinations one `match` answers, before it needs an `else`"),
    ("32", "types one inside another in a type a generic is copied over"),
    ("4096", "types a type a generic is copied over is written with, each "
             "mention counted"),
    ("16384", "copies of generics one program makes, functions and structs "
              "together"),
    ("256", "copies of itself a generic function asks for from within its own "
            "copies"),
    ("65535", "elements a `[T; N]` holds, and at least one"),
    ("65535", "bytes, and slots, in one value"),
    ("1048576", "values and cases the types of a program are together, every "
                "one written out"),
    ("65535", "slots a function's names hold at once, and slots of values it "
              "works on at once"),
    ("65536", "constant values in one function, counting every element of a "
              "table it reads"),
    ("256", "enum types whose values one function takes apart"),
    ("65536", "names a program asks the host for"),
    ("65536", "functions in a program, counting each copy of a generic"),
    ("65536", "types a program holds values of"),
    ("2147483647", "elements an array or a store holds, and bytes in text"),
    ("16777215", "places in one store"),
    ("1099511627775", "times a process hands out a place, counting the ones "
                      "taken back"),
]
failed = 0
for number, what in rows:
    if any(lowered in what for lowered in LOWERED):
        continue
    if not any(phrase in what for phrase, _, _, _ in PROBES):
        print("limits: nothing runs into `%s`, so its message is one nobody "
              "has seen" % what.strip())
        failed = 1

# The two rows the walk above steps over, because what meets them is a tree
# with the ceiling lowered: the number a program is refused at there is the one
# this file lowered it to and not the table's. What can be held is the define
# the lowering reads, which is where the table's number actually lives -- and
# until now nothing compared the two, so the table could say any number at all
# for either of them.
DEFINED = [
    ("elements an array or a store holds", "src/vm.c", "MAX_COUNTED",
     {"INT32_MAX": "2147483647"}),
    ("times a process hands out a place, counting the ones taken back",
     "src/vm.c", "MOST_STAMPS", {}),
    ("places in one store", "src/vm.c", "MOST_PLACES", {}),
    ("names a program asks the host for", "src/compile.c", "MAX_EXTERNS", {}),
    ("functions in a program", "src/compile.c", "MOST_FUNCTIONS", {}),
    ("types a program holds values of", "src/compile.c", "MOST_LAYOUTS", {}),
    ("slots a function's names hold", "src/compile.c", "MOST_SLOTS",
     {"UINT16_MAX": "65535"}),
    ("constant values in one function", "src/value.h", "KEST_MOST_CONSTANTS",
     {}),
    ("enum types whose values one function", "src/value.h", "KEST_MOST_ENUMS",
     {}),
    ("types one inside another in a type a generic", "src/types.h",
     "KEST_MOST_TYPE_DEPTH", {}),
    ("types a type a generic is copied over", "src/types.h",
     "KEST_MOST_TYPE_SIZE", {}),
    ("deep in one body or constant", "src/ast.h", "KEST_MOST_DEPTH", {}),
    ("copies of generics one program makes", "src/types.h", "KEST_MOST_COPIES",
     {}),
    ("copies of itself a generic function asks for", "src/types.h",
     "KEST_MOST_AGAIN", {}),
    ("values and cases the types of a program are", "src/types.h", "KEST_MOST_SPREAD",
     {}),
]
for phrase, path, define, written_as in DEFINED:
    number = [held for held, what in rows if phrase in what]
    found = re.search(r"#define %s (\S+)" % define,
                      open(os.path.join(WHERE, path)).read())
    if not number or found is None:
        print("limits: `%s` is a row in the table and `%s` is a number in "
              "`%s`, and one of the two is not there" % (phrase, define, path))
        failed = 1
        continue
    value = written_as.get(found.group(1), found.group(1))
    # Written with the width a C constant carries, which the table does not:
    # `16777215u` and `1099511627775ull` are the numbers beside them.
    value = value.rstrip("uUlL")
    if value != number[0]:
        print("limits: the table says %s %s and `%s` is %s"
              % (number[0], phrase.strip(), define, value))
        failed = 1

path = os.path.join(SCRATCH, "apart.kest")
open(path, "w").write(enums_apart())
said = subprocess.run([os.path.join(BUILD_DIR, "kest-debug"), "run", path],
                      capture_output=True, text=True, stdin=subprocess.DEVNULL)
os.remove(path)
if said.returncode != 0:
    print("limits: small functions that take apart one enum type each were "
          "refused where they are called; it said %r"
          % (said.stdout + said.stderr).strip()[:200])
    failed = 1

met = 0
for phrase, program, code, how in PROBES:
    written = [number for number, what in rows if phrase in what]
    if not written:
        print("limits: nothing in the table says `%s`, so there is no number "
              "to hold its message to" % phrase)
        failed = 1
        continue
    number = written[0]
    path = os.path.join(SCRATCH, "one-too-many.kest")
    open(path, "w").write(program())
    said = subprocess.run([os.path.join(BUILD_DIR, "kest"), how, path],
                          capture_output=True, text=True,
                          stdin=subprocess.DEVNULL)
    out = said.stdout + said.stderr
    os.remove(path)
    # The number has to be in what was said and not in where it was said about.
    # What is printed carries the path the program was written at, and that path
    # is a name somebody's temporary directory handed out -- so a number this is
    # looking for can turn up in it for no reason at all, and a check that reads
    # the whole of what was printed passes on a coincidence. A ceiling the words
    # no longer name would then be one nothing catches, now and again, on a
    # machine whose scratch happened to be called the right thing.
    #
    # Every line but that one, rather than the message alone: half of these
    # ceilings say the number in the message and half say it in the suggestion
    # under it, and both are the words somebody reads.
    says = "\n".join(line for line in out.splitlines() if path not in line)
    if code not in out or number not in says:
        print("limits: one too many `%s` is not `%s` with %s in it; it said %r"
              % (phrase, code, number, out.strip()[:120]))
        failed = 1
    # And not the compiler's mistake as well: a program past a ceiling is told
    # the ceiling, and a count that went on past it is not a fault it made.
    elif "a fault in the compiler" in says:
        print("limits: one too many `%s` was told it was a fault in the "
              "compiler as well; it said %r" % (phrase, out.strip()[:200]))
        failed = 1
    else:
        met += 1

print("met %u" % met)
sys.exit(failed)

LIMITS
if [ $? -ne 0 ]; then
    sed '/^met /d' "$scratch/limits"
    exit 1
fi
met=$(sed -n 's/^met //p' "$scratch/limits")

failed=0

# And a ladder walked from the command line rather than from a host, over every
# program in this tree. The ladders above lower a number inside a copy of the
# compiler and walk one program down each; this one hands the compiler its own
# ceiling and walks every program down, which is the same question asked where
# anybody can ask it -- and it is a question nothing asked at all until there
# was a way to say how much room a command may have.
#
# Reading, compiling, running, and being driven: the third is where the
# machine's own ways of running out are -- a heap that cannot grow, a frame that
# cannot be made, a piece of text with nowhere to go -- and it is the one where
# a rung that came back nought is a program that ran, wrote what it writes, and
# answered what it answers. Every example here answers nought, so nought is what
# a rung that did the whole job comes back as.
#
# And the fourth is the one a game is written against: a handler a frame, with a
# heap that grows across frames unless it is thrown away. A program with no
# handler is refused with no ceiling at all and skipped here, so what walks this
# is whatever takes events.
#
# What it holds of a rung is the whole of it: one that came back nought said
# what the same run with no ceiling said, and one that refused said which
# refusal it was. Both halves were broken the day this was written. A `check`
# with no room to work out which module a type belongs to wrote every type of
# every module the program imports, as though the file had declared them, and
# came back nought; and an `emit` whose compiler had no room for a layout wrote
# the program with one fewer layout than it has, and came back nought.
walked_down=0
walked_over=0
for reading in examples/*.kest lib/std/*.kest; do
    for asking in check emit run tick "tick --reset"; do
        # Only what answers with no ceiling at all. A program this command
        # refuses for its own reasons is one every rung refuses for the same
        # reason, and holding those would be holding the refusal rather than
        # the ceiling.
        # Unquoted, because what is walked is a command and the words that go
        # with it: `tick --reset` is one way of asking and `tick` is another,
        # and the two answer differently by the whole of what this is about.
        whole=$($build_dir/kest $asking "$reading" 2>&1 </dev/null) || continue
        # What it cost, which is where the ladder starts: twice that is a
        # ceiling every program here fits inside, and halving reaches one byte.
        # A number read out of the run rather than written here, because what a
        # program costs to read is a thing that moves.
        costs=$($build_dir/kest check --json "$reading" 2>/dev/null </dev/null |
            sed -n 's/.*"cost":\([0-9]*\).*/\1/p')
        if [ -z "$costs" ] || [ "$costs" -le 0 ]; then
            echo "ceilings: \`$reading\` says nothing about what reading it" \
                 "costs, so there is no ladder to walk it down"
            failed=1
            continue
        fi
        walked_over=$((walked_over + 1))
        rung=$((costs * 2))
        while [ "$rung" -gt 0 ]; do
            said=$($build_dir/kest $asking --room "$rung" "$reading" 2>&1 </dev/null)
            why=$?
            walked_down=$((walked_down + 1))
            if [ "$why" -eq 0 ]; then
                if [ "$said" != "$whole" ]; then
                    echo "ceilings: \`kest $asking --room $rung $reading\`" \
                         "came back nought and said something else than the" \
                         "same run with no ceiling:" \
                         "\`$(printf '%s' "$said" | head -1 | cut -c1-60)\`"
                    failed=1
                fi
            else
                case "$said" in
                *"error[K0"*) ;;
                *)
                    # Which covers a rung that was killed as well as one that
                    # came back on its own feet with nothing to say: a signal
                    # is a hundred and twenty-eight and the number of it, and
                    # neither of them named a refusal.
                    echo "ceilings: \`kest $asking --room $rung $reading\`" \
                         "came back $why saying" \
                         "\`$(printf '%s' "$said" | head -1 | cut -c1-60)\`," \
                         "which names no refusal"
                    failed=1
                    ;;
                esac
            fi
            rung=$((rung / 2))
        done
    done
done
if [ "$walked_down" -eq 0 ]; then
    echo "ceilings: no program was walked down a ceiling of its own, so" \
         "nothing here holds one"
    failed=1
fi

# And a program that cannot have done the job, walked down the same band. The
# sweep above reads a rung that ran the whole program and answered what it
# answers as a rung that did what it was asked -- which it is, and which says
# nothing about whether the ceiling it was given was ever applied. This one
# wants sixteen megabytes of array against a ceiling of one, so a rung of it
# that comes back nought is a rung whose ceiling went nowhere.
#
# One did. A machine is built from a question about what the program needs, and
# that question is answered in the build's own arena -- so a program big enough
# that the question runs out of room got no answer, and what this command line
# handed the machine then was nothing at all. Nothing at all is no ceiling: the
# program ran to the end and took thirty times what it had been allowed. The
# three hundred functions are what makes the question dear enough to run out.
{
    at=1
    while [ $at -le 300 ]; do
        printf 'fn f%d(n: i64) -> i64 no.alloc {\n    return n + %d\n}\n\n' \
            "$at" "$at"
        at=$((at + 1))
    done
    printf 'fn main() -> i32 {\n    let xs: [i64] = array()\n'
    printf '    let n: i64 = 0\n    while n < 2000000 {\n'
    printf '        push(xs, f1(n))\n        n += 1\n    }\n'
    printf '    return len(xs) - 2000000\n}\n'
} > "$work/hungry.kest"
# And the other program this walks, which is about the other half of a ceiling:
# what a handler keeps between the frames it is called in. A handler that
# allocates keeps what it allocated until something throws it away, so a ceiling
# a hundred frames fit inside is one two hundred do not -- unless the heap goes
# back between them, which is what `--reset` says to do. Sixty-four elements a
# frame is small enough that one frame fits anywhere and two hundred fit
# nowhere, which is the gap this is walked in.
# And the same shape asking for more than any rung of the ladder in one event,
# which is the other half of the pair: what a ceiling does is refuse, and a
# ceiling that refuses nothing is a ceiling nobody applied. The handler above
# does not meet it, because what a handler keeps nothing of is given back, so
# what is held here is that a handler which keeps nothing runs for as long as it
# is driven, and one that asks for more than there is in one event is refused
# however it is driven.
cat > "$work/greedy.kest" <<'KEST'
fn onEvent(event: i32) -> i32 {
    let kept: [i64] = array()
    let at: i64 = 0
    while at < 100000 {
        push(kept, at)
        at += 1
    }
    return len(kept) - 100000 + event - event
}

fn main() -> i32 {
    return onEvent(1)
}
KEST

cat > "$work/framed.kest" <<'KEST'
fn onEvent(event: i32) -> i32 {
    let kept: [i64] = array()
    let at: i64 = 0
    while at < 64 {
        push(kept, at)
        at += 1
    }
    return len(kept) - 64 + event - event
}

fn main() -> i32 {
    return onEvent(1)
}
KEST

# What each of them costs to compile, which is where its ladder starts. Both go
# through one door, because two readings of one number is one of them quietly
# stopping.
costs_of() {
    $build_dir/kest emit --json "$1" 2>/dev/null </dev/null |
        sed -n 's/.*"cost":\([0-9]*\).*/\1/p'
}
hungry_costs=$(costs_of "$work/hungry.kest")
framed_costs=$(costs_of "$work/framed.kest")
if [ -z "$hungry_costs" ] || [ "$hungry_costs" -le 0 ] ||
   [ -z "$framed_costs" ] || [ "$framed_costs" -le 0 ]; then
    echo "ceilings: a program written here to be walked down a ceiling of its" \
         "own says nothing about what compiling it costs"
    failed=1
else
    step=$hungry_costs
    while [ "$step" -ge 1 ]; do
        rung=$((hungry_costs + step))
        said=$($build_dir/kest run --room $rung "$work/hungry.kest" 2>&1 </dev/null)
        why=$?
        if [ "$why" -eq 0 ]; then
            echo "ceilings: a program wanting sixteen megabytes of heap ran" \
                 "under \`--room $rung\`, so the ceiling it was given went" \
                 "nowhere"
            failed=1
        fi
        step=$((step / 2))
    done

    # And the frames, from both sides. A handler that keeps nothing between
    # events runs to the end under a ceiling several times smaller than what
    # two hundred of its frames would once have come to, with `--reset` and
    # without it: what it made is given back when nothing can reach it. A
    # handler that asks for more than the whole ceiling in
    # one event is refused either way, which is what says the ceiling is
    # applied at all -- a machine given one and never applying it would run
    # both.
    # From nine times what compiling it costs down to twice it, which is a band
    # this program is always inside: it compiled in `framed_costs`, every rung
    # is well above that and what a command keeps back to say things with, and
    # the lowest still leaves several frames of it on the heap while the
    # highest leaves nothing like two hundred. A floor rather than a walk to
    # nothing, because under the band a rung has no heap to speak of and says
    # nothing about what is kept between frames -- two hundred frames and one
    # are refused alike where one of them does not fit.
    framed_rungs=0
    step=$((framed_costs * 8))
    while [ "$step" -ge $((framed_costs * 2)) ]; do
        rung=$((framed_costs + step))
        framed_rungs=$((framed_rungs + 1))
        answered=$($build_dir/kest tick --json --room $rung "$work/framed.kest" 200 \
            2>/dev/null </dev/null)
        kept=$?
        # And what the whole of it came to: what reading and compiling took,
        # what a machine for it took, and what the program was allowed to put
        # on the heap, against what the command was given. `--room` says it is
        # the most a command asks for, all of it, and the build kept a ceiling
        # of the whole number while the program ran -- a second purse the same
        # size as the first, and twenty thousand bytes allowed came to
        # twenty-four thousand spent.
        #
        # Asked of the run that is refused rather than of the one that
        # finishes. Both are given the same arithmetic, and only the refused
        # one has spent what was kept back for saying things -- so only there
        # does the sum come up against what the command was given. The one
        # that finishes never reaches its ceiling at all, because what it made
        # is given back.
        refused=$($build_dir/kest tick --json --room $rung "$work/greedy.kest" 200 \
            2>/dev/null </dev/null)
        spent=$(printf '%s' "$refused" | sed -n 's/.*"cost":\([0-9]*\).*/\1/p')
        grew=$(printf '%s' "$refused" |
            sed -n 's/.*"allowed":\([0-9]*\).*/\1/p')
        # The machine beside them, which is the third of the three: what it
        # cost to make and what it spent saying what happened, weighed together
        # because a wall against the first is a wall against nothing.
        engine=$(printf '%s' "$refused" |
            sed -n 's/.*"machine":{"bytes":\([0-9]*\).*/\1/p')
        # And the widest moment the one that finished reached, which has to be
        # inside what it was allowed: the ceiling said from the other side.
        peak=$(printf '%s' "$answered" | sed -n 's/.*"peak":\([0-9]*\).*/\1/p')
        held=$(printf '%s' "$answered" | sed -n 's/.*,"heap":\([0-9]*\).*/\1/p')
        allowed=$(printf '%s' "$answered" |
            sed -n 's/.*"allowed":\([0-9]*\).*/\1/p')
        if [ -z "$spent" ] || [ -z "$grew" ] || [ -z "$engine" ] ||
           [ -z "$peak" ] || [ -z "$held" ] || [ -z "$allowed" ]; then
            echo "ceilings: a run under \`--room $rung\` says nothing about" \
                 "what it took, so the number it was given holds nothing"
            failed=1
        elif [ $((spent + engine + grew)) -gt "$rung" ]; then
            echo "ceilings: a run allowed $rung bytes took $spent reading and" \
                 "compiling, $engine for a machine and $grew more on the" \
                 "heap, which is $((spent + engine + grew))"
            failed=1
        elif [ "$peak" -gt "$allowed" ]; then
            echo "ceilings: a run allowed $allowed bytes on the heap held" \
                 "$peak at its widest, so the ceiling it was given is kept" \
                 "nowhere"
            failed=1
        fi
        # And that `--reset` does what it says, which is now a thing to read
        # rather than a thing to infer from a refusal: a handler that keeps
        # nothing between events runs either way, so what tells the two apart
        # is the machine saying how many times it threw the heap away.
        threw=$($build_dir/kest tick --reset --json --room $rung "$work/framed.kest" \
            200 2>/dev/null </dev/null |
            sed -n 's/.*"thrown":\([0-9]*\).*/\1/p')
        kept_it=$(printf '%s' "$answered" |
            sed -n 's/.*"thrown":\([0-9]*\).*/\1/p')
        if [ "$threw" != "200" ] || [ "$kept_it" != "0" ]; then
            echo "ceilings: 200 events under \`--reset\` threw the heap away" \
                 "$threw time(s) and 200 without it threw it $kept_it, so" \
                 "throwing the heap away between events did not"
            failed=1
        fi
        if [ "$kept" -ne 0 ]; then
            echo "ceilings: a handler that keeps nothing between events was" \
                 "refused at \`--room $rung\` over 200 of them, so what it" \
                 "made is kept nowhere it can be given back from"
            failed=1
        fi
        $build_dir/kest tick --reset --room $rung "$work/greedy.kest" 200 \
            >/dev/null 2>&1 </dev/null
        greedy_thrown=$?
        if [ -z "$(printf '%s' "$refused" | grep -o '"errors":[1-9]')" ] ||
           [ "$greedy_thrown" -eq 0 ]; then
            echo "ceilings: a handler asking for more than the whole of" \
                 "\`--room $rung\` in one event was not refused, so the" \
                 "ceiling it was given is kept nowhere"
            failed=1
        fi
        step=$((step / 2))
    done
fi

# And what a machine costs, which is the third thing a command pays for and was
# weighed against nothing at all. A program that calls itself has no deepest
# frame, so what it is given is the usual number of slots and the usual depth
# rather than its own -- fifty thousand bytes of machine for nine lines of
# program -- and a command allowed twenty thousand made it and used it and never
# counted it. Weighed now, against what is left after reading and compiling,
# and refused where it does not fit.
cat > "$work/calls-itself.kest" <<'KEST'
fn down(n: i32) -> i32 {
    if n <= 0 {
        return 0
    }
    return down(n - 1) + 1
}

fn main() -> i32 {
    return down(3) - 3
}
KEST
itself_costs=$(costs_of "$work/calls-itself.kest")
if [ -z "$itself_costs" ] || [ "$itself_costs" -le 0 ]; then
    echo "ceilings: a program written here to be walked down a ceiling of its" \
         "own says nothing about what compiling it costs"
    failed=1
else
    # Twice what compiling it costs and less, which is nowhere near what its
    # machine wants: every rung of this is one the machine does not fit in.
    step=$itself_costs
    while [ "$step" -ge $((itself_costs / 4)) ]; do
        rung=$((itself_costs + step))
        # Read by what it said rather than by what it answered: what a run of
        # a program answers is the program's, and a refusal is the only thing
        # a status has to say that this is about.
        said=$($build_dir/kest run --room $rung "$work/calls-itself.kest" 2>&1 </dev/null)
        case "$said" in
        *"error[K0"*) ;;
        *)
            echo "ceilings: a program whose machine costs more than this" \
                 "command was allowed ran under \`--room $rung\` instead of" \
                 "being refused"
            failed=1
            ;;
        esac
        step=$((step / 2))
    done
fi

# And what a run says when it has no room left to say anything with. A
# diagnostic is words written into the arena the stage is working in, so a
# program with something wrong with it, compiled in a ceiling too small to
# write the message in, used to answer that there was not enough memory --
# which is true of the message and says nothing about the program. It says
# both now: the words it was about to say, kept in the list itself where a run
# with nothing left still has somewhere to put them, and then that it ran out.
#
# Sixteenths rather than halves, because the band this happens in is the one
# between reading the file and writing what is wrong with it, and halving walks
# straight over it.
cat > "$work/wrong.kest" <<'KEST'
fn main() -> i32 {
    let x: Nope = 1
    return 0
}
KEST
wrong_costs=$(costs_of "$work/wrong.kest")
if [ -z "$wrong_costs" ] || [ "$wrong_costs" -le 16 ]; then
    echo "ceilings: a program written here to be walked down a ceiling of its" \
         "own says nothing about what compiling it costs"
    failed=1
else
    told=0
    rung=$wrong_costs
    while [ "$rung" -gt 0 ]; do
        said=$($build_dir/kest check --room $rung "$work/wrong.kest" 2>&1 </dev/null)
        case "$said" in
        *"K0301"*"K06"*) told=$((told + 1)) ;;
        esac
        rung=$((rung - wrong_costs / 16))
    done
    if [ "$told" -eq 0 ]; then
        echo "ceilings: no rung of a program with something wrong with it was" \
             "refused for room and still said what was wrong, so what a run" \
             "was about to say when it ran out is kept nowhere"
        failed=1
    fi
fi

reached=0
# Each of the three, and the words it has to say: the number a program can be
# told it has, at the line that asked for one more.
# It adds and gives back rather than filling one, because what runs out is how
# many places a machine has handed out and not how many a store holds: a store
# of one, filled and emptied a thousand times, is a thousand stamps and one
# slot.
cat > "$work/stamping.kest" <<'KEST'
struct Thing {
    n: i32
}

fn main() -> i32 {
    let s: store<Thing> = store()
    for i in 0..1001 {
        let one = add(s, Thing(i))
        let _ = remove(s, one)
    }
    return len(s)
}
KEST

for one in "stamping:this process has handed out 1000 places in stores" \
           "counting:this array holds 100" \
           "holding:this store holds 100" \
           "joining:this text would hold 128"; do
    file=${one%%:*}
    said_it=${one#*:}
    out=$("$work/out/kest" run "$work/$file.kest" 2>&1 </dev/null)
    printf '%s' "$out" > "$scratch"/rung-said
    if grep -q K0630 "$scratch"/rung-said &&
       grep -qF "$said_it" "$scratch"/rung-said; then
        reached=$((reached + 1))
    else
        echo "ceilings: $file.kest was not told it had reached the ceiling"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
done

# And the heap a host fills itself. A lend costs a header and a place in the
# list of what is lent, both on the machine's heap, so a host that lends every
# frame and ends nothing pays for every one of them until the heap goes. What
# it used to get when that ran out was a value with nothing in it and no words
# anywhere: a lend refused because the type is not there and a lend refused
# because there is no room were the same answer, and only one of them is about
# the program.
cat > "$work/holding.kest" <<'KEST'
fn counted(bytes: [u8]) -> i32 no.alloc {
    return len(bytes)
}

fn main() -> i32 {
    let mine: [u8] = array()
    return counted(mine)
}
KEST

cat > "$work/lending.c" <<'HOST'
#include <stdio.h>
#include "kest.h"

int main(int argc, char **argv) {
    (void)argc;
    KestBuild *build = kest_build(argv[1], KEST_BUILD_OPTIONS(.errors = stderr));
    if (build == NULL) {
        return 2;
    }
    KestHost *host = kest_host_new();
    /* Small, so that what runs out is this number rather than the machine. */
    KestLimits limits = {sizeof(KestLimits), 0, 0, 65536, 0};
    KestRuntime *runtime = kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
    kest_host_free(host);
    if (runtime == NULL) {
        kest_build_report(build, stderr, KEST_FORM_TEXT);
        return 2;
    }
    /* Lent and never ended, which is the host mistake this is about. */
    static unsigned char bytes[8];
    for (int i = 0; i < 100000; i++) {
        if (kest_borrow(runtime, bytes, 8, "u8", 1).object == NULL) {
            kest_report(runtime, stdout, KEST_FORM_TEXT);
            return 0;
        }
    }
    printf("a heap of 65536 bytes took a hundred thousand lends\n");
    return 3;
}
HOST

if ! builds lending "lends until it cannot"; then
    failed=1
elif out=$("$work/lending" "$work/holding.kest" 2>&1 </dev/null) &&
     { printf '%s' "$out" > "$scratch"/lent-said; } &&
     grep -q K0643 "$scratch"/lent-said &&
     grep -qF "of its 65536 bytes left" "$scratch"/lent-said &&
     grep -qF "end the ones this host is done with" "$scratch"/lent-said; then
    reached=$((reached + 1))
else
    echo "ceilings: a host that lent until the heap it gave ran out was told" \
         "nothing"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And the least a host may ask a machine to wait before it walks its heap,
# which is a limit from below: one byte under it is no machine and a message
# with the number, and the number itself starts one.
cat > "$work/flooring.c" <<'HOST'
#include <stdio.h>
#include "kest.h"

int main(int argc, char **argv) {
    (void)argc;
    KestBuild *build = kest_build(argv[1], KEST_BUILD_OPTIONS(.errors = stderr));
    if (build == NULL) {
        return 2;
    }
    KestRuntime *under = kest_start(
        build, NULL, KEST_START_OPTIONS(.walk_floor = KEST_LEAST_WALK_FLOOR - 1));
    KestRuntime *at = kest_start(
        build, NULL, KEST_START_OPTIONS(.walk_floor = KEST_LEAST_WALK_FLOOR));
    kest_build_report(build, stdout, KEST_FORM_TEXT);
    int answer = under == NULL && at != NULL ? 0 : 3;
    kest_runtime_free(at);
    kest_runtime_free(under);
    kest_build_free(build);
    return answer;
}
HOST

if ! builds flooring "asks for a walk floor under the least"; then
    failed=1
elif out=$("$work/flooring" "$work/holding.kest" 2>&1 </dev/null) &&
     printf '%s' "$out" | grep -q K0672 &&
     printf '%s' "$out" | grep -qF "after 65535 bytes, and the least is 65536"; then
    reached=$((reached + 1))
else
    echo "ceilings: a host that asked for a walk floor under the least was" \
         "not told the least"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And text a host hands over, which is held to what `len` counts before a byte
# of it is read. A host handed 2,147,483,648 bytes over and the program's `len`
# answered more than an `i32` holds. The command line reading its standard
# input is a host handing text over, and a byte past the lowered ceiling is
# where it is refused.
cat > "$work/handed.kest" <<'KEST'
extern fn Io.read() -> text

fn main() -> i32 {
    return len(Io.read())
}
KEST
out=$(head -c 101 /dev/zero | tr '\0' a |
      "$work/out/kest" run "$work/handed.kest" 2>&1)
printf '%s' "$out" > "$scratch"/handed-said
if grep -q K0630 "$scratch"/handed-said &&
   grep -qF "handed over 101 bytes of text, and \`len\` counts no more than 100" \
       "$scratch"/handed-said; then
    reached=$((reached + 1))
else
    echo "ceilings: text a host handed over past what \`len\` counts was not" \
         "refused with the number"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And a body with more calls of small functions written into it than sixteen bits
# count, in the build that says where memory is written past its end.
awk 'BEGIN {
    print "fn note() {\n}\n\nfn main() -> i32 {"
    for (i = 0; i < 65540; i++) print "    note()"
    print "    return 0\n}"
}' >"$scratch"/carried-often.kest
if ! out=$($build_dir/kest-debug run "$scratch"/carried-often.kest 2>&1 \
        </dev/null); then
    echo "ceilings: a body that 65540 small functions are written into did not run"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And the one the same copy refuses while compiling: how many names a program
# asks the host for. It is met with `emit` rather than `run`, because a program
# refused for one of these has no machine to be run on, and the ceiling is
# reached where the name is called rather than where it is declared: a slot is
# what a call needs and what an instruction names.
cat > "$work/asking-names.kest" <<'KEST'
extern fn Host.one() -> i32
extern fn Host.two() -> i32
extern fn Host.three() -> i32
extern fn Host.four() -> i32
extern fn Host.five() -> i32

fn main() -> i32 {
    return Host.one() + Host.two() + Host.three() + Host.four() + Host.five()
}
KEST

out=$("$work/out/kest" emit "$work/asking-names.kest" 2>&1 </dev/null)
if printf '%s' "$out" | grep -q K0502 &&
   printf '%s' "$out" | grep -qF "at most 4 names"; then
    # Counted with the ones the compiler refuses, because that is what this is:
    # the copy is lowered so that a program can reach it, not so that it
    # happens somewhere else.
    met=$((met + 1))
else
    echo "ceilings: a program asking for one name too many was not refused"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And at its own size, how many types a program holds values of, where the first
# past what an instruction names is an enum with a case made or a function that
# is called through a value: each is told how many there may be, and not that
# memory ran out.
for last in made called; do
    awk -v last=$last 'BEGIN {
        many = 65600
        for (i = 0; i < many; i++) print "struct S" i " {\n    a: i32\n}\n"
        for (f = 0; f < many; f += 200) {
            printf "fn f%d(", f
            for (k = 0; k < 200; k++) printf "%sp%d: S%d", k ? ", " : "", k, f + k
            print ") -> i32 {\n    return 0\n}\n"
        }
        if (last == "made") {
            print "enum E {\n    A(i32)\n    B\n}\n\nfn main() -> i32 {"
            print "    let e = E.A(3)\n    return match e {"
            print "        A(x) -> x\n        B -> 0\n    }\n}"
        } else {
            print "fn one(n: i32) -> i32 {\n    return n\n}\n"
            print "fn through(f: fn(i32) -> i32) -> i32 {\n    return f(1)\n}\n"
            print "fn main() -> i32 {\n    return through(one)\n}"
        }
    }' >"$scratch"/many-types.kest
    out=$($build_dir/kest run "$scratch"/many-types.kest 2>&1 </dev/null)
    case "$out" in
    *K0639*) ;;
    *K0502*"at most 65536 types"*) continue ;;
    esac
    echo "ceilings: a program of 65600 types was not refused for them" \
         "where the last is $last"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
done

# And how many functions a program has and how many types its values are, which
# an instruction names in two bytes as well. Copies of a generic are functions,
# so half of these are.
awk 'BEGIN {
    print "fn same<T>(a: T) -> T {\n    return a\n}\n"
    for (i = 0; i < 100; i++) {
        print "struct S" i " {\n    a: i32\n}\n"
        print "fn f" i "(a: S" i ") -> S" i " {\n    return same(a)\n}\n"
    }
    print "fn main() -> i32 {\n    return 0\n}"
}' >"$work/functions.kest"
awk 'BEGIN {
    print "fn main() -> i32 {\n    return 0\n}\n"
    for (i = 0; i < 199; i++) {
        print "struct S" i " {\n    a: i32\n}\n"
        print "fn f" i "(a: S" i ", b: [S" i "]) {\n}\n"
    }
}' >"$work/types.kest"
for asked in "functions:at most 200 functions" "types:at most 200 types"; do
    out=$("$work/out/kest" emit "$work/${asked%%:*}.kest" 2>&1 </dev/null)
    if printf '%s' "$out" | grep -q K0502 &&
       printf '%s' "$out" | grep -qF "${asked#*:}"; then
        met=$((met + 1))
    else
        echo "ceilings: a program past \`${asked#*:}\` was not refused"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
done

# And the two a machine has rather than a program: how deep calls may nest and
# how much stack there is. Neither needs a lowered ceiling -- a program reaches
# both in a moment -- and neither was reached by anything here, so the two
# messages a host is likeliest to meet were the two nobody had seen.
cat > "$work/nesting.kest" <<'KEST'
fn down(n: i32) -> i32 {
    if n <= 0 {
        return 0
    }
    return 1 + down(n - 1)
}

fn main() -> i32 {
    return down(100000)
}
KEST

# A frame wide enough that the stack runs out before the nesting does, which is
# the same ceiling met from the other side: what a call needs is what it holds
# and not how many of it there are.
{
    echo 'fn down(n: i32) -> i32 {'
    at=0
    while [ $at -lt 120 ]; do
        echo "    let a$at = n + $at"
        at=$((at + 1))
    done
    echo '    if n <= 0 {'
    echo '        return a0'
    echo '    }'
    echo '    return a119 + down(n - 1)'
    echo '}'
    echo
    echo 'fn main() -> i32 {'
    echo '    return down(100000)'
    echo '}'
} > "$work/holding.kest"

# And the same ceiling met through a value rather than by name. A call through
# a function value is a second instruction with a second copy of the check in
# front of it, and the two are the same sentence in the machine and two places
# to leave it out of: taking it out of this one let a program run the machine
# off its own stack, and nothing here had ever gone that way.
cat > "$work/through.kest" <<'KEST'
fn down(n: i32) -> i32 {
    if n <= 0 {
        return 0
    }
    let again: fn(i32) -> i32 = down
    return again(n - 1)
}

fn main() -> i32 {
    return down(100000)
}
KEST

# And the stack met through a value as well, which is the other half of the
# same pair: the machine says "out of stack" in front of a call by name and
# again in front of a call through one, and only the first had ever been
# reached. A frame wide enough that the stack runs out before the nesting does,
# entered through a value.
{
    echo 'fn down(n: i32) -> i32 {'
    at=0
    while [ $at -lt 120 ]; do
        echo "    let a$at = n + $at"
        at=$((at + 1))
    done
    echo '    if n <= 0 {'
    echo '        return a0'
    echo '    }'
    echo '    let again: fn(i32) -> i32 = down'
    echo '    return a119 + again(n - 1)'
    echo '}'
    echo
    echo 'fn main() -> i32 {'
    echo '    return down(100000)'
    echo '}'
} > "$work/holding-through.kest"

# These four are the host's own two numbers, which are not rows of the table on
# purpose: how deep the calls go and how much stack there is are a host's to
# choose, and `kest.h` is where they are written. What is held here is that a
# program reaching either is told which number it reached, by name and through
# a value, which are two instructions with two copies of the guard: either one
# can be taken out with nothing else noticing.
for one in "nesting:calls nest more than 1024 deep" \
           "through:calls nest more than 1024 deep" \
           "holding:more than the 65536 slots of stack there are" \
           "holding-through:more than the 65536 slots of stack there are"; do
    file=${one%%:*}
    said_it=${one#*:}
    out=$($build_dir/kest run "$work/$file.kest" 2>&1 </dev/null)
    if printf '%s' "$out" | grep -q K0602 &&
       printf '%s' "$out" | grep -qF "$said_it"; then
        reached=$((reached + 1))
    else
        echo "ceilings: $file.kest was not told what the machine has"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
done

# And what a machine says it would have needed, which is the other half of
# every one of those four. A host picks the two numbers and the only thing that
# says whether it picked well is the program, so the refusal carries the answer
# -- a number to ask for, or the reason there is not one. The four above are
# programs with no answer, and every one of them is told so; this is the other
# kind, and the command line cannot be the host for it because the command line
# asks first and gets what it asked for. A host that picked too small a number
# is the one that needs telling.
# The innermost body takes a remainder, which can stop a program and so is
# never carried to where it is called: every call in the chain stays a call and
# the chain is five deep however small its bodies are.
cat > "$work/chained.kest" <<'KEST'
fn fifth(n: i32) -> i32 {
    return n % 7 + 1
}

fn fourth(n: i32) -> i32 {
    return fifth(n) + 1
}

fn third(n: i32) -> i32 {
    return fourth(n) + 1
}

fn second(n: i32) -> i32 {
    return third(n) + 1
}

fn first(n: i32) -> i32 {
    return second(n) + 1
}

fn main() -> i32 {
    return first(0)
}
KEST

cat > "$work/narrow.c" <<'HOST'
#include <stdio.h>
#include <stdlib.h>
#include "kest.h"

int main(int argc, char **argv) {
    (void)argc;
    KestBuild *build = kest_build(argv[1], KEST_BUILD_OPTIONS(.errors = stderr));
    if (build == NULL) {
        return 2;
    }
    KestHost *host = kest_host_new();
    /* A host that picks rather than asks, which is what every host did before
       there was anything to ask, and what one does when what it asks about is
       not what it calls. The numbers are this host's arguments so that one
       run is a machine too shallow and another is a machine wide enough. */
    KestLimits limits = {sizeof(KestLimits), (uint32_t)strtoul(argv[2], NULL, 10),
                         (uint32_t)strtoul(argv[3], NULL, 10),
                         (size_t)strtoul(argv[4], NULL, 10), 0};
    KestRuntime *runtime = kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
    kest_host_free(host);
    if (runtime == NULL) {
        return 2;
    }
    KestValue frame[2] = {{0}};
    int32_t main_at = -1;
    kest_entry(runtime, "main", &main_at);
    if (kest_call(runtime, main_at, frame, 2)) {
        printf("ran, answering %lld\n", (long long)frame[0].integer);
        return 0;
    }
    kest_report(runtime, stdout, KEST_FORM_TEXT);
    return 0;
}
HOST

if ! builds narrow "picks its own two numbers"; then
    failed=1
else
    out=$("$work/narrow" "$work/chained.kest" 4096 3 0 2>&1 </dev/null)
    what_it_said=$(printf '%s' "$out" | grep -o "needs .* was given .*" |
                   head -1)
    wanted=$(printf '%s' "$what_it_said" |
             sed -n 's/.* \([0-9]*\) frames.*/\1/p')
    had=$(printf '%s' "$what_it_said" |
          sed -n 's/.*was given [0-9]* and \([0-9]*\).*/\1/p')
    if printf '%s' "$out" | grep -q K0602 &&
       [ -n "$wanted" ] && [ -n "$had" ] && [ "$wanted" -gt "$had" ]; then
        reached=$((reached + 1))
    else
        echo "ceilings: a machine too shallow for a program that has an" \
             "answer did not say what the answer was"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
    # And the same program on a machine given what it was told to give, which
    # is what the number is for: a refusal that names a number nothing can be
    # run with is a refusal a reader cannot act on.
    out=$("$work/narrow" "$work/chained.kest" 4096 "$wanted" 0 2>&1 </dev/null)
    if ! printf '%s' "$out" | grep -qF "ran, answering 5"; then
        echo "ceilings: the number a refusal said to ask for was not enough"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
    # And the same machine with no heap left to work it out on. Working out
    # what a program needs is itself memory, so a machine that has spent its
    # heap and then runs off its stack has run out of both at once, and what
    # it says then is this machine's trouble rather than the program's. Walked
    # down rather than written as one number, because which heap is too small
    # to hold the working out is the arena's arithmetic and not a thing to
    # keep a copy of here.
    said_both=""
    for heap in 256 192 128 96 64 48; do
        out=$("$work/narrow" "$work/chained.kest" 4096 3 "$heap" 2>&1 \
              </dev/null)
        if printf '%s' "$out" | grep -q K0602 &&
           printf '%s' "$out" |
               grep -qF "cannot be worked out with the heap"; then
            said_both=$heap
            break
        fi
    done
    if [ -n "$said_both" ]; then
        reached=$((reached + 1))
    else
        echo "ceilings: a machine with nothing left to work out what it" \
             "needed said something else"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
fi

# And the sixth, which is the one this project talks about most: the heap a
# host says the program may have. There is no way to reach it from a command
# line -- how much heap a program may have is a host's to choose and this one
# does not choose -- so the host that reaches it is written here, the way
# `check.sh` writes the one that asks what came back before anything did.
cat > "$work/spending.kest" <<'KEST'
fn main() -> i32 {
    let many: [i32] = array()
    for i in 0..400000 {
        push(many, i)
    }
    return len(many)
}
KEST

cat > "$work/spending.c" <<'HOST'
#include <stdio.h>
#include <stdlib.h>
#include "kest.h"

int main(int argc, char **argv) {
    (void)argc;
    KestBuild *build = kest_build(argv[1], KEST_BUILD_OPTIONS(.errors = stderr));
    if (build == NULL) {
        return 2;
    }
    KestHost *host = kest_host_new();
    /* The ceiling is this host's second argument, and nought is a host that
       sets none: the same run either way, so what changes is which of the two
       says no. Small enough to be spent while the numbers are still small, so
       what the message says about what was growing is a number a reader can
       hold. */
    KestLimits limits = {sizeof(KestLimits), 0, 0, (size_t)strtoul(argv[2], NULL, 10), 0};
    KestRuntime *runtime = kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
    kest_host_free(host);
    if (runtime == NULL) {
        return 2;
    }
    KestValue frame[2] = {{0}};
    int32_t main_at = -1;
    kest_entry(runtime, "main", &main_at);
    if (kest_call(runtime, main_at, frame, 2)) {
        return 3;
    }
    /* Which of the two refused it, said before the report so that a reader of
       this output has it beside the message rather than after it. A list with
       nothing else in it: a fourth answer stops this host compiling. */
    switch (kest_heap_refused_by(runtime)) {
    case KEST_REFUSED_CEILING:
        printf("refused by a ceiling this host set\n");
        break;
    case KEST_REFUSED_MACHINE:
        printf("refused by the machine underneath\n");
        break;
    case KEST_REFUSED_NOTHING:
        printf("refused by nobody\n");
        break;
    }
    kest_report(runtime, stdout, KEST_FORM_TEXT);
    return 0;
}
HOST

if ! builds spending "spends a heap"; then
    failed=1
elif out=$("$work/spending" "$work/spending.kest" 65536 2>&1 </dev/null) &&
     printf '%s' "$out" | grep -q K0617 &&
     printf '%s' "$out" | grep -qF "of the 65536 bytes it was given" &&
     printf '%s' "$out" | grep -qF "refused by a ceiling this host set" &&
     printf '%s' "$out" | grep -qF "growing to"; then
    reached=$((reached + 1))
else
    echo "ceilings: a heap a host said was all there is was spent in silence"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And the same host with no ceiling at all, on a machine that has less than the
# program wants. The number a host reads is the same number in both, and what
# it does about it is not: a ceiling is a thing to raise and a machine with
# nothing left is not. Which of them it was is a thing the machine knows, and
# the only way to find out it says so is to be refused both ways.
cat > "$work/hungry.kest" <<'KEST'
fn main() -> i32 {
    let all: [i32] = array()
    for i in 0..100000000 {
        push(all, i)
    }
    return len(all)
}
KEST

out=$(ulimit -v 40000 2>/dev/null;
      exec "$work/spending" "$work/hungry.kest" 0 2>&1 </dev/null)
if printf '%s' "$out" | grep -q K0605 &&
   printf '%s' "$out" | grep -qF "refused by the machine underneath"; then
    reached=$((reached + 1))
else
    echo "ceilings: a machine with nothing left was read as a host's own" \
         "ceiling"
    printf '%s\n' "$out" | sed 's/^/    /' | head -6
    failed=1
fi

# And the same thing with nobody's ceiling on it: a program that keeps growing
# an array on a machine that runs out. A host that sets no heap is what the
# command line is, so this needs no host of its own -- what it needs is a
# machine with less memory than the program wants, which is `ulimit -v` again.
# The two numbers are the point: `out of memory` on its own tells a reader
# nothing it did not know, and whether this is a program that wants a gigabyte
# or a machine that has a megabyte left is the whole of what anybody does about
# it.
# Both ways to want more than there is: a thing that grows a bit at a time and
# a thing made in one go. Both end at the same refusal -- what grows asks for a
# bigger block, is told no, and then asks for a new one, which is the same door
# -- and what each says about what it was doing is not the same sentence, so
# both are asked for. Neither had ever been run.
cat > "$work/growing.kest" <<'KEST'
fn main() -> i32 {
    let all: [i32] = array()
    for i in 0..100000000 {
        push(all, i)
    }
    return len(all)
}
KEST

cat > "$work/atonce.kest" <<'KEST'
fn main() -> i32 {
    let all = array(100000000, 0)
    return len(all)
}
KEST

ran_out() {
    out=$(ulimit -v 40000 2>/dev/null;
          exec $build_dir/kest run "$work/$1.kest" 2>&1 </dev/null)
    used=$(printf '%s\n' "$out" |
           sed -n 's/.*has used \([0-9][0-9]*\) bytes.*/\1/p')
    more=$(printf '%s\n' "$out" |
           sed -n 's/.*asked for \([0-9][0-9]*\) more.*/\1/p')
    if printf '%s' "$out" | grep -q K0605 &&
       printf '%s' "$out" | grep -qF "this machine has not got" &&
       printf '%s' "$out" | grep -qF "$2" &&
       [ -n "$used" ] && [ "$used" -ge 0 ] &&
       [ -n "$more" ] && [ "$more" -gt 0 ]; then
        reached=$((reached + 1))
    else
        echo "ceilings: a program ran the machine out of memory $3 and was" \
             "told nothing about it"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
}

ran_out growing "push(all, i)" "a bit at a time"
ran_out atonce "array(100000000, 0)" "in one go"

# And the number a host picks rather than the number a program runs into: a
# stack of four billion slots is sixty-four gigabytes, and a host that asks for
# one used to get nothing back and no word about why. What it means to be
# unable to have it is a machine with less than that, so this asks under one:
# the memory a run may have is cut to a gigabyte and the asking is the same.
cat > "$work/asking.c" <<'HOST'
#include <stdio.h>
#include "kest.h"

int main(int argc, char **argv) {
    (void)argc;
    KestBuild *build = kest_build(argv[1], KEST_BUILD_OPTIONS(.errors = stderr));
    if (build == NULL) {
        return 2;
    }
    KestHost *host = kest_host_new();
    KestLimits limits = {sizeof(KestLimits), 4000000000u, 1024, 0, 0};
    KestRuntime *runtime = kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
    kest_host_free(host);
    if (runtime != NULL) {
        return 3;
    }
    kest_build_report(build, stdout, KEST_FORM_TEXT);
    return 0;
}
HOST

if ! builds asking "asks for too much"; then
    failed=1
else
    out=$(ulimit -v 1000000 2>/dev/null;
          exec "$work/asking" "$work/spending.kest" 2>&1 </dev/null)
    if printf '%s' "$out" | grep -q K0638 &&
       printf '%s' "$out" | grep -qF "4000000000 slots of stack"; then
        reached=$((reached + 1))
    else
        echo "ceilings: a host asked for more stack than there is and was told" \
             "nothing"
        printf '%s\n' "$out" | sed 's/^/    /' | head -6
        failed=1
    fi
fi

# And the ceiling nobody sets: the memory the machine this runs on has. Every
# allocation in this compiler answers NULL when there is none, and every caller
# handles it -- by giving up. What a caller gives up with is a diagnostic
# written into the arena that just refused, so a run with nothing left said
# nothing, came back nought, and read from outside exactly like a program that
# ran and printed nothing. Four levels of `ulimit -v` did that.
#
# So the ladder is walked rather than argued about: from a level where the
# program runs down to the level where the loader itself cannot start, every
# rung either runs or refuses in words. The numbers are this machine's and are
# found rather than written down, because what a run needs is what the C
# library beside it needs too.
# Walked for two programs rather than one. `examples/numbers.kest` only
# computes and `examples/grow.kest` allocates while it runs. The compiler runs
# out before either program fills a heap, but the two still differ in where the
# bands sit. Compiling numbers costs 446082 bytes and
# grow 56600, and their first refusals are eight hundred kilobytes apart, in the
# same place every time they are walked. The level a band starts at is the
# program's own cost rather than what the machine had left, and one program
# cannot show that.
all_rungs=0
all_ranged=0
library_goes=0
all_refused=0
died=0
walked=""

walk_the_ladder() {
    program=$1
    # What to call it in the sentence. Handed over rather than cut off the
    # path, because a name cut off a path is a name with a path in it as far as
    # the check that holds one name to one thing is concerned, and it is right:
    # the two are not the same kind.
    called=$2
    rungs=0
    ranged=0
    refused=0
    runnable=0
    first_refusal=0
    codes=""
    in_order=""
    before=""
    before_stage=0
    level=4000
    while [ $level -le 65536 ]; do
        out=$(ulimit -v $level 2>/dev/null;
              exec $build_dir/kest run "$program" 2>&1 </dev/null)
        # A level the loader cannot map this binary in is not a level the
        # program ran in, and it does not say `error` -- so a walk that read
        # only for that word took the bottom of the ladder for the top of it
        # and then walked no rungs at all. Which of the two happens at a given
        # level depends on how big the binary is, so a compiler that grows by a
        # few hundred kilobytes walks from one into the other: this is where it
        # did, on a machine that was not this one. The walk down already knows
        # these two sentences; this is the same knowledge at the other end.
        case "$out" in
        *"loading shared libraries"*|*"TLS data structures"*)
            level=$((level * 2))
            continue
            ;;
        esac
        if [ -n "$out" ] && [ "${out#*error}" = "$out" ]; then
            runnable=$level
            break
        fi
        level=$((level * 2))
    done
    if [ $runnable -eq 0 ]; then
        echo "ceilings: there is no amount of memory this program runs in"
        failed=1
        return
    fi
    level=$runnable
    while [ $level -ge 1000 ]; do
        out=$(ulimit -v $level 2>/dev/null;
              exec $build_dir/kest run "$program" 2>&1 </dev/null)
        answered=$?
        # Below some level the C library cannot be mapped and this program
        # never starts. That is the machine refusing rather than this compiler,
        # and it is where the ladder ends. Kept, because it is the bottom of
        # every other walk this check makes as well.
        #
        # There are two ways the loader says it, and only one of them mentions
        # a shared library: below the level where it can map one is a level
        # where it cannot make the first thread's own storage, and that says
        # `cannot allocate TLS data structures`. Which of the two a run meets
        # depends on how big the binary is, so a compiler that grows by a few
        # hundred bytes walks from one into the other.
        case "$out" in
        *"loading shared libraries"*|*"TLS data structures"*)
            library_goes=$level
            break
            ;;
        esac
        rungs=$((rungs + 1))
        if [ $answered -eq 0 ] && [ -n "$out" ]; then
            ranged=$((ranged + 1))
        elif [ $answered -ne 0 ] && printf '%s' "$out" | grep -q 'error\[K'; then
            refused=$((refused + 1))
            # Where this program's refusals begin, which is where the room it
            # takes to compile ran out. It is the program's number rather than
            # the machine's: two programs walked here start refusing eight
            # hundred kilobytes apart and each of them in the same place every
            # time.
            if [ $first_refusal -eq 0 ]; then
                first_refusal=$level
            fi
            # And what it refused with. Every rung of this ladder is the
            # compiler running out while it reads a program, not a program
            # running out while it runs: a machine this small never gets as far
            # as a heap. So the codes are the ones this compiler says about
            # itself, and a rung that answered with a program's would be news.
            said=$(printf '%s' "$out" | grep -o 'K[0-9][0-9][0-9][0-9]' | head -1)
            case " $codes " in
            *" $said "*) ;;
            *)
                codes="$codes $said"
                in_order=${in_order:+$in_order then }$said
                ;;
            esac
            # And where on the ladder each of them is. A refusal names the
            # stage that gave way: `K0605` is a program that filled its heap,
            # `K0638` is a machine that cannot be made, `K0639` is a read that
            # cannot finish. The later the stage, the more has already been
            # spent getting to it, so walking down it is the later stage that
            # gives way first and the bands come in that order. A rung saying
            # an earlier stage above one saying a later stage is this compiler
            # having grown somewhere a level cannot say. The order is what
            # another machine reads; the levels are this one's.
            case "$said" in
            K0605) stage=1 ;;
            K0638) stage=2 ;;
            K0639) stage=3 ;;
            *) stage=$before_stage ;;
            esac
            if [ $stage -lt $before_stage ]; then
                echo "ceilings: with ${level}K a rung refused with $said" \
                     "below one that refused with $before, so an earlier" \
                     "stage held on further down the ladder than a later one"
                failed=1
            fi
            before_stage=$stage
            before=$said
        elif [ $answered -ge 128 ]; then
            # A rung that neither ran nor refused, and was killed to boot: a
            # signal is a hundred and twenty-eight and the number of it. What a
            # reader needs is which rung and what it managed to say, not the
            # first one only, so the walk carries on -- one rung dying is told
            # apart from every rung below it dying.
            died=$((died + 1))
            if [ $died -le 3 ]; then
                echo "ceilings: with ${level}K of memory a run died rather" \
                     "than running or refusing: it came back $answered"
                printf '%s\n' "$out" | sed 's/^/    /' | head -3
            fi
            failed=1
        else
            # And a rung that came back on its own feet with nothing to say,
            # which is the shape a refusal takes when the thing that would have
            # said it could not be written down.
            echo "ceilings: with ${level}K of memory a run came back" \
                 "$answered and said:"
            printf '%s\n' "$out" | sed 's/^/    /' | head -3
            failed=1
            break
        fi
        level=$((level - 100))
    done
    # A ladder that never crossed the line walked no rungs that matter: every
    # one of them running is a ladder that started too low to say anything.
    if [ $refused -eq 0 ] || [ $ranged -eq 0 ]; then
        echo "ceilings: $rungs rungs of a ladder from ${runnable}K down," \
             "$ranged of them ran and $refused refused, so the line between" \
             "them was never crossed"
        failed=1
    fi
    # What the ladder is a ladder of: this compiler's own room, not a
    # program's. `K0638` is a machine that cannot have what it was asked for,
    # `K0639` is a run with nothing left to finish in, and `K0605` is the same
    # thing said where a value is made. A program's own `K0617` here would mean
    # a program had got as far as filling a heap at this size, which nothing on
    # this ladder does.
    for said in $codes; do
        case "$said" in
        K0638|K0639|K0605) ;;
        *)
            echo "ceilings: a rung refused with $said, which is not this" \
                 "compiler saying it has run out"
            failed=1
            ;;
        esac
    done
    all_rungs=$((all_rungs + rungs))
    all_ranged=$((all_ranged + ranged))
    all_refused=$((all_refused + refused))
    walked="${walked:+$walked, }$called from ${runnable}K, first"
    walked="$walked refusing at ${first_refusal}K with $in_order"
}

walk_the_ladder examples/numbers.kest numbers.kest
computing=$first_refusal
walk_the_ladder examples/grow.kest grow.kest
allocating=$first_refusal
# And one that asks for a big machine. The compiler works out what a call
# through a value costs, so every program here but one asks for under a hundred
# slots rather than 65536, and the rung where a machine cannot be made (the
# middle of the three bands) never comes for them. `examples/tree.kest` reaches
# itself and still takes the usual numbers, so it is the program that walks
# through all three.
walk_the_ladder examples/tree.kest tree.kest
# Two ladders are two measurements only where they part company. The level a
# band starts at is what the program cost to get that far, so a program that
# costs four hundred kilobytes more to compile starts refusing further up; two
# that start refusing at the same rung are one program walked twice, whatever
# the second one is called.
if [ $computing -eq $allocating ]; then
    echo "ceilings: both ladders started refusing at ${computing}K, which is" \
         "one program walked twice rather than two programs"
    failed=1
fi

# The two numbers this project has for what a program takes: `check-costs.sh`
# weighs compiling in bytes and this weighs it in rungs. Held against each
# other here, over every example the compiler can size a machine for.
#
# They agree where they are about the same thing. A program's first refusal is
# whichever ceiling it reaches first, and they are not one measurement: `K0638`
# is a machine that cannot be made, which is what the program asked for rather
# than what reading it cost, and `K0642` is a program whose standard input
# would not open, which is not memory at all. `K0639` is the reading itself
# running out, and that is the one the bytes are about -- so those are the
# programs weighed, and the rest are left out rather than read as though the
# same thing had happened to them.
#
# Over the thirteen that are left, from 67359 bytes to 629474 and from 4400K to
# 4900K, the rung never falls as the cost rises. That is the two numbers holding
# each other: a program that costs more to read runs out of room to read it
# sooner, and a day when it does not is one of them measuring something else.
read_ran_out=0
# And why each of the others is not weighed, by kind rather than as one number.
# A program leaves this weighing when the ceiling it meets first changes, and
# what that means is a machine that has grown or an input that has moved -- news
# either way, and news nothing could see while every reason it was left out was
# counted as the same reason.
no_answer=0
wanted_a_machine=0
wanted_its_input=0
# And a program whose own run meets the ceiling before its reading does, which
# is a kind of its own rather than a thing gone wrong: a program that makes as
# much as `churn.kest` makes runs out of heap where a small one is still being
# compiled.
ran_out_running=0
refused_anywhere=0
ran_throughout=0
said_nothing=0
# And two programs nobody wrote by hand. Every example is written to show the
# language, and the dearest of them costs about six hundred thousand bytes to
# compile -- one order of magnitude, where a compiler has to hold for several.
# So the check writes its own, costing about ten times the dearest example and
# pushing the rung they refuse at from four thousand to eleven thousand. What
# they are for is the range rather than the programs.
#
# Two of them, because big is not one shape. Measured over five shapes of the
# same source size: a long chain of operators costs 59.85 bytes of this
# compiler's memory for every byte of source, nesting to sixty deep 53.78, one
# long function 46.12, small functions 43.69 and struct declarations 31.86. So
# the two written here are the dearest shape there is and the one the examples
# are mostly made of, which is the widest pair of the five.
#
# How big is asked rather than written down. These were two numbers -- 1300
# functions and 340 chains -- measured once against an example that cost six
# hundred thousand bytes, and every example written since walked toward them: a
# function added to `embed.kest` is a few thousand bytes of the gap, and the day
# the gap closed this check refused for a reason that was nothing to do with
# ceilings. So the dearest example is weighed first and the two programs are
# sized from it, which is the rule the numbers were standing in for.
#
# Every example, including the ones the weighing below leaves out: what these
# two are written to be past is what anybody wrote, and a program this check
# cannot weigh is still a program somebody wrote.
dearest=0
for program in examples/*.kest; do
    cost=$($build_dir/kest emit --json "$program" 2>/dev/null |
           grep -o '"cost":[0-9]*' | head -1 | cut -d: -f2)
    if [ -n "$cost" ] && [ "$cost" -gt "$dearest" ]; then
        dearest=$cost
    fi
done
if [ "$dearest" -eq 0 ]; then
    echo "ceilings: no example said what compiling it costs, so there is" \
         "nothing to write a bigger program than"
    exit 1
fi
# What each of them costs a unit, measured: a chain of thirty terms is about
# 14069 bytes of this compiler's memory and a function of three statements about
# 3816. Eleven times the dearest example rather than ten, because ten is the
# rule and a program written to sit exactly on a rule is one rounding away from
# under it.
#
# These two go stale every time compiling gets cheaper, and they are meant to:
# the examples get cheaper by the same change and the ratio is what moves, so
# the check refuses and says both numbers. They were 4991 and 18855 until the
# token array stopped being taken again at every size, 4214 and 16364
# until where an instruction was written stopped being kept for every byte of
# it, 3816 and 14069 until a node stopped being as wide as its rarest
# inhabitant, and 3106 and 12992 until a token array stopped being
# doubled for a copy it does not make.
steps=$((dearest * 11 / 3280 + 1))
chains=$((dearest * 11 / 12900 + 1))
{
    echo "module steps"
    echo
    at=0
    while [ $at -lt $steps ]; do
        echo "fn step$at(n: i32) -> i32 {"
        echo "    let a = n * $((at % 7 + 1)) + $at"
        echo "    let b = a - n / $((at % 5 + 1))"
        echo "    return a + b"
        echo "}"
        echo
        at=$((at + 1))
    done
    echo "fn main() -> i32 {"
    echo "    let total = 0"
    at=0
    while [ $at -lt $steps ]; do
        echo "    total += step$at($((at % 11)))"
        at=$((at + 1))
    done
    echo "    if total == 0 {"
    echo "        return 1"
    echo "    }"
    echo "    return 0"
    echo "}"
} >"$scratch"/steps.kest
{
    echo "module chains"
    echo
    at=0
    while [ $at -lt $chains ]; do
        echo "fn chain$at(n: i32) -> i32 {"
        printf '    return n * 1'
        times=2
        while [ $times -le 30 ]; do
            printf ' + n * %s' $times
            times=$((times + 1))
        done
        echo
        echo "}"
        echo
        at=$((at + 1))
    done
    echo "fn main() -> i32 {"
    echo "    let total = 0"
    at=0
    while [ $at -lt $chains ]; do
        echo "    total += chain$at(2)"
        at=$((at + 1))
    done
    echo "    if total == 0 {"
    echo "        return 1"
    echo "    }"
    echo "    return 0"
    echo "}"
} >"$scratch"/chains.kest
: >"$scratch"/rungs-reading
: >"$scratch"/rungs-machine
: >"$scratch"/first-refusals
for program in examples/*.kest "$scratch"/steps.kest "$scratch"/chains.kest; do
    said=$($build_dir/kest emit --json "$program" 2>/dev/null)
    case "$said" in
    *'"needs":{"slots":null'*)
        # No answer for what it needs, so its machine is the default one
        # rather than its own and its first ceiling is that default.
        no_answer=$((no_answer + 1))
        continue
        ;;
    esac
    cost=$(printf '%s' "$said" | grep -o '"cost":[0-9]*' | head -1 | cut -d: -f2)
    if [ -z "$cost" ]; then
        said_nothing=$((said_nothing + 1))
        continue
    fi
    # And where it starts refusing, found by halving rather than by walking
    # every rung from the top. A run either runs at a level or refuses at it and
    # there is no third answer between them, so the level where it changes is
    # found in six runs rather than thirty-six. Both walks were run over every
    # example and answered the same for every one of them, which is what makes
    # this the same measurement and not a cheaper one.
    #
    # The two ends are known before the search: a program that refuses at the
    # top of the ladder is one this cannot weigh -- it wants a host, or
    # something that is not there -- and one that still runs at the bottom rung
    # never refuses at all.
    first_refusal=0
    said_first=""
    at_the_top=0
    high=$runnable
    low=$((library_goes + 100))
    out=$(ulimit -v $high 2>/dev/null;
          exec $build_dir/kest run "$program" 2>&1 </dev/null)
    # A program dearer than the ladder's own refuses where the ladder runs, so
    # the top of the search is found rather than taken: doubled until the
    # program runs in it, and a program that runs nowhere is one this cannot
    # weigh.
    while [ $high -lt 65536 ]; do
        if ! printf '%s' "$out" | grep -q 'error\[K'; then
            break
        fi
        high=$((high * 2))
        out=$(ulimit -v $high 2>/dev/null;
              exec $build_dir/kest run "$program" 2>&1 </dev/null)
    done
    if printf '%s' "$out" | grep -q 'error\[K'; then
        at_the_top=1
    else
        # The bottom rung is the lowest level the C library still maps in,
        # which the ladder found. A level under it answers neither way -- the
        # program never starts -- so the bottom is raised until it does, which
        # is nothing on a day the ladder found it and the whole search on a day
        # it did not.
        out=$(ulimit -v $low 2>/dev/null;
              exec $build_dir/kest run "$program" 2>&1 </dev/null)
        while [ $low -lt $high ]; do
            case "$out" in
            *"loading shared libraries"*|*"TLS data structures"*) ;;
            *) break ;;
            esac
            low=$((low + 100))
            out=$(ulimit -v $low 2>/dev/null;
                  exec $build_dir/kest run "$program" 2>&1 </dev/null)
        done
        if printf '%s' "$out" | grep -q 'error\[K'; then
            while [ $((high - low)) -gt 100 ]; do
                middle=$(((high + low) / 200 * 100))
                said_there=$(ulimit -v $middle 2>/dev/null;
                             exec $build_dir/kest run "$program" 2>&1 </dev/null)
                there=$?
                # A rung that was killed reads as a rung that ran, because
                # what this looks at is whether it refused in words and a run
                # that died said none. So the search walks past it and the
                # ladder it reports has a hole where the compiler crashes:
                # `parse.kest` in four and a half megabytes died here every
                # time this check has ever run, and what anybody saw was a
                # line on the standard error of a check that passed.
                if [ $there -ge 128 ]; then
                    echo "ceilings: with ${middle}K of memory \`$program\`" \
                         "died while this looked for where it first refuses:" \
                         "it came back $there"
                    failed=1
                    break
                fi
                if printf '%s' "$said_there" | grep -q 'error\[K'; then
                    low=$middle
                    out=$said_there
                else
                    high=$middle
                fi
            done
            first_refusal=$low
            said_first=$(printf '%s' "$out" |
                         grep -o 'K[0-9][0-9][0-9][0-9]' | head -1)
        fi
    fi
    if [ $at_the_top -eq 1 ]; then
        refused_anywhere=$((refused_anywhere + 1))
        continue
    fi
    # Where this program first refuses, whichever ceiling it met there. Kept
    # for every program rather than only for the weighed ones: what is held
    # against the ladder below is the rung, and which kind a program is
    # counted as depends on the ceiling it meets first, which is a thing about
    # this compiler rather than about the program. A table that held only the
    # weighed would lose the ladder's own program the day it met another
    # ceiling first.
    printf '%s %s\n' "$program" "$first_refusal" >>"$scratch"/first-refusals
    case "$said_first" in
    K0639)
        read_ran_out=$((read_ran_out + 1))
        printf '%s %s %s\n' "$cost" "$first_refusal" "$program" \
               >>"$scratch"/rungs-reading
        ;;
    K0638)
        wanted_a_machine=$((wanted_a_machine + 1))
        printf '%s %s %s\n' "$cost" "$first_refusal" "$program" \
               >>"$scratch"/rungs-machine
        ;;
    K0642) wanted_its_input=$((wanted_its_input + 1)) ;;
    K0605) ran_out_running=$((ran_out_running + 1)) ;;
    "") ran_throughout=$((ran_throughout + 1)) ;;
    *)
        echo "ceilings: $program was left out of the weighing because it" \
             "first said $said_first, which is not a reason this names"
        failed=1
        ;;
    esac
done
# The ordering, asked of each ceiling on its own. Programs that ran out of room
# being read and programs whose machine could not be made are two measurements,
# and each of them is in the same order by bytes as by rungs, but only against
# its own kind: weighed together, two pairs come out the wrong way round.
# What the two numbers say about each other, said rather than held. The dearer
# a program is to compile, the higher up it starts refusing, but not closely:
# `inline.kest`
# costs 387244 bytes and refuses at 4800K while `parse.kest` costs 497408 and
# refuses at 4700K. Near each other the two are about different things. A rung
# is the address space a run peaks at, which is blocks taken and doubled; the
# bytes are what the arena handed out. They agree over an order of magnitude
# and not over a hundred kilobytes, so what is said here is the span rather
# than a rule nothing could break.
span_of() {
    ceiling=$1
    sort -n "$scratch"/rungs-$ceiling >"$scratch"/rungs-by-cost
    # Named for what they are here rather than `cheapest` and `dearest`: the
    # second of those is the dearest example anybody wrote, which the programs
    # this check writes are held against, and one name is one thing.
    span_first=$(head -1 "$scratch"/rungs-by-cost)
    span_last=$(tail -1 "$scratch"/rungs-by-cost)
    if [ -z "$span_first" ] || [ -z "$span_last" ]; then
        return
    fi
    spans="${spans:+$spans, }$ceiling from $(echo "$span_first" | cut -d' ' -f1)"
    spans="$spans bytes at $(echo "$span_first" | cut -d' ' -f2)K to"
    spans="$spans $(echo "$span_last" | cut -d' ' -f1) bytes at"
    spans="$spans $(echo "$span_last" | cut -d' ' -f2)K"
}
spans=""
span_of reading
span_of machine
# And the two dearest of all of them, which are the two written here: they cost
# ten times anything anybody wrote, so they are the dear end of the weighing
# whichever ceiling each of them meets first.
#
# Which ceiling that is, is not theirs to decide. Measured: `steps` runs at
# 11200K, cannot be given a machine at 11100K and 11000K, and cannot be read at
# 10800K; `chains` runs at 10800K and cannot be read at 10700K, with no rung in
# between. Every program has a band where it has been read and the machine
# cannot be made, and the band is narrower than the hundred kilobytes a rung
# is -- so which kind a program is counted as is where the rungs fall against
# its band, not what the program is. That is why this holds the pair rather
# than each kind's own end.
cat "$scratch"/rungs-reading "$scratch"/rungs-machine |
    sort -n | tail -2 | cut -d' ' -f3 >"$scratch"/dearest-two
if [ "$(grep -c 'steps.kest\|chains.kest' "$scratch"/dearest-two)" != "2" ]; then
    echo "ceilings: the two dearest programs weighed are" \
         "$(tr '\n' ' ' <"$scratch"/dearest-two), and the two written here" \
         "for the range cost ten times anything anybody wrote"
    failed=1
fi
# And the two ways of asking, held to each other. `grow.kest` is walked rung by
# rung by the second ladder and found by halving here, and the halving is worth
# having only while it lands where the walk lands. Measured once by hand when it
# was written, which is a measurement that stops being true the day somebody
# rounds the other way; this is what the second ladder's rungs are for now that
# the weighing walks thirty-two programs over the same ground.
halved=$(grep '^examples/grow.kest ' "$scratch"/first-refusals |
         cut -d' ' -f2)
if [ -n "$halved" ] && [ "$halved" != "$allocating" ]; then
    echo "ceilings: walking every rung puts the first refusal of grow.kest at" \
         "${allocating}K and halving puts it at ${halved}K, so the two ways of" \
         "asking do not answer the same"
    failed=1
fi
# And a weighing of nothing weighs nothing: a filter that stops matching leaves
# a check that reads no programs and says the numbers agree. What guards
# against that is that something was weighed at all.
#
# It asked for one of each kind until `examples/boxes.kest` -- the only program
# in the tree that ever met `K0638` before `K0639`, and it met it by costing
# 157063 bytes to compile -- gained twenty lines and moved to the other count.
# It had asked for two of each before that, and moved to one for the same
# reason. Which kind of ceiling a program meets first is a fact about how dear
# that program happens to be to compile, and holding the tree to having one of
# each is holding it to a shape nobody chose. The message itself is held where
# it is made on purpose: a host asking for four thousand million slots of stack
# is above, and it is refused with `K0638` every time this runs.
if [ $read_ran_out -lt 1 ]; then
    echo "ceilings: $read_ran_out program(s) ran out of room being read," \
         "which is not enough to hold what compiling costs against what it" \
         "costs in rungs"
    failed=1
fi
# And the program this check writes for itself, which is there for the range:
# an order of magnitude past the dearest example, where nothing was written by
# hand. One that stopped being big would leave the weighing holding what the
# examples hold and saying it twice.
written=""
for shape in steps chains; do
    # From whichever of the two it landed in, and the first field of the first
    # line: a path with a colon in it would otherwise make `cut` read the
    # middle of a name as a number, and the name is a scratch directory's.
    costs=$(cat "$scratch"/rungs-reading "$scratch"/rungs-machine |
            grep "$shape.kest" | head -1 | cut -d' ' -f1)
    if [ -z "$costs" ] || [ "$costs" -lt $((dearest * 10)) ]; then
        echo "ceilings: the program this check writes as $shape costs" \
             "${costs:-no} bytes to compile and the dearest example costs" \
             "$dearest, which is not the order of magnitude past them it is" \
             "written for"
        failed=1
    fi
    # And what that is for every hundred bytes of the source it came from,
    # which is the one number here that is about the shape rather than the
    # size. Said rather than held: nothing written could be made to put the
    # chain shape under the function shape -- a chain of one term is still
    # dearer per byte than a function of four lines -- so a check holding the
    # order would be a net nobody has seen catch anything.
    source=$(wc -c <"$scratch"/$shape.kest)
    per_hundred=$((costs * 100 / source))
    written="${written:+$written and }$shape at ${costs:-no} bytes,"
    written="$written $per_hundred for every hundred of source"
done
if [ $died -gt 0 ]; then
    echo "ceilings: $died of $all_rungs rungs were killed rather than running" \
         "or refusing"
fi

# And what a compiler says when it has none left, asked of a particular
# nothing. Which message a half-built program gives depends on exactly which
# allocation failed, so a ladder over ceilings meets one of them by luck and
# nothing can be asked of it twice: `examples/inventory.kest` said four
# different things at four rungs, each of them blaming the program for the
# compiler's afternoon. `KEST_REFUSE_AT` refuses the nth allocation in the
# build that checks itself, which is the only way to mean a particular nothing
# -- and what is held here is that a run which says it has run out says that and
# nothing else.
# Three things are asked of every one of them, because an allocation coming
# back with nothing has three ways to go wrong and only one of them says
# anything: a run that refuses and blames the program, a run that dies rather
# than refusing, and a run that answers as though nothing had happened. The
# last is the quietest and the worst -- a program compiled with a piece missing
# and nobody told.
# How many allocations one way of reading one program takes, found rather than
# written down: a number here would be one more thing to keep in step with the
# compiler, and the answer moves every time anything in the tree does. Where a
# run ends is where refusing changes nothing, in what it says and in what it
# comes back as. It was where a run first came back nought, which is also what
# a wrong answer comes back as: `check` with no room to write a type's name
# said `?` for it and came back nought, and that was where every walk of it
# stopped looking.
allocations_of() {
    whole=$($build_dir/kest-debug "$@" 2>&1 </dev/null)
    whole_was=$?
    low=1
    high=200000
    while [ $((high - low)) -gt 1 ]; do
        middle=$(((high + low) / 2))
        said=$(KEST_REFUSE_AT=$middle $build_dir/kest-debug "$@" 2>&1 \
                   </dev/null)
        if [ $? -eq $whole_was ] && [ "$said" = "$whole" ]; then
            high=$middle
        else
            low=$middle
        fi
    done
    echo $high
}

aimed=0
# `machine` is `run` with the compiler's share taken off the front. A program
# that runs spends most of its allocations being read and compiled -- for
# `queue.kest` two thousand two hundred of two thousand eight hundred -- so a
# spread over the whole of it lands eight refusals in the machine and thirty in
# the compiler. These two are the machine's own life and nothing else: the heap
# it hands arrays and text out of, the frames it stands them on, and what it
# needs to say any of it went wrong.
# `tail` is a command with every one of its last allocations refused in turn.
# What a build does once the bodies are compiled -- proving what was emitted
# against what was promised -- takes a handful of allocations at the very end,
# where a spread lands one refusal or none: the proof's first one was refused
# there, answered nothing, and the build went on as though the module had been
# proved. And what `call --json` says the function it called needs is worked
# out last of all: with no room for it, the field said so and the run came back
# as though nothing had happened.
# `emit --c` writes C beside the bytecode from an arena the build does not
# own, which a build stopped partway never gave back. `every` is a command
# with each of its allocations refused in turn, over a program small enough to
# walk whole: a local whose name could not be copied was left in the
# compiler's list without one, three allocations wide in a thousand of `run`,
# and a body that resumes from a `wait` looked it up by name and read through
# it; and `check` wrote `?` for a type whose name it had no room to write and
# came back nought, in eight places of fifteen hundred. `parse`, `lex` and
# `fmt` read a file and nothing else, and a reader that gave up there said
# nothing: `parse` and `lex` printed no tree and no tokens and came back
# nought, and `fmt` said a file it had read whole was not read. `lex` and
# `fmt --json` copied a piece of the file only to end it with a nought, and
# wrote `""` where the copy was refused: `fmt --json` handed an editor an edit
# that replaced a file's changed lines with nothing, and `lex` left every
# comment out. The file `fmt --json` is asked about is one with something to
# change. `check --json` lists the files a build read by the doors a host has
# for it, after a refusal too: a file that was counted before it had a source
# was read there through nothing. Two small files are enough for that.
sed 's/^    /  /' examples/blocks.kest >"$scratch"/unformed.kest
mkdir "$scratch"/two
printf 'module main\n\nimport other\n\nfn main() -> i32 {\n    return other.n()\n}\n' \
    >"$scratch"/two/main.kest
printf 'module other\n\nfn n() -> i32 {\n    return 0\n}\n' \
    >"$scratch"/two/other.kest
for aimed_at in "check examples/inventory.kest" "run examples/queue.kest" \
                "check lib/std/text.kest" "run examples/flags.kest" \
                "emit examples/boxes.kest" "machine examples/words.kest" \
                "machine examples/pieces.kest" "tail emit examples/boxes.kest" \
                "tail call --json examples/vectors.kest steps" \
                "tail check --json examples/host.kest --reaches main" \
                "emit --c examples/boxes.kest" "every run examples/chores.kest" \
                "every check examples/borrow.kest" \
                "every check --json $scratch/two/main.kest" \
                "every parse examples/blocks.kest" \
                "every fmt examples/blocks.kest" \
                "every lex examples/chores.kest" \
                "every lex --json examples/chores.kest" \
                "every fmt --json $scratch/unformed.kest"; do
    how=${aimed_at%% *}
    what=${aimed_at#* }
    from_one=0
    every=0
    if [ "$how" = machine ]; then
        how=run
        # shellcheck disable=SC2086
        from_one=$(allocations_of check $what)
    fi
    last=256
    if [ "$how" = tail ]; then
        how=${what%% *}
        what=${what#* }
        every=1
    fi
    if [ "$how" = every ]; then
        how=${what%% *}
        what=${what#* }
        every=1
        last=0
    fi
    # shellcheck disable=SC2086
    takes=$(allocations_of "$how" $what)
    steps=40
    if [ $every -eq 1 ]; then
        from_one=$((last > 0 && takes > last ? takes - last : 0))
        steps=$((takes - from_one - 1))
    fi
    span=$((takes - from_one))
    step=1
    while [ $step -le $steps ]; do
        if [ $every -eq 1 ]; then
            at_one=$((from_one + step))
        else
            at_one=$((from_one + (span * step) / 41))
        fi
        [ $at_one -lt 1 ] && at_one=1
        # shellcheck disable=SC2086
        said=$(KEST_REFUSE_AT=$at_one $build_dir/kest-debug "$how" $what \
               2>&1 </dev/null)
        answered=$?
        step=$((step + 1))
        # A death is not a status here. The build that checks itself catches
        # the signal and writes a report, and what it comes back as is one --
        # the same number a refusal comes back as. So what says one from the
        # other is the report.
        case "$said" in
        *AddressSanitizer*|*"Sanitizer:"*)
            echo "ceilings: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` killed it rather than being refused by it"
            printf '%s\n' "$said" | sed -n '2,4p' | sed 's/^/    /'
            failed=1
            continue
            ;;
        esac
        if [ $answered -ge 128 ]; then
            echo "ceilings: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` killed it: it came back $answered rather" \
                 "than saying it had run out"
            failed=1
            continue
        fi
        if [ $answered -eq 0 ]; then
            # shellcheck disable=SC2086
            if [ "$said" = "$($build_dir/kest-debug "$how" $what 2>&1 \
                                  </dev/null)" ]; then
                echo "ceilings: refusing allocation $at_one of $takes in" \
                     "\`kest $how $what\` changed nothing it said, so a" \
                     "piece of the work went missing and the answer came" \
                     "back anyway"
            else
                echo "ceilings: refusing allocation $at_one of $takes in" \
                     "\`kest $how $what\` came back nought saying something" \
                     "a whole run does not, which is a wrong answer"
                printf '%s\n' "$said" | head -3 | sed 's/^/    /'
            fi
            failed=1
            continue
        fi
        aimed=$((aimed + 1))
        blamed=$(printf '%s' "$said" | grep -o 'K[0-9][0-9][0-9][0-9]' |
                 grep -v -e K0639 -e K0658 | sort -u | tr '\n' ' ')
        if [ -n "$blamed" ]; then
            echo "ceilings: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` made it say ${blamed}before it said it" \
                 "had run out, and a compiler with no room left has nothing to" \
                 "say about a program"
            failed=1
        elif ! printf '%s' "$said" | grep -q -e K0639 -e K0658; then
            # And a refusal that says nothing about room: `fmt` told its
            # reader a file it had read whole was not read, in a sentence
            # with no code at all, which the line above lets through.
            echo "ceilings: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` came back $answered without saying it" \
                 "had run out"
            printf '%s\n' "$said" | head -3 | sed 's/^/    /'
            failed=1
        fi
    done
done
if [ $aimed -eq 0 ]; then
    echo "ceilings: no allocation of any program could be" \
         "refused, so nothing here asked what a compiler says when it has" \
         "none left"
    failed=1
fi

# And one allocation refused with every one after it given, which is what a
# ceiling does to a large one: a stage that stopped without a word went unseen,
# since the walks above refuse what comes after it too. A program that is wrong
# is never let through, and never said to be the compiler's own fault, which is
# what it is when a body nobody checked is compiled and the proof refuses it.
# Its own mistake is said or that the room ran out, and nothing else.
{
    printf 'module wrong\n\nfn main() -> i32 {\n    return gives()\n}\n\n'
    printf 'fn takes(x: i32) {\n}\n\nfn gives() -> i32 {\n}\n'
} >"$scratch"/wrong.kest
{
    printf 'module copied\n\nstruct Pair<T> {\n    a: T\n    b: T\n}\n\n'
    printf 'fn one(x: i32) -> i32 {\n    return x\n}\n\n'
    printf 'fn one(x: f32) -> f32 {\n    return x\n}\n\n'
    printf 'fn twice<T>(x: T, y: T) -> Pair<T> {\n    return Pair(x, y)\n}\n\n'
    printf 'fn drops<T>(x: T) -> i32 {\n}\n\n'
    printf 'fn main() -> i32\n    ensures result >= 0 {\n'
    printf '    let p = twice(one(one(1)), 2)\n'
    printf '    return p.a + drops(p)\n}\n'
} >"$scratch"/copied.kest
alone=0
for wrong in wrong copied; do
    takes=$(allocations_of run "$scratch"/$wrong.kest)
    at_one=1
    while [ $at_one -lt "$takes" ]; do
        said=$(KEST_REFUSE_ONE=$at_one $build_dir/kest-debug run \
               "$scratch"/$wrong.kest 2>&1 </dev/null)
        answered=$?
        other=$(printf '%s' "$said" | grep -o 'error\[K[0-9]*\]' |
                grep -v -e K0316 -e K0639 | sort -u | tr '\n' ' ')
        case "$said" in *AddressSanitizer*|*"Sanitizer:"*) other=died ;; esac
        if [ $answered -ne 1 ] || [ -n "$other" ]; then
            echo "ceilings: refusing allocation $at_one alone in" \
                 "\`kest run\` of a wrong program came back $answered" \
                 "saying ${other:-nothing of it}"
            failed=1
        fi
        alone=$((alone + 1))
        at_one=$((at_one + 1))
    done
done

# The same under a ceiling, with a program that asks for much at once: the
# answers kept for three thousand calls of one of two functions outgrow their
# table by half a megabyte. They stand in a function that takes a block and is
# never called, which is checked and not compiled, so all that is left to do
# after that refusal is small.
{
    printf 'module large\n\nfn main() -> i32 {\n    return gives()\n}\n\n'
    printf 'fn one(x: i32) -> i32 {\n    return x\n}\n\n'
    printf 'fn one(x: f32) -> f32 {\n    return x\n}\n\n'
    printf 'fn never(x: i32, body: block(i32) -> i32) {\n'
    line=0
    while [ $line -lt 3000 ]; do
        echo '    one(one(x))'
        line=$((line + 1))
    done
    printf '}\n\nfn gives() -> i32 {\n}\n'
} >"$scratch"/large.kest
low=200000
high=8000000
while [ $((high - low)) -gt 1024 ]; do
    middle=$(((high + low) / 2))
    case "$($build_dir/kest run --room $middle "$scratch"/large.kest 2>&1 \
            </dev/null)" in
    *K0316*) high=$middle ;;
    *) low=$middle ;;
    esac
done
rung=0
while [ $rung -lt 160 ]; do
    room=$((high - rung * 4096))
    said=$($build_dir/kest run --room $room "$scratch"/large.kest 2>&1 \
           </dev/null)
    answered=$?
    other=$(printf '%s' "$said" | grep -o 'error\[K[0-9]*\]' |
            grep -v -e K0316 -e K0658 | sort -u | tr '\n' ' ')
    if [ $answered -ne 1 ] || [ -n "$other" ]; then
        echo "ceilings: \`kest run --room $room\` of a wrong program that asks" \
             "for much at once came back $answered saying" \
             "${other:-nothing of it}"
        failed=1
    fi
    alone=$((alone + 1))
    rung=$((rung + 1))
done

# And a ceiling on work, which may end a build anywhere, and gives it no more
# memory from there on: in the middle of a `try`, whose values are taken off a
# stack that has nothing on it by then, in a walk whose name there is no room
# to keep, in a body with no other, and in a proof that begins a body anew.
# Under all but what it takes a build says that the work ran out.
{
    printf 'module tries\n\nenum Read<T> failure {\n    ok got(T)\n'
    printf '    shut\n}\n\nfn read() -> Read<i32> {\n    return Read.got(1)\n'
    printf '}\n\nfn again() -> Read<i32> {\n    try read()\n'
    printf '    return Read.got(1)\n}\n\nfn main() -> i32 {\n'
    printf '    match again() {\n        got(x) {\n            return x - 1\n'
    printf '        }\n        else {\n            return 1\n        }\n    }\n}\n'
} >"$scratch"/tries.kest
walks_beside() {
    names=$1
    printf 'module walks\n\nstruct Body {\n    x: i32\n    y: i32\n    z: i32\n'
    printf '}\n\nenum Held {\n    some([Body]'
    at=0
    while [ $at -lt "$names" ]; do printf ', i32'; at=$((at + 1)); done
    printf ')\n    other\n}\n\nfn make() -> Held {\n    return Held.other\n}\n\n'
    printf 'fn first() -> i32 {\n    match make() {\n        some(bodies'
    at=0
    while [ $at -lt "$names" ]; do printf ', n%s' $at; at=$((at + 1)); done
    printf ') {\n            for b in bodies {\n                return b.x\n'
    printf '            }\n        }\n        else {\n        }\n    }\n'
    printf '    return 0\n}\n\nfn main() -> i32 {\n    return first()\n}\n'
}
walks_beside 0 >"$scratch"/walks.kest
ended=0
for program in "$scratch"/tries.kest "$scratch"/walks.kest \
               test/regress/given-back-and-put.kest \
               test/regress/turned.kest; do
    takes=$($build_dir/kest emit --json "$program" 2>/dev/null |
            grep -o '"work":[0-9]*' | cut -d: -f2)
    if [ "${takes:-0}" -lt 100 ]; then
        echo "ceilings: \`$program\` does not say what compiling it takes"
        failed=1
        continue
    fi
    given=1
    step=$((takes > 10000 ? takes / 200 : takes > 1000 ? 5 : 1))
    while [ $given -lt "$takes" ]; do
        said=$($build_dir/kest-debug emit --work $given "$program" 2>&1 \
               >/dev/null </dev/null)
        answered=$?
        case "$answered $said" in
        # Nothing is wrong with the program, so that is all there is to say.
        # A loop is tried in a form that may not fit, and what that form was
        # told goes with it, where the work runs out in it too.
        "1 "*error?K*error?K*) wrong=yes ;;
        "1 "*K0666*) wrong= ;;
        *) wrong=yes ;;
        esac
        if [ -n "$wrong" ]; then
            echo "ceilings: \`kest emit --work $given\` of" \
                 "\`$(basename "$program")\` came back $answered saying" \
                 "\`$(printf '%s' "$said" | grep -m1 '[a-z]')\`"
            failed=1
        fi
        ended=$((ended + 1))
        given=$((given + step))
    done
done

# The mistakes that are counted are the ones that are listed, where a form was
# taken back with what it was told and the work ended in it.
for given in 7000 8000 8500 9000; do
    if ! $build_dir/kest-debug check --json --work $given \
            test/regress/turned.kest 2>/dev/null </dev/null |
            python3 -c '
import json, sys
said = json.load(sys.stdin)
listed = sum(one["severity"] == "error" for one in said["diagnostics"])
sys.exit(listed != said["errors"])'; then
        echo "ceilings: \`check --json --work $given\` of \`turned.kest\`" \
             "counts other errors than it lists"
        failed=1
    fi
done

# The same walk with no name left for it, which no ceiling has a part in: as
# many as a function may have are held by the arm it stands in.
walks_beside 254 >"$scratch"/walks.kest
if ! $build_dir/kest-debug run "$scratch"/walks.kest >/dev/null 2>&1; then
    echo "ceilings: a walk that is the last name a function may have is refused"
    failed=1
fi
walks_beside 255 >"$scratch"/walks.kest
said=$($build_dir/kest-debug check "$scratch"/walks.kest 2>&1 &&
       $build_dir/kest-debug emit "$scratch"/walks.kest 2>&1 >/dev/null)
case "$said" in
*K0502*"holds at most 256 names"*) ;;
*)
    echo "ceilings: a walk with no name left for it said" \
         "\`$(printf '%s' "$said" | grep -m1 '[a-z]')\`"
    failed=1
    ;;
esac

# And a file with no room to read it, which the walk above cannot ask: it
# refuses every allocation from one on, so what was said about the file was
# refused too, and the run said it had run out for that reason instead. Under a
# ceiling of half the file, the file is refused and what is said about it is
# not, and every command said the file could not be read.
half=$(($(wc -c <examples/numbers.kest) / 2))
for how in fmt parse lex check run; do
    said=$($build_dir/kest-debug $how --room $half examples/numbers.kest 2>&1 \
           </dev/null)
    answered=$?
    case "$said" in
    *K0701*)
        echo "ceilings: \`kest $how --room $half examples/numbers.kest\`" \
             "said the file could not be read, when there was no room to"
        failed=1
        ;;
    *K0658*)
        if [ $answered -ne 1 ]; then
            echo "ceilings: \`kest $how --room $half examples/numbers.kest\`" \
                 "came back $answered with no room for the file"
            failed=1
        fi
        ;;
    *)
        echo "ceilings: \`kest $how --room $half examples/numbers.kest\`" \
             "did not say it had no room for the file"
        failed=1
        ;;
    esac
done

# And a project's manifest with no room to read it, which was taken for no
# manifest: the sources it names were never looked under, and an import from
# one of them said it could not be read. The manifest here is bigger than the
# ceiling and the program is not, so what is asked is that the manifest is
# refused as the room running out.
mkdir -p "$scratch"/project/src "$scratch"/project/vendor/shapes
{
    printf 'project p\nentry src/main.kest\nsource src\nsource vendor\n'
    line=0
    while [ $line -lt 400 ]; do
        echo "# line $line of a manifest bigger than the room it is read in"
        line=$((line + 1))
    done
} >"$scratch"/project/kest.project
cat >"$scratch"/project/vendor/shapes/area.kest <<'EOF'
module shapes.area

fn square(side: i32) -> i32 {
    return side * side
}
EOF
cat >"$scratch"/project/src/main.kest <<'EOF'
module main

import std.io
import shapes.area

fn main() {
    let four = area.square(2)
    io.print("square {four}")
}
EOF
manifest=$(wc -c <"$scratch"/project/kest.project)
for how in check run; do
    said=$(cd "$scratch"/project && $build_dir/kest-debug $how \
               --room $((manifest * 2 / 3)) src/main.kest 2>&1 </dev/null)
    answered=$?
    case "$said" in
    *K0701*)
        echo "ceilings: \`kest $how\` with no room for its project's" \
             "manifest said an import could not be read"
        failed=1
        ;;
    *K0658*)
        if [ $answered -ne 1 ]; then
            echo "ceilings: \`kest $how\` with no room for its project's" \
                 "manifest came back $answered"
            failed=1
        fi
        ;;
    *)
        echo "ceilings: \`kest $how\` with no room for its project's" \
             "manifest did not say it had no room"
        printf '%s\n' "$said" | head -3 | sed 's/^/    /'
        failed=1
        ;;
    esac
done

# And a file a program reads with no room on its heap for the text. The door
# handed back the empty piece `kest_text` writes when it cannot copy, and the
# machine refused that as text that did not come from it (`K0652`): this
# command line blamed as a broken host for the heap having no room. The
# ceiling is the file's own size, which compiling the program fits under and
# the text cannot.
mkdir -p "$scratch"/reading
head -c 1000000 /dev/zero | tr '\0' 'a' >"$scratch"/reading/big.txt
cat >"$scratch"/reading/reads.kest <<'KEST'
module reads

import std.os

fn main() -> i32 {
    if os.read("big.txt") == none {
        return 2
    }
    return 0
}
KEST
said=$(cd "$scratch"/reading &&
       $build_dir/kest-debug run --room 1000000 reads.kest 2>&1 </dev/null)
answered=$?
case "$answered:$said" in
*K0652*)
    echo "ceilings: a file read with no room for its text blamed the host"
    failed=1
    ;;
1:*K0662*"would not take what it read"*) ;;
*)
    echo "ceilings: a file read with no room for its text came back" \
         "$answered and did not say the door could not hand it over"
    printf '%s\n' "$said" | head -3 | sed 's/^/    /'
    failed=1
    ;;
esac

# And the command line's own memory, which it takes from `malloc` rather than
# an arena, so neither walk above reaches it. Three places went on without what
# they asked for: `kest test` ran the part of a project's tests it had room to
# list and answered for them as all of them, `build --release` made no binary
# and said nothing, and `tick` said nothing here takes events. A shim refuses
# one `malloc`, `calloc` or `realloc` of a size only that place asks for, the
# first, second and so on in turn; each run has to answer what the run with
# nothing refused answers, or say it had no room and come back 1. Only where a
# shared library can be put in front of the C library's, which is Linux here.
if [ "$(uname -s)" = Linux ] && command -v "${CC:-cc}" >/dev/null 2>&1; then
    mkdir -p "$scratch"/own
    cat >"$scratch"/own/refuse.c <<'C'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>

static void *(*real_malloc)(size_t);
static void *(*real_calloc)(size_t, size_t);
static void *(*real_realloc)(void *, size_t);
static long size = -1;
static long nth = 0;
static long seen = 0;
static int from = 0;
static int ready = 0;
static char early[4096];
static size_t early_used = 0;

static void setup(void) {
    if (ready != 0) {
        return;
    }
    ready = -1;
    real_malloc = (void *(*)(size_t))dlsym(RTLD_NEXT, "malloc");
    real_calloc = (void *(*)(size_t, size_t))dlsym(RTLD_NEXT, "calloc");
    real_realloc = (void *(*)(void *, size_t))dlsym(RTLD_NEXT, "realloc");
    const char *s = getenv("REFUSE_SIZE");
    const char *n = getenv("REFUSE_NTH");
    size = s != NULL ? atol(s) : -1;
    nth = n != NULL ? atol(n) : 0;
    /* And every one of that size from the nth on, for a refusal a machine
       would otherwise get past by asking again. */
    from = getenv("REFUSE_FROM") != NULL;
    ready = 1;
}

/* Only this process: a C compiler `build --release` starts would otherwise be
   refused too, and say so as the compiler failing. */
__attribute__((constructor)) static void alone(void) {
    setup();
    unsetenv("LD_PRELOAD");
}

static int refused(size_t asked) {
    if (ready != 1 || (long)asked != size) {
        return 0;
    }
    return from ? ++seen >= nth : ++seen == nth;
}

void *malloc(size_t asked) {
    setup();
    return refused(asked) ? NULL : real_malloc(asked);
}

void *calloc(size_t count, size_t each) {
    if (ready == -1) {
        void *at = early + early_used;
        early_used += (count * each + 15) & ~(size_t)15;
        memset(at, 0, count * each);
        return at;
    }
    setup();
    return refused(count * each) ? NULL : real_calloc(count, each);
}

void *realloc(void *at, size_t asked) {
    setup();
    return refused(asked) ? NULL : real_realloc(at, asked);
}

void free(void *at) {
    static void (*real_free)(void *);
    if ((char *)at >= early && (char *)at < early + sizeof early) {
        return;
    }
    if (real_free == NULL) {
        real_free = (void (*)(void *))dlsym(RTLD_NEXT, "free");
    }
    real_free(at);
}
C
    if "${CC:-cc}" -shared -fPIC -o "$scratch"/own/refuse.so \
           "$scratch"/own/refuse.c -ldl 2>"$scratch"/own/made; then
        # A project of seven tests, one failing, with a name of a length
        # nothing else here asks for.
        long=failing_test_with_a_name_nothing_else_has
        mkdir -p "$scratch"/own/project/src "$scratch"/own/project/tests
        printf 'project own\nentry src/main.kest\nsource src\ntests tests\n' \
            >"$scratch"/own/project/kest.project
        for one in t1 t2 t3 t4 t5 t6 $long; do
            answer=0
            [ $one = $long ] && answer=1
            printf 'module %s\n\nfn main() -> i32 {\n    return %s\n}\n' \
                $one $answer >"$scratch"/own/project/tests/$one.kest
        done
        sed 's/^module t1$/module main/' "$scratch"/own/project/tests/t1.kest \
            >"$scratch"/own/project/src/main.kest
        own_walk() {
            # $1 is the size refused, the rest the command, run in the project.
            refuse_size=$1
            shift
            whole=$(cd "$scratch"/own/project && "$build_dir"/kest "$@" 2>&1 \
                    </dev/null)
            whole_was=$?
            rm -f "$scratch"/own/project/main
            for refuse_nth in 1 2 3 4 5 6 7 8; do
                said=$(cd "$scratch"/own/project &&
                       LD_PRELOAD="$scratch"/own/refuse.so \
                       REFUSE_SIZE=$refuse_size REFUSE_NTH=$refuse_nth \
                       "$build_dir"/kest "$@" 2>&1 </dev/null)
                answered=$?
                rm -f "$scratch"/own/project/main
                if [ $answered -eq $whole_was ] && [ "$said" = "$whole" ]; then
                    continue
                fi
                case "$answered:$said" in
                1:*K0639*) ;;
                *)
                    echo "ceilings: \`kest $*\` with the $refuse_nth" \
                         "allocation of $refuse_size bytes refused came back" \
                         "$answered and did not say it had no room"
                    printf '%s\n' "$said" | tail -2 | sed 's/^/    /'
                    failed=1
                    ;;
                esac
            done
        }
        own_walk $((${#long} + 5 + 7)) test
        own_walk $((${#long} + 5 + 7)) test --json
        own_walk 5 build --release src/main.kest
        own_walk $((1237 * 4)) tick "$(pwd)"/examples/events.kest 1237
        # And a machine's ground, where a program's values live, which is
        # 632 bytes on a 64-bit Linux and taken once a machine. A machine
        # started without it took the first value the program made as the heap
        # being full: "the program has used 0 bytes and this asked for 0 more".
        # A refusal that lands nowhere checks nothing, so the first one has to
        # be said as no room; when the ground changes size, so does this.
        numbers="$(pwd)"/examples/numbers.kest
        own_walk 632 run "$numbers"
        grounded=$(cd "$scratch"/own/project &&
                   LD_PRELOAD="$scratch"/own/refuse.so \
                   REFUSE_SIZE=632 REFUSE_NTH=1 \
                   "$build_dir"/kest run "$numbers" 2>&1 \
                   </dev/null)
        case "$?:$grounded" in
        1:*K0639*) ;;
        *)
            echo "ceilings: a machine refused the 632 bytes of its ground" \
                 "did not say it had no room; if the ground is no longer 632" \
                 "bytes, this check names the wrong size"
            printf '%s\n' "$grounded" | tail -2 | sed 's/^/    /'
            failed=1
            ;;
        esac
        # And the lists a `scratch { }` block keeps: the blocks open, which
        # grows to eight of 24 bytes, and what the block took, which grows from
        # 32 to 64 places of 8. Neither said what it had asked for, so a
        # machine with no room for one said the program had asked for nought
        # more. Each is refused from its first ask on, and has to be said
        # with its size.
        cat >"$scratch"/own/lists.kest <<'KEST'
module lists

fn main() -> i32 {
    let seen = 0
    scratch {
        for i in 0..40 {
            let line = "number {i}"
            seen += len(line)
        }
    }
    if seen == 0 {
        return 1
    }
    return 0
}
KEST
        for size in 192 512; do
            named=no
            for refuse_nth in 1 2 3 4 5 6 7 8; do
                said=$(LD_PRELOAD="$scratch"/own/refuse.so REFUSE_FROM=1 \
                       REFUSE_SIZE=$size REFUSE_NTH=$refuse_nth \
                       "$build_dir"/kest run "$scratch"/own/lists.kest \
                       2>&1 </dev/null)
                case "$said" in
                *"asked for 0 more"*)
                    echo "ceilings: a scratch block with no room for $size" \
                         "bytes of its list said the program asked for none"
                    failed=1
                    ;;
                *"asked for $size more"*) named=yes ;;
                esac
            done
            if [ $named = no ]; then
                echo "ceilings: no run refused a scratch block's list of" \
                     "$size bytes; if the list is no longer that size, this" \
                     "check names the wrong one"
                failed=1
            fi
        done

        # And the doors that keep a world across a reload, which take theirs
        # the same way. A reload with no room to copy what `save` answered
        # said `save` did not answer bytes, and a watch list with no room for
        # it watched nothing, so no edit was ever noticed. The host says how
        # many files the program was read from, which is how big the list is.
        cat >"$scratch"/own/held.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

int main(int argc, char **argv) {
    KestHost *host = kest_host_new();
    if (host == NULL || argc < 2) {
        return 2;
    }
    if (strcmp(argv[1], "files") == 0) {
        KestBuild *build =
            kest_build("examples/held.kest", NULL);
        uint32_t many = 0;
        while (build != NULL && kest_build_read(build, many) != NULL) {
            many++;
        }
        printf("%u\n", many);
        kest_build_free(build);
        return 0;
    }
    if (strcmp(argv[1], "value") == 0) {
        printf("%zu\n", sizeof(KestValue));
        return 0;
    }
    /* The program's own text handed back in. The first time, the machine
       writes down where each piece of it is, sixteen bytes a piece. */
    if (strcmp(argv[1], "texts") == 0) {
        static const char program[] = "module own\n\nfn word() -> text {\n"
                                      "    return \"near\"\n}\n\n"
                                      "fn heard(t: text) -> i32 {\n"
                                      "    return len(t)\n}\n";
        const KestFile files[] = {{"own.kest", program, sizeof(program) - 1}};
        KestBuild *build =
            kest_build_from(files, 1, NULL);
        KestRuntime *runtime =
            build == NULL ? NULL : kest_start(build, host, NULL);
        KestValue frame[2] = {{0}, {0}};
        int32_t word = -1;
        int32_t heard = -1;
        kest_entry(runtime, "word", &word);
        kest_entry(runtime, "heard", &heard);
        if (runtime == NULL || !kest_call(runtime, word, frame, 2)) {
            printf("not started\n");
            return 0;
        }
        bool took = kest_call(runtime, heard, frame, 2);
        printf("%s\n", took ? "taken" : "refused");
        if (!took) {
            kest_report(runtime, stdout, KEST_FORM_TEXT);
        }
        kest_runtime_free(runtime);
        kest_build_free(build);
        kest_host_free(host);
        return 0;
    }
    /* A world `save` walks a frame a cell, made deeper than the frames a
       machine has when its walk cannot say how many it needs. */
    bool deep = strcmp(argv[1], "deep") == 0 && argc > 2;
    /* A door that gives a type of its own, which a reload holds to what it
       reaches. */
    bool row = strcmp(argv[1], "row") == 0 && argc > 2;
    KestHeld *held = kest_held_new(deep || row ? argv[2] : "examples/held.kest", host, NULL);
    KestValue cells = {.integer = deep ? 2000 : 57};
    if (held == NULL || !kest_held_begin(held, "begin", &cells, 1)) {
        printf("not held\n");
        return 0;
    }
    KestValue answer[4];
    if (row && !kest_held_call(held, "list", NULL, 0, answer)) {
        printf("not called\n");
        return 0;
    }
    if (strcmp(argv[1], "watch") == 0) {
        printf("changed %d\n", kest_held_changed(held) ? 1 : 0);
    } else if (strcmp(argv[1], "twice") == 0) {
        /* No more heap than the world holds, and reloaded twice: `save` is
           refused the same bytes both times. */
        KestRuntime *runtime = kest_held_runtime(held);
        kest_heap_allow(runtime, kest_heap_used(runtime));
        for (int i = 0; i < 2; i++) {
            char said[256] = "";
            bool again = kest_held_reload(held, NULL, said, sizeof(said));
            printf("reloaded %d: %s\n", again ? 1 : 0, said);
        }
    } else {
        char said[256] = "";
        bool again = kest_held_reload(held, argc > 2 && !deep ? argv[2] : NULL,
                                      said, sizeof(said));
        printf("reloaded %d: %s\n", again ? 1 : 0, said);
    }
    kest_held_free(held);
    kest_host_free(host);
    return 0;
}
C
        if "${CC:-cc}" -O1 -Iinclude -o "$scratch"/own/held \
               "$scratch"/own/held.c "$build_dir"/libkest.a -lm \
               2>"$scratch"/own/made; then
            # A machine with no room to write down where the program's own
            # text is refused text of it handed back as though the host had
            # written a length that ran past it. It is no room, and said so.
            # How many pieces the program and what it reaches hold is not
            # written here, so each count up to eight is refused in turn.
            texts_short=no
            texts=$("$scratch"/own/held texts 2>&1)
            if [ "$texts" != taken ]; then
                echo "ceilings: the program's own text handed back with room" \
                     "said \`$texts\`"
                failed=1
            fi
            for pieces in 1 2 3 4 5 6 7 8; do
                for refuse_nth in 1 2 3 4; do
                    texts=$(LD_PRELOAD="$scratch"/own/refuse.so \
                            REFUSE_SIZE=$((pieces * 16)) \
                            REFUSE_NTH=$refuse_nth \
                            "$scratch"/own/held texts 2>&1)
                    case "$texts" in
                    *"which the text there cannot be"*)
                        echo "ceilings: the program's own text handed back" \
                             "with no room blamed its length: \`$texts\`"
                        failed=1
                        ;;
                    *"K0605"*"no room to find which"*) texts_short=yes ;;
                    esac
                done
            done
            if [ $texts_short = no ]; then
                echo "ceilings: no run refused the room to write down where" \
                     "the program's own text is"
                failed=1
            fi
            files=$("$scratch"/own/held files)
            noticed=no
            for refuse_nth in 1 2 3 4 5 6 7 8; do
                said=$(LD_PRELOAD="$scratch"/own/refuse.so \
                       REFUSE_SIZE=$((files * 16)) REFUSE_NTH=$refuse_nth \
                       "$scratch"/own/held watch 2>&1)
                case "$said" in
                "changed 1") noticed=yes ;;
                "changed 0" | "not held") ;;
                *)
                    echo "ceilings: a held world with its watch list refused" \
                         "said \`$said\`"
                    failed=1
                    ;;
                esac
            done
            if [ $noticed = no ]; then
                echo "ceilings: a held world with no room to watch its" \
                     "files never said they changed"
                failed=1
            fi
            # What `save` answers is the turn and a byte a cell; the list a
            # machine keeps a host's handles in starts at eight values; and a
            # program whose world is three slots, reloaded under one of two,
            # is handed it in a wider frame than any call before it.
            value=$("$scratch"/own/held value)
            sed -e 's/^module examples.held$/module grown/' \
                -e 's/^    turns: \[i32\]$/    turns: [i32]\n    more: [i32]/' \
                -e 's/World(cells, array(1, 0))/World(cells, array(1, 0), array(1, 0))/' \
                -e 's/World(cells, array(1, turn))/World(cells, array(1, turn), array(1, 0))/' \
                examples/held.kest >"$scratch"/own/grown.kest
            for asked in "$((4 + 57))" "$((8 * value))" \
                         "$((3 * value)) $scratch/own/grown.kest"; do
                for refuse_nth in 1 2 3 4 5 6 7 8; do
                    # shellcheck disable=SC2086
                    said=$(set -- $asked
                           LD_PRELOAD="$scratch"/own/refuse.so \
                           REFUSE_SIZE=$1 REFUSE_NTH=$refuse_nth \
                           "$scratch"/own/held reload ${2:-} 2>&1)
                    case "$said" in
                    *"did not answer bytes"* | *"would not make a world"*)
                        echo "ceilings: a reload with no room blamed the" \
                             "program: \`$said\`"
                        failed=1
                        ;;
                    esac
                done
            done
            # And a second reload with no more room than the first. What a
            # refusal asked for was what told no room from `save`'s answer,
            # and a refusal of the same size leaves it where it was, so the
            # second reload blamed the program.
            said=$("$scratch"/own/held twice 2>&1)
            case "$said" in
            *"did not answer bytes"* | *"reloaded 1"*)
                echo "ceilings: a second reload with no room did not say so:" \
                     "\`$(printf '%s' "$said" | tr '\n' ' ')\`"
                failed=1
                ;;
            esac
            if [ "$(printf '%s\n' "$said" | grep -c "no room to call")" != 2 ]
            then
                echo "ceilings: two reloads with no room to call \`save\`" \
                     "said \`$(printf '%s' "$said" | tr '\n' ' ')\`"
                failed=1
            fi
            # And a `save` that nests deeper than the machine's frames, which
            # are room the way its heap is: a host that gives more lets the
            # same program through. The reload said `save` did not answer
            # bytes, because only a heap or a lend was counted as no room.
            cat >"$scratch"/own/deep.kest <<'KEST'
module deep

import std.bytes

struct World {
    cells: [u8]
}

fn begin(many: i32) -> World {
    return World(array(many, u8(0)))
}

fn put(out: [u8], w: World, i: i32) {
    if i < len(w.cells) {
        bytes.putU8(out, w.cells[i])
        put(out, w, i + 1)
    }
}

fn save(w: World) -> [u8] {
    let out: [u8] = array()
    put(out, w, 0)
    return out
}

fn restore(saved: [u8]) -> World {
    return World(saved)
}

fn main() -> i32 {
    return 0
}
KEST
            said=$("$scratch"/own/held deep "$scratch"/own/deep.kest 2>&1)
            case "$said" in
            *"reloaded 0: "*"no room to call"*) ;;
            *)
                echo "ceilings: a reload whose \`save\` nests deeper than" \
                     "the machine's frames said \`$said\`"
                failed=1
                ;;
            esac
            # And a world that reaches sixteen thousand structs, each through
            # an array in the one before it, on the smallest stack a thread
            # that compiles may have.
            awk 'BEGIN {
                for (i = 0; i < 16000; i++)
                    printf "struct S%d {\n    next: [S%d]\n}\n\n", i, i + 1
                print "struct S16000 {\n    last: i32\n}\n"
                print "fn begin(many: i32) -> S0 {\n    return S0(array())\n}\n"
                print "fn list(s: S0) -> [S1] {\n    return s.next\n}\n"
                print "fn save(s: S0) -> [u8] {\n    return array()\n}\n"
                print "fn restore(saved: [u8]) -> S0 {\n    return begin(0)\n}"
            }' >"$scratch"/own/row.kest
            said=$(ulimit -s 512; "$scratch"/own/held row \
                   "$scratch"/own/row.kest 2>&1)
            case "$said" in
            "reloaded 1: "*) ;;
            *)
                echo "ceilings: a reload of a world that reaches a long row" \
                     "of structs said \`$said\`"
                failed=1
                ;;
            esac
        else
            echo "ceilings: the host that keeps a world did not build"
            sed 's/^/    /' "$scratch"/own/made | head -3
            failed=1
        fi
    else
        echo "ceilings: the shim that refuses the command line's own memory" \
             "did not build"
        sed 's/^/    /' "$scratch"/own/made | head -3
        failed=1
    fi
fi

# And the most a door reads into one piece of text (`KEST_MOST_READ`). The
# buffer a file or the standard input is read into doubles as it fills, and
# where sizes are 32 bits wide that wrapped past 2 GiB: `realloc` was asked for
# nothing and what it gave back was written past. The limit stops short of it,
# and a build may set it smaller, which is how it is reached here: the command
# line and the host `emit --c` writes, each built with a limit of 8192, read a
# file of exactly that many bytes and refuse one of a byte more with the
# number, as they do the standard input.
if command -v "${CC:-cc}" >/dev/null 2>&1 && [ -f "$build_dir"/libkest.a ]; then
    mkdir -p "$scratch"/most
    head -c 8192 /dev/zero | tr '\0' 'a' >"$scratch"/most/fits.txt
    head -c 8193 /dev/zero | tr '\0' 'a' >"$scratch"/most/over.txt
    cat >"$scratch"/most/reads.kest <<'KEST'
module reads

import std.os

fn main() -> i32 {
    if let got = os.read("fits.txt") {
        if len(got) != 8192 {
            return 2
        }
    } else {
        return 1
    }
    if os.read("over.txt") != none {
        return 3
    }
    return 0
}
KEST
    cat >"$scratch"/most/stdin.kest <<'KEST'
module stdin

extern fn Io.read() -> text

fn main() -> i32 {
    let all = Io.read()
    if len(all) != 8192 {
        return 1
    }
    return 0
}
KEST
    most_lib="$(pwd)"/lib/
    if "${CC:-cc}" -std=c11 -O1 -Iinclude -DKEST_MOST_READ=8192 \
           -o "$scratch"/most/kest \
           src/main.c "$build_dir"/libkest.a -lm 2>"$scratch"/most/made &&
       "$build_dir"/kest emit --c "$scratch"/most/reads.kest \
           >"$scratch"/most/reads.c 2>>"$scratch"/most/made &&
       "${CC:-cc}" -std=c11 -O1 -Iinclude -DKEST_MOST_READ=8192 \
           -o "$scratch"/most/reads "$scratch"/most/reads.c \
           "$build_dir"/libkest.a -lm 2>>"$scratch"/most/made; then
        for how in "kest run reads.kest" "reads" \
                   "kest run stdin.kest <fits.txt" \
                   "kest run stdin.kest <over.txt"; do
            said=$(cd "$scratch"/most && KEST_LIB=$most_lib &&
                   export KEST_LIB && eval "./$how" 2>&1)
            answered=$?
            case "$how:$answered:$said" in
            *"<fits.txt:0:"*) ;;
            *"stdin.kest <fits.txt:"*)
                echo "ceilings: \`$how\` with the limit at 8192 came back" \
                     "$answered"
                failed=1
                ;;
            *":1:"*K0662*"more than 8192 bytes"*) ;;
            *)
                echo "ceilings: \`$how\` with the limit at 8192 did not refuse" \
                     "8193 bytes with the number: came back $answered"
                printf '%s\n' "$said" | head -3 | sed 's/^/    /'
                failed=1
                ;;
            esac
        done
    else
        echo "ceilings: a command line and a host with a smaller limit on" \
             "what a door reads did not build"
        sed 's/^/    /' "$scratch"/most/made | head -3
        failed=1
    fi
fi

# And every arena taken, refused in turn. Taking one is asking the host for its
# first block, which none of the refusals above is aimed at, so each stage that
# works in an arena of its own had never been seen told no -- and two of them
# answered wrong: the verifier said the compiler had written something wrong,
# and a build whose trees had nowhere to go read nothing, said nothing, and ran
# as though it had run the program. Walked until one is refused that changes
# nothing, and then past it, because an arena refused and quietly done without
# is the thing this is looking for and looks the same as the end. Every
# command that takes an arena is walked, because each takes its first one
# somewhere of its own: `lsp` and `dap` came back with nothing said, `new` and
# `doctor` with the machine's word for a heap that was full, `hostile` blamed
# the file, and a machine with nowhere for its bookkeeping told the host to
# ask for less stack. A command with no memory says it has none, and nothing
# else: no code but those three is an answer here. `new` makes its project in
# a directory emptied before every run, since one that is already there is
# refused for a reason of its own. A body that resumes is walked on its own,
# because the two names after `resumes` were read back in an arena of their
# own: with it refused, `fmt` printed the function without them and came back
# nought, the checker blamed its `wait` and the compiler blamed the checker.
arenas=0
for aimed_at in "run examples/vectors.kest" "emit examples/boxes.kest" \
                "fmt examples/chores.kest" "check examples/chores.kest" \
                "run examples/chores.kest" \
                "check lib/std/text.kest" "run examples/queue.kest" \
                "fmt examples/boxes.kest" "doc examples/inventory.kest" \
                "tick examples/events.kest 3" "call examples/vectors.kest steps" \
                "profile examples/queue.kest" "test examples/flags.kest" \
                "hostile examples/host.kest" "emit --c examples/boxes.kest" \
                "doctor ." "lsp" "dap" "new $scratch/made/game"; do
    how=${aimed_at%% *}
    what=${aimed_at#"$how"}
    what=${what# }
    if [ "$how" = new ]; then
        rm -rf "$scratch"/made
        mkdir "$scratch"/made
    fi
    # shellcheck disable=SC2086
    whole=$($build_dir/kest-debug "$how" $what 2>&1 </dev/null)
    at_one=1
    past=0
    while [ $past -lt 3 ] && [ $at_one -le 64 ]; do
        if [ "$how" = new ]; then
            rm -rf "$scratch"/made
            mkdir "$scratch"/made
        fi
        # shellcheck disable=SC2086
        said=$(KEST_REFUSE_ARENA=$at_one $build_dir/kest-debug "$how" $what \
               2>&1 </dev/null)
        answered=$?
        if [ $answered -eq 0 ] && [ "$said" = "$whole" ]; then
            past=$((past + 1))
            at_one=$((at_one + 1))
            continue
        fi
        if [ $past -gt 0 ]; then
            echo "ceilings: refusing arena $((at_one - past)) of" \
                 "\`kest $how $what\` changed nothing it said, and one after" \
                 "it did, so a stage went without the arena and said nothing"
            failed=1
            break
        fi
        arenas=$((arenas + 1))
        case "$said" in
        *AddressSanitizer*|*"Sanitizer:"*)
            echo "ceilings: refusing arena $at_one of \`kest $how $what\`" \
                 "killed it"
            failed=1
            ;;
        *"error[K04"*)
            echo "ceilings: refusing arena $at_one of \`kest $how $what\`" \
                 "was said as the compiler's own mistake:" \
                 "\`$(printf '%s' "$said" | grep -m1 'error\[K04' | cut -c1-70)\`"
            failed=1
            ;;
        *"error[K0"*)
            if [ $answered -ge 128 ] || [ $answered -eq 0 ]; then
                echo "ceilings: refusing arena $at_one of" \
                     "\`kest $how $what\` came back $answered"
                failed=1
            fi
            blamed=$(printf '%s' "$said" | grep -o 'K[0-9][0-9][0-9][0-9]' |
                     grep -v -e K0639 -e K0658 -e K0705 | sort -u |
                     tr '\n' ' ')
            if [ -n "$blamed" ]; then
                echo "ceilings: refusing arena $at_one of" \
                     "\`kest $how $what\` made it say ${blamed}rather than" \
                     "that it had no memory"
                failed=1
            fi
            ;;
        *)
            echo "ceilings: refusing arena $at_one of \`kest $how $what\`" \
                 "came back $answered and named no refusal"
            failed=1
            ;;
        esac
        at_one=$((at_one + 1))
    done
done
if [ $arenas -eq 0 ]; then
    echo "ceilings: no arena of any program could be refused"
    failed=1
fi

# And where the standard library is, which is worked out with `malloc` before
# any arena is taken. Each of those is refused in turn: no room to look in one
# place was read as the library not being there, and the lookup went on to the
# next place and named a library that was not the one beside the program, so a
# run that had run out blamed an import. Asked by a path, by a bare name found
# on `PATH`, which walks every directory on it, and by `doctor`, which said
# `NOT found` for a library it had no room to look in.
mallocs=0
for aimed_at in "path run examples/vectors.kest" \
                "bare run examples/vectors.kest" "path doctor ."; do
    called=${aimed_at%% *}
    what=${aimed_at#"$called" }
    command=$build_dir/kest-debug
    [ "$called" = bare ] && command=kest-debug
    # shellcheck disable=SC2086
    whole=$(PATH="$build_dir:$PATH" "$command" $what 2>&1 </dev/null)
    at_one=1
    past=0
    while [ $past -lt 3 ] && [ $at_one -le 64 ]; do
        # shellcheck disable=SC2086
        said=$(KEST_REFUSE_MALLOC=$at_one PATH="$build_dir:$PATH" \
               "$command" $what 2>&1 </dev/null)
        answered=$?
        if [ "$said" = "$whole" ]; then
            past=$((past + 1))
            at_one=$((at_one + 1))
            continue
        fi
        if [ $past -gt 0 ]; then
            echo "ceilings: refusing the library lookup's allocation" \
                 "$((at_one - past)) in \`kest $what\` ($called) changed" \
                 "nothing it said, and one after it did"
            failed=1
            break
        fi
        mallocs=$((mallocs + 1))
        blamed=$(printf '%s' "$said" | grep -o 'K[0-9][0-9][0-9][0-9]' |
                 grep -v -e K0639 | sort -u | tr '\n' ' ')
        if [ $answered -eq 0 ] || [ $answered -ge 128 ] || [ -n "$blamed" ] ||
           ! printf '%s' "$said" | grep -q K0639; then
            echo "ceilings: refusing the library lookup's allocation $at_one" \
                 "in \`kest $what\` ($called) came back $answered saying" \
                 "${blamed:-nothing about room}"
            printf '%s\n' "$said" | head -3 | sed 's/^/    /'
            failed=1
        fi
        at_one=$((at_one + 1))
    done
done
if [ $mallocs -eq 0 ]; then
    echo "ceilings: no allocation of the library lookup could be refused"
    failed=1
fi

# And the deepest a message to an editor's server may nest. Reading one level
# is one frame of the stack, so a message nested without end ran the stack out
# and the server with it, whatever memory there was. Both servers are asked at
# the deepest, where the request is answered as usual, one level past it, where
# the message is refused the way one that is not JSON is and the number is
# said, and far past it, where the same refusal has to come back rather than a
# crash. The adapter cannot answer what it did not read, so it says so in the
# debug console. The number is read from `wire.h` rather than written here.
deepest=$(sed -n 's/^#define KEST_WIRE_DEEPEST \([0-9]*\)$/\1/p' src/wire.h)
nested=$(python3 - "$build_dir"/kest-debug "${deepest:-0}" <<'PY'
import json, subprocess, sys

command, deepest = sys.argv[1], int(sys.argv[2])


def framed(text):
    body = text.encode()
    return b"Content-Length: %d\r\n\r\n" % len(body) + body


def heard(out):
    said, at = [], 0
    while True:
        head = out.find(b"Content-Length: ", at)
        blank = out.find(b"\r\n\r\n", head)
        if head < 0 or blank < 0:
            return said
        many = int(out[head + 16:blank])
        said.append(json.loads(out[blank + 4:blank + 4 + many]))
        at = blank + 4 + many


def lists(levels):
    return "[" * levels + "]" * levels


def lsp(levels):
    # The message is an object and its `params` another, so the lists inside
    # bring it to `levels` in all.
    asked = ('{"jsonrpc":"2.0","id":1,"method":"workspace/symbol",'
             '"params":{"query":"","deep":%s}}' % lists(levels - 2))
    shut = '{"jsonrpc":"2.0","id":2,"method":"shutdown"}'
    ran = subprocess.run([command, "lsp"], capture_output=True, timeout=120,
                         input=framed(asked) + framed(shut))
    return ran, heard(ran.stdout)


def dap(levels):
    asked = ('{"seq":1,"type":"request","command":"threads",'
             '"arguments":{"deep":%s}}' % lists(levels - 2))
    shut = '{"seq":2,"type":"request","command":"disconnect","arguments":{}}'
    ran = subprocess.run([command, "dap"], capture_output=True, timeout=120,
                         input=framed(asked) + framed(shut))
    return ran, heard(ran.stdout)


wrong = []
if deepest < 3:
    wrong.append("wire.h names no deepest")
for levels, read in ((deepest, True), (deepest + 1, False), (200000, False)):
    ran, said = lsp(levels)
    if ran.returncode != 0 or b"Sanitizer" in ran.stderr:
        wrong.append("lsp came back %d at %d deep" % (ran.returncode, levels))
        continue
    first = said[0] if said else {}
    if read and (first.get("id") != 1 or "result" not in first):
        wrong.append("lsp did not answer a message %d deep" % levels)
    if not read and (first.get("id", 0) is not None or
                     first.get("error", {}).get("code") != -32700 or
                     str(deepest) not in first["error"].get("message", "")):
        wrong.append("lsp did not refuse a message %d deep saying %d" %
                     (levels, deepest))
    if not any(one.get("id") == 2 for one in said):
        wrong.append("lsp stopped answering after a message %d deep" % levels)
    ran, said = dap(levels)
    if ran.returncode != 0 or b"Sanitizer" in ran.stderr:
        wrong.append("dap came back %d at %d deep" % (ran.returncode, levels))
        continue
    answered = [one.get("request_seq") for one in said
                if one.get("type") == "response"]
    told = [one["body"]["output"] for one in said
            if one.get("event") == "output" and
            one.get("body", {}).get("category") == "important"]
    if read and 1 not in answered:
        wrong.append("dap did not answer a message %d deep" % levels)
    if not read and (1 in answered or
                     not any(str(deepest) in one for one in told)):
        wrong.append("dap did not say it left a message %d deep unread, "
                     "saying %d" % (levels, deepest))
    if 2 not in answered:
        wrong.append("dap stopped answering after a message %d deep" % levels)
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$nested" != "yes" ]; then
    echo "ceilings: the deepest a message to lsp or dap nests: $nested"
    failed=1
fi

if [ $failed -eq 0 ]; then
    # What the ladder walked, said so that another machine reads the same
    # sentence with its own numbers: from where this program first runs down to
    # where the C library can no longer be mapped, every rung ran or refused
    # and none died. The counts are this machine's and the sentence is not.
    echo "every ceiling is a message at the line that asked:" \
         "$reached while running, $met while compiling, and a ladder for each" \
         "of three programs down to where the library stops being mappable --" \
         "$walked -- $all_rungs rungs in all, $all_ranged run and" \
         "$all_refused refused in words, and none died, and the bytes" \
         "compiling costs read beside the rungs it costs -- $spans -- over" \
         "$read_ran_out program(s) that ran out of room being read and" \
         "$wanted_a_machine that could not be given a machine, two of them" \
         "written here in the two shapes furthest apart, $written against" \
         "$dearest for the dearest example anybody wrote -- beside" \
         "$wanted_its_input that wanted an input, $ran_out_running whose own" \
         "run met the ceiling before their reading did, $no_answer with no" \
         "answer for what they need, $refused_anywhere refused wherever they" \
         "are run, $ran_throughout that ran at every rung and $said_nothing" \
         "that said nothing about what they cost, and a ladder of its own" \
         "under every program this command line reads --" \
         "$walked_down rung(s) over $walked_over of them, each either saying" \
         "what it says with no ceiling at all or naming the refusal it met," \
         "and what a handler keeps between the frames it is called in held" \
         "from both sides over $framed_rungs rung(s), and $told rung(s) where" \
         "a run with no room to write what was wrong wrote it anyway --" \
         "all of it measured on the machine this ran on, and" \
         "$aimed allocation(s) refused one at a time over seven ways of" \
         "reading six programs, two of them the machine's own life with the" \
         "compiler's share taken off the front, each of them a run that said" \
         "it had run out, said nothing else, and neither died nor answered as" \
         "though nothing had happened, and $arenas arena(s) refused in turn" \
         "over four ways of reading four programs, each said as having run" \
         "out, and $mallocs allocation(s) of the library lookup refused in" \
         "turn, each said the same way, and $alone refusal(s) of one large or" \
         "single allocation that let no wrong program through, and $ended" \
         "ceilings on work, wherever they end a build, each said"
fi
exit $failed
