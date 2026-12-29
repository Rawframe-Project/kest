#!/bin/sh
# The fast tier. The whole gate takes minutes; this is what
# a change is tried against while it is being written, and it takes seconds.
#
# It is not a gate and it is not held by `check-tables.sh` the way the ten
# checks are, because it proves nothing about itself: everything here is also
# done by the gate, in more shapes and under more builds. What this is for
# is the loop -- a build, the language run, the boundary crossed, a diagnostic
# said -- so that a change that breaks one of those is known about in the second
# after it is made rather than in the minute.
#
# ctest runs it as the test `fast`. The whole gate is what "it passes" means.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac

# Nothing here is given the terminal: an example that reads what it was handed
# waits forever when a check is run from one, which is a tier that hangs rather
# than a tier that is fast.
scratch=$(mktemp -d "${TMPDIR:-/tmp}/kest-fast.XXXXXX") || exit 1
trap 'rm -rf "$scratch"' EXIT INT TERM
failed=0

say() {
    printf '%-14s %s\n' "$1" "$2"
}

# The build, which is the first thing a change breaks: CMake made it before
# this ran, and what is held here is that it is there.
for built in $build_dir/kest $build_dir/libkest.a $build_dir/examples/embed; do
    if [ ! -e "$built" ]; then
        say build "$built is not there: cmake --build --preset dev first"
        exit 1
    fi
done
say build "release and the other host"

# Every example, run for the answer it is written to give. An example checks
# itself and answers with which of its own checks failed, so a number here is a
# line in that file. This is the language's own coverage.
# A file with a `main` is a program and has to run; one without is what a host
# drives, and there is nothing here to drive it with. Which it is is read from
# the file, because a program the command line cannot start says why it could
# not start rather than that there was nothing to run.
# Every example runs in a room of this run's own rather than in the tree:
# `examples/settlement.kest` writes its day where it is run and reads it back,
# and two checks running it in one directory at once read each other's day
# half written and answered 12.
here=$(pwd)
mkdir "$scratch"/runs
ran=0
driven=0
for one in examples/*.kest; do
    if ! grep -q '^fn main(' "$one"; then
        if ! $build_dir/kest check "$one" >"$scratch"/said 2>&1 </dev/null; then
            say examples "$one: $(head -3 "$scratch"/said)"
            failed=1
        fi
        driven=$((driven + 1))
        continue
    fi
    if ! (cd "$scratch"/runs &&
            $build_dir/kest run "$here/$one" >"$scratch"/said \
                2>"$scratch"/why </dev/null); then
        say examples "$one answered $(cat "$scratch"/why | head -3)"
        failed=1
    fi
    ran=$((ran + 1))
done
say examples "$ran run, each answering nought, and $driven a host drives"

# The library and the instruments resolve. They are not run here -- an
# instrument is a measurement and a measurement is not a pass -- but a library
# that stopped checking is a library nothing can import.
resolved=0
for one in lib/std/*.kest tools/*.kest; do
    if ! $build_dir/kest check "$one" >"$scratch"/said 2>&1 </dev/null; then
        say library "$one: $(head -3 "$scratch"/said)"
        failed=1
    fi
    resolved=$((resolved + 1))
done
say library "$resolved file(s) resolve"

# The one form. A file that is not in it is a file the next command reads
# differently from the one that wrote it. The four trees the gate's formatting
# step reads, `bench examples lib tools`, found the same way, and `test` beside
# them, whose programs the gate runs but does not format: this said `examples/*.kest
# lib/std/*.kest tools/*.kest` and a task file out of form went unseen here and
# stopped a gate thirty minutes later, which is the opposite of what a fast
# gate is for; and it left out `bench`, where a file out of form went unseen
# for two releases.
if ! $build_dir/kest fmt --check $(find bench examples lib test tools -name '*.kest' | sort) \
        >"$scratch"/formed 2>&1 </dev/null; then
    say formatting "these are not in the one form:"
    cat "$scratch"/formed
    failed=1
else
    say formatting "every file is in the one form"
fi

# And every line of every file committed ends in one character. Git is told to
# keep text with LF endings (`.gitattributes`), but a file staged around that
# is committed as it was: the 0.11.3 changelog went in with CR endings, every
# line of it one changed line. Asked of what is committed rather than of what
# is on disk, which a checkout on Windows may write either way; and of nothing
# where there is no Git, which is what a release archive is.
if command -v git >/dev/null 2>&1 &&
        git rev-parse --git-dir >/dev/null 2>&1; then
    git ls-files --eol |
        awk -F '\t' '{ split($1, how, " ") }
            how[1] == "i/crlf" || how[1] == "i/mixed" { print "    " $2 }' \
        >"$scratch"/endings
    if [ -s "$scratch"/endings ]; then
        say endings "these are committed with CR in their line endings:"
        cat "$scratch"/endings
        failed=1
    else
        say endings "every line of every file committed ends in LF"
    fi
    # And one that says what runs it may be run: the night's job starts its
    # tools by name, and one committed without the right is refused there and
    # nowhere before.
    git grep --cached -nI '^#!' | sed -n 's/^\([^:]*\):1:.*/\1/p' \
        >"$scratch"/begins
    git ls-files -s | awk '
        NR == FNR { run[$0] = 1; next }
        { mode = $1; sub(/^[^\t]*\t/, "") }
        mode == "100644" && $0 in run { print "    " $0 }' \
        "$scratch"/begins - >"$scratch"/refused
    if [ -s "$scratch"/refused ]; then
        say running "these begin with \`#!\` and are committed as files that" \
            "are not run (git update-index --chmod=+x):"
        cat "$scratch"/refused
        failed=1
    else
        say running "every file that says what runs it may be run"
    fi
