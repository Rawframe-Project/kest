#!/bin/sh
# Programs for defects that once escaped, held to staying fixed. Each one in
# `test/regress` checks itself and answers 0. It is checked with nothing to
# say, then run every way the tree can run it: the release build, the checking
# build, the checking build walking the heap at every allocation, without the
# lowering's fusions, without the IR rewrites, and compiled to C with them and
# without. Every run has to answer 0 and write what the release build wrote.
# Each one in
# `test/refused` says on its first line which code it is refused with, and in
# how many places where that is more than one way to one mistake, or that it is
# that code `alone` where nothing else may be said of the program, and
# both builds have to refuse it with that code first, and the release build
# in the same words and at the same place without the fusions and without the
# rewrites. One refused for what a `scratch` block lets out is refused by the
# verifier too, in as many places, where the compiler says nothing of it. The
# comment at the top of each file names the defect it guards.
#
#   tools/check-regress.sh [PART PARTS]
#
# Given two numbers it runs every PARTS-th program from the PART-th on, so that
# ctest runs the parts side by side and all of them are every program. Each is
# named with the time as it begins, on descriptor 3 where whoever asks has
# opened it, so that a run that is stopped says where it was.
set -u
part=${1:-1}
parts=${2:-1}
if ! (: >&3) 2>/dev/null; then
    exec 3>&2
fi

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$(dirname "$0")/.." || exit 1
here=$(pwd)
failed=0

complain() {
    printf '%s: %s\n' "$1" "$2"
    failed=1
}

# Whether the program that is next is one of this part's, counted by the list.
at=0
ours() {
    at=$((at + 1))
    [ $(((at - part) % parts)) -eq 0 ] || return 1
    printf '%s %s\n' "$(date +%H:%M:%S)" "$1" >&3
}

for need in kest kest-debug; do
    if [ ! -x "$build_dir/$need" ]; then
        printf 'regress: %s is not built in %s\n' "$need" "$build_dir"
        exit 1
    fi
done

