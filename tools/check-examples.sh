#!/bin/sh
# Every example and every module of the library, run every way this tree can run
# one: by the release build and the checking build, walking the heap before every
# allocation, without the lowering's fusions, without the optimizer, and by every
# command that reads a file, under the sanitisers.
#
#   tools/check-examples.sh [PART PARTS]
#
# Given two numbers it takes every PARTS-th file from the PART-th on, so that
# ctest runs the parts side by side and all of them are every file.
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

# Every example runs in a room of this run's own rather than in the tree:
# `examples/settlement.kest` writes its day where it is run and reads it back,
# and two checks running it in one directory at once read each other's day.
here=$(pwd)
runs="$scratch"/runs
mkdir "$runs"

failed=0
complain() {
    printf '%s: %s\n' "$1" "$2"
    failed=1
}

sources=$(find examples lib -name '*.kest' | sort)
# And the workloads, which are the programs with the most arithmetic in them.
workloads=$(find bench -name '*.kest' | sort)
if [ -z "$sources" ] || [ -z "$workloads" ]; then
    echo "examples: nothing was found to run"
    exit 1
fi
for need in kest kest-debug; do
    if [ ! -x "$build_dir/$need" ]; then
        echo "examples: $need is not built in $build_dir"
        exit 1
    fi
done

# Whether the file that is next is one of this part's, counted by the list.
at=0
ours() {
    at=$((at + 1))
    [ $(((at - part) % parts)) -eq 0 ]
}

# A file with a `main` has to run and answer nought; one without has to
# resolve. Which it is comes from the file rather than from a list here -- read
# out of it, because a program whose doors this command line does not bind says
# why it could not start rather than that there was nothing to run, and the two
# are not the same news.
ran=0
resolved=0
every_walked=0
not_walked=0
for file in $sources; do
    ours || continue
    if ! grep -q '^fn main(' "$file"; then
        if $build_dir/kest check "$file" >/dev/null 2>&1; then
            resolved=$((resolved + 1))
        else
            complain "examples" "$file does not resolve"
        fi
        continue
    fi
    # Nothing on the standard input, so an example that reads gets what it
    # would get from an empty file rather than what somebody's terminal
    # happens to have in it. An example is a program that answers the same
    # thing every time or it is not one.
    out=$(cd "$runs" && $build_dir/kest run "$here/$file" 2>&1 </dev/null)
    status=$?
    case "$out" in
    *"has no \`main\` to run"*)
        if $build_dir/kest check "$file" >/dev/null 2>&1; then
            resolved=$((resolved + 1))
        else
            complain "examples" "$file does not resolve"
        fi
        ;;
    *)
        if [ $status -eq 0 ]; then
            ran=$((ran + 1))
            # And the build that checks itself answers what the build that
            # ships answers. What it checks and the other does not is the
            # things nothing else can see: an arena that has lost track of
            # its own blocks, and the one read in this language that does not
            # ask where it is reading. Neither shows up as a sanitiser
            # report -- the byte past the end of a piece of text is a byte the
            # arena handed out for something else -- so a run of each and a
            # comparison is what there is.
            checked_said=$(cd "$runs" &&
                $build_dir/kest-debug run "$here/$file" 2>&1 </dev/null)
            checked_status=$?
            if [ "$checked_said" != "$out" ] ||
               [ $checked_status -ne $status ]; then
                complain "examples" \
                    "$file answers differently under the build that checks itself"
                printf '%s\n' "$checked_said" | sed 's/^/    /' | head -4
            fi
            # And again walking the heap before every allocation, which is
            # what finds a handle held somewhere a walk does not read: the
            # first allocation after it gives the handle's memory away, and
            # the sanitised build says so where the program reads it. A store
            # made one instruction after another was one of those for as long
            # as nothing walked there. Two examples grow worlds of
            # tens of thousands of things, and a walk at every one of those
            # is a walk of all of them each time, so they are left out and
            # said.
            case "$file" in
            examples/churn.kest | examples/holding.kest)
                not_walked=$((not_walked + 1))
                ;;
            *)
                walked_said=$(cd "$runs" && KEST_WALK_EVERY=1 \
                    $build_dir/kest-debug run "$here/$file" 2>&1 </dev/null)
                walked_status=$?
                if [ "$walked_said" != "$out" ] ||
                   [ $walked_status -ne $status ]; then
                    complain "examples" \
                        "$file answers differently walking before every allocation"
                    printf '%s\n' "$walked_said" | sed 's/^/    /' | head -4
                else
                    every_walked=$((every_walked + 1))
                fi
                ;;
            esac
        else
            complain "examples" "$file answered $status"
            printf '%s\n' "$out" | sed 's/^/    /' | head -6
            # An example checks itself and says which check failed by the
            # number it answers with. The number is in the file, so the file
            # is where the answer is: this shows the check that returned it,
            # rather than leaving somebody to count the returns.
            awk -v want="$status" '
                /^[ \t]*if / { held = $0; line = NR }
                $0 ~ ("^[ \t]*return " want "[ \t]*$") {
                    if (line == NR - 1 || line == NR - 2) {
                        printf "    %s:%d: %s\n", FILENAME, line, held
                    }
                    printf "    %s:%d: %s\n", FILENAME, NR, $0
                }
            ' "$file" | head -4
        fi
        ;;
    esac
