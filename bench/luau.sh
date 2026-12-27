#!/bin/sh
# Luau's own benchmarks beside the same work written in Kest. The workloads
# under `bench` are this project's choice; these are Luau's -- from the
# `bench/tests` of its own repository, run there by its own `bench_support.lua`
# -- and `bench/luau/` is each written in Kest with the same sizes, the same
# section timed, twenty-four runs and the four slowest thrown away, and said
# the way `bench_support.lua` says it. Five are Luau's own tests, and five the
# Computer Language Benchmarks Game's from its `tests/shootout`. What is printed
# is the middle of what is left, in milliseconds: Luau's interpreter at -O2, its
# native tier, Lua 5.4 and LuaJIT where `KEST_LUA` and `KEST_LUAJIT` name them
# and the test runs on them (Luau's own tests are written in Luau, so most do
# not; `-` says so), this language's machine, and its release engine. Each Kest
# one says a duration only
# when it is handed `time`; without it it does the work once and says whether it
# came out right, which is all the gate asks of it. Not part of the gate: a
# duration is not a pass or a fail. The same table is written to
# `bench/luau.tsv` with when, where and how busy, for `bench/chart.py` to draw
# as `bench/chart-luau.svg`.
#
# A test is not run on one engine and then the next: a round runs every test
# on every engine once and the next round runs them all again, `BEST` rounds
# (five unless it says otherwise), and each engine's number is the least of
# the middles its rounds said. What a neighbour did for a second falls on one
# run of many cells rather than on every run of one, which on a machine
# somebody else is using is the difference between a table and a guess.
#
#   KEST_LUAU=path/to/luau LUAU_BENCH=path/to/luau/bench sh bench/luau.sh
#
# `bench/rivals.sh` builds all three engines at the releases it pins and says
# every variable this reads.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
if [ -z "${KEST_LUAU:-}" ] || [ ! -x "${KEST_LUAU:-}" ] ||
        [ -z "${LUAU_BENCH:-}" ] || [ ! -d "${LUAU_BENCH:-}/tests" ]; then
    echo "set KEST_LUAU to a luau binary and LUAU_BENCH to its bench directory"
    exit 2
fi
# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-$here/out/dev}
kest=${KEST:-$build_dir/kest}
room=$(mktemp -d)
trap 'rm -rf "$room"' EXIT
# A release is built by `kest` as it is installed, with `kest.h` and
# `libkest.a` where it finds them, so the build is installed into the room.
if ! cmake --install "$build_dir" --prefix "$room/kest" >/dev/null; then
    echo "luau: $build_dir could not be installed"
    exit 2