ran=0
for file in test/regress/*.kest; do
    ours "$file" || continue
    name=$(basename "$file" .kest)
    if [ -n "$($build_dir/kest check "$file" 2>&1 >/dev/null </dev/null)" ]; then
        complain "$file" "has something to say about itself under check"
    fi
    $build_dir/kest run "$file" >"$scratch/$name.want" 2>&1 </dev/null
    status=$?
    if [ "$status" -ne 0 ]; then
        complain "$file" "answered $status under the release build"
        sed 's/^/    /' "$scratch/$name.want" | head -5
        continue
    fi
    for way in checking walking plain noopt tight; do
        case $way in
        checking) $build_dir/kest-debug run "$file" ;;
        walking) KEST_WALK_EVERY=1 $build_dir/kest-debug run "$file" ;;
        plain) KEST_PLAIN=1 $build_dir/kest run "$file" ;;
        noopt) KEST_NOOPT=1 $build_dir/kest run "$file" ;;
        tight) KEST_TIGHT=1 $build_dir/kest run "$file" ;;
        esac >"$scratch/$name.$way" 2>&1 </dev/null
        status=$?
        if [ "$status" -ne 0 ]; then
            complain "$file" "answered $status run $way"
            sed 's/^/    /' "$scratch/$name.$way" | head -5
        elif ! cmp -s "$scratch/$name.want" "$scratch/$name.$way"; then
            complain "$file" "wrote something else run $way"
            diff "$scratch/$name.want" "$scratch/$name.$way" | head -5
        fi
    done
    # The C once from the body the passes left and once from the one they had,
    # since what they get wrong the machine and the C get wrong alike.
    for way in KEST_UNSET KEST_NOOPT; do
        mkdir -p "$scratch/$way"
        if ! (cd "$scratch/$way" && env "$way=1" $build_dir/kest build \
                --release "$here/$file") >"$scratch/$name.build" 2>&1 \
                </dev/null; then
            complain "$file" "would not build as C under $way"
            sed 's/^/    /' "$scratch/$name.build" | head -5
            continue
        fi
        # In the megabyte of stack that Windows gives a program, where the shell
        # can say so: nothing counts what the C takes of it.
        (ulimit -s 1024 2>/dev/null
            env "$way=1" "$scratch/$way/$name" >"$scratch/$name.c" 2>&1 \
                </dev/null)
        status=$?
        if [ "$status" -ne 0 ]; then
            complain "$file" "answered $status compiled to C under $way"
            sed 's/^/    /' "$scratch/$name.c" | head -5
        elif ! cmp -s "$scratch/$name.want" "$scratch/$name.c"; then
            complain "$file" "wrote something else compiled to C under $way"
            diff "$scratch/$name.want" "$scratch/$name.c" | head -5
        fi
        # And with a collection at every allocation, which finds a handle that
        # the C keeps where the collector does not look.
        env "$way=1" KEST_WALK_EVERY=1 "$scratch/$way/$name" \
            >"$scratch/$name.c" 2>&1 </dev/null
        status=$?
        if [ "$status" -ne 0 ]; then
            complain "$file" "answered $status compiled to C under $way, walking"
            sed 's/^/    /' "$scratch/$name.c" | head -5
        elif ! cmp -s "$scratch/$name.want" "$scratch/$name.c"; then
            complain "$file" "wrote something else compiled under $way, walking"
            diff "$scratch/$name.want" "$scratch/$name.c" | head -5
        fi
    done
    ran=$((ran + 1))
done

refused=0
at=0
for file in test/refused/*.kest; do
    ours "$file" || continue
    code=$(sed -n '1s|^// Refused with \(K[0-9]\{4\}\)[. ].*|\1|p' "$file")
    places=$(sed -n '1s|^// Refused with K[0-9]* in \([0-9]*\) places\..*|\1|p' "$file")
    alone=$(sed -n '1s|^// Refused with K[0-9]* \(alone\)\..*|\1|p' "$file")
    if [ -z "$code" ]; then
        complain "$file" "does not say on its first line which code refuses it"
        continue
    fi
    for binary in kest kest-debug; do
        "$build_dir/$binary" run "$file" >"$scratch/refused" 2>&1 </dev/null
        status=$?
        first=$(grep -m 1 '^error\[' "$scratch/refused")
        if [ "$status" -eq 0 ]; then
            complain "$file" "ran under $binary instead of being refused"
        elif [ "${first#error\["$code"\]}" = "$first" ]; then
            complain "$file" "was refused under $binary with '$first', not $code"
        elif [ -n "$places" ] &&
            [ "$(grep -c "^error\[$code\]" "$scratch/refused")" -ne "$places" ]; then
            complain "$file" "was refused under $binary in $(grep -c "^error\[$code\]" "$scratch/refused") places, not $places"
        elif [ -n "$alone" ] &&
            grep '^error\[' "$scratch/refused" | grep -qv "^error\[$code\]"; then
            complain "$file" "was refused under $binary with more than $code"
        fi
    done
    # And said the same, word and place, without the lowering's fusions and
    # without the IR rewrites: a refusal is something a program writes, and
    # a fused instruction carries the origin of what in it can refuse.
    $build_dir/kest run "$file" >"$scratch/refused.want" 2>&1 </dev/null
    for way in plain noopt tight; do
        case $way in
        plain) KEST_PLAIN=1 $build_dir/kest run "$file" ;;
        noopt) KEST_NOOPT=1 $build_dir/kest run "$file" ;;
        tight) KEST_TIGHT=1 $build_dir/kest run "$file" ;;
        esac >"$scratch/refused.$way" 2>&1 </dev/null
        if ! cmp -s "$scratch/refused.want" "$scratch/refused.$way"; then
            complain "$file" "was refused in other words run $way"
            diff "$scratch/refused.want" "$scratch/refused.$way" | head -5
        fi
    done
    # What a block lets out is proved twice, by the compiler over the source
    # and by the verifier over the bytecode, and each has to find all of it
    # with the other silent.
    if [ "$code" = K0507 ]; then
        KEST_NOBLOCKS=1 $build_dir/kest-debug run "$file" \
            >"$scratch/refused.alone" 2>&1 </dev/null
        found=$(grep -c "^error\[K0411\]" "$scratch/refused.alone")
        if [ "$found" -ne "${places:-1}" ]; then
            complain "$file" "was refused by the verifier alone in $found places, not ${places:-1}"
            grep -m 5 "^error\|^ERROR" "$scratch/refused.alone"
        fi
    fi
    refused=$((refused + 1))
done

if [ "$ran" -eq 0 ] || [ "$refused" -eq 0 ]; then
    complain "regress" "found no programs in test/regress or test/refused"
fi
if [ "$failed" -ne 0 ]; then
    exit 1
fi
printf 'regress: %u program(s) answer the same six ways, and %u are refused with their code under both builds and in the same words three ways\n' \
    "$ran" "$refused"
