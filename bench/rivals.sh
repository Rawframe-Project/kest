#!/bin/sh
# The languages a game would embed instead of this one, fetched at one release
# each and built, so a comparison is taken against the same engines every time
# and anybody can take it again. Each source is checked against the checksum
# written here before anything in it is run; a release moves only by changing
# both lines, in a pull request that says why.
#
# Run on demand, never by CI: it downloads about 200 MB and builds three
# engines, and nothing it makes is a pass or a fail. What it prints is the
# `KEST_*` variables `bench/compare.sh` and `bench/compile.sh` read:
#
#   sh bench/rivals.sh && . out/rivals/env.sh && sh bench/compare.sh
#
# Linux on x86-64, where the comparisons are taken: the WebAssembly toolchain
# is a prebuilt one, and the other three are built from source with `cc`.
set -eu

where=${RIVALS:-out/rivals}
jobs=${JOBS:-8}

LUA_VERSION=5.4.9
LUA_URL=https://www.lua.org/ftp/lua-$LUA_VERSION.tar.gz
LUA_SHA256=2335b6c582a52654f94612bf10d2f4672805d05329aa6568b1d8cd9e5c6fb8e6

LUAU_VERSION=0.747
LUAU_URL=https://github.com/luau-lang/luau/archive/refs/tags/$LUAU_VERSION.tar.gz
LUAU_SHA256=2c72471f91c42af7f2c07cc4cc602b27c215346d491d7ab3d80da63050ad43f2

WASM3_VERSION=0.9.0
WASM3_URL=https://github.com/wasm3/wasm3/archive/refs/tags/v$WASM3_VERSION.tar.gz
WASM3_SHA256=cab79ce74bcac25bbf80b5ebe14af9795b9bac30b05ee8f620a3bc8002f3b8e6

# What compiles a workload's C++ to a module wasm3 runs: clang with the WASI
# library beside it, as a game shipping WebAssembly scripts would build them.
WASI_VERSION=34.0
WASI_URL=https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-34/wasi-sdk-$WASI_VERSION-x86_64-linux.tar.gz
WASI_SHA256=b761e3a0721dbae9c09a0059e5fdb2bf917d1b4a8a7b430fb3b5aafb0984b2c4

if [ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]; then
    echo "rivals: built for Linux on x86-64, and this is $(uname -s) $(uname -m)"
    exit 1
fi
mkdir -p "$where"
where=$(cd "$where" && pwd)

# Fetched once into the directory and checked every time, so a file changed
# under the same name is refused rather than built.
fetch() {
    name=$1
    url=$2
    sum=$3
    if [ ! -f "$where/$name.tar.gz" ]; then
        curl -sSfL -o "$where/$name.tar.gz.part" "$url"
        mv "$where/$name.tar.gz.part" "$where/$name.tar.gz"
    fi
    if ! printf '%s  %s\n' "$sum" "$where/$name.tar.gz" |
            sha256sum -c - >/dev/null 2>&1; then
        echo "rivals: $name.tar.gz is not the file this pins ($url)"
        exit 1
    fi
    if [ ! -d "$where/$name" ]; then
        mkdir -p "$where/$name.part"
        tar -xzf "$where/$name.tar.gz" -C "$where/$name.part" \
            --strip-components=1
        mv "$where/$name.part" "$where/$name"
    fi
}

fetch lua-$LUA_VERSION "$LUA_URL" $LUA_SHA256
fetch luau-$LUAU_VERSION "$LUAU_URL" $LUAU_SHA256
fetch wasm3-$WASM3_VERSION "$WASM3_URL" $WASM3_SHA256
fetch wasi-sdk-$WASI_VERSION "$WASI_URL" $WASI_SHA256

lua=$where/lua-$LUA_VERSION/src/lua
if [ ! -x "$lua" ]; then
    make -s -C "$where/lua-$LUA_VERSION" -j"$jobs" CC="${CC:-cc}" linux \
        >/dev/null
fi

luau=$where/luau-$LUAU_VERSION/build/luau
if [ ! -x "$luau" ]; then
    cmake -S "$where/luau-$LUAU_VERSION" -B "$where/luau-$LUAU_VERSION/build" \
        -DCMAKE_BUILD_TYPE=Release -DLUAU_BUILD_TESTS=OFF >/dev/null
    cmake --build "$where/luau-$LUAU_VERSION/build" --target Luau.Repl.CLI \
        -j"$jobs" >/dev/null
fi

# WASI as wasm3 writes it itself, so the build fetches nothing more.
wasm3=$where/wasm3-$WASM3_VERSION/build/wasm3
if [ ! -x "$wasm3" ]; then
    cmake -S "$where/wasm3-$WASM3_VERSION" \
        -B "$where/wasm3-$WASM3_VERSION/build" \
        -DCMAKE_BUILD_TYPE=Release -DBUILD_WASI=simple >/dev/null
    cmake --build "$where/wasm3-$WASM3_VERSION/build" --target wasm3 \
        -j"$jobs" >/dev/null
fi

wasi_cxx=$where/wasi-sdk-$WASI_VERSION/bin/clang++
for made in "$lua" "$luau" "$wasm3" "$wasi_cxx"; do
    if [ ! -x "$made" ]; then
        echo "rivals: $made was not made"
        exit 1
    fi
done

{
    printf 'export KEST_LUA=%s\n' "$lua"
    printf 'export KEST_LUAU=%s\n' "$luau"
    printf 'export KEST_WASM3=%s\n' "$wasm3"
    printf 'export KEST_WASI_CXX=%s\n' "$wasi_cxx"
} >"$where/env.sh"
cat "$where/env.sh"
echo "rivals: Lua $LUA_VERSION, Luau $LUAU_VERSION, wasm3 $WASM3_VERSION" \
     "and wasi-sdk $WASI_VERSION; . $where/env.sh to use them"
