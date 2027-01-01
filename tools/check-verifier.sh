#!/bin/sh
# What the machine reads without asking, proved before it runs. A program is
# compiled, then one number in one instruction is changed to one the program
# has not got -- a slot, a constant, a function, a door of the host, a layout,
# a run of slots, a jump past the end, a jump into the middle of the next
# instruction, a jump back past the start -- and the verifier is asked about
# the module. Each has to be refused with its code, `K0408` for a number that
# names what is not there and `K0409` for a jump that lands where no
# instruction starts, and the program as it was compiled has to be held.
# Nothing is run: what is asked is only whether the verifier would let it.
#
# It reads the module a build made, so what it is written in is C against the
# library's own headers as well as the public one, written here rather than
# kept in `tools/` because it is this check's and nothing else's.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac
cc=${CC:-cc}
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$(dirname "$0")/.." || exit 1

if [ ! -f $build_dir/libkest.a ]; then
    echo "the library is not built"
    exit 1
fi

cat > "$scratch"/refuse.c <<'REFUSE'
// The program `check-verifier.sh` builds and runs: chunks the verifier has to
// refuse. A program is compiled, and then one
// number in one instruction is changed to one the program does not have -- a
// slot past the frame, a constant past the body's, a function, a door or a
// layout past the module's, a jump that lands between two instructions or past
// the end -- and `kest_module_prove` is asked about the module. Each has to be
// refused with the code for what it is, and the program as it was compiled has
// to be held. Nothing here runs a chunk: what is asked is only whether the
// verifier would let it run.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"
#include "build.h"
#include "value.h"
#include "verify.h"

// Twenty lines with nothing in them that a budget hears of.
#define STRAIGHT                                                               \
    FIVE_LINES FIVE_LINES FIVE_LINES FIVE_LINES
#define FIVE_LINES                                                             \
    "k = k * 3 + 1\n" "k = k * 3 + 1\n" "k = k * 3 + 1\n" "k = k * 3 + 1\n"   \
    "k = k * 3 + 1\n"
static const char *PROGRAM =
    "module refused\n"
    "\n"
    "import std.io\n"
    "\n"
    "struct Pair {\n"
    "    a: i32\n"
    "    b: i32\n"
    "}\n"
    "\n"
    "enum Shape {\n"
    "    Dot\n"
    "    Box(i32, i32)\n"
    "}\n"
    "\n"
    "struct Trio {\n"
    "    a: i32\n"
    "    b: i32\n"
    "    c: i32\n"
    "}\n"
    "\n"
    "fn trios(n: i32) -> [Trio] {\n"
    "    return [Trio(n, n, n)]\n"
    "}\n"
    "\n"
    "fn made(n: i32) -> Pair {\n"
    "    return Pair(n, n + 1)\n"
    "}\n"
    "\n"
    "fn wide(s: Shape) -> i32 {\n"
    "    return match s {\n"
    "        Dot -> 0\n"
    "        Box(w, h) -> w * h\n"
    "    }\n"
    "}\n"
    "\n"
    "fn pieces(n: i32) -> i32 {\n"
    "    let a = \"{n}ab\"\n"
    "    let b = \"{n}cde\"\n"
    "    let c = \"{a}{b}\"\n"
    "    return len(a) + len(b) + len(c)\n"
    "}\n"
    "\n"
    "fn deeper(n: i32) -> i32 {\n"
    "    if n <= 0 {\n"
    "        return 0\n"
    "    }\n"
    "    return 1 + deeper(n - 1)\n"
    "}\n"
    "\n"
    "struct Inner {\n"
    "    tag: i32\n"
    "    xs: [i32; 4]\n"
    "}\n"
    "\n"
    "struct Outer {\n"
    "    ins: [Inner; 2]\n"
    "}\n"
    "\n"
    "struct Broad {\n"
    "    rows: [[i32; 9]; 9]\n"
    "}\n"
    "\n"
    "struct Many {\n"
    "    grid: [[i32; 4]; 2]\n"
    "    nest: [[Inner; 3]; 2]\n"
    "}\n"
    "\n"
    "fn main() -> i32 {\n"
    "    let xs: [Pair] = array()\n"
    "    let n = 0\n"
    "    while n < 40 {\n"
    "        push(xs, Pair(n, n * 2))\n"
    "        n += 3\n"
    "    }\n"
    "    let p = xs[2]\n"
    "    let total = xs[1].b + deeper(3) + p.a + p.b + pieces(1) +\n"
    "        wide(Shape.Box(2, 3)) + made(4).b\n"
    "    let outers: [Outer] = array()\n"
    "    let manys: [Many] = array()\n"
    "    io.print(\"{total} {inside(outers, 0, 2)} {many(manys, 0, 1, 2)}\")\n"
    "    io.print(\"{careful(total)} {heaped(total) + filled(1)} {worked(total)}\")\n"
    "    io.print(\"{guarded(total)} {stores(total)} {spelled(total)}\")\n"
    "    io.print(\"{called(total)} {handed(calm, total)}\")\n"
    "    let tg = tagged(Tagged.Two(1, 2), Tagged.Word(\"ab\"))\n"
    "    io.print(\"{tg}\")\n"
    "    io.print(\"{wide(shaped())} {weighed(xs, 0)} {kept(total)}\")\n"
    "    io.print(\"{broad(total)}\")\n"
    "    return total % 7\n"
    "}\n"
    "\n"
    "fn broad(n: i32) -> i32 {\n"
    "    let one: [i32; 9] = [n, n, n, n, n, n, n, n, n]\n"
    "    let a = Broad([one, one, one, one, one, one, one, one, one])\n"
    "    let b = a\n"
    "    return b.rows[n % 9][n % 9]\n"
    "}\n"
    "\n"
    "fn inside(outers: [Outer], k: i32, j: i32) -> i32 {\n"
    "    outers[k].ins[1].xs[j] = 9\n"
    "    return outers[k].ins[1].xs[j]\n"
    "}\n"
    "\n"
    "fn many(manys: [Many], k: i32, i: i32, j: i32) -> i32 {\n"
    "    manys[k].grid[i][j] = 9\n"
    "    return k\n"
    "}\n"
    "\n"
    "fn careful(n: i32) -> i32 no.alloc {\n"
    "    return calm(n) * 2\n"
    "}\n"
    "\n"
    "fn idly(n: i32) deterministic {\n"
    "}\n"
    "\n"
    "fn idles(n: i32) {\n"
    "    let f: fn(i32) = idly\n"
    "    f(n)\n"
    "}\n"
    "\n"
    "fn calm(n: i32) -> i32 {\n"
    "    return n + 1\n"
    "}\n"
    "\n"
    "fn filled(n: i32) -> i32 {\n"
    "    let row = array(2, n)\n"
    "    let rows = [row]\n"
    "    return row[0] + len(rows)\n"
    "}\n"
    "\n"
    "fn heaped(n: i32) -> i32 {\n"
    "    let ys: [i32] = array()\n"
    "    push(ys, n)\n"
    "    return ys[0]\n"
    "}\n"
    "\n"
    "fn worked(n: i32) -> i32 {\n"
    "    let total = 0\n"
    "    scratch {\n"
    "        let zs: [i32] = array()\n"
    "        push(zs, n)\n"
    "        total = zs[0]\n"
    "    }\n"
    "    return total\n"
    "}\n"
    "\n"
    "fn guarded(n: i32) -> i32 {\n"
    "    let total = 0\n"
    "    if n > 0 {\n"
    "        scratch {\n"
    "            let zs: [i32] = array()\n"
    "            push(zs, n)\n"
    "            total = zs[0]\n"
    "        }\n"
    "    }\n"
    "    return total\n"
    "}\n"
    "\n"
    "fn stores(n: i32) -> i32 {\n"
    "    let pairs: store<Pair> = store(2)\n"
    "    let ints: store<i32> = store(2)\n"
    "    add(pairs, Pair(n, n + 1))\n"
    "    add(ints, n)\n"
    "    return len(pairs) + len(ints)\n"
    "}\n"
    "\n"
    "fn spelled(n: i32) -> i32 {\n"
    "    let bytes: [u8] = array()\n"
    "    push(bytes, u8(65))\n"
    "    push(bytes, \"hi\")\n"
    "    let words: [i32] = array()\n"
    "    push(words, n)\n"
    "    return len(text(bytes)) + len(words)\n"
    "}\n"
    "\n"
    "fn called(n: i32) -> i32 {\n"
    "    let f: fn(i32) -> i32 = calm\n"
    "    return n + f(n)\n"
    "}\n"
    "\n"
    "fn handed(f: fn(i32) -> i32, n: i32) -> i32 {\n"
    "    return n + f(n)\n"
    "}\n"
    "\n"
    "fn handedRun(f: fn([i32]) -> i32, xs: [i32]) -> i32 {\n"
    "    return f(xs)\n"
    "}\n"
    "\n"
    "fn shaped() -> Shape {\n"
    "    return Shape.Box(2, 3)\n"
    "}\n"
    "\n"
    "fn rowed(k: i32) -> i32 {\n"
    "    let xs: [i32; 4] = [k, k + 1, k + 2, k + 3]\n"
    "    return xs[k]\n"
    "}\n"
    "\n"
    "fn turned(n: i32) -> i32 {\n"
    "    let k = 0\n"
    "    for i in 0..n {\n"
    STRAIGHT STRAIGHT
    "    }\n"
    "    return k\n"
    "}\n"
    "\n"
    "fn owing(k: i32) -> i32 {\n"
    STRAIGHT STRAIGHT
    "    return k\n"
    "}\n"
    "\n"
    "fn along(k: i32) -> i32 {\n"
    STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT
    STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT
    STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT STRAIGHT
    "    return k\n"
    "}\n"
    "\n"
    "fn weighed(pairs: [Pair], k: i32) -> i32 {\n"
    "    let ns: [i32] = array()\n"
    "    push(ns, len(pairs))\n"
    "    if ns[k] > 5 {\n"
    "        return 1\n"
    "    }\n"
    "    return 0\n"
    "}\n"
    "\n"
    "fn kept(n: i32) -> i32 {\n"
    "    let outer: [[i32]] = array()\n"
    "    let early: [i32] = array()\n"
    "    let total = 0\n"
    "    scratch {\n"
    "        let inner: [[i32]] = array()\n"
    "        let made: [i32] = array()\n"
    "        push(made, n)\n"
    "        push(inner, early)\n"
    "        push(inner, made)\n"
    "        stash(inner, made)\n"
    "        total = len(inner)\n"
    "    }\n"
    "    push(outer, early)\n"
    "    return total + len(outer)\n"
    "}\n"
    "\n"
    "enum Either {\n"
    "    names([text])\n"
    "    line(text)\n"
    "}\n"
    "\n"
    "fn either(n: i32) -> i32 {\n"
    "    let outer: [Either] = array()\n"
    "    push(outer, Either.line(\"b\"))\n"
    "    let total = 0\n"
    "    scratch {\n"
    "        let one = Either.line(\"a\")\n"
    "        if n > 0 {\n"
    "            one = Either.names([\"made {n}\"])\n"
    "        }\n"
    "        let inner: [Either] = array()\n"
    "        push(inner, one)\n"
    "        total = len(inner)\n"
    "    }\n"
    "    return total + len(outer)\n"
    "}\n"
    "\n"
    "fn stash(xs: [[i32]], x: [i32]) {\n"
    "    push(xs, x)\n"
    "    push(xs, x)\n"
    "}\n"
    "\n"
    "extern fn Host.words() -> [text]\n"
    "\n"
    "fn shelved(t: text) {\n"
    "    let words = Host.words()\n"
    "    push(words, t)\n"
    "    push(words, t)\n"
    "}\n"
    "\n"
    "fn through(t: text) {\n"
    "    shelved(t)\n"
    "    shelved(\"made {len(t)} here\")\n"
    "}\n"
    "\n"
    "fn boxed(xs: [[text]], t: text, n: i32) {\n"
    "    let box = [t]\n"
    "    if n > 0 {\n"
    "        push(xs, box)\n"
    "    }\n"
    "    push(xs, box)\n"
    "}\n"
    "\n"
    "fn unboxed(xs: [text], t: text, n: i32) {\n"
    "    let box = [t]\n"
    "    if n > 0 {\n"
    "        push(xs, box[0])\n"
    "    }\n"
    "    push(xs, box[0])\n"
    "}\n"
    "\n"
    "fn chosen(xs: [text], t: text, n: i32) {\n"
    "    let one = if n > 0 -> t else -> \"made {n}\"\n"
    "    push(xs, one)\n"
    "    push(xs, one)\n"
    "}\n"
    "\n"
    "fn shelf(xs: [[text]], ts: [text], n: i32) {\n"
    "    let rows = [ts, [\"made {n}\"]]\n"
    "    push(xs, rows[0])\n"
    "    push(xs, rows[1])\n"
    "}\n"
    "\n"
    "fn hosted(xs: [text], ts: [text], n: i32) {\n"
    "    let one = if n > 0 -> ts else -> Host.words()\n"
    "    push(xs, one[0])\n"
    "    push(xs, one[0])\n"
    "}\n"
    "\n"
    "extern fn Host.keep(ts: [text])\n"
    "\n"
    "fn stored(xs: [text], t: text) {\n"
    "    let mine: [text] = array()\n"
    "    Host.keep(mine)\n"
    "    push(mine, t)\n"
    "    push(xs, Host.words()[0])\n"
    "    push(xs, Host.words()[0])\n"
    "}\n"
    "\n"
    "fn wrapping(xs: [[text]], t: text) {\n"
    "    push(xs, [t])\n"
    "    push(xs, [t])\n"
    "}\n"
    "\n"
    "fn outer(ys: [text], t: text) {\n"
    "    let rows: [[text]] = array()\n"
    "    wrapping(rows, t)\n"
    "    push(ys, rows[0][0])\n"
    "    push(ys, rows[0][0])\n"
    "}\n"
    "\n"
    "fn laidin(xs: [[text]], t: text) {\n"
    "    push(xs[0], t)\n"
    "    push(xs[1], t)\n"
    "}\n"
    "\n"
    "fn given(xs: [[i32]]) -> [i32] {\n"
    "    push(xs, xs[0])\n"
    "    return xs[0]\n"
    "}\n"
    "\n"
    "fn rowed(xs: [[[i32]]]) -> [[i32]] {\n"
    "    let row: [[i32]] = array()\n"
    "    push(xs, row)\n"
    "    return row\n"
    "}\n"
    "\n"
    "fn byRow(xs: [[[i32]]], x: [i32]) {\n"
    "    let row = rowed(xs)\n"
    "    push(row, x)\n"
    "    push(row, x)\n"
    "}\n"
    "\n"
    "fn both(xs: [[[i32]]], ys: [[[i32]]]) {\n"
    "    let row: [[i32]] = array()\n"
    "    push(xs, row)\n"
    "    push(ys, row)\n"
    "}\n"
    "\n"
    "fn byBoth(xs: [[[i32]]], x: [i32]) {\n"
    "    let mine: [[[i32]]] = array()\n"
    "    both(xs, mine)\n"
    "    push(mine[0], x)\n"
    "    push(mine[0], x)\n"
    "}\n"
    "\n"
    "enum Said {\n"
    "    Quiet\n"
    "    Words(text)\n"
    "}\n"
    "\n"
    "enum Two {\n"
    "    Off\n"
    "    On(i32)\n"
    "}\n"
    "\n"
    "fn said(n: i32) -> Said {\n"
    "    if n > 0 {\n"
    "        return Said.Words(\"hi\")\n"
    "    }\n"
    "    return Said.Quiet\n"
    "}\n"
    "\n"
    "fn two(n: i32) -> Two {\n"
    "    return Two.On(n)\n"
    "}\n"
    "\n"
    "enum Lots {\n"
    "    A0\n"
    "    A1\n"
    "    A2\n"
    "    A3\n"
    "    A4\n"
    "    A5\n"
    "    A6\n"
    "    A7\n"
    "    A8\n"
    "    A9\n"
    "    A10\n"
    "    A11\n"
    "    A12\n"
    "    A13\n"
    "    A14\n"
    "    A15\n"
    "    A16\n"
    "    A17\n"
    "    A18\n"
    "    A19\n"
    "    A20\n"
    "    A21\n"
    "    A22\n"
    "    Count(i32)\n"
    "    Late(text)\n"
    "}\n"
    "\n"
    "fn late(m: Lots) -> i32 {\n"
    "    return match m {\n"
    "        A0 -> 0\n"
    "        A1 -> 1\n"
    "        A2 -> 2\n"
    "        A3 -> 3\n"
    "        A4 -> 4\n"
    "        A5 -> 5\n"
    "        A6 -> 6\n"
    "        A7 -> 7\n"
    "        A8 -> 8\n"
    "        A9 -> 9\n"
    "        A10 -> 10\n"
    "        A11 -> 11\n"
    "        A12 -> 12\n"
    "        A13 -> 13\n"
    "        A14 -> 14\n"
    "        A15 -> 15\n"
    "        A16 -> 16\n"
    "        A17 -> 17\n"
    "        A18 -> 18\n"
    "        A19 -> 19\n"
    "        A20 -> 20\n"
    "        A21 -> 21\n"
    "        A22 -> 22\n"
    "        Count(n) -> n\n"
    "        Late(t) -> 4242\n"
    "    }\n"
    "}\n"
    "\n"
    "enum Pick {\n"
    "    Num(i32)\n"
    "    Other(i32)\n"
    "}\n"
    "\n"
    "fn zeroed(c: bool, name: text) -> i32 {\n"
    "    let it = if c -> Lots.A0 else -> Lots.Late(\"x\")\n"
    "    return match it {\n"
    "        A0 -> 7171\n"
    "        Late(t) -> len(t)\n"
    "        else -> 0\n"
    "    }\n"
    "}\n"
    "\n"
    "fn zeroedSet(c: bool, d: bool, name: text) -> i32 {\n"
    "    let late = if d -> Lots.Count(1) else -> Lots.Late(\"x\")\n"
    "    let it = if c -> Lots.A0 else -> late\n"
    "    return match it {\n"
    "        A0 -> 7272\n"
    "        else -> 0\n"
    "    }\n"
    "}\n"
    "\n"
    "fn picked(c: bool, n: i32, name: text) -> i32 {\n"
    "    let e = if c -> Pick.Num(n) else -> Pick.Other(n + 1)\n"
    "    return match e {\n"
    "        Num(k) -> 6161\n"
    "        Other(k) -> k + len(name)\n"
    "    }\n"
    "}\n"
    "\n"
    "struct Clocks {\n"
    "    one: i64\n"
    "    two: i64\n"
    "}\n"
    "\n"
    "extern fn Host.clocks() -> Clocks\n"
    "\n"
    "fn late() -> Clocks {\n"
    "    return Host.clocks()\n"
    "}\n"
    "\n"
    "struct Holder {\n"
    "    f: fn(i32) -> i32 deterministic\n"
    "}\n"
    "\n"
    "fn halving(n: i32) -> i32 deterministic {\n"
    "    return n / 2\n"
    "}\n"
    "\n"
    "fn quartering(n: i32) -> i32 deterministic {\n"
    "    return n / 4\n"
    "}\n"
    "\n"
    "fn steadied(f: fn(i32) -> i32 deterministic, n: i32) -> i32 deterministic {\n"
    "    return f(n)\n"
    "}\n"
    "\n"
    "fn heldBy<T>(x: T, n: i32) -> i32 {\n"
    "    let kept: [T] = array()\n"
    "    push(kept, x)\n"
    "    return n + len(kept)\n"
    "}\n"
    "\n"
    "fn viaArgument(n: i32) -> i32 {\n"
    "    return steadied(halving, n)\n"
    "}\n"
    "\n"
    "fn viaField() -> Holder {\n"
    "    return Holder(halving)\n"
    "}\n"
    "\n"
    "fn viaElement() -> [fn(i32) -> i32 deterministic] {\n"
    "    let fs: [fn(i32) -> i32 deterministic] = array()\n"
    "    push(fs, halving)\n"
    "    return fs\n"
    "}\n"
    "\n"
    "fn viaGeneric(n: i32) -> i32 {\n"
    "    return heldBy(halving, n)\n"
    "}\n"
    "\n"
    "fn viaWrite(fs: [fn(i32) -> i32 deterministic]) {\n"
    "    fs[0] = halving\n"
    "}\n"
    "\n"
    "fn viaPush(fs: [fn(i32) -> i32 deterministic]) {\n"
    "    push(fs, halving)\n"
    "}\n"
    "\n"
    "fn handOn(fs: [fn(i32) -> i32]) {\n"
    "    push(fs, calm)\n"
    "}\n"
    "\n"
    "fn handOnSteady(fs: [fn(i32) -> i32 deterministic]) {\n"
    "    push(fs, halving)\n"
    "}\n"
    "\n"
    "fn viaHandle(fs: [fn(i32) -> i32 deterministic]) {\n"
    "    handOnSteady(fs)\n"
    "}\n"
    "\n"
    "enum Tagged {\n"
    "    Word(text)\n"
    "    Two(i64, i64)\n"
    "}\n"
    "\n"
    "fn tagged(a: Tagged, b: Tagged) -> i64 {\n"
    "    let c = a\n"
    "    let d = b\n"
    "    let one = match c {\n"
    "        Word(t) -> i64(t[0])\n"
    "        Two(x, y) -> x + y\n"
    "    }\n"
    "    let two = match d {\n"
    "        Word(t) -> i64(len(t))\n"
    "        Two(x, y) -> x * y\n"
    "    }\n"
    "    return one + two\n"
    "}\n"
    "\n"
    "fn viaJoin(c: bool, n: i32) -> i32 {\n"
    "    let f: fn(i32) -> i32 deterministic = if c -> halving else -> quartering\n"
    "    return steadied(f, n)\n"
    "}\n"
    "\n"
    "fn rowInto(grid: [[i32]], row: [i32], n: i32, at: i32) {\n"
    "    grid[at] = row\n"
    "}\n"
    "\n"
    "fn rowBefore(grid: [[i32]], row: [i32], n: i32) {\n"
    "    grid[n - 1] = row\n"
    "}\n"
    "\n"
    "fn stepInto(\n"
    "    fs: [fn(i32) -> i32 deterministic],\n"
    "    f: fn(i32) -> i32 deterministic,\n"
    "    g: fn(i32) -> i32,\n"
    "    at: i32\n"
    ") {\n"
    "    fs[at] = f\n"
    "}\n"
    "\n"
    "enum NestedRes<T> failure {\n"
    "    ok Ok(T)\n"
    "    Err(text)\n"
    "}\n"
    "\n"
    "enum OtherRes {\n"
    "    Ok(text)\n"
    "    Err(i32)\n"
    "}\n"
    "\n"
    "enum TwoNest {\n"
    "    First(NestedRes<i32>)\n"
    "    Second(OtherRes)\n"
    "}\n"
    "\n"
    "fn nestedOk(r: NestedRes<NestedRes<i32>>) -> NestedRes<i32> {\n"
    "    return match r {\n"
    "        Ok(v) -> v\n"
    "        Err(e) -> NestedRes.Err(e)\n"
    "    }\n"
    "}\n"
    "\n"
    "fn twoNestOk(t: TwoNest) -> NestedRes<i32> {\n"
    "    return match t {\n"
    "        First(v) -> v\n"
    "        Second(o) -> NestedRes.Err(\"x\")\n"
    "    }\n"
    "}\n"
    "\n"
    "fn cellOf(grid: [[i32]], n: i32, y: i32, x: i32) -> i32 {\n"
    "    return grid[y][x]\n"
    "}\n"
    "\n"
    "fn bytes(rows: [[u8]], row: [u8], at: i32) -> i32 {\n"
    "    return i32(rows[at][at]) + i32(row[at])\n"
    "}\n"
    "\n"
    "fn oneOf(xs: [i32], at: i32) -> i32 {\n"
    "    return xs[at]\n"
    "}\n"
    "\n"
    "fn times(xs: [i32], a: f64, b: f64) -> f64 {\n"
    "    return a * b\n"
    "}\n"
    "\n"
    "fn larger(xs: [i32], a: i32, b: i32) -> i32 {\n"
    "    let most = a\n"
    "    if b > a {\n"
    "        most = b\n"
    "    }\n"
    "    return most + 1\n"
    "}\n"
    "\n"
    "fn oneMore(xs: [i32], grid: [[i32]], n: i32, at: i32) {\n"
    "    xs[at] = n + 1\n"
    "}\n"
    "\n"
    "struct Both {\n"
    "    one: i64\n"
    "    two: i64\n"
    "}\n"
    "\n"
    "fn bothInto(xs: [Both], both: Both, ns: [i64], n: i64, at: i32) {\n"
    "    xs[at] = both\n"
    "    ns[at] = n\n"
    "}\n"
    "\n"
    "fn halved(xs: [f32], at: i32) -> f32 {\n"
    "    let one = xs[at]\n"
    "    return one / 2.0\n"
    "}\n";