fi

# A diagnostic, said both ways. What is held here is that the compiler still
# reports rather than stops: three mistakes in one file come back as three.
cat >"$scratch"/wrong.kest <<'KEST'
module wrong

fn one() -> i32 {
    return "text"
}

fn two() -> i32 {
    return missing(1)
}

fn main() -> i32 {
    let x: i32 = 1.5
    return x
}
KEST
$build_dir/kest check "$scratch"/wrong.kest >"$scratch"/said 2>&1 </dev/null
if [ $? -eq 0 ]; then
    say diagnostics "a file with three mistakes in it checked"
    failed=1
else
    codes=$(grep -c 'error\[K0' "$scratch"/said)
    if [ "$codes" -lt 3 ]; then
        say diagnostics "three mistakes in one file said $codes error(s)"
        cat "$scratch"/said
        failed=1
    else
        $build_dir/kest check --json "$scratch"/wrong.kest >"$scratch"/json 2>&1 \
                                                          </dev/null
        if ! python3 -c 'import json,sys; json.load(open(sys.argv[1]))' \
                "$scratch"/json 2>/dev/null; then
            say diagnostics "what it said as JSON is not JSON"
            failed=1
        else
            say diagnostics "$codes said at once, and as JSON"
        fi
    fi
fi

# A program that will not stop, stopped. The three memory ceilings are held by
# `check-ceilings.sh` and this is the fourth: a budget in steps, which is the
# one an embedding host cannot work around from outside.
cat >"$scratch"/spin.kest <<'KEST'
module spin

fn main() -> i32 {
    while true {
    }
    return 0
}
KEST
cat >"$scratch"/turns.kest <<'KEST'
module turns

fn turns(n: i32) -> i32 {
    let sum = 0
    for i in 0..n {
        sum += i
    }
    return sum
}

fn main() -> i32 {
    if turns(1000) != 499500 {
        return 1
    }
    return 0
}
KEST
# And the work an instruction does that is not a step. This one takes four
# steps and copies four hundred thousand bytes, which is what a budget that
# only counted steps could not see at all.
cat >"$scratch"/weighs.kest <<'KEST'
module weighs

fn main() -> i32 {
    let out: [u8] = array(200000, u8(65))
    let big = text(out)
    let joined = "{big}{big}"
    return len(joined) - 400000
}
KEST
if $build_dir/kest run --fuel 2000 "$scratch"/spin.kest >"$scratch"/spun 2>&1 </dev/null; then
    say fuel "a program with a loop that never ends ran to the end"
    failed=1
elif ! grep -q 'K0659' "$scratch"/spun; then
    say fuel "a program that ran out of steps said something else:"
    head -3 "$scratch"/spun
    failed=1
# And to the number rather than only to stopping: a budget that stops
# everything is a budget nobody can use. A thousand turns of a `for` and the
# call that reaches them is a thousand steps, and one fewer is not enough.
elif ! $build_dir/kest run --fuel 1000 "$scratch"/turns.kest >/dev/null 2>&1 </dev/null; then
    say fuel "a thousand turns would not run inside a thousand steps"
    failed=1
elif $build_dir/kest run --fuel 999 "$scratch"/turns.kest >"$scratch"/spun 2>&1 </dev/null ||
        ! grep -q 'K0659' "$scratch"/spun; then
    say fuel "a thousand turns were not out of steps inside nine hundred and \
ninety-nine:"
    head -3 "$scratch"/spun
    failed=1
elif $build_dir/kest run --fuel 100 "$scratch"/weighs.kest >"$scratch"/spun 2>&1 </dev/null ||
        ! grep -q 'K0659' "$scratch"/spun; then
    say fuel "copying four hundred thousand bytes of text was not out of \
steps inside a hundred:"
    head -3 "$scratch"/spun
    failed=1
elif ! $build_dir/kest run --fuel 40000 "$scratch"/weighs.kest >/dev/null 2>&1 \
        </dev/null; then
    say fuel "the same work would not run inside forty thousand"
    failed=1
else
    say fuel "a loop that never ends stops, a budget is a number, and work is \
charged for"
fi

# The boundary. `examples/embed` is the other host in this tree and it runs the
# program beside it frame by frame, so it crosses in both directions. It is
# also where the budget is asked of the library rather than of the command
# line: exhausted, replenished, spent to a number, cancelled and taken back.
# It writes the programs it reloads under `TMPDIR`, or where it is run when
# that is unset, by fixed names: a room of this run's own, so a second run at
# once is not reloading this one's file half written.
mkdir "$scratch"/embedded
if ! TMPDIR="$scratch"/embedded $build_dir/examples/embed >"$scratch"/crossed \
        2>&1 </dev/null; then
    say embedding "the other host refused"
    tail -5 "$scratch"/crossed
    failed=1
else
    say embedding "the other host ran its program"
fi

# The user documentation's programs, each checked and run for what the page
# says it prints. A page a reader copies from is a page that has to work.
if ! python3 tools/check_guide.py >"$scratch"/guide 2>&1 </dev/null; then
    say guide "a program in docs/user does not do what its page says"
    tail -20 "$scratch"/guide
    failed=1
else
    say guide "every program in docs/user does what its page says"
fi

if [ "$failed" -ne 0 ]; then
    printf 'fast: something above is wrong. The whole gate is ctest over the build.\n'
    exit 1
fi
printf 'fast: everything here passes. The whole gate is ctest over the build.\n'
