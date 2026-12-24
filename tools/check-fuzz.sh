#!/bin/sh
# The boundaries a stranger's bytes arrive through, under the checking build:
# eight seeds of four hundred inputs over each of the ten, which is a minute
# rather than an afternoon. A long campaign is the same fuzzer with other
# numbers. What each boundary holds is written in tools/fuzz.c; what they share
# is that every input ends in an answer or a refusal, which is what not
# crashing looks like from outside. Then the source boundary again with the
# lowering's fusions and the IR optimizer turned off: what it folds is what
# every one of those programs answered, so three runs that fold to the same
# number are three runs where neither changed anything a program can see. The
# programs about the edges of whole numbers are folded the same three ways.
#
# No seed is begun after `KEST_FUZZ_SECONDS`, and what was run is counted: a
# slow runner does fewer of them, and says so. So where the test's own limit
# stops this, a seed that was begun did not come back, which is a hang. One
# that was begun and answers nothing is a failure. The first seed is another
# each day, so that a slow runner does not leave the same ones out;
# `KEST_FUZZ_FIRST` names it to run a day's order again.
set -u
seconds=${KEST_FUZZ_SECONDS:-1000}
began=$(date +%s)
first=${KEST_FUZZ_FIRST:-$((began / 86400 % 8 + 1))}
seeds=
for step in 0 1 2 3 4 5 6 7; do
    seeds="$seeds $(((first - 1 + step) % 8 + 1))"
done
# Said past what holds this one's output, so that a hang names it too.
if (: >&3) 2>/dev/null; then
    echo "fuzzing: seed $first first" >&3
fi
in_time() {
    [ $(($(date +%s) - began)) -lt "$seconds" ]
}

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$(dirname "$0")/.." || exit 1

fuzzer=$build_dir/tools/fuzz-debug
if [ ! -x "$fuzzer" ]; then
    echo "fuzzing: there is no checking fuzzer in $build_dir to run"
    exit 1
fi

# One boundary each, side by side: none of them reads what another writes.
for what in source handles lends refs text migrate chunks fmt manifest edges; do
    (
        for seed in $seeds; do
            in_time || break
            said=$("$fuzzer" "$seed" 400 "$scratch/$what-$seed.kest" "$what" \
                2>&1) || {
                printf '%s at seed %s stopped it\n' "$what" "$seed"
                continue
            }
            case "$said" in
            *"none of them stopped this"*) echo 400 ;;
            *) printf '%s at seed %s: %s\n' "$what" "$seed" \
                "$(printf '%s' "$said" | head -3)" ;;
            esac
        done >"$scratch/$what.said"
    ) &
done
# And the source boundary and the edges compiled the other two ways, side by
# side with them, one after the other under each switch.
for how in fused plain bare; do
    (
        case $how in
        plain) export KEST_PLAIN=1 ;;
        bare) export KEST_NOOPT=1 ;;
        esac
        for seed in $seeds; do
            for folding in source edges; do
                in_time || break 2
                answered=$("$fuzzer" "$seed" 400 \
                    "$scratch/folding-$folding-$how-$seed.kest" "$folding" \
                    2>/dev/null | sed -n 's|.*folds to ||p')
                printf '%s\n' "${answered:-nothing}" \
                    >"$scratch/fold-$folding-$seed-$how"
            done
        done
    ) &
done
wait

fuzzed=$(cat "$scratch"/*.said | grep -cx 400)
wrong=$(cat "$scratch"/*.said | grep -vx 400 | head -5)
failed=0
# Each boundary has to have been asked at least once.
for what in source handles lends refs text migrate chunks fmt manifest edges; do
    if [ ! -s "$scratch/$what.said" ]; then
        echo "fuzzing: nothing was made for $what in $seconds seconds"
        failed=1
    fi
done
# Half of them is what says something about this compiler: under that a runner
# is too slow for this test, and passing would hide it.
if [ "$fuzzed" -lt 40 ] && [ -z "$wrong" ]; then
    echo "fuzzing: $fuzzed of 80 seeds were run in $seconds seconds, and fewer" \
         "than 40 say too little"
    failed=1
fi
folds=0
for folding in source edges; do
    came=0
    for seed in $seeds; do
        for how in fused plain bare; do
            [ -f "$scratch/fold-$folding-$seed-$how" ] || continue
            if [ "$(cat "$scratch/fold-$folding-$seed-$how")" = nothing ]; then
                echo "fuzzing: the $folding programs of seed $seed were begun" \
                     "$how and gave no answer"
                failed=1
            fi
        done
        [ -f "$scratch/fold-$folding-$seed-fused" ] || continue
        for how in plain bare; do
            [ -f "$scratch/fold-$folding-$seed-$how" ] || continue 2
        done
        came=$((came + 1))
        for how in plain bare; do
            case $how in
            plain) off="the lowering's fusions are" ;;
            bare) off="the optimizer is" ;;
            esac
            if ! cmp -s "$scratch/fold-$folding-$seed-fused" \
                    "$scratch/fold-$folding-$seed-$how"; then
                echo "fuzzing: $folding programs of seed $seed answer" \
                     "something else when $off turned off"
                failed=1
            fi
        done
    done
    if [ "$came" -eq 0 ]; then
        echo "fuzzing: no seed of the $folding programs was folded all three" \
             "ways in $seconds seconds"
        failed=1
    fi
    folds=$((folds + came))
done
if [ -n "$wrong" ]; then
    echo "fuzzing: bytes this compiler was not written for stopped it:"
    printf '%s\n' "$wrong" | sed 's/^/    /'
    failed=1
fi
if [ "$failed" -ne 0 ]; then
    exit 1
fi
echo "fuzzing: $((fuzzed * 400)) input(s) made from $fuzzed of 80 seeds, seed $first first, over ten" \
     "boundaries in $(($(date +%s) - began)) seconds, every one of them an" \
     "answer or a refusal under a build that checks itself, and the source and" \
     "edge ones of $folds of 16 seeds folding to the same answers compiled the" \
     "other two ways"