done
if [ $every_walked -eq 0 ]; then
    complain "examples" "no example was run walking before every allocation"
fi

# The same programs compiled the other way. `KEST_PLAIN` turns off the fusions
# the lowering makes, so the same body comes out as more instructions doing the
# same thing -- and what holds a fusion to being one is that the program
# answers what it answered. It is the whole of the differential test a
# transformation needs: not that the numbers look right, but that two ways of
# writing the same body down are the same program.
#
# Both the answer and everything written, because a program that answers nought
# either way and prints something else the second time is a program one of the
# two got wrong.
plainly=0
at=0
for file in $sources $workloads; do
    ours || continue
    if ! grep -q '^fn main(' "$file"; then
        continue
    fi
    fused_said=$(cd "$runs" && $build_dir/kest run "$here/$file" 2>&1 </dev/null)
    fused_was=$?
    plain_said=$(cd "$runs" &&
        KEST_PLAIN=1 $build_dir/kest run "$here/$file" 2>&1 </dev/null)
    plain_was=$?
    # And the same again with the optimizer turned off, which is the other
    # half of the same test: `KEST_PLAIN` holds the lowering's fusions and
    # `KEST_NOOPT` holds what the optimizer does to a body before the lowering
    # reads it. A pass that changes what a program answers is a pass that is
    # wrong, whatever it saved.
    bare_said=$(cd "$runs" &&
        KEST_NOOPT=1 $build_dir/kest run "$here/$file" 2>&1 </dev/null)
    bare_was=$?
    # And with nearly every value counted as a wide one, each of which has to
    # have what moving it costs written in front of it (`KEST_TIGHT`).
    tight_said=$(cd "$runs" &&
        KEST_TIGHT=1 $build_dir/kest run "$here/$file" 2>&1 </dev/null)
    if [ $? -ne "$fused_was" ] || [ "$fused_said" != "$tight_said" ]; then
        complain "optimized" "$file is not the same where a value of three \
slots is a wide one"
        printf '%s\n' "$tight_said" | grep -m1 error | sed 's/^/    /'
        continue
    fi
    case "$fused_said" in
    *"has no \`main\` to run"*) continue ;;
    esac
    if [ "$fused_was" -ne "$plain_was" ]; then
        complain "optimized" "$file answers $fused_was fused and $plain_was \
plainly"
        continue
    fi
    if [ "$fused_said" != "$plain_said" ]; then
        complain "optimized" "$file says something else when it is compiled \
plainly"
        continue
    fi
    if [ "$fused_was" -ne "$bare_was" ]; then
        complain "optimized" "$file answers $fused_was optimized and \
$bare_was with the optimizer off"
        continue
    fi
    if [ "$fused_said" != "$bare_said" ]; then
        complain "optimized" "$file says something else with the optimizer \
turned off"
        continue
    fi
    plainly=$((plainly + 1))
