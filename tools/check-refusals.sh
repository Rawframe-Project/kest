#!/bin/sh
# Allocations refused one at a time, in the build that checks itself: the
# compiler, the machine and every command that reads a program say that there is
# no room left, and nothing else, whichever one of them it was.
#
#   tools/check-refusals.sh [PART PARTS]
#
# Given two numbers it refuses every PARTS-th of them from the PART-th on, so
# that ctest runs the parts side by side and all of them are every allocation.
set -u
part=${1:-1}
parts=${2:-1}

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$(dirname "$0")/.." || exit 1

if [ ! -x $build_dir/kest-debug ]; then
    echo "refusals: the build that checks itself is not in $build_dir"
    exit 1
fi

failed=0
# Whether the next one is this part's: `turn` counts all of them, and `asked`
# this part's.
turn=0
asked=0
mine() {
    turn=$((turn + 1))
    [ $(((turn - part) % parts)) -eq 0 ] || return 1
    asked=$((asked + 1))
}

# What a compiler says when it has none left, asked of a particular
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
        step=$((step + 1))
        mine || continue
        # shellcheck disable=SC2086
        said=$(KEST_REFUSE_AT=$at_one $build_dir/kest-debug "$how" $what \
               2>&1 </dev/null)
        answered=$?
        # A death is not a status here. The build that checks itself catches
        # the signal and writes a report, and what it comes back as is one --
        # the same number a refusal comes back as. So what says one from the
        # other is the report.
        case "$said" in
        *AddressSanitizer*|*"Sanitizer:"*)
            echo "refusals: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` killed it rather than being refused by it"
            printf '%s\n' "$said" | sed -n '2,4p' | sed 's/^/    /'
            failed=1
            continue
            ;;
        esac
        if [ $answered -ge 128 ]; then
            echo "refusals: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` killed it: it came back $answered rather" \
                 "than saying it had run out"
            failed=1
            continue
        fi
        if [ $answered -eq 0 ]; then
            # shellcheck disable=SC2086
            if [ "$said" = "$($build_dir/kest-debug "$how" $what 2>&1 \
                                  </dev/null)" ]; then
                echo "refusals: refusing allocation $at_one of $takes in" \
                     "\`kest $how $what\` changed nothing it said, so a" \
                     "piece of the work went missing and the answer came" \
                     "back anyway"
            else
                echo "refusals: refusing allocation $at_one of $takes in" \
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
            echo "refusals: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` made it say ${blamed}before it said it" \
                 "had run out, and a compiler with no room left has nothing to" \
                 "say about a program"
            failed=1
        elif ! printf '%s' "$said" | grep -q -e K0639 -e K0658; then
            # And a refusal that says nothing about room: `fmt` told its
            # reader a file it had read whole was not read, in a sentence
            # with no code at all, which the line above lets through.
            echo "refusals: refusing allocation $at_one of $takes in" \
                 "\`kest $how $what\` came back $answered without saying it" \
                 "had run out"
            printf '%s\n' "$said" | head -3 | sed 's/^/    /'
            failed=1
        fi
    done
done
if [ $aimed -eq 0 ]; then
    echo "refusals: no allocation of any program could be" \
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
        at_one=$((at_one + 1))
        mine || continue
        said=$(KEST_REFUSE_ONE=$((at_one - 1)) $build_dir/kest-debug run \
               "$scratch"/$wrong.kest 2>&1 </dev/null)
        answered=$?
        other=$(printf '%s' "$said" | grep -o 'error\[K[0-9]*\]' |
                grep -v -e K0316 -e K0639 | sort -u | tr '\n' ' ')
        case "$said" in *AddressSanitizer*|*"Sanitizer:"*) other=died ;; esac
        if [ $answered -ne 1 ] || [ -n "$other" ]; then
            echo "refusals: refusing allocation $((at_one - 1)) alone in" \
                 "\`kest run\` of a wrong program came back $answered" \
                 "saying ${other:-nothing of it}"
            failed=1
        fi
        alone=$((alone + 1))
    done
done

if [ $alone -eq 0 ]; then
    echo "refusals: no allocation of a wrong program was refused alone"
    failed=1
fi

# Every one that was this part's was refused and said so, and there were as many
# as there are to refuse: a walk that ended early, because what a run takes was
# read wrong, asks less and finds nothing. The six programs take about 6,900.
if [ $failed -eq 0 ] && [ $((aimed + alone)) -ne $asked ]; then
    echo "refusals: $asked allocations were this part's and" \
         "$((aimed + alone)) of them were refused"
    failed=1
fi
if [ $turn -lt 6000 ]; then
    echo "refusals: there were $turn allocations to refuse in all parts, and" \
         "fewer than 6000 is a walk that ended early"
    failed=1
fi

if [ $failed -eq 0 ]; then
    echo "$aimed allocation(s) refused one at a time over seven ways of" \
         "reading six programs, two of them the machine's own life with the" \
         "compiler's share taken off the front, each of them a run that said" \
         "it had run out, said nothing else, and neither died nor answered as" \
         "though nothing had happened, and $alone refused alone that let no" \
         "wrong program through: part $part of $parts"
fi
exit $failed
