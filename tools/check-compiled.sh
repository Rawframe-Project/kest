#!/bin/sh
# Every program of the tree in C: `kest emit --c` writes it, the host's compiler
# takes it, and what comes out answers what the machine answers, in the same
# words. C that will not compile is the one kind of wrongness the backend can
# have that reading the file does not show, and the programs in this tree are a
# corpus of a thousand bodies nobody had to write for it. The programs written
# for the backend alone are in `check-c.sh`.
#
#   tools/check-compiled.sh PART PARTS FILE...
#
# It takes every PARTS-th file from the PART-th on, so that ctest runs the parts
# side by side and all of them are every file.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac
cc=${CC:-cc}
here=$(pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ $# -lt 3 ]; then
    echo "nothing was given to write as C, which is every sweep below passing"
    echo "without reading a file"
    exit 1
fi
if [ ! -x $build_dir/kest ] || [ ! -f $build_dir/libkest.a ]; then
    echo "the compiler and the library are not built"
    exit 1
fi
part=$1
parts=$2
shift 2
mine=""
turn=0
for file in "$@"; do
    turn=$((turn + 1))
    [ $(((turn - part) % parts)) -eq 0 ] && mine="$mine $file"
done

wrong=0
# What is wrong, kept rather than printed as it is found: what reads a check
# that refuses reads the first line, so the sentence saying how much is wrong
# comes before the list of it.
said="$work"/said
: >"$said"
# One file of the sweep, in a room of its own so eight run at once: what it
# found is written to its own file as lines of a count and a word, and read
# back in the order the files were given.
writes_c() {
    room="$work/sweep/$2"
    mkdir -p "$room"
    if ! $build_dir/kest emit --c "$1" >"$room"/wrote.c 2>"$room"/why; then
        return
    fi
    # How much of the file it wrote, read out of the file itself. A count of
    # bodies rather than of files: a module of generic functions nothing has
    # used yet has no bodies at all, and a file with none of them written and
    # a file with nothing in it read the same from outside.
    counted=$(sed -n 's,^// \([0-9]*\) of \([0-9]*\) bodies written$,\1 \2,p' \
              "$room"/wrote.c)
    if [ -z "$counted" ]; then
        {
            echo "wrong 1"
            echo "said     the C written for $1 does not say how much of it \
was written"
        } >"$room"/found
        return
    fi
    {
        echo "written ${counted% *}"
        echo "bodies ${counted#* }"
    } >"$room"/found
    # A function that says it gives back a value and can run off its end is
    # one the host's compiler only warns about, and what it gives back then is
    # whatever was in a register: refused here, where the one program in the
    # tree that ends in a loop is. A program with a `main` is compiled to be
    # run, and compiled here for that.
    if grep -q '^fn main(' "$1" && grep -q '^int main' "$room"/wrote.c; then
        # What its `main` cannot get to is left out of that, and read here. A
        # host builds this file with the warnings it likes, so both are read
        # with those most have.
        if $cc -O2 -Werror=return-type -Iinclude -o "$room"/one \
                "$room"/wrote.c $build_dir/libkest.a -lm 2>"$room"/why &&
                $cc -fsyntax-only -Wall -Wextra -Werror -Iinclude \
                    "$room"/wrote.c 2>"$room"/why &&
                $cc -fsyntax-only -Wall -Wextra -Werror -DKEST_NO_MAIN \
                    -Iinclude "$room"/wrote.c 2>"$room"/why; then
            echo "compiled 1" >>"$room"/found
            return
        fi
    elif $cc -O1 -Werror=return-type -Iinclude -c -o "$room"/wrote.o \
            "$room"/wrote.c 2>"$room"/why; then
        echo "compiled 1" >>"$room"/found
        return
    fi
    {
        echo "wrong 1"
        echo "said     the C written for $1 will not compile:"
        sed 's/^/said         /' "$room"/why | head -5
    } >>"$room"/found
}

# What a sweep found, added up: every `name number` line adds its number to the
# count of that name, and every `said` line is something wrong, kept in the
# order the files were given.
sweep_count() {
    cat "$work"/sweep/*/found 2>/dev/null |
        awk -v name="$1" '$1 == name {n += $2} END {print n + 0}'
}
read_sweep() {
    at=0
    while [ "$at" -lt "$1" ]; do
        at=$((at + 1))
        if [ -f "$work/sweep/$at/found" ]; then
            sed -n 's/^said //p' "$work/sweep/$at/found" >>"$said"
        fi
    done
    rm -rf "$work"/sweep
}

# Each is built again under the sanitisers, where the host's compiler has
# them: what this backend writes is C, and C's undefined arithmetic is a
# wrapped number in a build that does not look and a report in one that does.
sanitisers=""
printf 'int main(void) { return 0; }\n' >"$work"/probe.c
if $cc -fsanitize=undefined,address -fno-sanitize-recover=undefined \
        -o "$work"/probe "$work"/probe.c 2>/dev/null &&
        "$work"/probe 2>/dev/null; then
    sanitisers="-fsanitize=undefined,address -fno-sanitize-recover=undefined"
    # Not optimized on x86-64, which compiles in a quarter of the time. One look
    # is only there in an optimized build, whether an access lies in the object
    # it is made to, so every other processor compiles that.
    case $(uname -m) in
    x86_64) sanitisers="-O0 $sanitisers" ;;
    *) sanitisers="-O1 $sanitisers" ;;
    esac
elif [ -n "${CI:-}" ]; then
    # Left out on a machine whose compiler has none, and never in CI.
    echo "    $cc has no sanitisers, so nothing was run under them" >>"$said"
    wrong=$((wrong + 1))
fi

# One program that `writes_c` built, run both ways; what it found is written
# after what that found.
runs_both_ways() {
    file=$1
    room="$work/sweep/$2"
    found="$room"/found
    if [ ! -x "$room"/one ]; then
        return
    fi
    # Run in the room rather than in the tree, for the reason the gate's own
    # runs are: a program that writes where it is run, run by two checks at
    # once in one directory, reads the other's file half written.
    whole=$file
    case $whole in /*) ;; *) whole=$here/$file ;; esac
    machine_said=$(cd "$room" && $build_dir/kest run "$whole" 2>&1 </dev/null)
    machine_was=$?
    c_said=$(cd "$room" && KEST_LIB="$here"/lib/ "$room"/one "$whole" 2>&1 \
                 </dev/null)
    c_was=$?
    case "$c_said" in
    *"the host does not provide"*)
        echo "wants_a_host 1" >>"$found"
        return
        ;;
    esac
    if [ "$machine_was" -ne "$c_was" ] || [ "$machine_said" != "$c_said" ]; then
        {
            echo "wrong 1"
            echo "said     $file answers $machine_was run by the machine and \
$c_was with what was written as C, or says something else"
        } >>"$found"
        return
    fi
    # And the C again walking the heap before every allocation, which is what
    # finds a handle the collector's reach stops short of: a call to a body
    # written after its caller once asked no room for the callee's frame, and
    # what that frame held was given back at the next walk. The two examples
    # that grow worlds are left out and counted, for the reason the gate's own
    # walk leaves them out. The workloads under `bench` are worlds grown to be
    # measured, which a walk at every allocation reads whole each time, and
    # are not walked for the same reason.
    case "$file" in
    examples/churn.kest | examples/holding.kest)
        echo "not_walked 1" >>"$found"
        ;;
    examples/*)
        walked_said=$(cd "$room" && KEST_LIB="$here"/lib/ KEST_WALK_EVERY=1 \
                          "$room"/one "$whole" 2>&1 </dev/null)
        walked_was=$?
        if [ "$walked_was" -ne "$c_was" ] || [ "$walked_said" != "$c_said" ]; then
            {
                echo "wrong 1"
                echo "said     $file answers $c_was written as C and \
$walked_was walking the heap before every allocation, or says something else"
            } >>"$found"
            return
        fi
        echo "walked 1" >>"$found"
        ;;
    esac
    if [ -n "$sanitisers" ]; then
        # shellcheck disable=SC2086
        if ! $cc $sanitisers -Iinclude -o "$room"/one-sane "$room"/wrote.c \
                $build_dir/libkest.a -lm 2>"$room"/why; then
            {
                echo "wrong 1"
                echo "said     the C written for $file will not compile under \
the sanitisers:"
                sed 's/^/said         /' "$room"/why | head -5
            } >>"$found"
            return
        fi
        sane_said=$(cd "$room" && KEST_LIB="$here"/lib/ "$room"/one-sane \
                        "$whole" 2>&1 </dev/null)
        sane_was=$?
        if [ "$sane_was" -ne "$c_was" ] || [ "$sane_said" != "$c_said" ]; then
            {
                echo "wrong 1"
                echo "said     $file answers $c_was written as C and \
$sane_was under the sanitisers, or says something else:"
                printf '%s\n' "$sane_said" |
                    grep 'runtime error\|ERROR: AddressSanitizer' | head -2 |
                    sed 's/^/said         /'
            } >>"$found"
            return
        fi
        echo "sanitised 1" >>"$found"
    fi
    echo "alike 1" >>"$found"
}

at=0
for file in $mine; do
    at=$((at + 1))
    { writes_c "$file" "$at" && runs_both_ways "$file" "$at"; } &
    if [ $((at % 8)) -eq 0 ]; then
        wait
    fi
done
wait
written=$(sweep_count written)
bodies=$(sweep_count bodies)
compiled=$(sweep_count compiled)
alike=$(sweep_count alike)
wants_a_host=$(sweep_count wants_a_host)
walked=$(sweep_count walked)
not_walked=$(sweep_count not_walked)
sanitised=$(sweep_count sanitised)
wrong=$((wrong + $(sweep_count wrong)))
read_sweep "$at"

# That the sweep above was about anything. A backend that wrote nothing
# would hand the host's compiler a file of comments and pass. It used to be
# wrong to write everything as well -- there was no C for a crossing into the
# host, so a file that claimed the whole of a program was a file claiming what
# it could not do. There is now, and a program every body of which is
# written is the ordinary case rather than a fault; what says a body left out
# is left out honestly is the reason beside its name and the run that follows.
if [ "$compiled" -eq 0 ] || [ "$written" -eq 0 ] ||
        [ "$written" -gt "$bodies" ]; then
    echo "    $written of $bodies body(s) written over $compiled file(s), \
which is not a backend that wrote anything" >>"$said"
    wrong=$((wrong + 1))
fi

# A walk before every allocation that walked nothing is a pass nobody took.
if [ "$alike" -gt 0 ] && [ "$walked" -eq 0 ]; then
    echo "    no program written as C was run walking the heap before every \
allocation" >>"$said"
    wrong=$((wrong + 1))
fi

if [ "$wrong" -ne 0 ]; then
    echo "$wrong thing(s) wrong with the C this backend wrote"
    cat "$said"
    exit 1
fi
echo "$written of $bodies body(s) over $compiled program(s) written as C the \
host compiler takes, $alike of them run both ways for the same answer and the \
same words, $walked of those again walking the heap before every allocation \
with $not_walked left out for growing worlds, $sanitised again under the \
sanitisers, $wants_a_host that ask the host for what a file this wrote does \
not provide: part $part of $parts"