done

# Every command against every file, under the sanitisers, looking at what it
# said rather than at what it returned: a command that fails for a reason is
# fine and one that walks off the end of an array is not. The three that read each file on its own can be asked about all of them in
# one run, which is one mapping of the sanitiser's shadow memory rather than a
# hundred and fourteen. What that loses is which file, so a run that says
# anything is asked again file by file, which is the only time the slow way
# happens.
alone_at_once() {
    command=$1
    out=$($build_dir/kest-debug "$command" $mine 2>&1 </dev/null)
    case "$out" in
    *"unknown command"*)
        complain "sanitisers" "there is no \`$command\`"
        return
        ;;
    *ERROR:*|*"runtime error"*|*Sanitizer*)
        ;;
    *)
        return
        ;;
    esac
    for file in $mine; do
        out=$($build_dir/kest-debug "$command" "$file" 2>&1 </dev/null)
        sweep=$((sweep + 1))
        case "$out" in
        *ERROR:*|*"runtime error"*|*Sanitizer*)
            complain "sanitisers" "$command $file"
            printf '%s\n' "$out" | grep -m2 -E 'ERROR:|runtime error' |
                sed 's/^/    /'
            ;;
        esac
    done
}

# One file, every other command. It says nothing unless something is wrong,
# which is what lets these run at once and be read back in the order the files
# were given.
sanitise_one() {
    file=$1
    cd "$runs" || return
    for command in check run emit; do
        out=$($build_dir/kest-debug "$command" "$here/$file" 2>&1 </dev/null)
        case "$out" in
        *"unknown command"*)
            echo "there is no \`$command\`"
            ;;
        *ERROR:*|*"runtime error"*|*Sanitizer*)
            echo "$command $file"
            printf '%s\n' "$out" | grep -m2 -E 'ERROR:|runtime error' |
                sed 's/^/    /'
            ;;
        esac
    done
    out=$($build_dir/kest-debug tick "$here/$file" 8 2>&1 </dev/null)
    case "$out" in
    *ERROR:*|*"runtime error"*)
        echo "tick $file"
        printf '%s\n' "$out" | grep -m2 -E 'ERROR:|runtime error' |
            sed 's/^/    /'
        ;;
    esac
}

sweep=0
mine=
at=0
for file in $sources; do
    ours && mine="$mine $file"
done
for command in lex parse fmt; do
    alone_at_once "$command"
    sweep=$((sweep + 1))
done

swept="$scratch"/swept
mkdir "$swept"
at=0
for file in $mine; do
    at=$((at + 1))
    sanitise_one "$file" > "$swept/$(printf %04d $at)" 2>&1 &
    if [ $((at % 8)) -eq 0 ]; then
        # `jobs` says nothing in a script -- job control is off -- so what
        # holds the number down is counting them: eight are started and
        # waited for, and then eight more.
        wait
    fi
    sweep=$((sweep + 4))
done
wait
at=0
for file in $mine; do
    at=$((at + 1))
    found="$swept/$(printf %04d $at)"
    if [ -s "$found" ]; then
        while IFS= read -r line; do
            complain "sanitisers" "$line"
        done < "$found"
    fi
done

if [ $failed -eq 0 ]; then
    echo "$ran ran, $resolved resolved, $every_walked of them again walking the" \
         "heap before every allocation, with $not_walked left out for growing" \
         "worlds a walk at every allocation reads whole each time; $plainly" \
         "answer the same thing and write the same words compiled either way;" \
         "and $sweep runs under the sanitisers: part $part of $parts"
fi
exit $failed