fi
# Only the harness's own line: a test prints its answers too, and an answer can
# be a number.
middle() {
    grep '^|><|' | tr '|' '\n' | grep -E '^[0-9.]+$' | sort -g |
        awk '{ at[NR] = $1 } END { if (NR) print at[int((NR + 1) / 2)] }'
}
out=${OUT:-$here/bench/luau.tsv}
best=${BEST:-5}
cells=$room/cells
mkdir "$cells"
# Where each of the Kest programs is in Luau's tree, and the name the harness
# says it under.
source_of() {
    case $1 in
    binarytrees) echo shootout/binary-trees.lua ;;
    fannkuch) echo shootout/fannkuch-redux.lua ;;
    mandel) echo shootout/mandel.lua ;;
    nbody) echo shootout/n-body.lua ;;
    spectralnorm) echo shootout/spectral-norm.lua ;;
    *) echo "$1.lua" ;;
    esac
}
# A cell is a test and an engine; `note` keeps what one round said in it, and
# `least` is the least of those, or `-` where no round said a number.
note() {
    echo "${3:--}" >>"$cells/$1.$2"
}
least() {
    said=$(grep -v '^-$' "$cells/$1.$2" | sort -g | head -n 1)
    echo "${said:--}"
}
# The middle of what an engine said, or `-` where there is no engine or the
# test does not run on it.
rival() {
    if [ -z "$1" ] || [ ! -x "$1" ]; then
        echo -
        return
    fi
    said=$(cd "$LUAU_BENCH" && "$@" 2>/dev/null | middle)
    echo "${said:--}"
}
# Built before the rounds, because building is not what is measured.
for program in "$here"/bench/luau/*.kest; do
    # The library is the installed one's: `KEST_LIB` names a place that has no
    # `kest.h` and `libkest.a` beside it, and a release is built with those.
    if ! (cd "$room" && unset KEST_LIB && "$room/kest/bin/kest" build \
        --release "$program" >"$room/said" 2>&1); then
        echo "luau: $program was not compiled:"
        cat "$room/said"
        exit 2
    fi
done
loaded=$(cut -d' ' -f1 /proc/loadavg)
round=0
while [ "$round" -lt "$best" ]; do
    for program in "$here"/bench/luau/*.kest; do
        name=$(basename "$program" .kest)
        source=tests/$(source_of "$name")
        measure=$(basename "$source" .lua)
        note "$measure" 1 "$(rival "$KEST_LUAU" -O2 "$source")"
        note "$measure" 2 "$(rival "$KEST_LUAU" -O2 --codegen "$source")"
        note "$measure" 3 "$(rival "${KEST_LUA:-}" "$source")"
        note "$measure" 4 "$(rival "${KEST_LUAJIT:-}" "$source")"
        note "$measure" 5 "$("$kest" run "$program" -- time | middle)"
        note "$measure" 6 "$(rival "$room/$name" time)"
    done
    round=$((round + 1))
done
# How busy the machine was as the rounds began and as they ended, and what
# the command `KEST_BENCH_BUSY` names says it was doing that this kernel
# cannot see, asked as the rounds end.
{
    printf '# taken\t%s\n' "$(date -u +%Y-%m-%d)"
    printf '# commit\t%s\n' "$(cd "$here" && git rev-parse --short HEAD)"
    printf '# machine\t%s\n' \
        "$(awk -F': ' '/^model name/ { print $2; exit }' /proc/cpuinfo)"
    printf '# load\t%s\n' "$loaded"
    printf '# load after\t%s\n' "$(cut -d' ' -f1 /proc/loadavg)"
    if [ -n "${KEST_BENCH_BUSY:-}" ]; then
        printf '# busy\t%s\n' "$(sh -c "$KEST_BENCH_BUSY")"
    fi
    printf '# engines\t%s\n' "$("$kest" --version | cut -d, -f1 |
        sed 's/^kest/Kest/')${KEST_BENCH_RIVALS:+, $KEST_BENCH_RIVALS}, all by $(
        ${CC:-cc} --version | sed -n 1p)"
    printf '# best of\t%s\n' "$best"
    printf 'engine\tmeasure\tms\tanswer\n'
} >"$out"
printf 'test\tluau -O2\tluau --codegen\tlua 5.4\tluajit\tkest\tkest release\n'
for program in "$here"/bench/luau/*.kest; do
    name=$(basename "$program" .kest)
    measure=$(basename "$(source_of "$name")" .lua)
    interpreted=$(least "$measure" 1)
    native=$(least "$measure" 2)
    lua54=$(least "$measure" 3)
    luajit=$(least "$measure" 4)
    machine=$(least "$measure" 5)
    release=$(least "$measure" 6)
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$measure" "$interpreted" \
        "$native" "$lua54" "$luajit" "$machine" "$release"
    for engine in "Luau:$interpreted" "Luau, native:$native" \
        "Lua 5.4:$lua54" "LuaJIT:$luajit" "Kest:$machine" \
        "Kest, compiled:$release"; do
        if [ "${engine##*:}" != - ]; then
            printf '%s\t%s\t%s\t0\n' "${engine%:*}" "$measure" \
                "${engine##*:}" >>"$out"
        fi
    done
done
python3 "$here"/bench/chart.py "$here"/bench/results.tsv "$here"/bench
