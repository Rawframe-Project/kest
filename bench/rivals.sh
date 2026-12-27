#!/bin/sh
# The languages a game would embed instead of this one, fetched at one release
# each and built, so a comparison is taken against the same engines every time
# and anybody can take it again. Each source is checked against the checksum
# written here before anything in it is run; a release moves only by changing
# both lines, in a pull request that says why.
#
# Run on demand, never by CI: it downloads about 400 MB and builds five
# engines, and nothing it makes is a pass or a fail. What it prints is the
# `KEST_*` variables `bench/compare.sh` and `bench/compile.sh` read:
#
#   sh bench/rivals.sh && . out/rivals/env.sh && sh bench/compare.sh
#
# Linux on x86-64, where the comparisons are taken: the WebAssembly toolchain
# is a prebuilt one, and the other five are built from source with `cc`.
set -eu

where=${RIVALS:-out/rivals}
jobs=${JOBS:-8}

LUA_VERSION=5.4.9
LUA_URL=https://www.lua.org/ftp/lua-$LUA_VERSION.tar.gz
LUA_SHA256=2335b6c582a52654f94612bf10d2f4672805d05329aa6568b1d8cd9e5c6fb8e6

LUAU_VERSION=0.751
LUAU_URL=https://github.com/luau-lang/luau/archive/refs/tags/$LUAU_VERSION.tar.gz
LUAU_SHA256=d3646b335c301c2a178ebf4569d4e850941a98ae0a48c53e23d60ce002302112

# LuaJIT makes no releases any more; its `v2.1` branch is what is shipped, so
# one commit of it is pinned.
LUAJIT_VERSION=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
LUAJIT_URL=https://github.com/LuaJIT/LuaJIT/archive/$LUAJIT_VERSION.tar.gz
LUAJIT_SHA256=f3d3ac2702e8fac5e7db30d8ac8092e5180113f769d6f5ae0ac88d1f79c2ae9e

DAS_VERSION=0.6.5
DAS_URL=https://github.com/GaijinEntertainment/daScript/archive/refs/tags/v$DAS_VERSION.tar.gz
DAS_SHA256=2de2cf1a69d6df4b1ce5f1444a4f3913564e6efdac29b59121cb9bc68505ae7b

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
fetch luajit-$LUAJIT_VERSION "$LUAJIT_URL" $LUAJIT_SHA256
fetch daslang-$DAS_VERSION "$DAS_URL" $DAS_SHA256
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

luajit=$where/luajit-$LUAJIT_VERSION/src/luajit
if [ ! -x "$luajit" ]; then
    make -s -C "$where/luajit-$LUAJIT_VERSION" -j"$jobs" CC="${CC:-cc}" \
        >/dev/null
fi

# The language and the LLVM module its `-exe` compiles ahead of time with:
# every other module that binds a library is left out, so the build asks for
# nothing the machine has not got. The LLVM it binds is fetched by its own
# build, from daslang's releases against the checksum that release pins in
# `modules/dasLLVM/CMakeLists.txt` (`DAS_LLVM_FILE_HASH`). It
# puts what it makes in `bin` beside its sources.
das=$where/daslang-$DAS_VERSION/bin/daslang
if [ ! -x "$das" ]; then
    without=
    for module in ACCELERATE AOT_EXAMPLES AUDIO CLANG_BIND CLIPBOARD CRYPTO \
        CUDA FLEX_BISON GLFW HV IMGUI LIVE_HOST MESHOPTIMIZER METAL \
        MINFFT PUGIXML SMT SQLITE STBIMAGE STDDLG TERMINAL TESTS TREE_SITTER \
        TUTORIAL UNIT_TEST VULKAN; do
        without="$without -DDAS_${module}_DISABLED=ON"
    done
    # shellcheck disable=SC2086
    cmake -S "$where/daslang-$DAS_VERSION" -B "$where/daslang-$DAS_VERSION/build" \
        -DCMAKE_BUILD_TYPE=Release $without >/dev/null
    cmake --build "$where/daslang-$DAS_VERSION/build" --target daslang \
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
for made in "$lua" "$luau" "$luajit" "$das" "$wasm3" "$wasi_cxx"; do
    if [ ! -x "$made" ]; then
        echo "rivals: $made was not made"
        exit 1
    fi
done

{
    printf 'export KEST_LUA=%s\n' "$lua"
    printf 'export KEST_LUAU=%s\n' "$luau"
    printf 'export LUAU_BENCH=%s\n' "$where/luau-$LUAU_VERSION/bench"
    printf 'export KEST_LUAJIT=%s\n' "$luajit"
    printf 'export KEST_LUAJIT_SRC=%s\n' "$where/luajit-$LUAJIT_VERSION"
    printf 'export KEST_DAS=%s\n' "$das"
    printf 'export KEST_WASM3=%s\n' "$wasm3"
    printf 'export KEST_WASI_CXX=%s\n' "$wasi_cxx"
    # Said in a table's header, beside this language's own.
    printf "export KEST_BENCH_RIVALS='%s'\n" \
        "Luau $LUAU_VERSION, Lua $LUA_VERSION, LuaJIT 2.1 at $(
            printf %.8s "$LUAJIT_VERSION"), daslang $DAS_VERSION, wasm3 $WASM3_VERSION"
} >"$where/env.sh"
cat "$where/env.sh"
echo "rivals: Lua $LUA_VERSION, Luau $LUAU_VERSION," \
     "LuaJIT $(printf %.8s "$LUAJIT_VERSION"), daslang $DAS_VERSION," \
     "wasm3 $WASM3_VERSION" \
     "and wasi-sdk $WASI_VERSION; . $where/env.sh to use them"