// The layout of the type of this name, or UINT16_MAX.
static uint16_t layout_named(const KestModule *module, const char *name) {
    for (uint32_t i = 0; i < module->layout_count && i < UINT16_MAX; i++) {
        const KestType *type = module->layout_types[i];
        if (type != NULL && type->name != NULL &&
            strcmp(type->name, name) == 0) {
            return (uint16_t)i;
        }
    }
    return UINT16_MAX;
}

// The body the function of this name was compiled to, or NULL.
static KestChunk *body_named(KestModule *module, const char *name) {
    for (uint32_t f = 0; f < module->count; f++) {
        const char *wrote = module->functions[f]->wrote;
        if (wrote != NULL && strcmp(wrote, name) == 0) {
            return module->functions[f];
        }
    }
    return NULL;
}

// Whether the module is held, and if not, whether what was said carries this
// code.
static bool refused_with(KestBuild *build, const char *code) {
    KestDiags said;
    kest_diags_init(&said, build->arena);
    bool held = kest_module_prove(&build->module, build->arena, &said);
    if (code == NULL) {
        return held && said.error_count == 0;
    }
    for (uint32_t i = 0; i < said.count; i++) {
        if (strcmp(said.items[i].code, code) == 0) {
            return !held;
        }
    }
    return false;
}

// The same, and what was said with that code carries these words.
static bool refused_saying(KestBuild *build, const char *code,
                           const char *words) {
    KestDiags said;
    kest_diags_init(&said, build->arena);
    bool held = kest_module_prove(&build->module, build->arena, &said);
    for (uint32_t i = 0; i < said.count; i++) {
        if (strcmp(said.items[i].code, code) == 0 &&
            said.items[i].message != NULL &&
            strstr(said.items[i].message, words) != NULL) {
            return !held;
        }
    }
    return false;
}

// The first instruction anywhere in the module carrying an operand of this
// kind, as the chunk, where the instruction is and which operand, or the
// first in the function `body` names when it names one.
// One that carries nought is passed over when what is written is one fewer.
// The `weigh` numbered `nth` in a body, of those that say more than `over`
// slots.
static uint8_t *weigh_in(const KestModule *module, const char *body,
                         uint32_t over, uint32_t nth) {
    for (uint32_t f = 0; f < module->count; f++) {
        KestChunk *chunk = module->functions[f];
        if (body != NULL &&
            (chunk->wrote == NULL || strcmp(chunk->wrote, body) != 0)) {
            continue;
        }
        for (uint32_t i = 0; i < chunk->code_count;
             i += kest_op_wide(chunk->code[i])) {
            if (strcmp(kest_op_name(chunk->code[i]), "weigh") == 0 &&
                (uint32_t)(chunk->code[i + 1] | (chunk->code[i + 2] << 8)) >
                    over &&
                nth-- == 0) {
                return chunk->code + i + 1;
            }
        }
    }
    return NULL;
}

static bool first_with(KestModule *module, const char *named, uint32_t operand,
                       bool counted, const char *body, KestChunk **in,
                       uint32_t *at) {
    for (uint32_t f = 0; f < module->count; f++) {
        KestChunk *chunk = module->functions[f];
        if (body != NULL &&
            (chunk->wrote == NULL || strcmp(chunk->wrote, body) != 0)) {
            continue;
        }
        for (uint32_t i = 0; i < chunk->code_count;
             i += kest_op_wide(chunk->code[i])) {
            if (strcmp(kest_op_name(chunk->code[i]), named) == 0 &&
                kest_op_wide(chunk->code[i]) >= 3 + 2 * operand &&
                (!counted || chunk->code[i + 1 + 2 * operand] != 0 ||
                 chunk->code[i + 2 + 2 * operand] != 0)) {
                *in = chunk;
                *at = i;
                return true;
            }
        }
    }
    return false;
}

// The next instruction in the chunk that is the same one as the instruction
// at `at`, or UINT32_MAX when there is none.
static uint32_t next_same(const KestChunk *chunk, uint32_t at) {
    for (uint32_t i = at + kest_op_wide(chunk->code[at]); i < chunk->code_count;
         i += kest_op_wide(chunk->code[i])) {
        if (chunk->code[i] == chunk->code[at]) {
            return i;
        }
    }
    return UINT32_MAX;
}

// What is written in place of a number that is one fewer than it was, and in
// place of a jump one byte further than it lands.
#define FEWER 0xFFFE
#define BETWEEN 0xFFFD
// And in place of a slot, the last one the body has.
#define LAST 0xFFFC
// The layout beside it: what the other of a grid's two layouts is.
#define SAME 0xFFFB

typedef struct {
    const char *what;
    const char *op;
    uint32_t operand;
    uint16_t written;
    const char *code;
} Case;

// Bodies that hold a value read by what stands before it, a tag or the bytes
// of a text, and a write beside it to be turned onto that.
static const char *OVER =
    "module over\n"
    "\n"
    "enum F {\n"
    "    word(text)\n"
    "    pair(i32, i32)\n"
    "}\n"
    "\n"
    "enum X {\n"
    "    only(F)\n"
    "}\n"
    "\n"
    "fn said(e: F) -> i32 {\n"
    "    match e {\n"
    "        word(t) {\n"
    "            return i32(t[0])\n"
    "        }\n"
    "        pair(a, b) {\n"
    "            return a + b\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn tag(e: F, n: i32) -> i32 {\n"
    "    let z = 1\n"
    "    if n > 3 {\n"
    "        z = 0\n"
    "    }\n"
    "    return said(e) + z\n"
    "}\n"
    "\n"
    "fn bytes(t: text, n: i32) -> i32 {\n"
    "    let z = 1\n"
    "    if n > 3 {\n"
    "        z = 0\n"
    "    }\n"
    "    return i32(t[0]) + z\n"
    "}\n"
    "\n"
    "fn runs(run: [F; 2], n: i32, i: i32) -> i32 {\n"
    "    let z = n\n"
    "    z = 0\n"
    "    return said(run[i]) + z\n"
    "}\n"
    "\n"
    "fn cut(x: X, y: X, n: i32) -> i32 {\n"
    "    let kept = x\n"
    "    if n > 3 {\n"
    "        kept = y\n"
    "    }\n"
    "    match kept {\n"
    "        only(e) {\n"
    "            return said(e) + n\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn made(e: F, n: i32) -> i32 {\n"
    "    let kept = e\n"
    "    let z = 1\n"
    "    if n > 3 {\n"
    "        z = 0\n"
    "    } else {\n"
    "        kept = F.word(\"ab\")\n"
    "    }\n"
    "    match kept {\n"
    "        word(t) {\n"
    "            return i32(t[0]) + z\n"
    "        }\n"
    "        pair(a, b) {\n"
    "            return a + b + z\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "enum G {\n"
    "    word(i32, text)\n"
    "    pair(i32, i32, i32)\n"
    "}\n"
    "\n"
    "enum Y {\n"
    "    held(G)\n"
    "    plain(i64)\n"
    "}\n"
    "\n"
    "fn inner(e: Y, n: i32) -> i32 {\n"
    "    let kept = e\n"
    "    let z = 1\n"
    "    if n > 3 {\n"
    "        z = 0\n"
    "    } else {\n"
    "        kept = Y.held(G.word(1, \"ab\"))\n"
    "    }\n"
    "    match kept {\n"
    "        held(g) {\n"
    "            match g {\n"
    "                word(k, t) {\n"
    "                    return i32(t[0]) + k + z\n"
    "                }\n"
    "                pair(a, b, c) {\n"
    "                    return a + b + c + z\n"
    "                }\n"
    "            }\n"
    "        }\n"
    "        plain(w) {\n"
    "            return z\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "enum N1 {\n"
    "    only(F)\n"
    "}\n"
    "\n"
    "enum N2 {\n"
    "    only(N1)\n"
    "}\n"
    "\n"
    "enum N3 {\n"
    "    only(N2)\n"
    "}\n"
    "\n"
    "enum N4 {\n"
    "    only(N3)\n"
    "}\n"
    "\n"
    "enum N5 {\n"
    "    only(N4)\n"
    "}\n"
    "\n"
    "enum N6 {\n"
    "    only(N5)\n"
    "}\n"
    "\n"
    "enum N7 {\n"
    "    only(N6)\n"
    "}\n"
    "\n"
    "enum N8 {\n"
    "    only(N7)\n"
    "}\n"
    "\n"
    "fn s1(e: N1) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return said(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn s2(e: N2) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return s1(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn s3(e: N3) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return s2(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn s4(e: N4) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return s3(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn s5(e: N5) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return s4(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn s6(e: N6) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return s5(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn s7(e: N7) -> i32 {\n"
    "    match e {\n"
    "        only(a) {\n"
    "            return s6(a)\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn deep(e: N8, n: i32) -> i32 {\n"
    "    let kept = e\n"
    "    let z = 1\n"
    "    if n > 3 {\n"
    "        z = 0\n"
    "    } else {\n"
    "        kept = N8.only(N7.only(N6.only(N5.only(N4.only(N3.only(N2.only(N1.only(F.word(\"ab\")))))))))\n"
    "    }\n"
    "    match kept {\n"
    "        only(a) {\n"
    "            return s7(a) + z\n"
    "        }\n"
    "    }\n"
    "}\n"
    "\n"
    "fn main() -> i32 {\n"
    "    let f = F.pair(7, 1000000)\n"
    "    let all = tag(f, 5) + bytes(\"a\", 1) + runs([f, f], 1, 0)\n"
    "    all += made(f, 1) + inner(Y.held(G.pair(1, 7, 1000000)), 1)\n"
    "    all += deep(N8.only(N7.only(N6.only(N5.only(N4.only(N3.only(N2.only(N1.only(f)))))))), 1)\n"
    "    return all + cut(X.only(F.word(\"a\")), X.only(f), 5) & 0\n"
    "}\n";

int main(int argc, char **argv) {
    const char *where = argc > 1 ? argv[1] : "refused.kest";
    FILE *out = fopen(where, "w");
    if (out == NULL) {
        fprintf(stderr, "refuse: cannot write %s\n", where);
        return 2;
    }
    fputs(PROGRAM, out);
    fclose(out);
    KestBuild *build = kest_build(where, KEST_BUILD_OPTIONS(.errors = stderr));
    remove(where);
    if (build == NULL) {
        fprintf(stderr, "refuse: the program did not compile\n");
        return 2;
    }
    if (!refused_with(build, NULL)) {
        printf("refuse: the program as it was compiled is not held\n");
        return 1;
    }
    Case cases[] = {
        {"a slot past the frame", "store", 0, 0xFFFF, "K0408"},
        {"a constant past the body's", "const", 0, 0xFFFF, "K0408"},
        {"a function past the module's", "call", 0, 0xFFFF, "K0408"},
        {"a door past the module's", "call.host", 0, 0xFFFF, "K0408"},
        {"a layout past the module's", "make.array", 0, 0xFFFF, "K0408"},
        {"a run of slots past the frame", "load.n", 1, 0xFFFF, "K0408"},
        {"a jump past the end", "jump.false.lt.k", 2, 0xFFFF, "K0409"},
        {"a jump between two instructions", "jump.false.lt.k", 2, BETWEEN,
         "K0409"},
        {"a jump back to before the body", "loop", 0, 0xFFFF, "K0409"},
        {"a return one slot short of the declaration", "return", 0, FEWER,
         "K0410"},
        {"a call handing a function another number of slots", "call", 1,
         0xFFFF, "K0410"},
        {"a concat of more pieces than there are", "concat", 0, 0xFFFF,
         "K0410"},
        {"a concat of no pieces, leaving two slots nothing reads", "concat",
         0, 0, "K0410"},
        // The first `concat.i` is `"{n}ab"`: a number and then a piece of
        // text, which is `1` in what it says about them.
        {"a concat.i saying a piece past the last is a number", "concat.i", 1,
         0xFFFF, "K0410"},
        {"a concat.i reading a piece of text as a number", "concat.i", 1, 2,
         "K0411"},
        {"an element written past the end of the frame", "index.to", 1, LAST,
         "K0408"},
        {"a slot read before anything wrote it", "load.k", 0, 2, "K0411"},
        {"a number handed over as an array", "load.k", 0, 1, "K0411"},
        {"an array read as a number", "mod.i.k", 0, 0, "K0411"},
        {"a rotation of none", "rotate", 0, 0, "K0410"},
        {"a piece taken past the end of its value", "field", 0, 0xFFFF,
         "K0410"},
        // `outers[k].ins[1].xs[j]`: a run 24 bytes into an `Outer`, inside
        // the second of its two `Inner`s. Twenty bytes in is that one's
        // `tag`, where no run is. Forty-four is where the `xs` of a third
        // would be, past the end of the forty bytes there are, which only
        // the run's own length says: its place in one `Inner` is a run.
        {"a run read where one of a run holds none", "load.at", 0, 20,
         "K0411"},
        {"a run read past the last of the run it is in", "load.at", 0, 44,
         "K0411"},
        {"a run written where one of a run holds none", "store.elem.run", 0,
         20, "K0411"},
        {"a run written past the last of the run it is in", "store.elem.run",
         0, 44, "K0411"},
        // A run of no rows, which nothing compiles to: the walk of kinds
        // read the first row's width of it all the same, past the frame.
        {"a run of slots of no rows", "load.slots", 2, 0, "K0408"},
    };
    uint32_t refused = 0;
    uint32_t missed = 0;
    for (size_t c = 0; c < sizeof(cases) / sizeof(cases[0]); c++) {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, cases[c].op, cases[c].operand,
                        cases[c].written == FEWER, NULL, &chunk, &at)) {
            printf("refuse: no `%s` in the program for %s\n", cases[c].op,
                   cases[c].what);
            missed++;
            continue;
        }
        uint32_t place = at + 1 + 2 * cases[c].operand;
        uint8_t low = chunk->code[place];
        uint8_t high = chunk->code[place + 1];
        uint16_t written = cases[c].written;
        if (written == BETWEEN) {
            // Between two instructions: one byte further than it lands.
            written = (uint16_t)((low | (high << 8)) + 1);
        } else if (written == FEWER) {
            written = (uint16_t)((low | (high << 8)) - 1);
        } else if (written == LAST) {
            written = (uint16_t)(chunk->slot_count - 1);
        }
        chunk->code[place] = (uint8_t)(written & 0xFF);
        chunk->code[place + 1] = (uint8_t)(written >> 8);
        if (refused_with(build, cases[c].code)) {
            refused++;
        } else {
            printf("refuse: %s was held\n", cases[c].what);
            missed++;
        }
        chunk->code[place] = low;
        chunk->code[place + 1] = high;
    }
    // What a way through a body weighs, and a payment on it that says less. The
    // last has all of them but one at its end, which pays for the whole way, so
    // that only how far it goes unpaid is wrong with it.
    {
        static const struct {
            const char *body;
            uint32_t over;
            uint16_t written;
            const char *what;
        } unpaid[] = {
            {NULL, 64, 64, "a wide value moved for less than it costs"},
            {"refused.turned", 0, 0, "a turn of a loop that weighs more than "
                                     "the step it pays"},
            {"refused.owing", 0, 0, "a body that gives back what it owes"},
        };
        for (size_t c = 0; c < sizeof(unpaid) / sizeof(unpaid[0]); c++) {
            uint8_t *at =
                weigh_in(&build->module, unpaid[c].body, unpaid[c].over, 0);
            if (at == NULL) {
                printf("refuse: no `weigh` for %s\n", unpaid[c].what);
                missed++;
                continue;
            }
            uint8_t was[2] = {at[0], at[1]};
            at[0] = (uint8_t)unpaid[c].written;
            at[1] = 0;
            if (refused_with(build, "K0410")) {
                refused++;
            } else {
                printf("refuse: %s was held\n", unpaid[c].what);
                missed++;
            }
            memcpy(at, was, 2);
        }
        uint32_t many = 0;
        while (weigh_in(&build->module, "refused.along", 0, many) != NULL) {
            many++;
        }
        if (many < 2) {
            printf("refuse: no long way with a `weigh` in the middle\n");
            missed++;
        } else {
            uint8_t *at[8] = {NULL};
            uint8_t was[8] = {0};
            many = many > 8 ? 8 : many;
            for (uint32_t i = 0; i < many; i++) {
                at[i] = weigh_in(&build->module, "refused.along", 0, i);
                was[i] = at[i][0];
            }
            at[many - 1][1] = 0x40;
            bool held = refused_with(build, NULL);
            for (uint32_t i = 0; i + 1 < many; i++) {
                at[i][0] = 0;
            }
            if (held && refused_with(build, "K0410")) {
                refused++;
            } else {
                printf("refuse: a way that goes too far unpaid was held, or "
                       "one that pays too much was not\n");
                missed++;
            }
            for (uint32_t i = 0; i < many; i++) {
                at[i][0] = was[i];
            }
            at[many - 1][1] = 0;
        }
    }
    // `manys[k].grid[i][j]`: eight `i32` read as one run, 0 bytes into a
    // `Many`. Thirty-six bytes in is the `xs` of the first `Inner` of `nest`,
    // a run of four that is not all of its `Inner`, so eight from there would
    // step on into the next one's `tag`. Asked of `many`'s own write, because
    // the first one in the module is `inside`'s.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, "store.elem.run", 0, false,
                        "refused.many", &chunk, &at)) {
            printf("refuse: no `store.elem.run` in `many`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 1];
            uint8_t high = chunk->code[at + 2];
            chunk->code[at + 1] = 36;
            chunk->code[at + 2] = 0;
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: a run of runs written where a run of them "
                       "holds a shorter run was held\n");
                missed++;
            }
            chunk->code[at + 1] = low;
            chunk->code[at + 2] = high;
        }
    }
    // A piece of text and another piece's length, side by side and each
    // what it says it is: the `load2` of the first text's two slots made one
    // of its text and the second text's length.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint8_t load2 = 0;
        while (load2 < 255 && strcmp(kest_op_name(load2), "load2") != 0) {
            load2++;
        }
        for (uint32_t f = 0; chunk == NULL && f < build->module.count; f++) {
            KestChunk *one = build->module.functions[f];
            if (strstr(one->name, "pieces") == NULL) {
                continue;
            }
            for (uint32_t i = 0; i < one->code_count;
                 i += kest_op_wide(one->code[i])) {
                if (one->code[i] == load2 &&
                    (one->code[i + 3] | (one->code[i + 4] << 8)) ==
                        (one->code[i + 1] | (one->code[i + 2] << 8)) + 1) {
                    chunk = one;
                    at = i;
                    break;
                }
            }
        }
        if (chunk == NULL) {
            printf("refuse: no text loaded whole for a piece and another's "
                   "length\n");
            missed++;
        } else {
            uint8_t was[5];
            memcpy(was, chunk->code + at, 5);
            uint32_t first = (uint32_t)(was[1] | (was[2] << 8));
            uint32_t other = first + 3;
            chunk->code[at + 3] = (uint8_t)(other & 0xFF);
            chunk->code[at + 4] = (uint8_t)(other >> 8);
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: a piece of text and another's length was "
                       "held\n");
                missed++;
            }
            memcpy(chunk->code + at, was, 5);
        }
    }
    // A body given room for 65535 slots of stack that fills every one of
    // them and then loops onto itself. The walk of the stack kept each
    // place's depth in sixteen bits with 65535 meaning not reached yet, so
    // the loop was a place never reached however often it was, and the walk
    // went round it for ever. Reading 65535 slots nothing wrote is what it
    // has to be refused for, as it is one slot shallower.
    {
        uint8_t load_n = 0;
        uint8_t loop = 0;
        uint8_t give = 0;
        uint8_t weigh = 0;
        while (load_n < 255 && strcmp(kest_op_name(load_n), "load.n") != 0) {
            load_n++;
        }
        while (weigh < 255 && strcmp(kest_op_name(weigh), "weigh") != 0) {
            weigh++;
        }
        while (loop < 255 && strcmp(kest_op_name(loop), "loop") != 0) {
            loop++;
        }
        while (give < 255 && strcmp(kest_op_name(give), "return") != 0) {
            give++;
        }
        KestChunk *chunk = NULL;
        for (uint32_t f = 0; chunk == NULL && f < build->module.count; f++) {
            if (strstr(build->module.functions[f]->name, "deeper") != NULL) {
                chunk = build->module.functions[f];
            }
        }
        if (chunk == NULL) {
            printf("refuse: no `deeper` to fill to the brim\n");
            missed++;
        } else {
            uint8_t brim[14] = {weigh, 0xFF, 0xFF, load_n, 0, 0, 0xFF,
                                0xFF, loop, 3, 0, give, 1, 0};
            uint8_t *code = chunk->code;
            uint32_t code_count = chunk->code_count;
            uint16_t slot_count = chunk->slot_count;
            uint16_t stack_needed = chunk->stack_needed;
            chunk->code = brim;
            chunk->code_count = sizeof(brim);
            chunk->slot_count = 0xFFFF;
            chunk->stack_needed = 0xFFFF;
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: a stack filled to its room was held\n");
                missed++;
            }
            chunk->code = code;
            chunk->code_count = code_count;
            chunk->slot_count = slot_count;
            chunk->stack_needed = stack_needed;
        }
    }
    // And a body given one slot less than the answer of the door it calls takes.
    // A host writes the answer over the arguments and past them, so what keeps
    // it inside the stack is this count and nothing asked where the door is.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, "call.host", 0, false, "refused.late",
                        &chunk, &at) ||
            chunk->stack_needed != 2) {
            printf("refuse: no door that answers two slots\n");
            missed++;
        } else {
            chunk->stack_needed = 1;
            if (refused_with(build, "K0410")) {
                refused++;
            } else {
                printf("refuse: a door answering past the room of a body was "
                       "held\n");
                missed++;
            }
            chunk->stack_needed = 2;
        }
    }
    // And a function the program makes a value of, no longer marked as one:
    // what a call through a value costs is counted over those that are.
    {
        KestChunk *chunk = NULL;
        for (uint32_t f = 0; chunk == NULL && f < build->module.count; f++) {
            if (build->module.functions[f]->as_value) {
                chunk = build->module.functions[f];
            }
        }
        if (chunk == NULL) {
            printf("refuse: no function made a value of\n");
            missed++;
        } else {
            chunk->as_value = false;
            if (refused_with(build, "K0408")) {
                refused++;
            } else {
                printf("refuse: a value of a function not marked as one was "
                       "held\n");
                missed++;
            }
            chunk->as_value = true;
        }
    }
    // A promise the checker held and the code does not keep: `careful`
    // promises `no.alloc` and calls `calm`, and its call is turned to
    // `heaped`, which takes and gives as much and makes an array. Every
    // instruction is what it says it is, so only the walk of what each body
    // reaches finds it, and says so as a fault in the compiler.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint32_t heaped = UINT32_MAX;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote != NULL && strcmp(wrote, "refused.heaped") == 0) {
                heaped = f;
            }
        }
        if (heaped == UINT32_MAX ||
            !first_with(&build->module, "call", 0, false, "refused.careful",
                        &chunk, &at)) {
            printf("refuse: no call in `careful` to turn to `heaped`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 1];
            uint8_t high = chunk->code[at + 2];
            chunk->code[at + 1] = (uint8_t)(heaped & 0xFF);
            chunk->code[at + 2] = (uint8_t)(heaped >> 8);
            if (refused_with(build, "K0405")) {
                refused++;
            } else {
                printf("refuse: a `no.alloc` body calling one that makes an "
                       "array was held\n");
                missed++;
            }
            chunk->code[at + 1] = low;
            chunk->code[at + 2] = high;
        }
    }
    // A block of working memory closed where it was opened, and opened where
    // it was closed: `worked`'s `scratch` written as `unscratch` closes a
    // block nothing opened, and its `unscratch` written as `scratch` leaves
    // with one open. Both name one slot and the stack is the same either way,
    // so only the walk of the blocks can tell. The first is pointed at `n`,
    // which holds a number, because the slot `scratch` would have written
    // holds nothing yet and that would be refused first.
    {
        uint8_t scratch = 0;
        uint8_t unscratch = 0;
        while (scratch < 255 && strcmp(kest_op_name(scratch), "scratch") != 0) {
            scratch++;
        }
        while (unscratch < 255 &&
               strcmp(kest_op_name(unscratch), "unscratch") != 0) {
            unscratch++;
        }
        const char *swapped[2] = {"scratch", "unscratch"};
        const uint8_t into[2] = {unscratch, scratch};
        const char *saying[2] = {"nothing opened", "leaves with"};
        for (uint32_t s = 0; s < 2; s++) {
            KestChunk *chunk = NULL;
            uint32_t at = 0;
            if (!first_with(&build->module, swapped[s], 0, false,
                            "refused.worked", &chunk, &at)) {
                printf("refuse: no `%s` in `worked`\n", swapped[s]);
                missed++;
                continue;
            }
            uint8_t was[3];
            memcpy(was, chunk->code + at, 3);
            chunk->code[at] = into[s];
            if (s == 0) {
                chunk->code[at + 1] = 0;
                chunk->code[at + 2] = 0;
            }
            if (refused_saying(build, "K0411", saying[s])) {
                refused++;
            } else {
                printf("refuse: `%s` written as `%s` was held\n", swapped[s],
                       kest_op_name(into[s]));
                missed++;
            }
            memcpy(chunk->code + at, was, 3);
        }
    }
    // Two ways into the middle of a block of working memory: the jump past
    // `guarded`'s `if` landed just after its `scratch`, so the instruction
    // there is reached with the block open by one way and not by the other.
    // Every instruction is what it says it is and the stack is as deep both
    // ways, so only the walk of the blocks can tell.
    {
        KestChunk *chunk = NULL;
        uint32_t opened = 0;
        uint32_t jump = UINT32_MAX;
        uint32_t operand = 0;
        if (first_with(&build->module, "scratch", 0, false, "refused.guarded",
                       &chunk, &opened)) {
            for (uint32_t i = 0; jump == UINT32_MAX && i < opened;
                 i += kest_op_wide(chunk->code[i])) {
                for (uint32_t k = 0; k < 5; k++) {
                    if (kest_instructions[chunk->code[i]].is[k] ==
                        KEST_OPERAND_FORWARD) {
                        jump = i;
                        operand = k;
                        break;
                    }
                }
            }
        }
        if (jump == UINT32_MAX) {
            printf("refuse: no jump past the block in `guarded`\n");
            missed++;
        } else {
            uint32_t place = jump + 1 + 2 * operand;
            uint8_t low = chunk->code[place];
            uint8_t high = chunk->code[place + 1];
            uint32_t inside = opened + kest_op_wide(chunk->code[opened]) -
                              (jump + kest_op_wide(chunk->code[jump]));
            chunk->code[place] = (uint8_t)(inside & 0xFF);
            chunk->code[place + 1] = (uint8_t)(inside >> 8);
            if (refused_saying(build, "K0411", "where another way arrives")) {
                refused++;
            } else {
                printf("refuse: a jump into a block of working memory was "
                       "held\n");
                missed++;
            }
            chunk->code[place] = low;
            chunk->code[place + 1] = high;
        }
    }
    // Two ways into one instruction with the stack two different depths,
    // which is the walk of the depth's own refusal and the one place it
    // compares a way it took with one it took before. First `main`'s loop
    // sent back two instructions further than its top, past the `load.n` of
    // its body, so it arrives where its body is two deeper than it is.
    {
        KestChunk *chunk = NULL;
        uint32_t loop = 0;
        if (!first_with(&build->module, "loop", 0, false, "refused.main",
                        &chunk, &loop)) {
            printf("refuse: no loop in `main`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[loop + 1];
            uint8_t high = chunk->code[loop + 2];
            uint32_t wide = kest_op_wide(chunk->code[loop]);
            uint32_t top = loop + wide - kest_chunk_u16(chunk, loop + 1);
            uint32_t past = top + kest_op_wide(chunk->code[top]);
            past += kest_op_wide(chunk->code[past]);
            uint32_t back = loop + wide - past;
            chunk->code[loop + 1] = (uint8_t)(back & 0xFF);
            chunk->code[loop + 2] = (uint8_t)(back >> 8);
            char words[64];
            snprintf(words, sizeof words, "`loop` at %u arrives at %u with",
                     loop, past);
            if (refused_saying(build, "K0410", words) &&
                refused_saying(build, "K0410", "where another way arrives")) {
                refused++;
            } else {
                printf("refuse: a loop landing inside its own body was "
                       "held\n");
                missed++;
            }
            chunk->code[loop + 1] = low;
            chunk->code[loop + 2] = high;
        }
    }
    // And the other way round: `guarded`'s jump past its `if` sent to the
    // second of the two constants inside, which the way through reaches with
    // the first one on the stack and the jump with nothing.
    {
        KestChunk *chunk = NULL;
        uint32_t opened = 0;
        uint32_t jump = UINT32_MAX;
        uint32_t operand = 0;
        if (first_with(&build->module, "scratch", 0, false, "refused.guarded",
                       &chunk, &opened)) {
            for (uint32_t i = 0; jump == UINT32_MAX && i < opened;
                 i += kest_op_wide(chunk->code[i])) {
                for (uint32_t k = 0; k < 5; k++) {
                    if (kest_instructions[chunk->code[i]].is[k] ==
                        KEST_OPERAND_FORWARD) {
                        jump = i;
                        operand = k;
                        break;
                    }
                }
            }
        }
        if (jump == UINT32_MAX) {
            printf("refuse: no jump past the block in `guarded`\n");
            missed++;
        } else {
            uint32_t place = jump + 1 + 2 * operand;
            uint8_t low = chunk->code[place];
            uint8_t high = chunk->code[place + 1];
            uint32_t first = opened + kest_op_wide(chunk->code[opened]);
            uint32_t second = first + kest_op_wide(chunk->code[first]);
            uint32_t ahead = second - (jump + kest_op_wide(chunk->code[jump]));
            chunk->code[place] = (uint8_t)(ahead & 0xFF);
            chunk->code[place + 1] = (uint8_t)(ahead >> 8);
            char words[64];
            snprintf(words, sizeof words, "`%s` at %u arrives at %u with",
                     kest_op_name(chunk->code[first]), first, second);
            if (refused_saying(build, "K0410", words) &&
                refused_saying(build, "K0410", "where another way arrives")) {
                refused++;
            } else {
                printf("refuse: a jump landing between two constants was "
                       "held\n");
                missed++;
            }
            chunk->code[place] = low;
            chunk->code[place + 1] = high;
        }
    }
    // A store made as one of what another store holds: `stores` makes a
    // store of `Pair` and one of `i32`, and the first is written as made of
    // the second's layout. Adding a `Pair` to it then writes two slots into
    // a store its handle says holds one, a layout the module has and a stack
    // as deep as before, so only the walk of what each slot holds can tell.
    {
        KestChunk *chunk = NULL;
        uint32_t first = 0;
        uint32_t second = UINT32_MAX;
        if (first_with(&build->module, "new.store", 1, false, "refused.stores",
                       &chunk, &first)) {
            second = next_same(chunk, first);
        }
        if (second == UINT32_MAX) {
            printf("refuse: no two stores made in `stores`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[first + 3];
            uint8_t high = chunk->code[first + 4];
            chunk->code[first + 3] = chunk->code[second + 3];
            chunk->code[first + 4] = chunk->code[second + 4];
            if (refused_saying(build, "K0411", "into a store of what it")) {
                refused++;
            } else {
                printf("refuse: a `Pair` added to a store made of `i32` was "
                       "held\n");
                missed++;
            }
            chunk->code[first + 3] = low;
            chunk->code[first + 4] = high;
        }
    }
    // Text read out of an array that is not bytes: `spelled` loads `bytes`
    // for `text`, and the load is pointed at `words`, the slot the next load
    // reads, which holds an array of `i32`. An array either way and the
    // stack as deep, so only the walk of what each slot holds can tell.
    {
        KestChunk *chunk = NULL;
        uint32_t loaded = UINT32_MAX;
        uint32_t other = UINT32_MAX;
        uint8_t load = 0;
        while (load < 255 && strcmp(kest_op_name(load), "load") != 0) {
            load++;
        }
        for (uint32_t f = 0; chunk == NULL && f < build->module.count; f++) {
            KestChunk *one = build->module.functions[f];
            if (one->wrote == NULL ||
                strcmp(one->wrote, "refused.spelled") != 0) {
                continue;
            }
            // `text.from` carries no number, so it is looked for here rather
            // than through `first_with`, with the instruction before it.
            for (uint32_t i = 0; i < one->code_count;
                 i += kest_op_wide(one->code[i])) {
                if (strcmp(kest_op_name(one->code[i]), "text.from") == 0) {
                    chunk = one;
                    break;
                }
                loaded = i;
            }
        }
        if (chunk != NULL && loaded != UINT32_MAX &&
            chunk->code[loaded] == load) {
            other = next_same(chunk, loaded);
        }
        if (other == UINT32_MAX) {
            printf("refuse: no `bytes` and `words` loaded in `spelled`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[loaded + 1];
            uint8_t high = chunk->code[loaded + 2];
            chunk->code[loaded + 1] = chunk->code[other + 1];
            chunk->code[loaded + 2] = chunk->code[other + 2];
            if (refused_saying(build, "K0411", "an array that is not bytes")) {
                refused++;
            } else {
                printf("refuse: text read out of an array of `i32` was "
                       "held\n");
                missed++;
            }
            chunk->code[loaded + 1] = low;
            chunk->code[loaded + 2] = high;
        }
    }
    // A function value that is known exactly, called as what it is not:
    // `called` keeps the constant that is `calm` and calls it, and the
    // constant is made `made` instead, which takes the one slot `calm` does
    // and gives two. A function the module has and a call as deep as
    // before, so only the walk of what each slot holds can tell.
    {
        KestChunk *chunk = NULL;
        uint32_t kept = 0;
        int64_t calm = -1;
        int64_t made = -1;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote != NULL && strcmp(wrote, "refused.calm") == 0) {
                calm = (int64_t)f;
            } else if (wrote != NULL && strcmp(wrote, "refused.made") == 0) {
                made = (int64_t)f;
            }
        }
        uint32_t which = UINT32_MAX;
        if (first_with(&build->module, "store.k", 1, false, "refused.called",
                       &chunk, &kept)) {
            which = (uint32_t)(chunk->code[kept + 3] |
                               (chunk->code[kept + 4] << 8));
        }
        if (which >= (chunk == NULL ? 0 : chunk->constant_count) ||
            chunk->constant_classes[which] != KEST_CONST_FN ||
            chunk->constants[which].integer != calm || made < 0) {
            printf("refuse: no `calm` kept in `called`\n");
            missed++;
        } else {
            chunk->constants[which].integer = made;
            bool marked = build->module.functions[made]->as_value;
            build->module.functions[made]->as_value = true;
            if (refused_saying(build, "K0411", "as a type it is not")) {
                refused++;
            } else {
                printf("refuse: `made` called as a function giving one slot "
                       "was held\n");
                missed++;
            }
            chunk->constants[which].integer = calm;
            build->module.functions[made]->as_value = marked;
        }
    }
    // And one handed over, which is only its type: `handed` calls `f` with
    // one slot and takes one back, and the call is written handing over two
    // and taking back two. The stack ends as deep either way, so only the
    // type the function was handed over as can tell.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, "call.value", 0, false,
                        "refused.handed", &chunk, &at) ||
            chunk->code[at + 1] != 1 || chunk->code[at + 3] != 1) {
            printf("refuse: no call of `f` in `handed`\n");
            missed++;
        } else {
            chunk->code[at + 1] = 2;
            chunk->code[at + 3] = 2;
            if (refused_saying(build, "K0411",
                               "hands over 2 slot(s) to a function that "
                               "takes 1")) {
                refused++;
            } else {
                printf("refuse: a function taking one slot handed two was "
                       "held\n");
                missed++;
            }
            chunk->code[at + 1] = 1;
            chunk->code[at + 3] = 1;
        }
    }
    // And the same function handed over, called handing over what it takes
    // and taking back two slots where its type gives one. The `add` after it
    // is written as a `pop.n` of two, so the stack ends as deep as before and
    // only the type the function was handed over as can tell.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint8_t pop_n = 0;
        while (pop_n < 255 && strcmp(kest_op_name(pop_n), "pop.n") != 0) {
            pop_n++;
        }
        uint32_t after = 0;
        if (first_with(&build->module, "call.value", 0, false, "refused.handed",
                       &chunk, &at)) {
            after = at + kest_op_wide(chunk->code[at]);
        }
        if (chunk == NULL || chunk->code[at + 1] != 1 ||
            chunk->code[at + 3] != 1 || after >= chunk->code_count ||
            kest_op_wide(chunk->code[after]) != kest_op_wide(pop_n)) {
            printf("refuse: no call of `f` in `handed` with a step of its "
                   "width after it\n");
            missed++;
        } else {
            uint8_t was[3] = {chunk->code[after], chunk->code[after + 1],
                              chunk->code[after + 2]};
            chunk->code[at + 3] = 2;
            chunk->code[after] = pop_n;
            chunk->code[after + 1] = 2;
            chunk->code[after + 2] = 0;
            if (refused_saying(build, "K0411",
                               "takes back 2 slot(s) from a function that "
                               "gives 1")) {
                refused++;
            } else {
                printf("refuse: a function giving one slot taken back as two "
                       "was held\n");
                missed++;
            }
            chunk->code[at + 3] = 1;
            memcpy(&chunk->code[after], was, sizeof was);
        }
    }
    // And called as another function type of the program that is as wide, the
    // one `handedRun` takes: it is handed an array where these hand over a
    // number, and the machine enters what the named type says. Once with `f`
    // known by its type and once with `f` known to be exactly `calm`, which a
    // slot says of a function it may hold nought instead of.
    {
        static const char *const callers[2] = {"refused.handed",
                                               "refused.called"};
        uint16_t other = UINT16_MAX;
        for (uint32_t i = 0; i < build->module.layout_count && i < UINT16_MAX;
             i++) {
            const KestType *type = build->module.layout_types[i];
            if (type != NULL && type->tag == KEST_T_FN && !type->block &&
                type->param_count == 1 && type->params[0]->tag == KEST_T_ARRAY &&
                type->result != NULL && type->result->tag == KEST_T_INT) {
                other = (uint16_t)i;
                break;
            }
        }
        for (uint32_t c = 0; c < 2; c++) {
            KestChunk *chunk = NULL;
            uint32_t at = 0;
            if (other == UINT16_MAX ||
                !first_with(&build->module, "call.value", 2, false, callers[c],
                            &chunk, &at)) {
                printf("refuse: no call through a value in `%s`, or no other "
                       "function type as wide\n", callers[c]);
                missed++;
                continue;
            }
            uint8_t was[2] = {chunk->code[at + 5], chunk->code[at + 6]};
            chunk->code[at + 5] = (uint8_t)(other & 0xFF);
            chunk->code[at + 6] = (uint8_t)(other >> 8);
            if (refused_saying(build, "K0411", "as a type it is not")) {
                refused++;
            } else {
                printf("refuse: `%s` calling a function as one that takes an "
                       "array was held\n", callers[c]);
                missed++;
            }
            memcpy(&chunk->code[at + 5], was, sizeof was);
        }
    }
    // And the type the call names, written as the layout of something that
    // is no function type: the machine holds the function it enters to that
    // layout's number, which nothing but a function type has.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint16_t other = UINT16_MAX;
        for (uint32_t i = 0; i < build->module.layout_count && i < UINT16_MAX;
             i++) {
            const KestType *type = build->module.layout_types[i];
            if (type != NULL && type->tag != KEST_T_FN) {
                other = (uint16_t)i;
                break;
            }
        }
        if (other == UINT16_MAX ||
            !first_with(&build->module, "call.value", 2, false,
                        "refused.handed", &chunk, &at)) {
            printf("refuse: no call of `f` in `handed` naming its type\n");
            missed++;
        } else {
            uint8_t was[2] = {chunk->code[at + 5], chunk->code[at + 6]};
            chunk->code[at + 5] = (uint8_t)(other & 0xFF);
            chunk->code[at + 6] = (uint8_t)(other >> 8);
            if (refused_saying(build, "K0411", "not a function type")) {
                refused++;
            } else {
                printf("refuse: a call through a value naming no function "
                       "type was held\n");
                missed++;
            }
            memcpy(&chunk->code[at + 5], was, sizeof was);
        }
    }
    // Text pushed onto an array as its bytes, said to be pushed onto one of
    // `i32`: `spelled` pushes "hi" onto `bytes`, and the push is rewritten to
    // name the layout `words` was made with.
    {
        KestChunk *chunk = NULL;
        uint32_t pushed = 0;
        uint32_t made = 0;
        uint32_t words = UINT32_MAX;
        if (first_with(&build->module, "push.text", 0, false, "refused.spelled",
                       &chunk, &pushed) &&
            first_with(&build->module, "make.array", 0, false,
                       "refused.spelled", &chunk, &made)) {
            words = next_same(chunk, made);
        }
        if (words == UINT32_MAX ||
            (chunk->code[words + 1] == chunk->code[pushed + 1] &&
             chunk->code[words + 2] == chunk->code[pushed + 2])) {
            printf("refuse: no text pushed and `words` made in `spelled`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[pushed + 1];
            uint8_t high = chunk->code[pushed + 2];
            chunk->code[pushed + 1] = chunk->code[words + 1];
            chunk->code[pushed + 2] = chunk->code[words + 2];
            if (refused_saying(build, "K0411", "which is not bytes")) {
                refused++;
            } else {
                printf("refuse: text pushed onto an array of `i32` was "
                       "held\n");
                missed++;
            }
            chunk->code[pushed + 1] = low;
            chunk->code[pushed + 2] = high;
        }
    }
    // A number held as a handle. `filled` makes an array of its own number and
    // an array of that array, and the first is said to be made of arrays as the
    // second is: the walk of the heap would follow the number as an address.
    {
        KestChunk *chunk = NULL;
        uint32_t row = 0;
        uint32_t rows = 0;
        if (!first_with(&build->module, "make.array", 0, false,
                        "refused.filled", &chunk, &row) ||
            !first_with(&build->module, "array", 0, false, "refused.filled",
                        &chunk, &rows)) {
            printf("refuse: no two arrays made in `filled`\n");
            missed++;
        } else {
            // `array` names its layout after how many it takes.
            uint8_t low = chunk->code[row + 1];
            uint8_t high = chunk->code[row + 2];
            chunk->code[row + 1] = chunk->code[rows + 3];
            chunk->code[row + 2] = chunk->code[rows + 4];
            if (refused_saying(build, "K0411",
                               "as an array and it holds a number")) {
                refused++;
            } else {
                printf("refuse: an array of arrays holding a number was "
                       "held\n");
                missed++;
            }
            chunk->code[row + 1] = low;
            chunk->code[row + 2] = high;
        }
    }
    // A case an enum has not got. `shaped` gives `Shape.Box(2, 3)`, whose
    // tag is the constant 1, and the constant is rewritten to 7: `Shape` has
    // two cases, so what is given is not a `Shape`. And to 0x1000001, whose
    // low three bytes say case 1: a number's case is all of it, and only a
    // length's is the three bytes under its depth.
    const int64_t not_had[] = {7, 0x1000001};
    for (size_t n = 0; n < sizeof(not_had) / sizeof(not_had[0]); n++) {
        KestChunk *chunk = NULL;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote != NULL && strcmp(wrote, "refused.shaped") == 0) {
                chunk = build->module.functions[f];
            }
        }
        uint32_t tag = UINT32_MAX;
        for (uint32_t k = 0; chunk != NULL && k < chunk->constant_count; k++) {
            if (chunk->constant_classes[k] == KEST_CONST_INT &&
                chunk->constants[k].integer == 1) {
                tag = k;
            }
        }
        if (tag == UINT32_MAX) {
            printf("refuse: no tag of 1 in `shaped`\n");
            missed++;
        } else {
            char saying[96];
            snprintf(saying, sizeof saying,
                     "makes a value of an enum with case %lld, which it has "
                     "not got",
                     (long long)not_had[n]);
            chunk->constants[tag].integer = not_had[n];
            if (refused_saying(build, "K0411", saying)) {
                refused++;
            } else {
                printf("refuse: a `Shape` of case %lld was held\n",
                       (long long)not_had[n]);
                missed++;
            }
            chunk->constants[tag].integer = 1;
        }
    }
    // A field read from the middle of another. The first `elem.at` is
    // `xs[1].b`, the `i32` 4 bytes into a `Pair`; 2 bytes in is the middle of
    // `a`, where no field starts.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, "elem.at", 0, false, NULL, &chunk,
                        &at)) {
            printf("refuse: no `elem.at` in the program\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 1];
            uint8_t high = chunk->code[at + 2];
            chunk->code[at + 1] = 2;
            chunk->code[at + 2] = 0;
            if (refused_saying(build, "K0411",
                               "into an element that has no such field "
                               "there")) {
                refused++;
            } else {
                printf("refuse: a field read from the middle of another was "
                       "held\n");
                missed++;
            }
            chunk->code[at + 1] = low;
            chunk->code[at + 2] = high;
        }
    }
    // An element weighed as a number when it is not one. `weighed` weighs
    // `ns[k]`, an `i32`, against 5; the element is rewritten to be read from
    // `pairs` as the `Pair` it is there, which is two numbers and not one.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        KestChunk *made = NULL;
        uint32_t making = 0;
        if (!first_with(&build->module, "jump.false.gt.e", 0, false,
                        "refused.weighed", &chunk, &at) ||
            !first_with(&build->module, "make.array", 0, false, "refused.main",
                        &made, &making)) {
            printf("refuse: no element weighed in `weighed`, or no `[Pair]` "
                   "made in `main`\n");
            missed++;
        } else {
            // `pairs` is the first slot, and the first array `main` makes is
            // `xs`, of `Pair`s.
            uint8_t was[6];
            memcpy(was, &chunk->code[at + 1], 6);
            chunk->code[at + 1] = 0;
            chunk->code[at + 2] = 0;
            chunk->code[at + 5] = made->code[making + 1];
            chunk->code[at + 6] = made->code[making + 2];
            if (refused_saying(build, "K0411",
                               "weighs an element of a layout that is not a "
                               "number")) {
                refused++;
            } else {
                printf("refuse: a `Pair` weighed as a number was held\n");
                missed++;
            }
            memcpy(&chunk->code[at + 1], was, 6);
        }
    }
    // What a block of working memory made, kept in or handed beside
    // something made outside it. `kept` makes `outer` and `early` outside
    // its `scratch` block and `inner` and `made` inside, and pushes `early`
    // into `inner` and hands `inner` and `made` to `stash`. Each is rewritten
    // to read `outer` and `made` instead: `outer` outlives the block, so
    // keeping `made` in it would keep what the block is about to reuse.
    {
        KestChunk *chunk = NULL;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote != NULL && strcmp(wrote, "refused.kept") == 0) {
                chunk = build->module.functions[f];
            }
        }
        // Where each array is kept: the slot each `make.array` is stored to,
        // in the order they are made.
        uint32_t kept_at[4] = {0};
        uint32_t made_count = 0;
        uint32_t into = UINT32_MAX;
        uint32_t handing = UINT32_MAX;
        for (uint32_t i = 0; chunk != NULL && i < chunk->code_count;
             i += kest_op_wide(chunk->code[i])) {
            const char *name = kest_op_name(chunk->code[i]);
            uint32_t next = i + kest_op_wide(chunk->code[i]);
            // A call may have what stands before it paid for in front of it.
            if (strcmp(name, "load2") == 0 && next < chunk->code_count &&
                strcmp(kest_op_name(chunk->code[next]), "weigh") == 0) {
                next += kest_op_wide(chunk->code[next]);
            }
            if (strcmp(name, "make.array") == 0 && made_count < 4 &&
                next < chunk->code_count &&
                strcmp(kest_op_name(chunk->code[next]), "store") == 0) {
                kept_at[made_count++] = chunk->code[next + 1];
            } else if (made_count == 4 && strcmp(name, "load2") == 0 &&
                       chunk->code[i + 1] == kept_at[2] && into == UINT32_MAX) {
                into = i;
            } else if (next < chunk->code_count &&
                       strcmp(kest_op_name(chunk->code[next]), "call") == 0 &&
                       strcmp(name, "load2") == 0) {
                // The two slots of `inner` and `made`.
                handing = i;
            }
        }
        if (into == UINT32_MAX || handing == UINT32_MAX) {
            printf("refuse: `kept` does not push into `inner` and hand it "
                   "on as it was written\n");
            missed++;
        } else {
            const char *saying[2] = {
                "keeps what a block of working memory 1 deep made in "
                "something made 0 deep",
                "hands a call something made 0 deep that could keep what a "
                "block of working memory 1 deep made",
            };
            uint32_t sites[2] = {into, handing};
            for (uint32_t s = 0; s < 2; s++) {
                uint8_t was[5];
                memcpy(was, &chunk->code[sites[s]], 5);
                chunk->code[sites[s] + 1] = (uint8_t)kept_at[0];
                chunk->code[sites[s] + 2] = 0;
                chunk->code[sites[s] + 3] = (uint8_t)kept_at[3];
                chunk->code[sites[s] + 4] = 0;
                if (refused_saying(build, "K0411", saying[s])) {
                    refused++;
                } else {
                    printf("refuse: `kept` %s was held\n",
                           s == 0 ? "keeping `made` in `outer`"
                                  : "handing `made` beside `outer`");
                    missed++;
                }
                memcpy(&chunk->code[sites[s]], was, 5);
            }
        }
    }
    // And what a case carries, where the case is not known: a slot of `one`
    // is an array in one and text in the other, and as deep in both. `either`
    // pushes it into `inner`, and is rewritten to push it into `outer`.
    {
        KestChunk *chunk = body_named(&build->module, "refused.either");
        uint32_t kept_at[2] = {0};
        uint32_t made_count = 0;
        uint32_t into = UINT32_MAX;
        for (uint32_t i = 0; chunk != NULL && i < chunk->code_count;
             i += kest_op_wide(chunk->code[i])) {
            const char *name = kest_op_name(chunk->code[i]);
            uint32_t next = i + kest_op_wide(chunk->code[i]);
            if (next >= chunk->code_count) {
                break;
            }
            const char *after = kest_op_name(chunk->code[next]);
            if (strcmp(name, "make.array") == 0 && made_count < 2 &&
                strcmp(after, "store") == 0) {
                kept_at[made_count++] = chunk->code[next + 1];
            } else if (made_count == 2 && strcmp(name, "load") == 0 &&
                       chunk->code[i + 1] == kept_at[1] &&
                       strcmp(after, "load.n") == 0) {
                into = i;
            }
        }
        if (into == UINT32_MAX) {
            printf("refuse: `either` does not push into `inner` as it was "
                   "written\n");
            missed++;
        } else {
            chunk->code[into + 1] = (uint8_t)kept_at[0];
            if (refused_saying(build, "K0411",
                               "keeps what a block of working memory 1 deep "
                               "made in something made 0 deep")) {
                refused++;
            } else {
                printf("refuse: `either` keeping what a case carries in "
                       "`outer` was held\n");
                missed++;
            }
            chunk->code[into + 1] = (uint8_t)kept_at[1];
        }
    }
    // What a body says of itself its callers rest on: what it puts where of
    // what it is handed and of what it makes, what it gives back, and that it
    // reaches what the host kept, itself or by what it calls. A body that says
    // less than it does is refused itself.
    {
        KestChunk *stash = body_named(&build->module, "refused.stash");
        KestChunk *shelved = body_named(&build->module, "refused.shelved");
        KestChunk *through = body_named(&build->module, "refused.through");
        KestChunk *given = body_named(&build->module, "refused.given");
        KestChunk *by_row = body_named(&build->module, "refused.byRow");
        KestChunk *by_both = body_named(&build->module, "refused.byBoth");
        KestChunk *boxed = body_named(&build->module, "refused.boxed");
        KestChunk *unboxed = body_named(&build->module, "refused.unboxed");
        KestChunk *chosen = body_named(&build->module, "refused.chosen");
        KestChunk *shelf = body_named(&build->module, "refused.shelf");
        KestChunk *hosted = body_named(&build->module, "refused.hosted");
        KestChunk *stored = body_named(&build->module, "refused.stored");
        KestChunk *outer = body_named(&build->module, "refused.outer");
        KestChunk *laidin = body_named(&build->module, "refused.laidin");
        if (stash == NULL || shelved == NULL || through == NULL ||
            given == NULL || boxed == NULL || unboxed == NULL ||
            chosen == NULL || shelf == NULL || hosted == NULL ||
            stored == NULL || outer == NULL || by_row == NULL ||
            by_both == NULL || laidin == NULL) {
            printf("refuse: a body that puts things somewhere is not there\n");
            return 1;
        }
        const char *puts = "puts into what it was handed";
        const char *reaches = "may reach what the host kept";
        const struct {
            const char *what;
            const char *saying;
            uint64_t *says;
            bool *reaches;
        } LESS[] = {
            {"`stash`: nothing it is handed", puts, &stash->puts_handed, NULL},
            {"`stash`: out of nothing", puts, &stash->puts_from, NULL},
            {"`stash`: into nothing", puts, &stash->puts_into, NULL},
            {"`boxed`: out of nothing", puts, &boxed->puts_from, NULL},
            {"`unboxed`: out of nothing", puts, &unboxed->puts_from, NULL},
            {"`chosen`: out of nothing", puts, &chosen->puts_from, NULL},
            {"`shelf`: out of nothing", puts, &shelf->puts_from, NULL},
            {"`hosted`: out of nothing", puts, &hosted->puts_from, NULL},
            {"`stored`: out of nothing", puts, &stored->puts_from, NULL},
            {"`outer`: out of nothing", puts, &outer->puts_from, NULL},
            {"`shelved`: nothing it is handed", puts, &shelved->puts_handed,
             NULL},
            {"`shelved`: not the host's", reaches, NULL,
             &shelved->reaches_kept},
            {"`through`: nothing it is handed", puts, &through->puts_handed,
             NULL},
            {"`through`: nothing it makes", puts, &through->puts_made, NULL},
            {"`through`: not the host's", reaches, NULL,
             &through->reaches_kept},
            {"`given`: gives back nothing it is handed", "gives back",
             &given->puts_back, NULL},
            {"`byRow`: out of nothing", puts, &by_row->puts_from, NULL},
            {"`byBoth`: out of nothing", puts, &by_both->puts_from, NULL},
        };
        for (size_t s = 0; s < sizeof LESS / sizeof LESS[0]; s++) {
            uint64_t bits = LESS[s].says == NULL ? 1 : *LESS[s].says;
            bool was = LESS[s].reaches == NULL ? true : *LESS[s].reaches;
            if (LESS[s].says != NULL) {
                *LESS[s].says = 0;
            } else {
                *LESS[s].reaches = false;
            }
            if (bits != 0 && was &&
                refused_saying(build, "K0411", LESS[s].saying)) {
                refused++;
            } else {
                printf("refuse: %s was held\n", LESS[s].what);
                missed++;
            }
            if (LESS[s].says != NULL) {
                *LESS[s].says = bits;
            } else {
                *LESS[s].reaches = was;
            }
        }
        // `laidin` puts what it is handed into an array inside another.
        if (laidin->puts_itself) {
            printf("refuse: `laidin` says it puts into nothing further in\n");
            missed++;
        }
        laidin->puts_itself = true;
        if (refused_saying(build, "K0411", "says it does not")) {
            refused++;
        } else {
            printf("refuse: `laidin`: nothing further in was held\n");
            missed++;
        }
        laidin->puts_itself = false;
    }
    // What a body says it made where: a claim the walk holds the value to,
    // never one it believes. `shaped` makes one `Shape` and `said` two
    // `Said`s, each where an instruction as wide as one finishes it.
    {
        KestModule *module = &build->module;
        KestChunk *shaped = body_named(module, "refused.shaped");
        KestChunk *made_two = body_named(module, "refused.said");
        uint16_t shape = layout_named(module, "refused.Shape");
        uint16_t words = layout_named(module, "refused.Said");
        uint16_t narrow = layout_named(module, "refused.Two");
        uint16_t trio = layout_named(module, "refused.Trio");
        if (shaped == NULL || shaped->made_count != 1 || made_two == NULL ||
            made_two->made_count != 2 || shape == UINT16_MAX ||
            words == UINT16_MAX || narrow == UINT16_MAX ||
            trio == UINT16_MAX || shaped->made[0].layout != shape) {
            printf("refuse: `shaped` and `said` do not say what they make\n");
            missed++;
        } else {
            KestMadeCase was = shaped->made[0];
            uint32_t past = was.at + kest_op_wide(shaped->code[was.at]);
            struct {
                const char *what;
                uint32_t at;
                uint16_t layout;
                const char *saying;
            } claims[] = {
                {"made inside an instruction", was.at + 1, was.layout,
                 "where no instruction starts"},
                {"made by the instruction after", past, was.layout,
                 "where no `rotate` or run of constants as wide as one is"},
                {"of a layout past the module's", was.at, UINT16_MAX,
                 "where no `rotate` or run of constants as wide as one is"},
                {"of a struct as wide", was.at, trio,
                 "where no `rotate` or run of constants as wide as one is"},
                {"of a narrower enum", was.at, narrow,
                 "where no `rotate` or run of constants as wide as one is"},
                {"of an enum as wide whose case carries text there", was.at,
                 words, "as text"},
            };
            for (size_t c = 0; c < sizeof(claims) / sizeof(claims[0]); c++) {
                shaped->made[0].at = claims[c].at;
                shaped->made[0].layout = claims[c].layout;
                if (refused_saying(build, "K0411", claims[c].saying)) {
                    refused++;
                } else {
                    printf("refuse: a `Shape` said to be %s was held\n",
                           claims[c].what);
                    missed++;
                }
            }
            shaped->made[0] = was;
            KestMadeCase first = made_two->made[0];
            made_two->made[0] = made_two->made[1];
            made_two->made[1] = first;
            if (refused_saying(build, "K0411", "where no instruction starts")) {
                refused++;
            } else {
                printf("refuse: `said` with what it makes out of order was "
                       "held\n");
                missed++;
            }
            made_two->made[1] = made_two->made[0];
            made_two->made[0] = first;
        }
    }
    // An arm past the twenty-fourth case. `late` weighs `m`'s tag against
    // each case in turn, and past the test of the twenty-fourth the tag can
    // still be the twenty-fifth: the arm for `Late` runs, and is walked. Its
    // `4242` is rewritten to a load of the slot after the tag, which holds
    // `Late`'s text and is handed back as a number. That the program as it
    // was compiled is held says the other half: the arm for `Count`, the
    // twenty-fourth, reads its `i32` where `Late` has text, through that one
    // case alone.
    {
        KestChunk *chunk = body_named(&build->module, "refused.late");
        uint32_t at = UINT32_MAX;
        for (uint32_t i = 0; chunk != NULL && i < chunk->code_count;
             i += kest_op_wide(chunk->code[i])) {
            if (chunk->code[i] == KEST_OP_CONST) {
                uint32_t k = kest_chunk_u16(chunk, i + 1);
                if (k < chunk->constant_count &&
                    chunk->constant_classes[k] == KEST_CONST_INT &&
                    chunk->constants[k].integer == 4242) {
                    at = i;
                }
            }
        }
        if (at == UINT32_MAX) {
            printf("refuse: no `4242` in `late`\n");
            missed++;
        } else {
            uint8_t was[3];
            memcpy(was, chunk->code + at, 3);
            chunk->code[at] = KEST_OP_LOAD;
            chunk->code[at + 1] = 1;
            chunk->code[at + 2] = 0;
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: text handed back as a number in the arm for "
                       "the twenty-fifth case was held\n");
                missed++;
            }
            memcpy(chunk->code + at, was, 3);
        }
    }
    // A tag that is nought on one way, case 0 as a constant with nothing
    // said about it, meeting a tag that says more on the other. Nought is
    // case 0, so what they meet as can be case 0, and an arm for it is
    // walked. Each arm's marker is rewritten to hand a parameter's text back
    // as a number, which a walk of it refuses.
    //
    // `zeroed`: `Lots.A0`'s run of noughts, its claim taken away, meets a
    // `Late` made where it is written, which is exactly `Late`.
    // `zeroedSet`: the same, meeting a `Count` or a `Late`, which is the
    // last bit of the set and no exact case.
    // `picked`: `Num`'s `rotate` made a jump to `Other`'s, its claim taken
    // away, so a tag of nought and a tag of 1 meet before the value is made,
    // and what is made is not said to be `Other`.
    {
        struct {
            const char *body;
            int64_t marker;
            uint16_t text;
            bool jumps;
        } meets[] = {
            {"refused.zeroed", 7171, 1, false},
            {"refused.zeroedSet", 7272, 2, false},
            {"refused.picked", 6161, 2, true},
        };
        for (size_t m = 0; m < sizeof(meets) / sizeof(meets[0]); m++) {
            KestChunk *chunk = body_named(&build->module, meets[m].body);
            uint32_t marker = UINT32_MAX;
            for (uint32_t i = 0; chunk != NULL && i < chunk->code_count;
                 i += kest_op_wide(chunk->code[i])) {
                if (chunk->code[i] == KEST_OP_CONST) {
                    uint32_t k = kest_chunk_u16(chunk, i + 1);
                    if (k < chunk->constant_count &&
                        chunk->constant_classes[k] == KEST_CONST_INT &&
                        chunk->constants[k].integer == meets[m].marker) {
                        marker = i;
                    }
                }
            }
            // The claim taken away: the run of noughts, or the first
            // `rotate`, which the second is where it jumps to.
            uint32_t dropped = UINT32_MAX;
            for (uint32_t c = 0; chunk != NULL && c < chunk->made_count;
                 c++) {
                uint8_t op = chunk->code[chunk->made[c].at];
                if (dropped == UINT32_MAX &&
                    (meets[m].jumps ? op == KEST_OP_ROTATE
                                    : op == KEST_OP_CONST_RUN)) {
                    dropped = c;
                }
            }
            if (marker == UINT32_MAX || dropped == UINT32_MAX ||
                (meets[m].jumps && dropped + 1 >= chunk->made_count)) {
                printf("refuse: `%s` is not laid out as this asks\n",
                       meets[m].body);
                missed++;
                continue;
            }
            KestMadeCase *claims = chunk->made;
            uint32_t claim_count = chunk->made_count;
            KestMadeCase kept[8];
            uint32_t left = 0;
            for (uint32_t c = 0; c < claim_count && left < 8; c++) {
                if (c != dropped) {
                    kept[left++] = claims[c];
                }
            }
            uint32_t from = claims[dropped].at;
            uint8_t turned[3];
            memcpy(turned, chunk->code + from, 3);
            if (meets[m].jumps) {
                uint32_t to = claims[dropped + 1].at;
                uint32_t over = to - (from + 3u);
                chunk->code[from] = KEST_OP_JUMP;
                chunk->code[from + 1] = (uint8_t)(over & 0xFF);
                chunk->code[from + 2] = (uint8_t)(over >> 8);
            }
            uint8_t was[3];
            memcpy(was, chunk->code + marker, 3);
            chunk->made = kept;
            chunk->made_count = left;
            if (!refused_with(build, NULL)) {
                printf("refuse: `%s` with nought meeting its tag was not "
                       "held before its arm was rewritten\n",
                       meets[m].body);
                missed++;
            }
            chunk->code[marker] = KEST_OP_LOAD;
            chunk->code[marker + 1] = (uint8_t)(meets[m].text & 0xFF);
            chunk->code[marker + 2] = (uint8_t)(meets[m].text >> 8);
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: `%s` handing text back as a number in the "
                       "arm for case 0 was held\n",
                       meets[m].body);
                missed++;
            }
            memcpy(chunk->code + marker, was, 3);
            memcpy(chunk->code + from, turned, 3);
            chunk->made = claims;
            chunk->made_count = claim_count;
        }
    }
    // A door handed one slot more than it takes, or giving one more than it
    // gives. The stack has room for either, so only the door's declaration
    // says it is wrong: the host would read the caller's value as an
    // argument, or the caller a slot the host never wrote.
    for (uint32_t operand = 1; operand <= 2; operand++) {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, "call.host", operand, false, NULL,
                        &chunk, &at)) {
            printf("refuse: no `call.host` in the program\n");
            missed++;
            continue;
        }
        uint32_t place = at + 1 + 2 * operand;
        uint8_t low = chunk->code[place];
        uint8_t high = chunk->code[place + 1];
        uint32_t one_more = (uint32_t)(low | (high << 8)) + 1;
        chunk->code[place] = (uint8_t)(one_more & 0xFF);
        chunk->code[place + 1] = (uint8_t)(one_more >> 8);
        if (refused_saying(build, "K0410",
                           "hands a door other than what it takes or gives")) {
            refused++;
        } else {
            printf("refuse: a door %s one slot more than it declares was "
                   "held\n",
                   operand == 1 ? "handed" : "giving");
            missed++;
        }
        chunk->code[place] = low;
        chunk->code[place + 1] = high;
    }
    // A body promising what the function value it calls does not: `handed`
    // calls an `fn(i32) -> i32`, which promises nothing, and is marked as
    // promising each in turn. The proof of what a body reaches follows
    // `call` and not a value, so only the type the value is called as can
    // say.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        if (!first_with(&build->module, "call.value", 0, false,
                        "refused.handed", &chunk, &at)) {
            printf("refuse: no `call.value` in `handed`\n");
            missed++;
        } else {
            const char *promises[] = {"no.alloc", "no.host", "deterministic"};
            for (uint32_t p = 0; p < 3; p++) {
                chunk->no_alloc = p == 0;
                chunk->no_host = p == 1;
                chunk->deterministic = p == 2;
                char saying[96];
                snprintf(saying, sizeof saying,
                         "calls a function value that does not promise `%s`",
                         promises[p]);
                if (refused_saying(build, "K0405", saying)) {
                    refused++;
                } else {
                    printf("refuse: a body promising `%s` calling a "
                           "function value that does not was held\n",
                           promises[p]);
                    missed++;
                }
            }
            chunk->no_alloc = false;
            chunk->no_host = false;
            chunk->deterministic = false;
        }
    }
    // A function that promises nothing made a value of a type that promises
    // `deterministic`, by every road a value takes that a program can be
    // written to take: handed to a call, put in a field or an element,
    // through a generic copy, and where two ways meet. (An optional of a
    // function is a road too, and `function_as` holds it the same way, but
    // the compiler cannot yet put a function value in an optional. A generic
    // copy here takes the function and keeps it, rather than giving it back,
    // for the same reason: a copy that gives back a function is compiled as
    // giving nothing.) Each body names `halving` (or `quartering`) as a constant,
    // and the constant is turned to `calm`, which is called alike and
    // promises nothing. A call through the type is proved by what the type
    // promises, so the value has to be held to it where it becomes one.
    {
        uint32_t calm = UINT32_MAX;
        uint32_t halving = UINT32_MAX;
        uint32_t idly = UINT32_MAX;
        uint32_t quartering = UINT32_MAX;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote == NULL) {
                continue;
            }
            if (strcmp(wrote, "refused.calm") == 0) {
                calm = f;
            } else if (strcmp(wrote, "refused.halving") == 0) {
                halving = f;
            } else if (strcmp(wrote, "refused.quartering") == 0) {
                quartering = f;
            } else if (strcmp(wrote, "refused.idly") == 0) {
                idly = f;
            }
        }
        const struct {
            const char *body;
            const char *what;
        } roads[] = {
            {"refused.viaArgument", "handed to a call"},
            {"refused.viaField", "put in a field"},
            {"refused.viaElement", "pushed onto an array"},
            {"refused.viaGeneric", "handed through a generic copy"},
            {"refused.viaJoin", "met with another where two ways join"},
            // Both of these promise what is asked, and only one gives
            // something back.
            {"refused.viaJoin", "and giving nothing met with one that gives"},
        };
        for (size_t r = 0; r < sizeof roads / sizeof roads[0]; r++) {
            KestChunk *chunk = NULL;
            for (uint32_t f = 0; f < build->module.count; f++) {
                const char *wrote = build->module.functions[f]->wrote;
                if (wrote != NULL && strcmp(wrote, roads[r].body) == 0) {
                    chunk = build->module.functions[f];
                }
            }
            uint32_t named = UINT32_MAX;
            uint32_t was = strcmp(roads[r].body, "refused.viaJoin") == 0
                               ? quartering
                               : halving;
            for (uint32_t c = 0; chunk != NULL && c < chunk->constant_count;
                 c++) {
                if (chunk->constant_classes[c] == KEST_CONST_FN &&
                    chunk->constants[c].integer == (int64_t)was) {
                    named = c;
                }
            }
            if (calm == UINT32_MAX || idly == UINT32_MAX ||
                named == UINT32_MAX) {
                printf("refuse: no constant naming a promising function in "
                       "`%s`\n",
                       roads[r].body);
                missed++;
                continue;
            }
            chunk->constants[named].integer = (int64_t)(r == 5 ? idly : calm);
            if (!refused_with(build, NULL)) {
                refused++;
            } else {
                printf("refuse: a function promising nothing %s as one "
                       "promising `deterministic` was held\n",
                       roads[r].what);
                missed++;
            }
            chunk->constants[named].integer = (int64_t)was;
        }
    }
    // And by a write that says it writes something else. `viaWrite` puts
    // `halving` into an element of an array of functions promising
    // `deterministic`; turned to `calm`, and with the write saying it writes
    // a plain `fn(i32) -> i32`, the value fits what the write says and what
    // the write says fits a read of the element. Only asking whether what is
    // written may be held where it goes refuses it.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint32_t calm = UINT32_MAX;
        uint32_t halving = UINT32_MAX;
        uint32_t plain = UINT32_MAX;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote != NULL && strcmp(wrote, "refused.calm") == 0) {
                calm = f;
            } else if (wrote != NULL && strcmp(wrote, "refused.halving") == 0) {
                halving = f;
            }
        }
        for (uint32_t l = 0; l < build->module.layout_count; l++) {
            const KestType *type = build->module.layout_types[l];
            if (type != NULL && type->tag == KEST_T_FN &&
                type->param_count == 1 && !type->no_alloc &&
                !type->no_host && !type->deterministic) {
                plain = l;
            }
        }
        uint32_t named = UINT32_MAX;
        if (first_with(&build->module, "store.elem", 1, false,
                       "refused.viaWrite", &chunk, &at)) {
            for (uint32_t c = 0; c < chunk->constant_count; c++) {
                if (chunk->constant_classes[c] == KEST_CONST_FN &&
                    chunk->constants[c].integer == (int64_t)halving) {
                    named = c;
                }
            }
        }
        if (chunk == NULL || calm == UINT32_MAX || plain == UINT32_MAX ||
            named == UINT32_MAX) {
            printf("refuse: no write of `halving` into an element in "
                   "`viaWrite`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 3];
            uint8_t high = chunk->code[at + 4];
            chunk->constants[named].integer = (int64_t)calm;
            chunk->code[at + 3] = (uint8_t)(plain & 0xFF);
            chunk->code[at + 4] = (uint8_t)(plain >> 8);
            if (refused_saying(build, "K0411", "writes layout")) {
                refused++;
            } else {
                printf("refuse: a function promising nothing written into an "
                       "element promising `deterministic`, as a plain "
                       "function, was held\n");
                missed++;
            }
            chunk->code[at + 3] = low;
            chunk->code[at + 4] = high;
            chunk->constants[named].integer = (int64_t)halving;
        }
    }
    // And by a write out of a slot that holds something else than what the
    // element does: a number where the array holds arrays, which the next read
    // of the element takes for one, and a function promising nothing where it
    // holds ones that promise. Each of these bodies keeps the one that does
    // not belong in the slot after the one that does.
    {
        static const struct {
            const char *body;
            const char *op;
            uint32_t operand;
            const char *what;
        } writes[] = {
            {"refused.rowInto", "elem.from.ll.w", 1,
             "a number into an array of arrays"},
            {"refused.rowBefore", "elem.from", 2,
             "a number into an array of arrays"},
            {"refused.stepInto", "elem.from.ll.w", 1,
             "a function promising nothing into an array of ones that "
             "promise"},
        };
        for (size_t i = 0; i < sizeof(writes) / sizeof(writes[0]); i++) {
            KestChunk *chunk = NULL;
            uint32_t at = 0;
            if (!first_with(&build->module, writes[i].op, writes[i].operand,
                            false, writes[i].body, &chunk, &at) ||
                chunk->code[at + 1 + 2 * writes[i].operand] != 1 ||
                chunk->code[at + 2 + 2 * writes[i].operand] != 0) {
                printf("refuse: no `%s` out of slot 1 in `%s`\n",
                       writes[i].op, writes[i].body);
                missed++;
                continue;
            }
            chunk->code[at + 1 + 2 * writes[i].operand] = 2;
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: `%s` writing %s was held\n", writes[i].op,
                       writes[i].what);
                missed++;
            }
            chunk->code[at + 1 + 2 * writes[i].operand] = 1;
        }
    }
    // And by a cell of a grid read, a write of what was worked out, a product
    // and a move, which read what they take out of the slots that hold it: each
    // named wrong in turn. What a row holds is asked of the grid, so a row said to
    // hold what the grid does is refused as well.
    {
        static const struct {
            const char *body;
            const char *op;
            uint32_t operand;
            uint16_t written;
            const char *what;
        } places[] = {
            {"refused.cellOf", "index.lll", 0, 1, "a grid out of a number"},
            {"refused.cellOf", "index.lll", 1, 0, "a row at an array"},
            {"refused.cellOf", "index.lll", 2, 0, "a cell at an array"},
            {"refused.cellOf", "index.lll", 3, SAME, "a row that is a cell"},
            {"refused.cellOf", "index.lll", 4, SAME, "a cell that is a row"},
            {"refused.oneMore", "store.elem.ll.w", 1, 1,
             "a number into an array of arrays"},
            {"refused.oneMore", "store.elem.ll.w", 1, 2,
             "a number into a number"},
            {"refused.oneMore", "store.elem.ll.w", 2, 0,
             "a number at an array"},
            {"refused.times", "mul.f.ll", 0, 0, "an array by a number"},
            {"refused.times", "mul.f.ll", 1, 0, "a number by an array"},
            {"refused.larger", "move", 1, 0,
             "an array to where a number is read"},
        };
        for (size_t i = 0; i < sizeof(places) / sizeof(places[0]); i++) {
            KestChunk *chunk = NULL;
            uint32_t at = 0;
            if (!first_with(&build->module, places[i].op, places[i].operand,
                            false, places[i].body, &chunk, &at)) {
                printf("refuse: no `%s` in `%s`\n", places[i].op,
                       places[i].body);
                missed++;
                continue;
            }
            uint32_t place = at + 1 + 2 * places[i].operand;
            uint8_t low = chunk->code[place];
            uint8_t high = chunk->code[place + 1];
            uint16_t written = places[i].written;
            if (written == SAME) {
                // The row's layout is the operand before the cell's.
                uint32_t other = at + 1 + 2 * (7 - places[i].operand);
                written = (uint16_t)(chunk->code[other] |
                                     (chunk->code[other + 1] << 8));
            }
            chunk->code[place] = (uint8_t)(written & 0xFF);
            chunk->code[place + 1] = (uint8_t)(written >> 8);
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: `%s` of %s was held\n", places[i].op,
                       places[i].what);
                missed++;
            }
            chunk->code[place] = low;
            chunk->code[place + 1] = high;
        }
    }
    // And by a cell of a grid of bytes read as a cell of a grid of numbers,
    // with the grid, its rows and its cells all named as they are: four bytes
    // read where there is one.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint8_t whole = 0;
        while (whole < 255 && strcmp(kest_op_name(whole), "index.lll") != 0) {
            whole++;
        }
        if (!first_with(&build->module, "index.lll.s", 0, false,
                        "refused.bytes", &chunk, &at)) {
            printf("refuse: no cell of a grid of bytes\n");
            missed++;
        } else {
            uint8_t was = chunk->code[at];
            chunk->code[at] = whole;
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: a cell of bytes read as a number was held\n");
                missed++;
            }
            chunk->code[at] = was;
        }
    }
    // And by an element read as whole words or as an `i32` that is neither: a
    // byte as one of the two, which reads the ones beside it as well, and as
    // two words, which is what a piece of text is read as.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint8_t reads[3] = {0, 0, 0};
        static const char *const NAMES[3] = {"index.ll", "index.ll.w",
                                             "index.ll.t"};
        for (uint32_t n = 0; n < 3; n++) {
            while (reads[n] < 255 &&
                   strcmp(kest_op_name(reads[n]), NAMES[n]) != 0) {
                reads[n]++;
            }
        }
        for (uint32_t f = 0; chunk == NULL && f < build->module.count; f++) {
            KestChunk *one = build->module.functions[f];
            for (uint32_t i = 0; i < one->code_count;
                 i += kest_op_wide(one->code[i])) {
                if (one->code[i] == reads[0]) {
                    chunk = one;
                    at = i;
                    break;
                }
            }
        }
        for (uint32_t n = 1; n < 3; n++) {
            if (chunk == NULL) {
                printf("refuse: no element read that is none of those\n");
                missed++;
                break;
            }
            chunk->code[at] = reads[n];
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: an element read by `%s` that is not one was "
                       "held\n", NAMES[n]);
                missed++;
            }
            chunk->code[at] = reads[0];
        }
    }
    // And by a write of a whole element that names a field of it: how far
    // apart the elements stand says how much is written, so one word named
    // would be two read out of the frame. And by a read of one that is not
    // whole words nor an `i32`.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint32_t narrow = 0;
        if (!first_with(&build->module, "elem.from.ll.w", 0, false,
                        "refused.bothInto", &chunk, &at) ||
            (narrow = next_same(chunk, at)) == UINT32_MAX) {
            printf("refuse: no two whole elements written\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 1];
            uint8_t high = chunk->code[at + 2];
            chunk->code[at + 1] = chunk->code[narrow + 1];
            chunk->code[at + 2] = chunk->code[narrow + 2];
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: a field written as a whole element was "
                       "held\n");
                missed++;
            }
            chunk->code[at + 1] = low;
            chunk->code[at + 2] = high;
        }
        uint8_t whole = 0;
        while (whole < 255 &&
               strcmp(kest_op_name(whole), "index.to.ll.w") != 0) {
            whole++;
        }
        if (!first_with(&build->module, "index.to.ll", 0, false,
                        "refused.halved", &chunk, &at)) {
            printf("refuse: no `f32` read into a local\n");
            missed++;
        } else {
            uint8_t was = chunk->code[at];
            chunk->code[at] = whole;
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: an `f32` read as a whole element was held\n");
                missed++;
            }
            chunk->code[at] = was;
        }
    }
    // And by a push that says it pushes something else, and by a handle to
    // an array of promising functions handed where one of plain functions is
    // taken. An array's element is one type, not one a read may take as less:
    // a push of a plain function onto an array of promising ones, and a body
    // pushing what it likes into an array it was told holds plain functions,
    // both leave something in the array that does not keep its promise.
    {
        KestChunk *chunk = NULL;
        uint32_t at = 0;
        uint32_t calm = UINT32_MAX;
        uint32_t halving = UINT32_MAX;
        uint32_t plain_hand = UINT32_MAX;
        uint32_t plain = UINT32_MAX;
        for (uint32_t f = 0; f < build->module.count; f++) {
            const char *wrote = build->module.functions[f]->wrote;
            if (wrote != NULL && strcmp(wrote, "refused.calm") == 0) {
                calm = f;
            } else if (wrote != NULL && strcmp(wrote, "refused.halving") == 0) {
                halving = f;
            } else if (wrote != NULL && strcmp(wrote, "refused.handOn") == 0) {
                plain_hand = f;
            }
        }
        for (uint32_t l = 0; l < build->module.layout_count; l++) {
            const KestType *type = build->module.layout_types[l];
            if (type != NULL && type->tag == KEST_T_FN &&
                type->param_count == 1 && !type->no_alloc &&
                !type->no_host && !type->deterministic) {
                plain = l;
            }
        }
        uint32_t named = UINT32_MAX;
        if (first_with(&build->module, "push", 0, false, "refused.viaPush",
                       &chunk, &at)) {
            for (uint32_t c = 0; c < chunk->constant_count; c++) {
                if (chunk->constant_classes[c] == KEST_CONST_FN &&
                    chunk->constants[c].integer == (int64_t)halving) {
                    named = c;
                }
            }
        }
        if (chunk == NULL || calm == UINT32_MAX || plain == UINT32_MAX ||
            named == UINT32_MAX) {
            printf("refuse: no push of `halving` in `viaPush`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 1];
            uint8_t high = chunk->code[at + 2];
            chunk->constants[named].integer = (int64_t)calm;
            chunk->code[at + 1] = (uint8_t)(plain & 0xFF);
            chunk->code[at + 2] = (uint8_t)(plain >> 8);
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: a function promising nothing pushed onto an "
                       "array of ones promising `deterministic`, as a plain "
                       "function, was held\n");
                missed++;
            }
            chunk->code[at + 1] = low;
            chunk->code[at + 2] = high;
            chunk->constants[named].integer = (int64_t)halving;
        }
        chunk = NULL;
        if (plain_hand == UINT32_MAX ||
            !first_with(&build->module, "call", 0, false, "refused.viaHandle",
                        &chunk, &at)) {
            printf("refuse: no call in `viaHandle` to turn to `handOn`\n");
            missed++;
        } else {
            uint8_t low = chunk->code[at + 1];
            uint8_t high = chunk->code[at + 2];
            chunk->code[at + 1] = (uint8_t)(plain_hand & 0xFF);
            chunk->code[at + 2] = (uint8_t)(plain_hand >> 8);
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: an array of functions promising "
                       "`deterministic` handed to a body taking an array of "
                       "plain ones was held\n");
                missed++;
            }
            chunk->code[at + 1] = low;
            chunk->code[at + 2] = high;
        }
    }
    // A tag moved without what its cases carry. `tagged` copies `a` into
    // `c` and `b` into `d`, three slots each, then matches each copy. The
    // second copy is made to move one slot or two of `b` -- its tag, or its
    // tag and the first slot of what it carries -- onto `c`, and the second
    // match to read `b` itself. `c`'s tag then says `Word` while what `c`
    // carries is `a`'s `Two(1, 2)`, and the match reads it as text: a run of
    // two numbers read as where text is. Moved whole, all three slots of
    // `b` onto `c`, it is `b`, and is held.
    {
        KestChunk *chunk = body_named(&build->module, "refused.tagged");
        uint32_t stores[2] = {UINT32_MAX, UINT32_MAX};
        uint32_t found = 0;
        for (uint32_t at = 0; chunk != NULL && at < chunk->code_count;
             at += kest_op_wide(chunk->code[at])) {
            if (found < 2 &&
                strcmp(kest_op_name(chunk->code[at]), "store.n") == 0) {
                stores[found++] = at;
            }
        }
        uint32_t second_load = found == 2 ? stores[1] - 5u : UINT32_MAX;
        uint32_t reads_d = UINT32_MAX;
        for (uint32_t at = found == 2 ? stores[1] : UINT32_MAX;
             chunk != NULL && at < chunk->code_count;
             at += kest_op_wide(chunk->code[at])) {
            if (strcmp(kest_op_name(chunk->code[at]), "load.n") == 0 &&
                chunk->code[at + 1] == chunk->code[stores[1] + 1]) {
                reads_d = at;
                break;
            }
        }
        if (reads_d == UINT32_MAX ||
            strcmp(kest_op_name(chunk->code[second_load]), "load.n") != 0) {
            printf("refuse: no two copies and a match of the second in "
                   "`tagged`\n");
            missed++;
        } else {
            uint8_t kept[10];
            memcpy(kept, chunk->code + second_load, 10);
            uint8_t was_read = chunk->code[reads_d + 1];
            uint8_t c_slot = chunk->code[stores[0] + 1];
            const uint8_t moved[] = {1, 2, 3};
            for (size_t m = 0; m < sizeof moved; m++) {
                chunk->code[second_load + 3] = moved[m];
                chunk->code[stores[1] + 1] = c_slot;
                chunk->code[stores[1] + 3] = moved[m];
                chunk->code[reads_d + 1] = chunk->code[second_load + 1];
                bool whole = moved[m] == 3;
                if (whole ? refused_with(build, NULL)
                          : refused_with(build, "K0411")) {
                    refused += whole ? 0u : 1u;
                } else {
                    printf("refuse: %u slot(s) of an enum moved onto "
                           "another's tag was %s\n",
                           moved[m], whole ? "refused" : "held");
                    missed++;
                }
                memcpy(chunk->code + second_load, kept, 10);
                chunk->code[reads_d + 1] = was_read;
            }
        }
    }
    // A nested enum payload whose outer tag is flipped to another case must
    // still be refused: `Ok(NestedRes<i32>)` cannot be read from `Err(text)`,
    // and `First(NestedRes<i32>)` cannot be read from `Second(OtherRes)`,
    // whose tag assigns the opposite payload kinds to cases 0 and 1.
    {
        const char *bodies[] = {"refused.nestedOk", "refused.twoNestOk"};
        const char *whats[] = {
            "a nested enum read from an outer `Err(text)` payload",
            "a nested enum read from an outer case carrying a different enum",
        };
        for (size_t i = 0; i < 2; i++) {
            KestChunk *chunk = NULL;
            uint32_t at = 0;
            if (!first_with(&build->module, "jump.false.eq.k", 1, false,
                            bodies[i], &chunk, &at)) {
                printf("refuse: no tag test in `%s`\n", bodies[i]);
                missed++;
                continue;
            }
            uint16_t was = kest_chunk_u16(chunk, at + 3);
            uint32_t one = UINT32_MAX;
            for (uint32_t c = 0; c < chunk->constant_count; c++) {
                if (chunk->constant_classes[c] == KEST_CONST_INT &&
                    chunk->constants[c].integer == 1) {
                    one = c;
                    break;
                }
            }
            if (one == UINT32_MAX) {
                printf("refuse: no case 1 constant in `%s`\n", bodies[i]);
                missed++;
                continue;
            }
            chunk->code[at + 3] = (uint8_t)(one & 0xFF);
            chunk->code[at + 4] = (uint8_t)(one >> 8);
            if (refused_with(build, "K0411")) {
                refused++;
            } else {
                printf("refuse: %s was held\n", whats[i]);
                missed++;
            }
            chunk->code[at + 3] = (uint8_t)(was & 0xFF);
            chunk->code[at + 4] = (uint8_t)(was >> 8);
        }
    }
    if (!refused_with(build, NULL)) {
        printf("refuse: the program as it was compiled is not held once "
               "every case was put back\n");
        missed++;
    }
    kest_build_free(build);
    // A write turned onto what the slots after it are read by, on one way of
    // two or in one row of a few. What they hold is still the value's that the
    // tag or the bytes were written with, so nought there, which where two ways
    // meet is a tag or the bytes of a text again, is not to be read with them.
    out = fopen(where, "w");
    if (out == NULL) {
        fprintf(stderr, "refuse: cannot write %s\n", where);
        return 2;
    }
    fputs(OVER, out);
    fclose(out);
    build = kest_build(where, KEST_BUILD_OPTIONS(.errors = stderr));
    remove(where);
    if (build == NULL || !refused_with(build, NULL)) {
        printf("refuse: the bodies that write beside a tag are not held\n");
        return 1;
    }
    static const struct {
        const char *what;
        const char *body;
        struct {
            const char *op;
            // Which of the body's, which of its numbers, and what that becomes.
            uint32_t which;
            uint32_t number;
            uint8_t is;
        } writes[2];
    } OVERS[] = {
        {"nought over a tag on one way", "over.tag", {{"store.k", 1, 0, 0}}},
        {"nought over the bytes of a text on one way",
         "over.bytes",
         {{"store.k", 1, 0, 0}}},
        {"nought over the tag of one of two rows",
         "over.runs",
         {{"store.k", 0, 0, 0}}},
        // Three slots of the four, so that the last is still the other's.
        {"part of a value over a whole one",
         "over.cut",
         {{"load.n", 1, 1, 3}, {"store.n", 1, 1, 3}}},
        // The other way makes the value where it is written, so that the tag
        // says one case there and either of two here, until it is asked.
        {"nought over the bytes a case carries, beside a value just made",
         "over.made",
         {{"store.k", 1, 0, 5}}},
        {"nought over the tag of an enum in another",
         "over.inner",
         {{"store.k", 1, 0, 7}}},
        {"nought over the tag nine deep", "over.deep", {{"store.k", 1, 0, 20}}},
        {"nought over the length nine deep",
         "over.deep",
         {{"store.k", 1, 0, 22}}},
    };
    for (size_t i = 0; i < sizeof OVERS / sizeof OVERS[0]; i++) {
        KestChunk *chunk = body_named(&build->module, OVERS[i].body);
        uint8_t *put[2] = {NULL, NULL};
        uint8_t was[2] = {0, 0};
        for (size_t e = 0; e < 2 && OVERS[i].writes[e].op != NULL; e++) {
            uint32_t left = OVERS[i].writes[e].which + 1;
            for (uint32_t at = 0; chunk != NULL && at < chunk->code_count;
                 at += kest_op_wide(chunk->code[at])) {
                if (strcmp(kest_op_name(chunk->code[at]),
                           OVERS[i].writes[e].op) == 0 &&
                    --left == 0) {
                    put[e] =
                        chunk->code + at + 1 + 2 * OVERS[i].writes[e].number;
                    was[e] = *put[e];
                    *put[e] = OVERS[i].writes[e].is;
                    break;
                }
            }
            if (put[e] == NULL) {
                printf("refuse: no `%s` in `%s`\n", OVERS[i].writes[e].op,
                       OVERS[i].body);
                missed++;
            }
        }
        if (refused_with(build, "K0411")) {
            refused++;
        } else {
            printf("refuse: %s was held\n", OVERS[i].what);
            missed++;
        }
        for (size_t e = 0; e < 2; e++) {
            if (put[e] != NULL) {
                *put[e] = was[e];
            }
        }
    }
    kest_build_free(build);
    if (missed > 0) {
        return 1;
    }
    printf("%u way(s) a chunk can name what it has not got, move the stack "
           "wrong or read a slot as what it does not hold, each refused, and "
           "the program as it was compiled held\n",
           refused);
    return 0;
}
REFUSE

if ! $cc -std=c11 -Wall -Wextra -Wshadow -Wconversion -Werror -O2 -Iinclude \
        -Isrc -o "$scratch"/refuse "$scratch"/refuse.c $build_dir/libkest.a -lm \
        2>"$scratch"/why; then
    echo "the verifier's own test does not build:"
    sed 's/^/    /' "$scratch"/why | head -5
    exit 1
fi
"$scratch"/refuse "$scratch"/refused.kest
