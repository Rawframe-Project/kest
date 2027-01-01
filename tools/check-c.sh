#!/bin/sh
# The other backend, held to answering what the first one does. `kest emit --c`
# writes the same bodies as C for the compiler a release is built with, and
# what says the two are one program is that a program compiled both ways
# answers the same thing. The gate runs this.
#
# The programs are written here and run both ways, because a file that compiles
# says nothing about what it does. They are written here rather than kept in the
# tree for the reason `check-lends.sh` writes its own: what they are for is this
# check, and a program in `examples` is for a reader. `check-compiled.sh` does
# the same with every program of the tree.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac
cc=${CC:-cc}
here=$(pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ ! -x $build_dir/kest ] || [ ! -f $build_dir/libkest.a ]; then
    echo "the compiler and the library are not built"
    exit 1
fi

wrong=0
# What is wrong, kept rather than printed as it is found: what reads a check
# that refuses reads the first line, so the sentence saying how much is wrong
# comes before the list of it.
said="$work"/said
: >"$said"
mkdir "$work"/programs
cat >"$work"/programs/numbers.kest <<'PROGRAM'
module numbers

fn mix(a: i64, b: i64) -> i64 no.alloc no.host deterministic {
    let c = a * 3 - b / 2
    let d = c % 7
    return c + d * 2
}

fn widths(i: i32) -> i64 no.alloc {
    let a: u8 = u8(i % 256)
    let b: i16 = i16(0 - i)
    let c: u32 = u32(i) * 3000000
    let d: i8 = i8(i % 128)
    let e: u16 = u16(c % 65536)
    let f: u64 = u64(c) << 3
    let g: i64 = i64(b) >> 2
    return i64(a) + i64(b) + i64(c) + i64(d) + i64(e) + i64(f % 1000) + g
}

fn main() -> i32 {
    let total: i64 = 0
    let i: i64 = 1
    while i < 200 {
        total = (total + mix(i, i * 2 + 1) + widths(i32(i))) % 1000003
        i += 1
    }
    return i32((total % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/floats.kest <<'PROGRAM'
module floats

fn main() -> i32 {
    let sum: f64 = 0.0
    for i in 0..500 {
        let x = f64(i) * 0.5
        sum += x * x - x / 3.0 + x % 7.0
    }
    let narrow: f32 = f32(sum) * 2.0
    if narrow > 0.0 {
        sum = sum + f64(narrow)
    }
    return i32((i64(sum) % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/shapes.kest <<'PROGRAM'
module shapes

struct Point {
    x: f64
    y: f64
    tag: i32
}

enum State {
    Idle
    Hunting(i32)
    Fleeing(i32, i32)
}

fn moved(p: Point, by: f64) -> Point no.alloc {
    return Point(p.x + by, p.y - by, p.tag + 1)
}

fn worth(state: State) -> i32 no.alloc {
    return match state {
        Idle -> 1
        Hunting(at) -> at * 2
        Fleeing(from, to) -> to - from
    }
}

fn pick(i: i32) -> State no.alloc {
    if i % 3 == 0 {
        return State.Idle
    }
    if i % 3 == 1 {
        return State.Hunting(i)
    }
    return State.Fleeing(i, i * 2)
}

fn main() -> i32 {
    let p = Point(1.0, 2.0, 0)
    let total: i32 = 0
    for i in 0..300 {
        p = moved(p, f64(i) * 0.25)
        total = (total + worth(pick(i))) % 100003
    }
    return i32((i64(p.x + p.y) + i64(total)) % 251) + p.tag % 7
}
PROGRAM
cat >"$work"/programs/control.kest <<'PROGRAM'
module control

fn fib(n: i32) -> i64 no.alloc {
    if n < 2 {
        return i64(n)
    }
    return fib(n - 1) + fib(n - 2)
}

fn main() -> i32 {
    let total: i64 = fib(18)
    let i: i32 = 1
    while i < 400 {
        if i % 17 == 0 {
            i += 1
            continue
        }
        for k in 0..4 {
            total += i64(k * i)
        }
        total = total % 1000003
        if total < 0 {
            break
        }
        i += 1
    }
    return i32(total % 251)
}
PROGRAM
cat >"$work"/programs/elements.kest <<'PROGRAM'
module elements

struct Body {
    x: f64
    y: f64
    tag: i32
    small: u8
}

// A field of an element rather than the whole of it, which is the read a
// frame does most and the one that carries a byte offset into the element.
fn tagsOf(world: [Body]) -> i32 no.alloc no.host deterministic {
    let sum = 0
    for at in 0..len(world) {
        sum += world[at].tag + i32(world[at].small)
    }
    return sum
}

fn spread(world: [Body]) -> f64 no.alloc no.host deterministic {
    let sum: f64 = 0.0
    for at in 0..len(world) {
        sum += world[at].y
    }
    return sum
}

fn step(world: [Body], rounds: i32) -> f64 no.alloc no.host deterministic {
    let sum: f64 = 0.0
    let i = 0
    while i < rounds {
        for at in 0..len(world) {
            let one = world[at]
            one.x += one.y
            one.tag = (one.tag + 1) % 7
            one.small = u8((i32(one.small) + 3) % 256)
            world[at] = one
        }
        i += 1
    }
    for one in world {
        sum += one.x + one.y + f64(one.tag) + f64(one.small)
    }
    return sum
}

fn main() -> i32 {
    let world: [Body] = array()
    for i in 0..64 {
        push(world, Body(f64(i), f64(i) * 0.5, i % 5, u8(i % 256)))
    }
    let total = i64(step(world, 20)) + i64(tagsOf(world)) +
        i64(spread(world))
    return i32((total % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/world.kest <<'PROGRAM'
module world

struct Thing {
    name: text
    worth: i32
    next: ref<Thing>?
}

fn build(many: i32) -> store<Thing> {
    let all: store<Thing> = store(many)
    let made: [ref<Thing>] = array()
    for i in 0..many {
        push(made, add(all, Thing("thing", i, none)))
    }
    for i in 0..len(made) {
        if let one = get(all, made[i]) {
            let linked = one
            linked.next = made[(i + 1) % len(made)]
            let _ = set(all, made[i], linked)
        }
    }
    return all
}

fn worth(all: store<Thing>) -> i64 no.host {
    let total: i64 = 0
    for r in all {
        if let one = get(all, r) {
            total += i64(one.worth)
            if let onward = one.next {
                if let there = get(all, onward) {
                    total += i64(there.worth % 3)
                }
            }
        }
    }
    return total
}

fn thin(all: store<Thing>, every: i32) -> i32 no.host {
    let gone = 0
    for r in all {
        if let one = get(all, r) {
            if one.worth % every == 0 {
                let _ = remove(all, r)
                gone += 1
            }
        }
    }
    return gone
}

fn main() -> i32 {
    let all = build(200)
    let sum: i64 = 0
    for round in 0..8 {
        sum += worth(all)
        if round == 4 {
            sum += i64(thin(all, 7))
        }
    }
    return i32((sum % 251 + 251) % 251) + len(all) % 7
}
PROGRAM
cat >"$work"/programs/growing.kest <<'PROGRAM'
module growing

struct Item {
    name: text
    many: i32
}

fn fill(how: i32) -> [Item] {
    let bag: [Item] = array()
    for i in 0..how {
        push(bag, Item("thing", i))
    }
    return bag
}

fn drain(bag: [Item]) -> i32 no.host {
    let total = 0
    while len(bag) > 0 {
        let one = remove(bag, 0)
        total += one.many + i32(len(one.name))
    }
    return total
}

fn counted(how: i32, what: i32) -> i32 no.host {
    let counts: [i32] = array(how, what)
    let sum = 0
    for at in 0..len(counts) {
        sum += counts[at]
    }
    return sum
}

fn main() -> i32 {
    let bag = fill(24)
    let total = drain(bag) + counted(6, 7)
    if len(bag) != 0 {
        return 1
    }
    return i32((total % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/stacked.kest <<'PROGRAM'
module stacked

struct Point {
    x: f64
    y: i32
}

fn bump(n: i32) -> i32 {
    return n + 1
}

fn walk(world: [Point], rounds: i32) -> i64 {
    let sum: i64 = 0
    let i = 0
    while i < rounds {
        for at in 0..len(world) {
            let one = world[at]
            one.y = bump(one.y) % 11
            one.x += f64(one.y)
            world[at] = one
            sum += i64(one.y)
        }
        i = bump(i)
    }
    return sum
}

fn main() -> i32 {
    let world: [Point] = array()
    for i in 0..32 {
        push(world, Point(f64(i), i % 7))
    }
    return i32((walk(world, 20) % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/deep.kest <<'PROGRAM'
module deep

fn down(n: i32) -> i64 no.alloc no.host deterministic {
    if n <= 0 {
        return 0
    }
    return 1 + down(n - 1)
}

fn main() -> i32 {
    return i32(down(100000) % 251)
}
PROGRAM
cat >"$work"/programs/words.kest <<'PROGRAM'
module words

struct Tag {
    name: text
    rank: i32
}

fn same(a: Tag, b: Tag) -> bool no.alloc no.host deterministic {
    return a == b
}

fn weigh(t: Tag) -> i64 no.alloc no.host deterministic {
    let mixed = hash(t)
    let named = hash(t.name)
    let ranked = hash(t.rank)
    let odd = hash(f64(t.rank) * 0.5)
    return i64(mixed % 1000) + i64(named % 1000) + i64(ranked % 100) +
        i64(odd % 10)
}

fn label(which: i32) -> text no.alloc no.host deterministic {
    if which == 0 {
        return "bread"
    }
    if which == 1 {
        return "hammer"
    }
    return "coin"
}

fn main() -> i32 {
    // The same words made again somewhere else hash the same, which is what
    // a hash of text is. Asked outright rather than left to the total below,
    // where a hash of where the text is rather than what it says comes out
    // different by an amount that is whatever the addresses were -- and one
    // run in 251 it came out the same.
    if hash(label(0)) != hash("{label(0)}") {
        return 200
    }
    let total: i64 = 0
    for i in 0..30 {
        let one = Tag(label(i % 3), i % 7)
        let two = Tag(label((i + 1) % 3), i % 7)
        total += weigh(one)
        if same(one, two) {
            total += 3
        }
        total += i64(len(label(i % 3)))
    }
    return i32((total % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/tagged.kest <<'PROGRAM'
module tagged

enum Kind {
    Food(i32)
    Tool(i32)
    Coin
    Note(i32)
}

struct Item {
    name: text
    kind: Kind
    many: i32
    spare: f32?
}

// Two cases carrying something in the same place and not the same kind of
// thing: a byte and a float are read as what their case says, not as the
// other one.
enum Mark {
    Scored(u8)
    Weighed(f32)
    Blank
}

fn marks(ms: [Mark]) -> i32 no.alloc no.host deterministic {
    let total = 0
    for at in 0..len(ms) {
        total += match ms[at] {
            Scored(n) -> i32(n)
            Weighed(w) -> i32(w * 4.0)
            Blank -> 7
        }
        ms[at] = if at % 2 == 0 -> Mark.Weighed(f32(at) + 0.5)
            else -> Mark.Scored(u8(at * 3))
    }
    return total
}

fn worth(items: [Item], round: i32) -> i32 no.alloc no.host deterministic {
    let total = 0
    for at in 0..len(items) {
        let one = items[at]
        total += match one.kind {
            Food(fills) -> fills * one.many
            Tool(power) -> power * 3
            Coin -> one.many
            Note(which) -> if which == 0 -> 0 else -> 1
        }
        if let held = one.spare {
            total += i32(held)
        }
        one.many = (one.many + round) % 5
        one.kind = Kind.Tool(at % 3)
        items[at] = one
    }
    return total
}

fn main() -> i32 {
    let items: [Item] = array()
    for i in 0..16 {
        let spare: f32? = none
        if i % 3 == 0 {
            spare = f32(i)
        }
        push(items, Item("a", Kind.Food(i % 4), i, spare))
    }
    let total = 0
    for round in 0..5 {
        total += worth(items, round)
    }
    let ms: [Mark] = array()
    for i in 0..9 {
        push(
            ms,
            if i % 3 == 0 -> Mark.Blank
                else -> if i % 3 == 1 -> Mark.Scored(u8(i))
                else -> Mark.Weighed(f32(i) * 0.25)
        )
    }
    for round in 0..3 {
        total += marks(ms)
    }
    return i32((total % 251 + 251) % 251)
}
PROGRAM
cat >"$work"/programs/ordered.kest <<'PROGRAM'
module ordered

fn pick(i: i32) -> text no.alloc no.host deterministic {
    if i % 5 == 0 { return "apple" }
    if i % 5 == 1 { return "apricot" }
    if i % 5 == 2 { return "ap" }
    if i % 5 == 3 { return "" }
    return "banana"
}

fn least(names: [text]) -> text no.host deterministic {
    let best = names[0]
    for i in 1..len(names) {
        if names[i] < best {
            best = names[i]
        }
    }
    return best
}

fn weigh(a: text, b: text) -> i64 no.alloc no.host deterministic {
    let n: i64 = 0
    if a == b { n += 1 }
    if a != b { n += 2 }
    if a < b { n += 4 }
    if a <= b { n += 8 }
    if a > b { n += 16 }
    if a >= b { n += 32 }
    return n
}

fn main() -> i32 {
    let names: [text] = array()
    for i in 0..10 {
        push(names, pick(i))
    }
    let total: i64 = 0
    if least(names) == "" {
        total += 7
    }
    for i in 0..16 {
        total += weigh(pick(i), pick(i / 4))
    }
    return i32(total % 251)
}
PROGRAM
cat >"$work"/programs/texting.kest <<'PROGRAM'
module texting

struct Tag {
    name: text
    rank: i32
}

fn parts(line: text, sep: text) -> i32 no.alloc no.host deterministic {
    let many = 1
    let at = 0
    while true {
        if let found = find(line, sep, at) {
            many += 1
            at = found + len(sep)
        } else {
            break
        }
    }
    return many
}

fn headed(line: text) -> text no.alloc no.host deterministic {
    if matches(line, 0, "## ") {
        return rest(line, 3)
    }
    return slice(line, 0, 2)
}

fn spaces(line: text) -> i32 no.alloc no.host deterministic {
    let n = 0
    for b in line {
        if b == 32 {
            n += 1
        }
    }
    return n + i32(line[0])
}

fn spelled(t: Tag, n: i32, f: f64, g: f32, b: bool, u: u32) -> text {
    return "{t} {n} {f} {g} {b} {u}"
}

// A number on its own in a hole is made into text alone, where one beside
// other pieces is written into the join: both ways, and both signs.
fn alone(n: i32) -> text {
    return "{n}"
}

fn bytes(what: text, room: i32) -> i32 {
    let out: [u8] = array()
    room(out, room)
    let fitted = 0
    for i in 0..4 {
        if fit(out, what) {
            fitted += 1
        }
        if fit(out, 46) {
            fitted += 1
        }
    }
    push(out, "-tail")
    let whole = text(out)
    clear(out)
    return len(whole) + fitted + len(out)
}

fn drained(all: [i32]) -> i32 no.alloc no.host deterministic {
    let sum = 0
    while true {
        if let one = pop(all) {
            sum += one
        } else {
            break
        }
    }
    return sum
}

fn main() -> i32 {
    let line = "## a line of words, with a comma"
    let total = 0
    total += parts(line, ", ")
    total += len(headed(line))
    total += len(headed("a line with no heading on it"))
    total += spaces(line)
    total += len(spelled(Tag("thing", 4), -7, 0.5, 1.25, true, 9))
    total += len(alone(-12)) + len(alone(345))
    total += bytes("ab", 4)
    total += bytes("ab", 64)
    total += drained([1, 2, 3, 4])
    return total % 251
}
PROGRAM
cat >"$work"/programs/across.kest <<'PROGRAM'
module across

// A run written into the program rather than made while it runs, read at an
// index.
const TIERS: [i32; 4] = [0, 90, 250, 1200]

// And one holding a number with no spelling C reads back, which is the one
// thing this backend will not write: the bits an infinity is made of cannot
// go in an initialiser. A body holding this is a body the machine runs, and
// what is written for it hands the call to the machine.
const FAR: [f64; 2] = [1.0 / 0.0, 0.0 - 1.0 / 0.0]

fn through(f: fn(i32, i32) -> i32 no.alloc no.host deterministic, a: i32,
           b: i32) -> i32 no.alloc no.host deterministic {
    return f(a, b) + 1
}

fn apart(a: i32, b: i32) -> i32 no.alloc no.host deterministic {
    return a * 2 + b
}

fn stretched(which: i32, by: i32) -> i32 no.alloc no.host deterministic {
    if FAR[which % 2] > 0.0 {
        return by * 3
    }
    return by
}

fn tier(i: i32) -> i32 no.alloc no.host deterministic {
    return TIERS[i]
}

fn down(n: i32, by: i32) -> i32 no.alloc no.host deterministic {
    if n <= 0 {
        return 0
    }
    return 1 + through(down, n - by, by)
}

fn main() -> i32 {
    let total = 0
    for i in 0..20 {
        total += through(apart, i, i % 3)
    }
    total += down(50, 1)
    for i in 0..4 {
        total += tier(i)
    }
    total += stretched(0, 5)
    total += stretched(1, 7)
    return total % 251
}
PROGRAM
cat >"$work"/programs/crossed.kest <<'PROGRAM'
module crossed

// A run holding a number with no spelling C reads back, which is the one
// thing this backend will not write. `through` holds it, so `through` is a
// body the machine runs -- and it is in the middle of a run of calls that
// nests until the machine refuses it, so one half of the chain is C and the
// other half is the machine, and both halves count.
const FAR: [f64; 2] = [1.0 / 0.0, 0.0 - 1.0 / 0.0]

fn through(n: i32) -> i32 no.alloc no.host deterministic {
    if FAR[n % 2] != 0.0 {
        return down(n) + 1
    }
    return 0
}

fn down(n: i32) -> i32 no.alloc no.host deterministic {
    if n <= 0 {
        return 0
    }
    return 1 + through(n - 1)
}

fn main() -> i32 {
    return down(100000) % 251
}
PROGRAM
cat >"$work"/programs/crossing.kest <<'PROGRAM'
module crossing

import std.io

struct Row {
    name: text
    worth: i32
}

fn said(r: Row) -> i32 {
    io.print("{r.name} is worth {r.worth}")
    return r.worth
}

fn main() -> i32 {
    let total = 0
    for i in 0..4 {
        total += said(Row("row {i}", i * 3))
    }
    io.print("total {total}")
    return total % 251
}
PROGRAM
cat >"$work"/programs/fixedrun.kest <<'PROGRAM'
module fixedrun

struct Cell {
    worth: i32
    weight: f32
}

struct Board {
    cells: [Cell; 4]
    turn: i32
}

fn made() -> Board no.alloc no.host deterministic {
    return Board([Cell(3, 0.5), Cell(1, 1.5), Cell(4, 2.5), Cell(1, 3.5)], 0)
}

fn walked(b: Board) -> i32 no.alloc no.host deterministic {
    let sum = 0
    for one in b.cells {
        sum += one.worth + i32(one.weight)
    }
    return sum
}

fn at(b: Board, i: i32) -> i32 no.alloc no.host deterministic {
    return b.cells[i].worth + i32(b.cells[i].weight * 2.0)
}

fn turned(b: Board, i: i32, to: i32) -> Board no.alloc no.host deterministic {
    let one = b
    one.cells[i] = Cell(to, f32(to) + 0.5)
    one.turn += 1
    return one
}

fn main() -> i32 {
    let b = made()
    let total = walked(b)
    for i in 0..4 {
        total += at(b, i) * (i + 1)
    }
    let after = turned(turned(b, 0, 7), 3, 2)
    total += walked(after) + after.turn
    return total % 251
}
PROGRAM
cat >"$work"/programs/runoff.kest <<'PROGRAM'
module runoff

struct Board {
    cells: [i32; 4]
    turn: i32
}

fn at(b: Board, i: i32) -> i32 no.alloc no.host deterministic {
    return b.cells[i]
}

fn main() -> i32 {
    let b = Board([3, 1, 4, 1], 0)
    let sum = 0
    for i in 0..6 {
        sum += at(b, i)
    }
    return sum
}
PROGRAM
cat >"$work"/programs/held.kest <<'PROGRAM'
module held

struct Cell {
    at: i32
    weight: f32
}

struct Row {
    cells: [Cell; 3]
    tag: i32
}

const TIERS: [i32; 4] = [0, 90, 250, 1200]
const NAMES: [text; 3] = ["bronze", "silver", "gold"]

fn tier(i: i32) -> i32 no.alloc no.host deterministic {
    return TIERS[i]
}

fn named(i: i32) -> text no.alloc no.host deterministic {
    return NAMES[i]
}

// A number with no spelling C reads back, which is what the bits are for.
fn far(by: f64) -> f64 no.alloc no.host deterministic {
    let big: f64 = 1.0 / 0.0
    if by > 0.0 {
        return big
    }
    return 0.0 - big
}

fn rowOf(tag: i32) -> Row no.alloc no.host deterministic {
    return Row([Cell(1, 0.5), Cell(2, 0.75), Cell(3, 1.0)], tag)
}

// One of a fixed run inside memory the program holds an address into, at an
// index worked out while it runs.
fn cellAt(rows: [Row], which: i32,
          cell: i32) -> i32 no.alloc no.host deterministic {
    return rows[which].cells[cell].at
}

fn scratched(rounds: i32) -> i32 no.host deterministic {
    let sum = 0
    for i in 0..rounds {
        scratch {
            let made: [i32] = array(4, i)
            sum += len(made) + made[0]
        }
    }
    return sum
}

fn main() -> i32 {
    let total = 0
    for i in 0..4 {
        total += tier(i)
    }
    for i in 0..3 {
        total += len(named(i))
    }
    if far(1.0) > 0.0 {
        total += 1
    }
    if far(-1.0) < 0.0 {
        total += 2
    }
    let rows: [Row] = array()
    push(rows, rowOf(1))
    push(rows, rowOf(2))
    for w in 0..2 {
        for c in 0..3 {
            total += cellAt(rows, w, c)
        }
    }
    total += scratched(3)
    return total % 251
}
PROGRAM
# Two walks whose element is not inside the array by the time it is read,
# because the body made it shorter: once through a body it called and once
# by taking from it where it stands. A walk the compiler proves inside its
# array is read with nothing asked, so these are what says the proof
# looks at the body: both engines have to refuse at the same place.
cat >"$work"/programs/shrunk.kest <<'PROGRAM'
module shrunk

fn drop(xs: [i32]) {
    remove(xs, len(xs) - 1)
}

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    let total = 0
    for x in xs {
        total += x
        drop(xs)
    }
    return total % 251
}
PROGRAM
cat >"$work"/programs/taken.kest <<'PROGRAM'
module taken

fn main() -> i32 {
    let ys: [i32] = array()
    for i in 0..6 {
        push(ys, i)
    }
    let total = 0
    for at in 0..len(ys) {
        total += ys[at]
        remove(ys, 0)
    }
    return total % 251
}
PROGRAM
# And a walk that calls a body which only calls another: a call is proved
# harmless when what it calls keeps runs, and this one calls a body that
# takes from the array, so the walk proves nothing.
cat >"$work"/programs/handed.kest <<'PROGRAM'
module handed

fn shorten(xs: [i32]) {
    remove(xs, 0)
}

fn through(xs: [i32]) {
    shorten(xs)
}

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    let total = 0
    for x in xs {
        total += x
        through(xs)
    }
    return total % 251
}
PROGRAM
# And a walk that counts past the end of an array it indexes: the question
# asked where a walk begins says the array is shorter than the limit, and
# every element goes back to being asked about, so both engines refuse at
# the sixth.
cat >"$work"/programs/shorter.kest <<'PROGRAM'
module shorter

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..5 {
        push(xs, i)
    }
    let total = 0
    for at in 0..10 {
        total += xs[at]
    }
    return total % 251
}
PROGRAM
# And a walk that puts a shorter array in the slot it is asking about: the
# question was asked of the array that was there, so an array stored there in
# the walk makes the walk prove nothing.
cat >"$work"/programs/swapped.kest <<'PROGRAM'
module swapped

fn main() -> i32 {
    let xs: [i32] = array()
    let short: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    push(short, 7)
    let total = 0
    for at in 0..6 {
        total += xs[at]
        xs = short
    }
    return total % 251
}
PROGRAM
# A body every way out of which is a `return` inside a `match`: the jump each
# arm would have made past the others follows its `return` and is never
# taken, and what it would have landed on is reached by nothing. The backend
# refused a label only those land on, and handed `colony.work` and every body
# of this to the machine.
cat >"$work"/programs/returns.kest <<'PROGRAM'
module returns

enum Job {
    Idle
    Chop(i32)
    Sow(i32)
}

fn work(job: Job, worked: i32) -> i32 {
    match job {
        Idle {
            return 0
        }
        Chop(c) {
            if worked < 3 {
                return 1
            }
            return c
        }
        Sow(c) {
            return c + worked
        }
    }
}

fn main() -> i32 {
    match Job.Chop(7) {
        Idle {
            return 1
        }
        Chop(c) {
            if work(Job.Chop(c), 5) != 7 || work(Job.Sow(2), 3) != 5 ||
                    work(Job.Idle, 9) != 0 {
                return 2
            }
            return 0
        }
        Sow(c) {
            return 3 + c
        }
    }
}
PROGRAM
# A walk to an array's length is proved inside the array only where nothing in
# it makes the array shorter or starts below nought, and each way of doing
# either is a program here: a `pop` and a `clear` in the walk, a call through
# a function value that pops, and a walk from minus one. Each stops at the
# first element past what is there, run by the machine; with the proof made
# where it may not be, the compiled walk reads what the bytes still hold.
# Taken out one at a time, each condition was not refused by anything else.
cat >"$work"/programs/popped.kest <<'PROGRAM'
module popped

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    let total = 0
    for at in 0..len(xs) {
        total += xs[at]
        let _ = pop(xs)
    }
    return total % 251
}
PROGRAM
cat >"$work"/programs/cleared.kest <<'PROGRAM'
module cleared

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    let total = 0
    for at in 0..len(xs) {
        total += xs[at]
        clear(xs)
    }
    return total % 251
}
PROGRAM
cat >"$work"/programs/throughvalue.kest <<'PROGRAM'
module throughvalue

fn dropLast(xs: [i32]) {
    let _ = pop(xs)
}

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    let shorten: fn([i32]) = dropLast
    let total = 0
    for at in 0..len(xs) {
        total += xs[at]
        shorten(xs)
    }
    return total % 251
}
PROGRAM
cat >"$work"/programs/below.kest <<'PROGRAM'
module below

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i)
    }
    let from = 0 - 1
    let total = 0
    for at in from..len(xs) {
        total += xs[at]
    }
    return total % 251
}
PROGRAM
# And the question a walk to a limit asks where it begins, on its edge: a limit
# one past the array's length. `shorter.kest` walks to ten over five, which a
# flag off by one answers the same as the right one.
cat >"$work"/programs/onepast.kest <<'PROGRAM'
module onepast

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..5 {
        push(xs, i + 1)
    }
    let total = 0
    for at in 0..6 {
        total += xs[at]
    }
    return total % 251
}
PROGRAM
# An index worked out of the count, `at * 2 + 1`, which the question asked
# where a walk begins answers for the last turn's index: an array that
# holds every one of them, and one a single element short, which both engines
# refuse at the fifth turn in the same words.
cat >"$work"/programs/pairs.kest <<'PROGRAM'
module pairs

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..10 {
        push(xs, i + 1)
    }
    let total = 0
    for at in 0..5 {
        total += xs[at * 2] * 3 + xs[at * 2 + 1]
    }
    return total % 251
}
PROGRAM
cat >"$work"/programs/pairpast.kest <<'PROGRAM'
module pairpast

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..9 {
        push(xs, i + 1)
    }
    let total = 0
    for at in 0..5 {
        total += xs[at * 2 + 1]
    }
    return total % 251
}
PROGRAM
# And a walk that grows the array it writes: the bytes move under it, so where
# they are is not read once where the walk begins. A walk that read it there
# writes where the array was, and the sum after it is of where it is.
cat >"$work"/programs/growing.kest <<'PROGRAM'
module growing

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..4 {
        push(xs, i + 1)
    }
    for at in 0..len(xs) {
        for more in 0..64 {
            push(xs, more)
        }
        xs[at] = xs[at] * 10
    }
    let total = 0
    for x in xs {
        total += x
    }
    return total % 251
}
PROGRAM
cat >"$work"/programs/outside.kest <<'PROGRAM'
module outside

fn look(world: [i32], at: i32) -> i32 no.alloc no.host deterministic {
    return world[at]
}

fn main() -> i32 {
    let world: [i32] = array()
    for i in 0..4 {
        push(world, i)
    }
    // One past the end rather than far past it, because one past is the
    // index a bounds test written with the wrong comparison lets through and
    // nine is the index any test at all refuses.
    return look(world, 4)
}
PROGRAM
cat >"$work"/programs/shifted.kest <<'PROGRAM'
module shifted

fn main() -> i32 {
    let by: i32 = 0
    for i in 0..3 {
        by -= i
    }
    return 1 << by
}
PROGRAM
cat >"$work"/programs/stopped.kest <<'PROGRAM'
module stopped

fn main() -> i32 {
    let n: i32 = 0
    for i in 0..3 {
        n += i * 0
    }
    return 10 / n
}
PROGRAM

both=0
for file in "$work"/programs/*.kest; do
    name=$(basename "$file")
    $build_dir/kest emit --c "$file" >"$work"/one.c 2>"$work"/why
    # Every one of these is written whole on purpose: a program half of which
    # the machine runs would be a differential test of the half that is left.
    if ! grep -q '^int main' "$work"/one.c; then
        {
            echo "    $name has no \`main\` written for it:"
            grep '^// not written' "$work"/one.c | head -3 | sed 's/^/        /'
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    # And the whole of it: a `main` of its own over bodies the machine runs
    # is the machine run twice. Two are written to be halves -- a number with
    # no spelling in C, handed to the machine on purpose, which is what they
    # hold the crossing to.
    whole=$(sed -n 's,^// \([0-9]*\) of \([0-9]*\) bodies written$,\1 \2,p' \
            "$work"/one.c)
    case "$name" in
    across.kest | crossed.kest) whole="halves" ;;
    esac
    if [ "$whole" != "halves" ] && [ "${whole% *}" != "${whole#* }" ]; then
        {
            echo "    $name was not written whole: $whole"
            grep '^// not written' "$work"/one.c | head -3 | sed 's/^/        /'
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    if ! $cc -O2 -Iinclude -o "$work"/one "$work"/one.c $build_dir/libkest.a -lm \
            2>"$work"/why; then
        {
            echo "    the C written for $name will not compile:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    # Both streams, because what a program writes and what a refusal says are
    # both what it said: the program that stops while it runs is here to hold
    # a compiled body's refusal to being the machine's refusal, word for word
    # and with the same line under it.
    machine_said=$($build_dir/kest run "$file" 2>&1 </dev/null)
    machine_was=$?
    c_said=$(KEST_LIB=lib/ "$work"/one "$file" 2>&1 </dev/null)
    c_was=$?
    if [ "$machine_was" -ne "$c_was" ]; then
        echo "    $name answers $machine_was run by the machine and $c_was \
compiled as C" >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    if [ "$machine_said" != "$c_said" ]; then
        echo "    $name writes something else compiled as C" >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    # And that any of it ran. Two engines that answer alike answer alike when
    # one of them never started, so what this reads is the run's own count of
    # which bodies it entered: a backend whose C is never called is a backend
    # nothing here would notice. Every program above is written whole, so at
    # least one of its bodies has to have been the C's.
    ran=$(KEST_LIB=lib/ KEST_NATIVES=1 "$work"/one "$file" 2>&1 >/dev/null |
          sed -n 's/^natives: [0-9]* written, \([0-9]*\) entered.*$/\1/p')
    if [ -z "$ran" ] || [ "$ran" -eq 0 ]; then
        echo "    nothing written for $name was entered, so what ran was the \
machine" >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    both=$((both + 1))
done

# And a multiply and an add built where the host's compiler may fuse them.
# The machine rounds twice; a compiler that fuses rounds once, and where the
# target has FMA -- every arm64, and x86 told `-mfma` -- GCC fuses by default,
# so a `deterministic` body answered other bits compiled than run. Clang fuses
# across statements only when told to, and where it is told to heed the file's
# pragmas that is the build that holds its half of the guard. A probe asks
# whether fusing across statements is live here at all, the way the generated
# C writes a multiply and an add, because a build that cannot fuse answers
# alike for the wrong reason, and says so rather than passing.
fused_said="none built where the host's compiler fuses, which it does not here"
cat >"$work"/probe.c <<'PROBE'
#include <stdio.h>
int main(void) {
    volatile double x = 0.1, y = 10.0, z = -1.0;
    double product = x * y;
    double sum = product + z;
    return sum != 0.0 ? 0 : 1;
}
PROBE
fusing=""
for flags in "-mfma" "-mfma -ffp-contract=fast-honor-pragmas" "" \
        "-ffp-contract=fast-honor-pragmas"; do
    # shellcheck disable=SC2086
    if $cc -O2 $flags -o "$work"/probe "$work"/probe.c 2>/dev/null &&
            "$work"/probe 2>/dev/null; then
        fusing="-O2 $flags"
        break
    fi
done
if [ -n "$fusing" ]; then
    cat >"$work"/fused.kest <<'PROGRAM'
module fused

import std.io

fn muladd(x: f64, y: f64, z: f64) -> f64 no.alloc deterministic {
    return x * y + z
}

fn main() -> i32 {
    let xs: [f64] = array()
    push(xs, 0.1)
    push(xs, 10.0)
    push(xs, 0.0 - 1.0)
    io.print("{bits(muladd(xs[0], xs[1], xs[2]))}")
    return 0
}
PROGRAM
    $build_dir/kest emit --c "$work"/fused.kest >"$work"/fused.c 2>"$work"/why
    # shellcheck disable=SC2086
    if ! $cc $fusing -Iinclude -o "$work"/fused "$work"/fused.c $build_dir/libkest.a \
            -lm 2>"$work"/why; then
        {
            echo "    fused.kest will not compile with $fusing:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
    else
        machine_said=$($build_dir/kest run "$work"/fused.kest 2>&1 </dev/null)
        c_said=$(KEST_LIB=lib/ "$work"/fused 2>&1 </dev/null)
        if [ "$machine_said" != "$c_said" ]; then
            echo "    fused.kest answers $machine_said run by the machine and \
$c_said compiled as C with $fusing, where the compiler fuses a multiply and \
an add" >>"$said"
            wrong=$((wrong + 1))
        fi
        fused_said="one built with ${fusing% } where the host's compiler \
fuses"
    fi
fi

# And arithmetic that may be fast or is wider than its numbers, which neither
# the C this writes nor the machine keeps its bits under: both refuse the build
# and name the flag. The single flags are asked of a compiler that has a name
# for them, which gcc has, and the x87 where there is one to give.
$build_dir/kest emit --c examples/determinism.kest >"$work"/fast.c 2>"$work"/why
fast_flags="-ffast-math -ffinite-math-only"
if $cc -freciprocal-math -dM -E -x c /dev/null 2>/dev/null |
        grep -q __RECIPROCAL_MATH__; then
    fast_flags="$fast_flags -freciprocal-math -fno-signed-zeros"
    fast_flags="$fast_flags -funsafe-math-optimizations"
fi
if printf '#include <float.h>\n#if FLT_EVAL_METHOD != 2\n#error\n#endif\n' |
        $cc -mfpmath=387 -fsyntax-only -x c - 2>/dev/null; then
    fast_flags="$fast_flags -mfpmath=387"
fi
for flags in $fast_flags; do
    for file in "$work"/fast.c src/vm.c; do
        if $cc -std=gnu11 $flags -fsyntax-only -Iinclude "$file" \
                2>"$work"/why ||
                ! grep -q "error.*build .*Kest" "$work"/why; then
            echo "    $(basename "$file") was not refused under $flags" >>"$said"
            wrong=$((wrong + 1))
        fi
    done
done

# A body carried into its caller is still called in the C, which asks the stack
# for its slots above the caller's, and for those of what it carries itself above
# them. A machine made by what `kest_bound_of` says has room for all of them
# where the frame that carries is the only one there may be.
cat >"$work"/bounded.kest <<'PROGRAM'
module bounded

fn inner(a: f64, b: f64, c: f64) -> f64 {
    return a * b + (b * c + (c * a + (a + b)))
}

fn outer(a: f64, b: f64, c: f64) -> f64 {
    return inner(a, b, c) + a
}

fn round(n: i32, a: f64, b: f64, c: f64) -> f64 {
    if n <= 0 {
        return outer(a, b, c)
    }
    return round(n - 1, a, b, c)
}
PROGRAM
cat >"$work"/bounded.c <<'HOST'
#include <stdio.h>
#include <stdlib.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *rt);

int main(int argc, char **argv) {
    (void)argc;
    KestBuild *build =
        kest_build(argv[1], KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"),
                                               .errors = stdout));
    KestLimits limits = {.size = sizeof limits};
    if (!kest_bound_of(build, "bounded.round", 1, &limits, NULL)) {
        puts("no bound");
        return 1;
    }
    KestStartOptions options = kest_start_options();
    options.limits = &limits;
    KestRuntime *rt = kest_start(build, NULL, &options);
    int32_t round = -1;
    KestValue frame[4] = {
        {.integer = 0}, {.real = 3.0}, {.real = 4.0}, {.real = 3.0}};
    if (rt == NULL || !kest_natives_here(rt) ||
        !kest_entry(rt, "bounded.round", &round) ||
        !kest_call(rt, round, frame, 4)) {
        kest_report(rt, stdout, KEST_FORM_TEXT);
        return 1;
    }
    puts(frame[0].real == 43.0 ? "right" : "wrong");
    return 0;
}
HOST
$build_dir/kest emit --c "$work"/bounded.kest >"$work"/bodies.c 2>"$work"/why
if ! $cc -std=gnu11 -O1 -Iinclude -DKEST_NO_MAIN -o "$work"/bounded \
        "$work"/bounded.c "$work"/bodies.c \
        $build_dir/libkest.a -lm 2>"$work"/why ||
        ! KEST_LIB=lib/ "$work"/bounded "$work"/bounded.kest >"$work"/why 2>&1 ||
        ! grep -qx right "$work"/why; then
    echo "    a compiled body was not run in the stack its bound gives" >>"$said"
    sed 's/^/        /' "$work"/why | head -3 >>"$said"
    wrong=$((wrong + 1))
fi

# And a store of things of another width, handed to compiled C in a value of the
# right shape: as an argument, and as what a door answers. The C steps through a
# store by the width it was written for, so each way in has to ask the type.
cat >"$work"/widths.kest <<'KEST'
module widths

struct Thin {
    n: i32
}

struct Wide {
    a: i64
    b: i64
    c: i64
    d: i64
}

struct World {
    turn: i32
    all: store<Wide>
}

struct Other {
    turn: i32
    all: store<Thin>
}

extern fn Gate.world() -> World

fn first(world: World, at: ref<Wide>) -> i64 {
    if let one = get(world.all, at) {
        return one.d
    }
    return -1
}

fn asked(at: ref<Wide>) -> i64 {
    return first(Gate.world(), at)
}

fn born(world: World) -> ref<Wide> {
    return add(world.all, Wide(1, 2, 3, 4))
}

fn wide() -> World {
    return World(0, store())
}

fn thin() -> Other {
    let all: store<Thin> = store()
    for i in 0..40 {
        let _ = add(all, Thin(i))
    }
    return Other(0, all)
}
KEST
cat >"$work"/widths.c <<'HOST'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *rt);

static void world(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    memcpy(frame, context, 2 * sizeof(KestValue));
}

int main(int argc, char **argv) {
    (void)argc;
    static KestValue given[2];
    KestHost *host = kest_host_new();
    KestBuild *build =
        kest_build(argv[1], KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"),
                                               .errors = stdout));
    if (!kest_host_bind(host, "Gate.world", world, given)) {
        return 1;
    }
    KestRuntime *rt = kest_start(build, host, NULL);
    static const char *const names[5] = {"first", "asked", "born", "wide",
                                         "thin"};
    int32_t entry[5];
    for (int i = 0; i < 5; i++) {
        if (rt == NULL || !kest_entry(rt, names[i], &entry[i])) {
            return 1;
        }
    }
    KestValue frame[8] = {{0}};
    if (!kest_natives_here(rt) || !kest_call(rt, entry[3], frame, 8)) {
        kest_report(rt, stdout, KEST_FORM_TEXT);
        return 1;
    }
    KestValue right[2] = {frame[0], frame[1]};
    bool went = kest_keeps(rt, frame[1]) && kest_call(rt, entry[2], frame, 8);
    KestValue at = frame[0];
    went = went && kest_call(rt, entry[4], frame, 8) &&
           kest_keeps(rt, frame[1]);
    KestValue wrong[2] = {frame[0], frame[1]};
    for (int which = 0; went && which < 2; which++) {
        memcpy(given, which == 0 ? right : wrong, sizeof given);
        memcpy(frame, given, sizeof given);
        frame[2] = at;
        bool took = kest_call(rt, entry[0], frame, 8);
        printf("%s\n", !took ? "refused" : frame[0].integer == 4 ? "4" : "read");
        kest_report(rt, stdout, KEST_FORM_TEXT);
        frame[0] = at;
        took = kest_call(rt, entry[1], frame, 8);
        printf("%s\n", !took ? "refused" : frame[0].integer == 4 ? "4" : "read");
        kest_report(rt, stdout, KEST_FORM_TEXT);
    }
    return went ? 0 : 1;
}
HOST
$build_dir/kest emit --c "$work"/widths.kest >"$work"/bodies.c 2>"$work"/why
if ! $cc -std=gnu11 -O1 -Iinclude -DKEST_NO_MAIN -o "$work"/widths \
        "$work"/widths.c "$work"/bodies.c \
        $build_dir/libkest.a -lm 2>"$work"/why ||
        ! KEST_LIB=lib/ "$work"/widths "$work"/widths.kest >"$work"/why 2>&1 ||
        [ "$(grep -cx 4 "$work"/why)" -ne 2 ] ||
        [ "$(grep -cx refused "$work"/why)" -ne 2 ] ||
        [ "$(grep -c 'K0661' "$work"/why)" -ne 2 ]; then
    echo "    a store of another width was taken by compiled C" >>"$said"
    sed 's/^/        /' "$work"/why | head -12 >>"$said"
    wrong=$((wrong + 1))
fi

# And the flags no file can see, on the machine's own source and on compiled C:
# where a processor has one instruction for a product and a sum, clang uses it
# under `-ffp-contract=fast` whatever the file asks for, and it has no name for a
# single flag of the fast group. What is built with a flag that changes
# arithmetic says so as it starts, and what is built with one that changes none
# answers right. Each flag here is the one that a question of
# `KEST_AS_WRITTEN_CODE` in src/value.h is there for, by the compiler that has it.
cat >"$work"/written.kest <<'PROGRAM'
module written

fn left(tenth: f64) -> f64 {
    let sum = tenth * 10.0
    sum = sum - tenth * 10.0
    return sum
}
PROGRAM
cat >"$work"/written.c <<'HOST'
#include <stdio.h>
#include <stdlib.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *rt);

int main(int argc, char **argv) {
    KestBuild *build =
        kest_build(argv[1], KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"),
                                               .errors = stdout));
    KestRuntime *rt = kest_start(build, NULL, NULL);
    if (rt == NULL) {
        kest_build_report(build, stdout, KEST_FORM_TEXT);
        return 1;
    }
    int32_t left = -1;
    KestValue frame[4] = {{.real = 0.1}};
    if ((argc > 2 && !kest_natives_here(rt)) ||
        !kest_entry(rt, "written.left", &left) ||
        !kest_call(rt, left, frame, 4)) {
        kest_report(rt, stdout, KEST_FORM_TEXT);
        return 1;
    }
    puts(frame[0].real == 0.0 ? "right" : "wrong");
    return 0;
}
HOST
$build_dir/kest emit --c "$work"/written.kest >"$work"/bodies.c 2>"$work"/why
# The processor's own fusing is asked of a program built to use it and run: a
# compiler takes `-mfma` for a processor that has no such instruction, and where
# nothing fuses, the flag for it changes nothing.
fma=""
fast="right"
for flags in "-mfma" ""; do
    # shellcheck disable=SC2086
    if $cc -O1 $flags -ffp-contract=fast -o "$work"/probe "$work"/probe.c \
            2>/dev/null && "$work"/probe 2>/dev/null; then
        fma=$flags
        fast="refused"
        break
    fi
done
if $cc --version 2>/dev/null | grep -qi clang; then
    told="$fast $fma -ffp-contract=fast
refused -freciprocal-math
refused -fno-signed-zeros
refused -fno-honor-infinities
refused -fno-honor-nans
refused -fdenormal-fp-math=preserve-sign"
else
    told="right $fma -ffp-contract=fast
refused -fassociative-math"
fi
printf 'right %s\n%s\n' "$fma" "$told" >"$work"/flags
while read -r wanted flags; do
    # The machine first and then the C, each beside the rest as it was built.
    for file in src/vm.c "$work"/bodies.c; do
        own="$work"/bodies.c
        compiled=
        [ "$file" = src/vm.c ] || { own=; compiled=yes; }
        # shellcheck disable=SC2086
        if ! { $cc -std=gnu11 -O1 $flags -Iinclude -DKEST_NO_MAIN \
                   -c -o "$work"/flagged.o "$file" &&
               $cc -std=gnu11 -O1 -Iinclude -DKEST_NO_MAIN -o "$work"/written \
                   "$work"/written.c "$work"/flagged.o $own \
                   $build_dir/libkest.a -lm; } 2>"$work"/why; then
            answer=$(head -5 "$work"/why)
        else
            answer=$(KEST_LIB=lib/ "$work"/written "$work"/written.kest \
                         $compiled 2>&1 </dev/null)
        fi
        case "$wanted:$answer" in
        right:right | refused:*"error[K0674]"*) ;;
        *)
            echo "    $(basename "$file") compiled with ${flags:-no flag} is \
not $wanted: $answer" >>"$said"
            wrong=$((wrong + 1))
            ;;
        esac
    done
done <"$work"/flags

# And the same answers whatever mode the host's thread is in: how it rounds,
# whether it flushes, whether it traps. A host of its own puts the thread in
# each before it builds the program and calls it, with the C and without, and
# asks for the answers of the mode a process starts in and for its own mode
# back. A door sees the host's mode, one declared `deterministic` the profile's,
# and one that changes it changes it for the host and not for the program.
modes_said="no host was built that changes the mode of its thread"
cat >"$work"/modes.kest <<'PROGRAM'
module modes

import std.hash

extern fn Host.seen() -> i64
extern fn Host.steady() -> i64 deterministic
extern fn Host.turns() -> i64
extern fn Host.nests() -> i64

const THIRD: f64 = 1.0 / 3.0
const WRITTEN: f64 = 0.3

fn worked(small: f64, tenth: f64, single: f32) -> u64 no.alloc no.host {
    let mark = hash.join(bits(small * 0.5), bits(tenth + 0.2))
    mark = hash.join(mark, bits(1.0 / tenth))
    mark = hash.join(mark, bits(THIRD) ^ bits(WRITTEN))
    return hash.join(mark, u64(bits(single * single)))
}

fn asks(small: f64, tenth: f64, single: f32) -> u64 {
    let first = worked(small, tenth, single)
    if "{tenth} {WRITTEN} {0.0 - tenth * 3.0}" != "0.1 0.3 -0.30000000000000004" {
        return 5
    }
    if Host.seen() != 1 {
        return 1
    }
    if Host.steady() != 1 {
        return 2
    }
    if Host.nests() != 1 || worked(small, tenth, single) != first {
        return 3
    }
    if Host.turns() != 1 || worked(small, tenth, single) != first {
        return 4
    }
    return first
}

fn stops(over: i32) -> i32 {
    return 100 / over
}

fn endless(zero: f64) -> f64 no.alloc no.host {
    return 1.0 / zero
}
PROGRAM
cat >"$work"/modes.c <<'HOST'
#include <fenv.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *rt);

#if defined(__x86_64__) || defined(__i386__)
static unsigned mode(void) {
    unsigned value;
    __asm__ volatile("stmxcsr %0" : "=m"(value) : : "memory");
    return value & 0xFFC0u;
}
static void turn(unsigned value) {
    __asm__ volatile("ldmxcsr %0" : : "m"(value) : "memory");
}
#define USUAL 0x1F80u
#define ROUNDS(value) (int)((value) >> 3 & 0xC00u)
static const unsigned MODES[] = {0x1F80u, 0x9FC0u, 0x9F80u, 0x3F80u,
                                 0x5F80u, 0x7F80u, 0x1D80u, 0x0000u};
#elif defined(__aarch64__)
static unsigned mode(void) {
    unsigned long value;
    __asm__ volatile("mrs %0, fpcr" : "=r"(value) : : "memory");
    return (unsigned)value;
}
static void turn(unsigned value) {
    __asm__ volatile("msr fpcr, %0" : : "r"((unsigned long)value) : "memory");
}
#define USUAL 0u
#define ROUNDS(value) (int)((value) & 3u << 22)
static const unsigned MODES[] = {0u, 1u << 24, 1u << 22, 2u << 22,
                                 3u << 22, 1u << 25, 1u << 24 | 3u << 22};
#else
static unsigned mode(void) { return 0; }
static void turn(unsigned value) { (void)value; }
#define USUAL 0u
#define ROUNDS(value) FE_TONEAREST
static const unsigned MODES[] = {0u};
#endif

// Turned the way a host does it as well, which sets the older unit of an x86.
static void put(unsigned value) {
    turn(value);
    fesetround(ROUNDS(value));
}
static bool in_mode(unsigned value) {
    return mode() == value && fegetround() == ROUNDS(value);
}

typedef struct {
    unsigned host;
    unsigned turned;
    KestRuntime *other;
    int32_t worked;
    uint64_t answer;
} World;

static void hand(KestValue *frame) {
    volatile double small = 1e-310;
    volatile double tenth = 0.1;
    volatile float single = 1e-20f;
    frame[0].real = small;
    frame[1].real = tenth;
    frame[2].real = single;
}

static void seen(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    frame[0].integer = in_mode(((World *)context)->host);
}

static void steady(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    (void)context;
    frame[0].integer = in_mode(USUAL);
    // And leaves it another, which is dropped.
    fesetround(FE_UPWARD);
}

// Another machine on this thread, called from a function the first one called.
static void nests(KestValue *frame, KestRuntime *runtime, void *context) {
    World *world = context;
    (void)runtime;
    if (world->other == NULL) {
        frame[0].integer = 1;
        return;
    }
    KestValue inner[8];
    memset(inner, 0, sizeof inner);
    hand(inner);
    bool went = kest_call(world->other, world->worked, inner, 8);
    frame[0].integer = went && in_mode(world->host) &&
                       (uint64_t)inner[0].integer == world->answer;
}

static void turns(KestValue *frame, KestRuntime *runtime, void *context) {
    World *world = context;
    (void)runtime;
    put(world->turned);
    world->host = world->turned;
    frame[0].integer = 1;
}

static KestRuntime *started(const char *path, World *world, bool compiled,
                            KestBuild **build) {
    *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"),
                                                 .errors = stderr));
    KestHost *host = kest_host_new();
    if (*build == NULL || host == NULL ||
        !kest_host_bind(host, "Host.seen", seen, world) ||
        !kest_host_bind(host, "Host.steady", steady, world) ||
        !kest_host_bind(host, "Host.nests", nests, world) ||
        !kest_host_bind(host, "Host.turns", turns, world) ||
        !kest_host_open(host, "Host.seen") ||
        !kest_host_open(host, "Host.steady") ||
        !kest_host_open(host, "Host.nests") ||
        !kest_host_open(host, "Host.turns")) {
        return NULL;
    }
    KestRuntime *rt = kest_start(*build, host, NULL);
    kest_host_free(host);
    if (rt == NULL) {
        kest_build_report(*build, stderr, KEST_FORM_TEXT);
        return NULL;
    }
    return compiled && !kest_natives_here(rt) ? NULL : rt;
}

static int wrong(KestRuntime *rt, const char *what, unsigned in,
                 bool compiled) {
    put(USUAL);
    if (rt != NULL) {
        kest_report(rt, stdout, KEST_FORM_TEXT);
    }
    printf("%s, %s, in the mode %x\n", what,
           compiled ? "compiled" : "in the machine", in);
    return 1;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        return 2;
    }
    uint64_t wanted = 0;
    unsigned many = sizeof MODES / sizeof MODES[0];
    for (unsigned at = 0; at < many; at++) {
        for (int compiled = 0; compiled < 2; compiled++) {
            unsigned in = MODES[at];
            World world = {in, MODES[(at + 1) % many], NULL, -1, wanted};
            KestBuild *build = NULL;
            KestBuild *beside = NULL;
            put(in);
            KestRuntime *rt = started(argv[1], &world, compiled, &build);
            KestRuntime *other = started(argv[1], &world, compiled, &beside);
            if (!in_mode(in)) {
                return wrong(NULL, "a build left the mode another", in, compiled);
            }
            int32_t asks = -1, stops = -1, endless = -1;
            if (rt == NULL || other == NULL ||
                !kest_entry(rt, "modes.asks", &asks) ||
                !kest_entry(rt, "modes.stops", &stops) ||
                !kest_entry(rt, "modes.endless", &endless) ||
                !kest_entry(rt, "modes.worked", &world.worked)) {
                return wrong(rt, "no program", in, compiled);
            }
            KestValue frame[8];
            memset(frame, 0, sizeof frame);
            if (kest_call(rt, stops, frame, 8) || !in_mode(in)) {
                return wrong(rt, "a call that failed left the mode another", in,
                             compiled);
            }
            memset(frame, 0, sizeof frame);
            if (!kest_call(rt, endless, frame, 8) || !in_mode(in)) {
                return wrong(rt, "a division by nought", in, compiled);
            }
            memset(frame, 0, sizeof frame);
            hand(frame);
            if (!kest_call(rt, world.worked, frame, 8) || !in_mode(in)) {
                return wrong(rt, "a call left the mode another", in, compiled);
            }
            if (wanted == 0) {
                wanted = world.answer = (uint64_t)frame[0].integer;
            }
            if ((uint64_t)frame[0].integer != wanted) {
                return wrong(rt, "another answer", in, compiled);
            }
            world.other = other;
            memset(frame, 0, sizeof frame);
            hand(frame);
            bool went = kest_call(rt, asks, frame, 8);
            if (!went || (uint64_t)frame[0].integer != wanted) {
                put(USUAL);
                printf("asked and told %llu\n",
                       (unsigned long long)frame[0].integer);
                return wrong(rt, "another answer around the doors", in, compiled);
            }
            if (!in_mode(world.turned)) {
                return wrong(rt, "what a door made of the mode was lost", in,
                             compiled);
            }
            kest_runtime_free(other);
            kest_runtime_free(rt);
            kest_build_free(beside);
            kest_build_free(build);
        }
    }
    put(USUAL);
    printf("%u modes\n", many);
    return 0;
}
HOST
if ! $build_dir/kest emit --c "$work"/modes.kest >"$work"/modeswrote.c 2>"$work"/why ||
        ! $cc -O2 -Iinclude -DKEST_NO_MAIN -c -o "$work"/modeswrote.o \
            "$work"/modeswrote.c 2>>"$work"/why ||
        ! $cc -std=gnu11 -O1 -Iinclude -o "$work"/modes "$work"/modes.c \
            "$work"/modeswrote.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    the host that changes its thread's mode will not build:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
elif ! KEST_LIB=lib/ "$work"/modes "$work"/modes.kest >"$work"/why 2>&1; then
    {
        echo "    a program answers by the mode its host's thread is in:"
        sed 's/^/        /' "$work"/why | tail -12
    } >>"$said"
    wrong=$((wrong + 1))
else
    in_modes=$(tail -1 "$work"/why)
    modes_said="the same answers both ways in $in_modes a thread can be in, \
and the host's own mode back"
fi

# And one program run both ways inside one process, by a host of its own. It
# is the only thing here that holds the seam in the direction a game meets it:
# a host that calls back into the program while a body the host's compiler
# compiled is the frame underneath. The two hosts in this tree that call back
# in drive the machine, and the little host at the bottom of a generated file
# only writes -- so this one is written here, links the generated file with
# `-DKEST_NO_MAIN`, and calls `kest_natives_here` for one of its two runs and
# not for the other. Same answer, same words, one binary.
inside_said="no host of its own was built"
cat >"$work"/reentry.kest <<'PROGRAM'
module reentry

import std.io

extern fn Host.askedBack(n: i32) -> i32

fn doubled(n: i32) -> i32 {
    return n * 2 + 1
}

fn worked(n: i32) -> i32 {
    return Host.askedBack(n) + doubled(n)
}

fn main() -> i32 {
    let total = 0
    for i in 0..5 {
        total += worked(i)
    }
    io.print("reentry {total}")
    return total % 251
}
PROGRAM
cat >"$work"/twice.c <<'HOST'
/* One program run twice in one process: once with the bodies this backend
   wrote bound to their chunks and once with none of them bound. The door it
   binds calls back into the program, which is the path nothing else here
   runs. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *rt);

static void wrote_it(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    (void)context;
    uint32_t length = 0;
    const char *bytes = kest_text_bytes(frame, &length);
    if (bytes != NULL && length > 0) {
        fwrite(bytes, 1, length, stdout);
    }
}

static void asked_back(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)context;
    int32_t which = -1;
    kest_entry(runtime, "reentry.doubled", &which);
    if (which < 0) {
        kest_native_failed(runtime, "there is no `doubled`");
        return;
    }
    KestValue handing[8];
    memset(handing, 0, sizeof handing);
    handing[0] = frame[0];
    if (!kest_call(runtime, which, handing,
                   sizeof handing / sizeof handing[0])) {
        kest_native_failed(runtime, "the call back in did not run");
        return;
    }
    frame[0] = handing[0];
}

// Once with the C, once without, and once with the C linked in and the machine
// started for code nobody trusts, which runs what the verifier proved and not
// what the host's compiler made of it: what says so is how many instructions
// the machine itself ran, which the C does not add to.
static int ran(const char *path, bool compiled, bool untrusted,
               unsigned long long *stepped) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    if (build == NULL) {
        fprintf(stderr, "no program\n");
        return -1;
    }
    KestHost *host = kest_host_new();
    if (host == NULL ||
        !kest_host_bind(host, "Io.write", wrote_it, NULL) ||
        !kest_host_bind(host, "Host.askedBack", asked_back, NULL) ||
        !kest_host_open(host, "Io.write") ||
        !kest_host_open(host, "Host.askedBack")) {
        fprintf(stderr, "no host\n");
        return -1;
    }
    KestLimits bounded = {sizeof(KestLimits), 0, 0, (size_t)1 << 22, (uint64_t)1 << 32};
    KestRuntime *rt = untrusted ? kest_start(build, host, KEST_START_OPTIONS(.limits = &bounded, .untrusted = true))
                                : kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL) {
        kest_build_report(build, stderr, KEST_FORM_TEXT);
        kest_build_free(build);
        return -1;
    }
    if (compiled && !kest_natives_here(rt)) {
        fprintf(stderr, "this C was written from another program\n");
        kest_runtime_free(rt);
        kest_build_free(build);
        return -1;
    }
    int32_t which = -1;
    kest_entry(rt, "reentry.main", &which);
    KestValue answer[8];
    memset(answer, 0, sizeof answer);
    kest_count(rt, true);
    bool went = which >= 0 &&
                kest_call(rt, which, answer,
                          sizeof answer / sizeof answer[0]);
    if (!went) {
        kest_report(rt, stderr, KEST_FORM_TEXT);
    }
    KestCounted counted = {.size = sizeof(KestCounted)};
    kest_counted(rt, &counted);
    *stepped = (unsigned long long)counted.steps;
    int said = went ? (int)answer[0].integer : -1;
    kest_runtime_free(rt);
    kest_build_free(build);
    return said;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: twice <program>\n");
        return 2;
    }
    unsigned long long compiled_steps = 0;
    unsigned long long machine_steps = 0;
    unsigned long long untrusted_steps = 0;
    int with = ran(argv[1], true, false, &compiled_steps);
    int without = ran(argv[1], false, false, &machine_steps);
    int distrusted = ran(argv[1], true, true, &untrusted_steps);
    printf("compiled %d machine %d untrusted %d\n", with, without, distrusted);
    printf("the machine ran %llu instruction(s) beside the C, %llu without it "
           "and %llu for code nobody trusts with the C linked in\n",
           compiled_steps, machine_steps, untrusted_steps);
    return with == without && with == distrusted && with >= 0 &&
                   untrusted_steps == machine_steps &&
                   compiled_steps < untrusted_steps
               ? 0
               : 1;
}
HOST
if ! $build_dir/kest emit --c "$work"/reentry.kest >"$work"/reentry.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/reentry.o \
            "$work"/reentry.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/twice "$work"/twice.c "$work"/reentry.o \
            $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host of its own will not build against the C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    inside=$(KEST_LIB=lib/ "$work"/twice "$work"/reentry.kest 2>&1 </dev/null)
    inside_was=$?
    inside_said="one run both ways inside one process by a host of its own, \
which calls back into the program from a body this backend wrote, and a third \
for code nobody trusts, which runs none of it"
    case "$inside" in
    *"reentry 50"*"reentry 50"*"reentry 50"*"compiled 50 machine 50 untrusted 50"*)
        if [ "$inside_was" -ne 0 ]; then
            echo "    a host running one program both ways said the right \
thing and came back $inside_was" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a host running one program both ways, with a door that \
calls back in, said \`$inside\` and came back $inside_was" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# And a loop that never ends, stopped by its host from another thread, in
# both engines. A compiled body spends no budget, so what reaches one
# is `kest_cancel`, which a body written as C asks after at the back of every
# `while`: the host runs it compiled and then on the machine, gives the
# stop a thread of its own, and holds each run to coming back refused with
# `K0660`. An alarm is what says a run that never came back.
stopped_said="no loop that never ends was stopped"
cat >"$work"/spinning.kest <<'PROGRAM'
module spinning

fn spin(start: i32) -> i32 {
    let n = start
    while true {
        n = n % 1000 + 1
    }
    return n
}

fn main() -> i32 {
    return spin(1) - spin(1)
}
PROGRAM
cat >"$work"/stopper.c <<'HOST'
#define _POSIX_C_SOURCE 200809L
#include "kest.h"

#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

bool kest_natives_here(KestRuntime *runtime);

static void *asking(void *runtime) {
    struct timespec wait = {0, 50L * 1000L * 1000L};
    nanosleep(&wait, NULL);
    kest_cancel(runtime);
    return NULL;
}

static void never(int signal) {
    (void)signal;
    static const char said[] = "a loop its host asked to stop never came back\n";
    if (write(2, said, sizeof said - 1) < 0) {
        _exit(4);
    }
    _exit(3);
}

static int stopped(const char *path, bool compiled) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *rt =
        build == NULL || host == NULL ? NULL : kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL || (compiled && !kest_natives_here(rt))) {
        fprintf(stderr, "no machine\n");
        return 2;
    }
    int32_t which = -1;
    kest_entry(rt, "spinning.spin", &which);
    KestValue slots[4];
    memset(slots, 0, sizeof slots);
    slots[0].integer = 1;
    pthread_t thread;
    if (which < 0 || pthread_create(&thread, NULL, asking, rt) != 0) {
        return 2;
    }
    alarm(20);
    bool went = kest_call(rt, which, slots, 4);
    alarm(0);
    pthread_join(thread, NULL);
    printf("%s %s\n", compiled ? "compiled" : "machine",
           went ? "came back" : "stopped");
    fflush(stdout);
    if (!went) {
        kest_report(rt, stdout, KEST_FORM_TEXT);
    }
    kest_runtime_free(rt);
    kest_build_free(build);
    return went ? 1 : 0;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: stopper <program>\n");
        return 2;
    }
    signal(SIGALRM, never);
    int compiled = stopped(argv[1], true);
    int machine = stopped(argv[1], false);
    return compiled == 0 && machine == 0 ? 0 : 1;
}
HOST
if ! $build_dir/kest emit --c "$work"/spinning.kest >"$work"/spinning.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/spinning.o \
            "$work"/spinning.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/stopper "$work"/stopper.c \
            "$work"/spinning.o $build_dir/libkest.a -lm -lpthread 2>>"$work"/why; then
    {
        echo "    a host stopping a loop will not build against the C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    stopping=$(KEST_LIB=lib/ "$work"/stopper "$work"/spinning.kest 2>&1 </dev/null)
    stopping_was=$?
    case "$stopping" in
    "compiled stopped"*K0660*"machine stopped"*K0660*)
        stopped_said="a loop that never ends stopped by its host from another \
thread in both engines"
        if [ "$stopping_was" -ne 0 ]; then
            echo "    a host stopping a loop both ways came back \
$stopping_was" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a loop that never ends, stopped by its host, said \
\`$(printf '%s' "$stopping" | head -3 | tr '\n' ' ')\` and came back \
$stopping_was" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# And a tag a host wrote into a lend that names no case, read by a body this
# backend wrote and then by the machine, for an enum whose name is longer than
# the 96 bytes the C used to say it in. The sentence was cut short in the C and
# whole on the machine; the two engines say one sentence.
tag_said="no tag without a case was read from a lend"
cat >"$work"/tagsaid.kest <<'PROGRAM'
module tagsaid

enum WhatTheWorldSaidHappenedToTheSettlementOnTheDayTheRaidersCameDown {
    Quiet
    Raided(i32)
}

fn lost(days: [WhatTheWorldSaidHappenedToTheSettlementOnTheDayTheRaidersCameDown]) -> i32 {
    let lost = 0
    for day in days {
        lost += match day {
            Quiet -> 0
            Raided(many) -> many
        }
    }
    return lost
}
PROGRAM
cat >"$work"/tagsaid.c <<'HOST'
#include "kest.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

bool kest_natives_here(KestRuntime *runtime);

// The program's enum as this host lays it out: a four byte tag, and the one
// case that carries something carries it four bytes in.
typedef struct {
    int32_t tag;
    int32_t many;
} Day;

// The line of the report with the code in it, or NULL when the run was not
// refused with it.
static char *refused(const char *path, bool compiled) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *rt =
        build == NULL || host == NULL ? NULL : kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL || (compiled && !kest_natives_here(rt))) {
        fprintf(stderr, "no machine\n");
        return NULL;
    }
    Day days[2] = {{1, 3}, {1234567, 0}};
    KestValue slots[4];
    memset(slots, 0, sizeof slots);
    slots[0] = kest_borrow(
        rt, days, 2,
        "WhatTheWorldSaidHappenedToTheSettlementOnTheDayTheRaidersCameDown",
        sizeof(Day));
    int32_t which = -1;
    kest_entry(rt, "tagsaid.lost", &which);
    char *line = NULL;
    FILE *report = tmpfile();
    if (slots[0].object != NULL && which >= 0 && report != NULL &&
        !kest_call(rt, which, slots, 4)) {
        kest_report(rt, report, KEST_FORM_TEXT);
        rewind(report);
        char read[1024];
        while (line == NULL && fgets(read, sizeof read, report) != NULL) {
            if (strstr(read, "K0651") != NULL) {
                line = malloc(strlen(read) + 1);
                if (line != NULL) {
                    memcpy(line, read, strlen(read) + 1);
                }
            }
        }
    }
    if (report != NULL) {
        fclose(report);
    }
    kest_runtime_free(rt);
    kest_build_free(build);
    return line;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: tagsaid <program>\n");
        return 2;
    }
    char *compiled = refused(argv[1], true);
    char *machine = refused(argv[1], false);
    printf("compiled %s", compiled == NULL ? "ran\n" : compiled);
    printf("machine %s", machine == NULL ? "ran\n" : machine);
    int same = compiled != NULL && machine != NULL &&
               strcmp(compiled, machine) == 0;
    free(compiled);
    free(machine);
    return same ? 0 : 1;
}
HOST
if ! $build_dir/kest emit --c "$work"/tagsaid.kest >"$work"/tagsaid-body.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/tagsaid-body.o \
            "$work"/tagsaid-body.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/tagsaid "$work"/tagsaid.c \
            "$work"/tagsaid-body.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host lending a tag with no case will not build against the \
C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    tagging=$(KEST_LIB=lib/ "$work"/tagsaid "$work"/tagsaid.kest 2>&1 </dev/null)
    tagging_was=$?
    case "$tagging" in
    *"compiled "*"Down\` here holds tag 1234567 and has no such case"*"machine "*)
        tag_said="a tag with no case lent under a long enum name, said in one \
sentence by both engines"
        if [ "$tagging_was" -ne 0 ]; then
            echo "    a tag with no case under a long enum name was said two \
ways: $(printf '%s' "$tagging" | tr '\n' ' ')" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a tag with no case under a long enum name said \
\`$(printf '%s' "$tagging" | head -3 | tr '\n' ' ')\` and came back \
$tagging_was" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# And a truth and a set a host wrote into a lend that are no value of their
# type: a byte of 2 where a `bool` is, and a bit no name covers in a set. Each
# was read as it was, a truth that was not `true` and took the branch for it,
# and a set that wrote itself as one it did not equal. Both engines refuse the
# read with `K0668` in one sentence, and so does the machine for a truth read
# through an address worked out while running, where it is not told whose
# memory that is, and for a truth a case of an enum carries.
unmade_said="no truth or set that is no value was read from a lend"
cat >"$work"/unmade.kest <<'PROGRAM'
module unmade

flags Mood: u8 {
    Hungry
    Tired
}

enum Held {
    Empty
    Holding(bool)
}

struct Near {
    seen: [bool; 2]
    up: bool
    mood: Mood
    maybe: bool?
}

struct Sense {
    near: Near
    held: Held
}

fn glanced(senses: [Sense], at: i32) -> i32 {
    if senses[0].near.seen[at] {
        return 1
    }
    return 2
}

fn felt(senses: [Sense]) -> i32 {
    let felt = 0
    for one in senses {
        if one.near.up {
            felt += 1
        }
        if one.near.mood == Mood.Hungry {
            felt += 10
        }
    }
    return felt
}

fn whole(senses: [Sense], at: i32) -> i32 {
    return weighed(senses[at - 1])
}

fn listed(senses: [Sense], at: i32) -> i32 {
    return nearly(senses[at - 1].near)
}

fn nearly(near: Near) -> i32 {
    if near.up {
        return 1
    }
    return 2
}

fn weighed(sense: Sense) -> i32 {
    if sense.near.up {
        return 1
    }
    return 2
}

fn each(senses: [Sense]) -> i32 {
    let all = 0
    for one in senses {
        if one.near.up && holds(one.held) {
            all += 1
        }
    }
    return all
}

fn holds(held: Held) -> bool {
    return match held {
        Empty -> false
        Holding(it) -> it
    }
}

struct Said {
    n: i32
    name: text
    sure: bool?
    at: i32?
}

fn keeps(said: Said) -> i32 {
    let all: [Said] = array()
    push(all, said)
    for one in all {
        if one.sure != none || len(one.name) != 4 {
            return 1
        }
        if let at = one.at {
            return at
        }
    }
    return 7
}
PROGRAM
cat >"$work"/unmade.c <<'HOST'
#include "kest.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

bool kest_natives_here(KestRuntime *runtime);

// The program's struct as this host lays it out: a byte each.
typedef struct {
    unsigned char seen[2];
    unsigned char up;
    unsigned char mood;
    // What the optional holds, and then whether it holds it.
    unsigned char maybe[2];
    // Which case, and then what that case carries.
    int32_t held;
    unsigned char holding[4];
} Sense;

// The line of the report with the code in it after reading `senses`, or NULL
// when the run was not refused with it.
static char *refused(const char *path, bool compiled, const char *reader,
                     Sense first) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *rt =
        build == NULL || host == NULL ? NULL : kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL || (compiled && !kest_natives_here(rt))) {
        fprintf(stderr, "no machine\n");
        return NULL;
    }
    Sense senses[2] = {{{0, 1}, 1, 1}, {{0, 0}, 0, 0}};
    KestValue slots[4];
    memset(slots, 0, sizeof slots);
    slots[0] = kest_borrow(rt, senses, 2, "Sense", sizeof(Sense));
    slots[1].integer = 1;
    // Written after the lend, which is when a host's bytes change.
    senses[0] = first;
    int32_t which = -1;
    kest_entry(rt, reader, &which);
    char *line = NULL;
    FILE *report = tmpfile();
    if (slots[0].object != NULL && which >= 0 && report != NULL &&
        !kest_call(rt, which, slots, 4)) {
        kest_report(rt, report, KEST_FORM_TEXT);
        rewind(report);
        char read[1024];
        while (line == NULL && fgets(read, sizeof read, report) != NULL) {
            if (strstr(read, "K0668") != NULL) {
                line = malloc(strlen(read) + 1);
                if (line != NULL) {
                    memcpy(line, read, strlen(read) + 1);
                }
            }
        }
    }
    if (report != NULL) {
        fclose(report);
    }
    kest_runtime_free(rt);
    kest_build_free(build);
    return line;
}

// What the program answers of two empty optionals, one handed in with 2 where
// the truth would be, which it keeps in an array of its own and reads there. And
// of the same frame with nothing changed but that the other one holds: what the
// host left in it is still there.
static void kept(const char *path, bool compiled) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *rt =
        build == NULL || host == NULL ? NULL : kest_start(build, host, NULL);
    kest_host_free(host);
    KestValue slots[8];
    memset(slots, 0, sizeof slots);
    int32_t which = -1;
    if (rt != NULL && (!compiled || kest_natives_here(rt)) &&
        kest_text(rt, "crow", 4, &slots[1]) &&
        kest_entry(rt, "unmade.keeps", &which)) {
        slots[3].integer = 2;
        slots[5].integer = 5;
        for (int holds = 0; holds < 2; holds++) {
            slots[6].integer = holds;
            if (kest_call(rt, which, slots, 8)) {
                printf(" %d", (int)slots[0].integer);
            } else {
                kest_report(rt, stderr, KEST_FORM_TEXT);
            }
        }
    }
    kest_runtime_free(rt);
    kest_build_free(build);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: unmade <program>\n");
        return 2;
    }
    // The third is read through an address worked out while running, which
    // the machine reads without being told whose memory it is. The next are
    // a struct read at once, so what is no value is one of a run inside it
    // and not a field asked for on its own: a truth, an optional holding a
    // truth that says it holds it with 2, and a set. And the whole element,
    // with a case that carries a truth of 2, by its index, and that case by its address.
    const Sense wrong[8] = {{{0, 1}, 2, 1, {0, 0}, 0, {0}},
                            {{0, 1}, 1, 255, {0, 0}, 0, {0}},
                            {{0, 2}, 1, 1, {0, 0}, 0, {0}},
                            {{0, 2}, 1, 1, {0, 0}, 0, {0}},
                            {{0, 1}, 1, 1, {1, 2}, 0, {0}},
                            {{0, 1}, 1, 255, {0, 0}, 0, {0}},
                            {{0, 1}, 1, 1, {0, 0}, 1, {2}},
                            {{0, 1}, 1, 1, {0, 0}, 1, {2}}};
    const char *readers[8] = {"unmade.felt", "unmade.felt",
                              "unmade.glanced", "unmade.listed",
                              "unmade.listed", "unmade.listed",
                              "unmade.whole", "unmade.each"};
    int same = 1;
    for (int i = 0; i < 8; i++) {
        char *compiled = refused(argv[1], true, readers[i], wrong[i]);
        char *machine = refused(argv[1], false, readers[i], wrong[i]);
        printf("compiled %s", compiled == NULL ? "ran\n" : compiled);
        printf("machine %s", machine == NULL ? "ran\n" : machine);
        same = same && compiled != NULL && machine != NULL &&
               strcmp(compiled, machine) == 0;
        free(compiled);
        free(machine);
    }
    printf("kept");
    kept(argv[1], true);
    kept(argv[1], false);
    printf("\n");
    return same ? 0 : 1;
}
HOST
if ! $build_dir/kest emit --c "$work"/unmade.kest >"$work"/unmade-body.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/unmade-body.o \
            "$work"/unmade-body.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/unmade "$work"/unmade.c \
            "$work"/unmade-body.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host lending a truth and a set that are no value will not \
build against the C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    unmaking=$(KEST_LIB=lib/ "$work"/unmade "$work"/unmade.kest 2>&1 </dev/null)
    unmaking_was=$?
    case "$unmaking" in
    *"compiled "*"\`bool\` here holds 2, which is neither true nor false"*"machine "*"compiled "*"\`Mood\` here holds 255, which has bits it has no names for"*"machine "*"compiled "*"\`bool\` here holds 2"*"machine "*"\`bool\` here holds 2"*"compiled "*"\`bool\` here holds 2"*"machine "*"\`bool\` here holds 2"*"compiled "*"an optional here says whether it holds something with 2"*"machine "*"an optional here says whether it holds something with 2"*"compiled "*"\`Mood\` here holds 255"*"machine "*"\`Mood\` here holds 255"*"compiled "*"\`bool\` here holds 2"*"machine "*"\`bool\` here holds 2"*"compiled "*"\`bool\` here holds 2"*"machine "*"\`bool\` here holds 2"*"kept 7 5 7 5"*)
        unmade_said="a truth of 2, a set with bits no name covers and an \
optional that says it holds something with 2 lent, each refused in one \
sentence by both engines, through an address, in a whole element and in \
what a case carries too"
        if [ "$unmaking_was" -ne 0 ]; then
            echo "    a truth or a set that is no value was said two ways: \
$(printf '%s' "$unmaking" | tr '\n' ' ')" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a truth and a set that are no value said \
\`$(printf '%s' "$unmaking" | head -4 | tr '\n' ' ')\` and came back \
$unmaking_was" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# And the same handed over in slots, by a door that answers and by a call that
# is made: a truth of 2, an optional that says it holds with 2, and a tag that is
# a case only in its low half. A slot is as wide as nothing it holds, so each is
# asked, and by the same words from both engines.
handing_said="no truth of 2 was handed over"
cat >"$work"/handing.kest <<'PROGRAM'
module handing

enum Held {
    nothing
    many(i32)
}

struct Sense {
    up: bool
    maybe: i32?
    held: Held
}

// Nothing here is read by its type, so it is weighed by its pieces.
struct Plain {
    up: bool
    maybe: i32?
}

extern fn Host.sense() -> Sense

extern fn Host.plain() -> Plain

fn told(s: Sense) -> i32 {
    let n = if s.up -> 1 else -> 0
    if let m = s.maybe {
        n += m
    }
    match s.held {
        many(k) {
            n += k
        }
        nothing {
            n += 100
        }
    }
    return n
}

fn asked() -> i32 {
    return told(Host.sense())
}

fn told_plain(p: Plain) -> i32 {
    let n = if p.up -> 1 else -> 0
    if let m = p.maybe {
        n += m
    }
    return n
}

fn asked_plain() -> i32 {
    return told_plain(Host.plain())
}
PROGRAM
cat >"$work"/handing.c <<'HOST'
#include "kest.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

bool kest_natives_here(KestRuntime *runtime);

// The five slots of a `Sense`: the truth, the number and whether it is held,
// the tag and what the case carries.
typedef struct {
    int64_t slot[5];
} Filled;

static void sense(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    const Filled *filled = context;
    for (int i = 0; i < 5; i++) {
        frame[i].integer = filled->slot[i];
    }
}

static void plain(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    const Filled *filled = context;
    for (int i = 0; i < 3; i++) {
        frame[i].integer = filled->slot[i];
    }
}

// What `entry` answers, or the first line of why it does not.
static void ran(const char *path, bool compiled, const char *entry,
                Filled filled, char *said, size_t room) {
    snprintf(said, room, "no machine");
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    if (build != NULL && host != NULL &&
        kest_host_bind(host, "Host.sense", sense, &filled) &&
        kest_host_open(host, "Host.sense") &&
        kest_host_bind(host, "Host.plain", plain, &filled) &&
        kest_host_open(host, "Host.plain")) {
        KestRuntime *rt = kest_start(build, host, NULL);
        int32_t which = -1;
        if (rt != NULL && (!compiled || kest_natives_here(rt)) &&
            kest_entry(rt, entry, &which)) {
            KestValue slots[8];
            memset(slots, 0, sizeof slots);
            if (strncmp(entry, "handing.told", 12) == 0) {
                for (int i = 0; i < 5; i++) {
                    slots[i].integer = filled.slot[i];
                }
            }
            FILE *report = tmpfile();
            if (kest_call(rt, which, slots, 8)) {
                snprintf(said, room, "%lld", (long long)slots[0].integer);
            } else if (report != NULL) {
                kest_report(rt, report, KEST_FORM_TEXT);
                rewind(report);
                if (fgets(said, (int)room, report) == NULL) {
                    snprintf(said, room, "refused without a word");
                }
                said[strcspn(said, "\n")] = 0;
            }
            if (report != NULL) {
                fclose(report);
            }
        }
        kest_runtime_free(rt);
    }
    kest_host_free(host);
    kest_build_free(build);
}

int main(int argc, char **argv) {
    static const struct {
        Filled filled;
        const char *answers;
        bool by_pieces;
    } cases[] = {
        {{{1, 7, 1, 1, 20}}, "28", false},
        {{{2, 7, 1, 1, 20}}, "`bool` in slot 0 and 2 is neither 0 nor 1",
         false},
        {{{1, 7, 2, 1, 20}},
         "whether an optional holds in slot 2 and 2 is neither 0 nor 1", false},
        {{{1, 7, 1, 4294967297, 20}}, "4294967297 is no case of it", false},
        {{{1, 7, 1}}, "8", true},
        {{{1, 7, 2}},
         "whether an optional holds in slot 2 and 2 is neither 0 nor 1", true},
    };
    int wrong = argc < 2;
    for (int i = 0; argc > 1 && i < 6; i++) {
        for (int way = 0; way < 4; way++) {
            const char *entry = way < 2 ? "handing.asked" : "handing.told";
            if (cases[i].by_pieces) {
                entry = way < 2 ? "handing.asked_plain" : "handing.told_plain";
            }
            char said[512];
            ran(argv[1], way % 2 == 1, entry, cases[i].filled, said,
                sizeof said);
            const char *code = i == 0 || i == 4 ? ""
                               : way >= 2 ? "K0636"
                               : i == 3   ? "K0650"
                                          : "K0652";
            if (strstr(said, cases[i].answers) == NULL ||
                strstr(said, code) == NULL) {
                printf("%s %s: %s\n", way % 2 == 1 ? "compiled" : "machine",
                       entry, said);
                wrong = 1;
            }
        }
    }
    return wrong;
}
HOST
if ! $build_dir/kest emit --c "$work"/handing.kest >"$work"/handing-body.c \
            2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/handing-body.o \
            "$work"/handing-body.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/handing "$work"/handing.c \
            "$work"/handing-body.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host handing over a truth will not build against the C \
this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    handing=$(KEST_LIB=lib/ "$work"/handing "$work"/handing.kest 2>&1 </dev/null)
    if [ $? -ne 0 ]; then
        echo "    what no program could have made, handed over in slots: \
$(printf '%s' "$handing" | tr '\n' ' ')" >>"$said"
        wrong=$((wrong + 1))
    else
        handing_said="a truth of 2, an optional that says 2 and a tag past 32 \
bits refused from a door and from a call in both engines"
    fi
fi

# And one of a run inside an element at an index past the run, written and
# divided into, in a body compiled to C. Both are refused with the machine's
# own `K0604` line before anything is read or written: the division is by
# nought, so a read past the run would be said as a division instead, and the
# write would go into whatever comes after the run.
runpast_said="no write past a run inside an element was refused in C"
runpast_ways=0
for runpast_does in "= 9" "/= nought"; do
    cat >"$work"/runpast.kest <<PROGRAM
module runpast

struct Row {
    tag: i32
    count: [i32; 3]
}

fn main() -> i32 {
    let rows: [Row] = array()
    push(rows, Row(7, [1, 2, 3]))
    let at = len(rows) + 2
    let nought = len(rows) - 1
    rows[0].count[at] $runpast_does
    return nought
}
PROGRAM
    if ! $build_dir/kest emit --c "$work"/runpast.kest \
            >"$work"/runpast.c 2>"$work"/why ||
            ! $cc -O1 -Iinclude -o "$work"/runpast "$work"/runpast.c \
                $build_dir/libkest.a -lm 2>>"$work"/why; then
        {
            echo "    a write past a run inside an element will not build \
against the C this wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    runpast_compiled=$(KEST_LIB=lib/ "$work"/runpast "$work"/runpast.kest \
                           2>&1 >/dev/null </dev/null)
    runpast_machine=$(KEST_LIB=lib/ $build_dir/kest run "$work"/runpast.kest \
                          2>&1 >/dev/null </dev/null)
    case "$runpast_compiled" in
    *"K0604"*"index 3 is outside 3 of them"*)
        if [ "$runpast_compiled" = "$runpast_machine" ]; then
            runpast_ways=$((runpast_ways + 1))
        else
            echo "    \`rows[0].count[at] $runpast_does\` past the run was \
said \`$runpast_compiled\` in C and \`$runpast_machine\` by the machine" \
                >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    \`rows[0].count[at] $runpast_does\` past the run said \
\`${runpast_compiled:-nothing}\` in C" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
done
if [ "$runpast_ways" -eq 2 ]; then
    runpast_said="a run inside an element written and divided into past its \
end, refused in C with the machine's line"
fi

# And a reference made from a place a store never had. A loop over a store
# asks only for places it found, so what asks for another is C changed after
# it was written: the index the loop hands the door is replaced by one past
# every place the store has had. The door has to stop with `K0604` rather
# than read a count that is not there.
storeref_said="no reference to a place a store never had was refused in C"
cat >"$work"/storeref.kest <<'PROGRAM'
module storeref

fn main() -> i32 {
    let s: store<i32> = store(4)
    let _ = add(s, 7)
    let total = 0
    for r in s {
        if let one = get(s, r) {
            total += one
        }
    }
    return if total == 7 -> 0 else -> 1
}
PROGRAM
if ! $build_dir/kest emit --c "$work"/storeref.kest >"$work"/storeref.c \
        2>"$work"/why ||
        ! grep -q 'kest_store_ref(rt, [^,]*, [^,]*\.integer,' "$work"/storeref.c; then
    {
        echo "    a loop over a store wrote no call to \`kest_store_ref\` to \
change:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    sed 's/kest_store_ref(rt, \([^,]*\), [^,]*\.integer,/kest_store_ref(rt, \1, (int64_t)9999,/' \
        "$work"/storeref.c >"$work"/storepast.c
    if ! $cc -O1 -Iinclude -o "$work"/storepast "$work"/storepast.c \
            $build_dir/libkest.a -lm 2>"$work"/why; then
        {
            echo "    a loop over a store changed to ask for a place it never \
had will not build:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
    else
        storepast=$(KEST_LIB=lib/ "$work"/storepast "$work"/storeref.kest \
                        2>&1 >/dev/null </dev/null)
        case "$storepast" in
        *"K0604"*"index 9999 is outside 1 of them"*)
            storeref_said="a reference to a place a store never had refused \
in C with \`K0604\`"
            ;;
        *)
            echo "    a reference to place 9999 of a store that has had one \
said \`$(printf '%s' "$storepast" | head -2 | tr '\n' ' ')\`" >>"$said"
            wrong=$((wrong + 1))
            ;;
        esac
    fi
fi

# And a contract that does not hold, of each kind, in a body compiled to C:
# both stop where the contract is written, in the machine's words.
broken_said="no broken contract was refused in C"
broken_ways=0
for broken_kind in requires ensures; do
    cat >"$work"/broken.kest <<PROGRAM
module broken

fn half(n: i32) -> i32 $broken_kind n % 2 == 0 {
    return n / 2
}

fn main() -> i32 {
    return half(5)
}
PROGRAM
    if ! $build_dir/kest emit --c "$work"/broken.kest \
            >"$work"/broken.c 2>"$work"/why ||
            ! $cc -O1 -Iinclude -o "$work"/broken "$work"/broken.c \
                $build_dir/libkest.a -lm 2>>"$work"/why; then
        {
            echo "    a broken \`$broken_kind\` will not build against the C \
this wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    broken_compiled=$(KEST_LIB=lib/ "$work"/broken "$work"/broken.kest \
                          2>&1 >/dev/null </dev/null)
    broken_machine=$(KEST_LIB=lib/ $build_dir/kest run "$work"/broken.kest \
                         2>&1 >/dev/null </dev/null)
    case "$broken_compiled" in
    *"K0670"*"\`$broken_kind\` does not hold"*)
        if [ "$broken_compiled" = "$broken_machine" ]; then
            broken_ways=$((broken_ways + 1))
        else
            echo "    a broken \`$broken_kind\` was said \`$broken_compiled\` \
in C and \`$broken_machine\` by the machine" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a broken \`$broken_kind\` said \
\`${broken_compiled:-nothing}\` in C" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
done
if [ "$broken_ways" -eq 2 ]; then
    broken_said="a broken \`requires\` and \`ensures\` refused in C with the \
machine's line"
fi

# And one of a run of runs written with its second index past its run, in a
# local and inside an element. The runs are reached as one run, which the
# index still fits, so only each index's own check refuses it: without it,
# the write goes into the next row and the program answers what is there.
runsof_said="no write past a run of runs was refused in C"
runsof_ways=0
for runsof_place in "grid" "boards[0].grid"; do
    cat >"$work"/runsof.kest <<PROGRAM
module runsof

struct Board {
    tag: i32
    grid: [[i32; 3]; 2]
}

fn main() -> i32 {
    let grid: [[i32; 3]; 2] = [[1, 2, 3], [4, 5, 6]]
    let boards: [Board] = array()
    push(boards, Board(7, [[1, 2, 3], [4, 5, 6]]))
    let at = len(boards) + 2
    let nought = len(boards) - 1
    $runsof_place[nought][at] = 9
    return $runsof_place[1][0] + grid[0][0] - 1
}
PROGRAM
    if ! $build_dir/kest emit --c "$work"/runsof.kest \
            >"$work"/runsof.c 2>"$work"/why ||
            ! $cc -O1 -Iinclude -o "$work"/runsof "$work"/runsof.c \
                $build_dir/libkest.a -lm 2>>"$work"/why; then
        {
            echo "    a write past a run of runs will not build against the \
C this wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    runsof_compiled=$(KEST_LIB=lib/ "$work"/runsof "$work"/runsof.kest \
                          2>&1 >/dev/null </dev/null)
    runsof_machine=$(KEST_LIB=lib/ $build_dir/kest run "$work"/runsof.kest \
                         2>&1 >/dev/null </dev/null)
    case "$runsof_compiled" in
    *"K0604"*"index 3 is outside 3 of them"*)
        if [ "$runsof_compiled" = "$runsof_machine" ]; then
            runsof_ways=$((runsof_ways + 1))
        else
            echo "    \`$runsof_place[nought][at] = 9\` past the run was said \
\`$runsof_compiled\` in C and \`$runsof_machine\` by the machine" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    \`$runsof_place[nought][at] = 9\` past the run said \
\`${runsof_compiled:-nothing}\` in C" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
done
if [ "$runsof_ways" -eq 2 ]; then
    runsof_said="a run of runs written past its second run, in a local and \
in an element, refused in C with the machine's line"
fi

# And a walk that hands its array to the host, whose door calls back into the
# program and shortens it. The walk proofs refuse a walk that calls the host,
# because a host handed an array can do exactly this, and only a host can
# show that the refusal is needed: taken out, the release engine read past
# the end and answered 21 where the machine stops at index three. Both runs
# have to stop, alike.
cat >"$work"/hostwalk.kest <<'PROGRAM'
module hostwalk

extern fn Host.shorten(xs: [i32])

fn dropLast(xs: [i32]) {
    let _ = pop(xs)
}

fn main() -> i32 {
    let xs: [i32] = array()
    for i in 0..6 {
        push(xs, i + 1)
    }
    let total = 0
    for at in 0..len(xs) {
        total += xs[at]
        Host.shorten(xs)
    }
    return total % 251
}
PROGRAM
cat >"$work"/walked.c <<'HOST'
/* A walk that hands its array to the host, which calls back into the
   program to shorten it: run once with the bodies this backend wrote and
   once without, and the two held to stopping alike. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *rt);

static void shorten(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)context;
    int32_t which = -1;
    kest_entry(runtime, "hostwalk.dropLast", &which);
    if (which < 0) {
        kest_native_failed(runtime, "there is no `dropLast`");
        return;
    }
    KestValue handing[8];
    memset(handing, 0, sizeof handing);
    handing[0] = frame[0];
    if (!kest_call(runtime, which, handing,
                   sizeof handing / sizeof handing[0])) {
        kest_native_failed(runtime, "the call back in did not run");
    }
}

static int ran(const char *path, bool compiled) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    if (build == NULL) {
        return -2;
    }
    KestHost *host = kest_host_new();
    if (host == NULL || !kest_host_bind(host, "Host.shorten", shorten, NULL)) {
        return -2;
    }
    KestRuntime *rt = kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL || (compiled && !kest_natives_here(rt))) {
        return -2;
    }
    int32_t which = -1;
    kest_entry(rt, "hostwalk.main", &which);
    KestValue answer[8];
    memset(answer, 0, sizeof answer);
    bool went = which >= 0 &&
                kest_call(rt, which, answer, sizeof answer / sizeof answer[0]);
    if (!went) {
        kest_report(rt, stdout, KEST_FORM_TEXT);
    }
    int said = went ? (int)answer[0].integer : -1;
    kest_runtime_free(rt);
    kest_build_free(build);
    return said;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        return 2;
    }
    int with = ran(argv[1], true);
    int without = ran(argv[1], false);
    printf("compiled %d machine %d\n", with, without);
    return 0;
}
HOST
if ! $build_dir/kest emit --c "$work"/hostwalk.kest >"$work"/hostwalk.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/hostwalk.o \
            "$work"/hostwalk.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/walked "$work"/walked.c \
            "$work"/hostwalk.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host walking an array it shortens will not build:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    walked_out=$(KEST_LIB=lib/ "$work"/walked "$work"/hostwalk.kest 2>&1 \
                     </dev/null)
    case "$walked_out" in
    *"outside an array"*"outside an array"*"compiled -1 machine -1"*) ;;
    *)
        echo "    a walk whose array the host shortens does not stop alike \
both ways: $(printf '%s' "$walked_out" | tail -1)" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# A host asking for a function by the name the file writes, in a program whose
# module is named in 256 bytes. The name is looked for under the module too,
# and that was built in 256 bytes and given up on when it did not fit: the
# host was told the program had no such function.
printf 'module %s\n\nfn seven() -> i32 {\n    return 7\n}\n\nfn main() -> i32 {\n    return 0\n}\n' \
    "$(printf 'abcd.%.0s' $(seq 51))z" >"$work"/farnamed.kest
cat >"$work"/farnamed.c <<'HOST'
/* Asks for `seven` by the name its file writes, through both doors that find
   a function by name, and calls what they find. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

int main(int argc, char **argv) {
    if (argc < 2) {
        return 2;
    }
    KestBuild *build = kest_build(argv[1], KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *rt = build == NULL || host == NULL
                          ? NULL
                          : kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL) {
        return 2;
    }
    int32_t named = -1;
    kest_entry(rt, "seven", &named);
    int32_t first = -1;
    kest_entry_of(rt, "seven", 0, &first);
    KestValue answer[4];
    memset(answer, 0, sizeof answer);
    bool went = named >= 0 &&
                kest_call(rt, named, answer, sizeof answer / sizeof answer[0]);
    printf("entry %s, entry_of %s, answered %lld\n",
           named >= 0 ? "found" : "missing",
           first == named ? "the same" : "another",
           went ? (long long)answer[0].integer : -1LL);
    kest_runtime_free(rt);
    kest_build_free(build);
    return 0;
}
HOST
if ! $cc -O1 -Iinclude -o "$work"/farnamed "$work"/farnamed.c \
        $build_dir/libkest.a -lm 2>"$work"/why; then
    {
        echo "    a host asking for a function by name will not build:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    far_out=$(KEST_LIB=lib/ "$work"/farnamed "$work"/farnamed.kest 2>&1 \
                  </dev/null)
    case "$far_out" in
    "entry found, entry_of the same, answered 7") ;;
    *)
        echo "    a host could not find a function in a module named in 256 \
bytes: $(printf '%s' "$far_out" | tail -1)" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# A host handing a function value of another shape, naming a function whose
# name is 180 bytes long, to a body this backend wrote and then to the machine.
# Both said why in 160 bytes of their own, so the name was cut and what it
# takes and gives was left out; the words are said whole, and alike. And one
# as wide as the call that takes an array where it is handed a number, which
# both entered, reading the number as the array. And one that allocates,
# called from a body that promises nothing through a type that promises
# `no.alloc`, which both entered because only the body's promises were asked.
summed=$(printf 'summed%.0s' $(seq 30))
printf 'module valued\n\nfn apply(f: fn(i32) -> i32, n: i32) -> i32 {\n    return f(n)\n}\n\nfn once(n: i32) -> i32 {\n    return n\n}\n\nfn listed(xs: [i32]) -> i32 {\n    return xs[0]\n}\n\nfn %s(a: i32, b: i32) -> i32 {\n    return a + b\n}\n\nfn applyLean(f: fn(i32) -> i32 no.alloc, n: i32) -> i32 {\n    return f(n)\n}\n\nfn still(n: i32) -> i32 no.alloc {\n    return n\n}\n\nfn grows(n: i32) -> i32 {\n    let made: [i32] = array()\n    push(made, n)\n    return len(made) + n\n}\n\nfn main() -> i32 {\n    return %s(0, 0) + apply(once, 0) + listed([0]) + applyLean(still, 0) + grows(0) - 1\n}\n' \
    "$summed" "$summed" >"$work"/valued.kest
cat >"$work"/valued.c <<'HOST'
/* Calls `apply`, or the function the third argument names, with the function
   value the second names, once on the compiled bodies and once on the
   machine, and writes the line of each report that says K0657 or K0623. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "kest.h"

bool kest_natives_here(KestRuntime *runtime);

static void refused(const char *path, const char *summed, const char *through,
                    bool compiled) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    KestRuntime *rt = build == NULL || host == NULL
                          ? NULL
                          : kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL || (compiled && !kest_natives_here(rt))) {
        printf("no machine\n");
        return;
    }
    KestValue slots[4];
    memset(slots, 0, sizeof slots);
    int32_t summing = -1;
    kest_entry(rt, summed, &summing);
    slots[0].integer = summing;
    slots[1].integer = 5;
    int32_t apply = -1;
    kest_entry(rt, through, &apply);
    FILE *report = tmpfile();
    if (apply >= 0 && slots[0].integer >= 0 && report != NULL &&
        !kest_call(rt, apply, slots, 4)) {
        kest_report(rt, report, KEST_FORM_TEXT);
        rewind(report);
        char line[2048];
        while (fgets(line, sizeof line, report) != NULL) {
            if (strstr(line, "K0657") != NULL ||
                strstr(line, "K0623") != NULL) {
                printf("%s %s", compiled ? "compiled" : "machine", line);
            }
        }
    } else {
        printf("%s ran\n", compiled ? "compiled" : "machine");
    }
    if (report != NULL) {
        fclose(report);
    }
    kest_runtime_free(rt);
    kest_build_free(build);
}

int main(int argc, char **argv) {
    if (argc < 3) {
        return 2;
    }
    const char *through = argc > 3 ? argv[3] : "apply";
    refused(argv[1], argv[2], through, true);
    refused(argv[1], argv[2], through, false);
    return 0;
}
HOST
if ! $build_dir/kest emit --c "$work"/valued.kest >"$work"/valued-body.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/valued-body.o \
            "$work"/valued-body.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/valued "$work"/valued.c \
            "$work"/valued-body.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host handing a function value will not build against the \
C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    valued=$(KEST_LIB=lib/ "$work"/valued "$work"/valued.kest "$summed" 2>&1 \
                 </dev/null)
    compiled_line=$(printf '%s\n' "$valued" | sed -n 's/^compiled //p')
    machine_line=$(printf '%s\n' "$valued" | sed -n 's/^machine //p')
    case "$compiled_line" in
    *"$summed\` takes 2 and gives 1"*)
        if [ "$compiled_line" != "$machine_line" ]; then
            echo "    a function value of another shape was refused two ways: \
$(printf '%s' "$valued" | tr '\n' ' ')" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a function value of another shape with a long name said \
\`$(printf '%s' "$valued" | head -2 | tr '\n' ' ')\`" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
    listed=$(KEST_LIB=lib/ "$work"/valued "$work"/valued.kest listed 2>&1 \
                 </dev/null)
    compiled_line=$(printf '%s\n' "$listed" | sed -n 's/^compiled //p')
    machine_line=$(printf '%s\n' "$listed" | sed -n 's/^machine //p')
    case "$compiled_line" in
    *"listed\` takes and gives other things in them"*)
        if [ "$compiled_line" != "$machine_line" ]; then
            echo "    a function value of another type was refused two ways: \
$(printf '%s' "$listed" | tr '\n' ' ')" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a function value as wide as the call and of another type \
said \`$(printf '%s' "$listed" | head -2 | tr '\n' ' ')\`" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
    lean=$(KEST_LIB=lib/ "$work"/valued "$work"/valued.kest grows applyLean \
               2>&1 </dev/null)
    compiled_line=$(printf '%s\n' "$lean" | sed -n 's/^compiled //p')
    machine_line=$(printf '%s\n' "$lean" | sed -n 's/^machine //p')
    case "$compiled_line" in
    *"K0623"*"promising \`no.alloc\` and enters \`valued.grows\`"*)
        if [ "$compiled_line" != "$machine_line" ]; then
            echo "    a function value breaking its type's promise was refused \
two ways: $(printf '%s' "$lean" | tr '\n' ' ')" >>"$said"
            wrong=$((wrong + 1))
        fi
        ;;
    *)
        echo "    a function value breaking the promise of the type it was \
called as said \`$(printf '%s' "$lean" | head -2 | tr '\n' ' ')\`" >>"$said"
        wrong=$((wrong + 1))
        ;;
    esac
fi

# What is built again under the sanitisers, where the host's compiler has
# them: what this backend writes is C, and C's undefined arithmetic is a
# wrapped number in a build that does not look and a report in one that does.
# The count of an unsigned walk was one more than the top of `int64_t` in the
# generated C and answered right for as long as nothing looked.
sanitisers=""
printf 'int main(void) { return 0; }\n' >"$work"/probe.c
if $cc -fsanitize=undefined,address -fno-sanitize-recover=undefined \
        -o "$work"/probe "$work"/probe.c 2>/dev/null &&
        "$work"/probe 2>/dev/null; then
    sanitisers="-fsanitize=undefined,address -fno-sanitize-recover=undefined"
fi
# And the doors a store and a piece of text are asked through, handed a number
# no program has: a source program's places and counts are `i32`, so what hands
# over a wider one is C changed after it was written. Each copy has one number
# replaced, and the door has to refuse it or answer that nothing is there,
# rather than add it to a place, cut it to 32 bits or read by it. Under the
# sanitisers where there are some, because an addition that comes round answers
# as if nothing had happened.
ranged_said="no number wider than text or a store was refused in C"
cat >"$work"/ranged.kest <<'PROGRAM'
module ranged

fn main() -> i32 {
    let s: store<i32> = store(4)
    let _ = add(s, 7)
    let word = "hello"
    let n = i32(len(word))
    let cut = slice(word, n - 4, 2)
    let at = matches(word, n - 4, "el")
    if !at {
        return 3
    }
    let found = 9
    if let where = find(cut, "l") {
        found = where
    }
    if found != 1 {
        return 4
    }
    let total = 0
    for r in s {
        if let one = get(s, r) {
            total += one
        }
    }
    return if total == 7 -> 0 else -> 5
}
PROGRAM
ranged_lib=$build_dir/libkest.a
ranged_flags=""
if [ -n "$sanitisers" ] && [ -f $build_dir/libkest-checked.a ]; then
    ranged_lib=$build_dir/libkest-checked.a
    ranged_flags=$sanitisers
fi
# What `ranged.c` says and how it ends with the script `$2` run over it, held
# to ending as `$3` and to saying `$4`, or to saying nothing where that is
# empty.
ranged() {
    sed "$2" "$work"/ranged.c >"$work"/ranged-one.c
    if [ -n "$2" ] && cmp -s "$work"/ranged.c "$work"/ranged-one.c; then
        echo "    a door handed $1: the C written calls it another way" >>"$said"
        wrong=$((wrong + 1))
        return
    fi
    if ! $cc -O1 $ranged_flags -Iinclude -o "$work"/ranged-one \
            "$work"/ranged-one.c $ranged_lib -lm 2>"$work"/why; then
        {
            echo "    a door handed $1 will not build:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        return
    fi
    KEST_LIB=lib/ "$work"/ranged-one "$work"/ranged.kest >/dev/null \
        2>"$work"/ranged-one.err </dev/null
    ended=$?
    if [ "$ended" -ne "$3" ] ||
            { [ -n "$4" ] && ! grep -qF "$4" "$work"/ranged-one.err; } ||
            { [ -z "$4" ] && [ -s "$work"/ranged-one.err ]; }; then
        echo "    a door handed $1 ended $ended and said \`$(head -2 \
"$work"/ranged-one.err | tr '\n' ' ')\`" >>"$said"
        wrong=$((wrong + 1))
        return
    fi
    ranged_count=$((ranged_count + 1))
}
if ! $build_dir/kest emit --c "$work"/ranged.kest >"$work"/ranged.c \
        2>"$work"/why; then
    {
        echo "    a program asking text and a store will not be written as C:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    ranged_count=0
    ranged "what the program asks" "" 0 ""
    ranged "room for 4294967297" \
        's/kest_store_new(rt, \([^,]*\), [^,]*,/kest_store_new(rt, \1, INT64_C(4294967297),/' \
        1 "a store cannot have room for 4294967297"
    ranged "a count of INT64_MAX to cut" \
        '/kest_text_cut(rt,/{n;s/^ *[^,]*,/INT64_MAX,/;}' \
        1 "9223372036854775807 bytes from 1 is outside text of 5 bytes"
    ranged "a needle of INT64_MAX bytes to match" \
        '/kest_text_matches(rt,/{n;s/, [^,]*,/, INT64_MAX,/;}' 3 ""
    ranged "a needle of -1 bytes to find" \
        '/kest_text_find(rt,/{n;s/^ *[^,]*,/-1,/;}' 4 ""
    if [ "$ranged_count" -eq 5 ]; then
        ranged_said="4 numbers wider than text or a store refused in C or \
answered as nothing there"
    fi
fi
# And a sine taken at the deepest frame there is, by the function standing there
# and by one written into it that can stop. The machine answers the sine in one
# instruction with no frame, and C writes the sine where it is taken, so both
# answer at that frame and both refuse the call one past it. It is built against
# the sanitised library where there is one, whose arena keeps a poisoned gap
# after the frames. The note under a refusal, which says how the frames were
# sized, is worked out from each engine's own bodies and is not asked here.
deepest_said="no body holding a sine was run from the deepest frame in C"
deepest_depth=$(sed -n 's/^#define KEST_CALL_DEPTH \([0-9]*\).*/\1/p' \
                    include/kest.h)
deepest_lib=$build_dir/libkest.a
deepest_flags=""
if [ -n "$sanitisers" ] && [ -f $build_dir/libkest-checked.a ]; then
    deepest_lib=$build_dir/libkest-checked.a
    deepest_flags=$sanitisers
fi
deepest_same=0
for deepest_case in "1 wave(x, n)" "2 wave(x, n)" "1 math.sin(x) + 1.0" \
        "2 math.sin(x) + 1.0"; do
    deepest_short=${deepest_case%% *}
    deepest_last=${deepest_case#* }
    cat >"$work"/deepest.kest <<PROGRAM
module deepest

import std.math

fn wave(x: f64, n: i32) -> f64 {
    return math.sin(x) + f64(n + 1)
}

fn down(n: i32, x: f64) -> f64 {
    if n == 0 {
        return $deepest_last
    }
    return down(n - 1, x)
}

fn main() -> i32 {
    if down($((deepest_depth - deepest_short)), 0.5) > wave(0.5, -1) {
        return 0
    }
    return 1
}
PROGRAM
    # shellcheck disable=SC2086 # the sanitisers are several flags
    if ! $build_dir/kest emit --c "$work"/deepest.kest \
            >"$work"/deepest.c 2>"$work"/why ||
            ! $cc -O1 $deepest_flags -Iinclude -o "$work"/deepest \
                "$work"/deepest.c "$deepest_lib" -lm 2>>"$work"/why; then
        {
            echo "    a body holding a sine will not build against the C this \
wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    deepest_compiled=$(KEST_LIB=lib/ "$work"/deepest "$work"/deepest.kest \
                           2>&1 </dev/null
                       echo "ended $?")
    deepest_machine=$(KEST_LIB=lib/ $build_dir/kest run "$work"/deepest.kest \
                          2>&1 </dev/null
                      echo "ended $?")
    deepest_compiled=$(printf '%s\n' "$deepest_compiled" | grep -v ' = \|^ *|')
    deepest_machine=$(printf '%s\n' "$deepest_machine" | grep -v ' = \|^ *|')
    case "$deepest_short $deepest_machine" in
    "1 "*"K0602"* | "2 ended 0") ;;
    *)
        echo "    \`$deepest_last\` $deepest_short frames short of the deepest \
said \`$(printf '%s' "$deepest_machine" | head -2 | tr '\n' ' ')\` on the \
machine" >>"$said"
        wrong=$((wrong + 1))
        continue
        ;;
    esac
    if [ "$deepest_compiled" = "$deepest_machine" ]; then
        deepest_same=$((deepest_same + 1))
    else
        echo "    \`$deepest_last\` $deepest_short frames short of the deepest \
said otherwise in C than on the machine:" >>"$said"
        printf '%s\n' "$deepest_compiled" | head -6 | sed 's/^/        /' \
            >>"$said"
        wrong=$((wrong + 1))
    fi
done
if [ "$deepest_same" -eq 4 ]; then
    deepest_said="a sine answered at the deepest frame and refused past it, in \
C as on the machine"
fi

# And a body that cannot stop, called from the deepest frame there is and from
# the one before it. The C keeps no frame for such a call, because nothing in
# it can be refused, and still asks for the depth the machine gives a frame at:
# the last call is refused by both and the one before it answers in both. The
# body is wide enough that neither engine writes it into its caller.
leafless_said="no body that cannot stop was called from the deepest frame in C"
leafless_same=0
for leafless_short in 2 3; do
    cat >"$work"/leafless.kest <<PROGRAM
module leafless

fn mixed(a: u32, b: u32) -> u32 {
    let x = a ^ (b << 13)
    let y = b ^ (a >> 7)
    let z = (x & 0xffff) | (y << 16)
    let w = z ^ (z >> 11) ^ (x << 3) ^ (y >> 5)
    let v = w ^ (w << 9) ^ (z >> 2) ^ (x >> 17)
    let u = v ^ (v >> 6) ^ (w << 21) ^ (y << 1)
    return (u ^ (u >> 16)) | (v & 1) | (w & 2) | 4
}

fn down(n: i32, x: u32) -> u32 {
    if n == 0 {
        return mixed(x, 77)
    }
    return down(n - 1, x)
}

fn main() -> i32 {
    if down($((deepest_depth - leafless_short)), 5) > 0 {
        return 0
    }
    return 1
}
PROGRAM
    # shellcheck disable=SC2086 # the sanitisers are several flags
    if ! $build_dir/kest emit --c "$work"/leafless.kest \
            >"$work"/leafless.c 2>"$work"/why ||
            ! $cc -O1 $deepest_flags -Iinclude -o "$work"/leafless \
                "$work"/leafless.c "$deepest_lib" -lm 2>>"$work"/why; then
        {
            echo "    a body that cannot stop will not build against the C \
this wrote:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    if ! grep -q "^#define KS_[0-9]* 0\$" "$work"/leafless.c; then
        echo "    a body of shifts and masks was written as one that can \
stop, so no call without a frame was run" >>"$said"
        wrong=$((wrong + 1))
        continue
    fi
    leafless_compiled=$(KEST_LIB=lib/ "$work"/leafless \
                            "$work"/leafless.kest 2>&1 </dev/null
                        echo "ended $?")
    leafless_machine=$(KEST_LIB=lib/ $build_dir/kest run \
                           "$work"/leafless.kest 2>&1 </dev/null
                       echo "ended $?")
    # The note under a refusal is each engine's own reckoning of its bodies.
    leafless_compiled=$(printf '%s\n' "$leafless_compiled" | grep -v ' = \|^ *|')
    leafless_machine=$(printf '%s\n' "$leafless_machine" | grep -v ' = \|^ *|')
    case "$leafless_short $leafless_machine" in
    "2 "*"K0602"* | "3 ended 0") ;;
    *)
        echo "    a body called $leafless_short frames short of the deepest \
said \`$(printf '%s' "$leafless_machine" | head -2 | tr '\n' ' ')\` on the \
machine" >>"$said"
        wrong=$((wrong + 1))
        continue
        ;;
    esac
    if [ "$leafless_compiled" = "$leafless_machine" ]; then
        leafless_same=$((leafless_same + 1))
    else
        echo "    a body that cannot stop, called $leafless_short frames \
short of the deepest, said otherwise in C than on the machine:" >>"$said"
        printf '%s\n' "$leafless_compiled" | head -6 | sed 's/^/        /' \
            >>"$said"
        wrong=$((wrong + 1))
    fi
done
if [ "$leafless_same" -eq 2 ]; then
    leafless_said="a body that cannot stop refused past the deepest frame and \
answered at it, in C as on the machine"
fi

# Four of them are programs that stop while they are running, and both halves
# have to stop: a backend that wrote a division by nought as one the host's machine
# traps on, or as one it quietly answers, would be a program that means
# something else. Counted rather than assumed, because a program that stops is
# one whose answer is the same either way for the wrong reason.
for stopping in stopped shifted outside deep crossed runoff shrunk taken handed shorter swapped popped cleared throughvalue below onepast; do
    stops=$($build_dir/kest run "$work"/programs/$stopping.kest 2>/dev/null </dev/null
            echo $?)
    if [ "$stops" -eq 0 ]; then
        echo "    $stopping.kest is written to stop while it runs and does \
not stop" >>"$said"
        wrong=$((wrong + 1))
    fi
done

# And the program whose calls stand in both frames there are past what calls may
# nest, beside the library that checks itself: a frame more would be written into
# what follows them, and the program answers right all the same.
if [ -f $build_dir/libkest-checked.a ] && [ -n "$sanitisers" ]; then
    # shellcheck disable=SC2086
    if ! $build_dir/kest emit --c test/regress/wide-calls.kest \
            >"$work"/wide-calls.c 2>"$work"/why ||
            ! $cc -O0 -g $sanitisers -Iinclude -o "$work"/wide-calls \
                "$work"/wide-calls.c $build_dir/libkest-checked.a -lm \
                2>>"$work"/why ||
            ! KEST_LIB=lib/ "$work"/wide-calls test/regress/wide-calls.kest \
                >>"$work"/why 2>&1 </dev/null; then
        echo "    wide-calls.kest did not run beside the library that checks \
itself:" >>"$said"
        grep . "$work"/why | head -5 | sed 's/^/        /' >>"$said"
        wrong=$((wrong + 1))
    fi
fi

# And a host this writes, starting a program that asks for a door it does not
# provide, with every allocation refused in turn. A machine that cannot start
# hands what it said to the build and gives its own memory back, and a sentence
# whose copy was refused was handed over as it stood: a pointer into the memory
# just given back, which the report then printed. Built against the library
# that checks itself, where a refusal can be aimed, when the build made one.
refused_walked=0
if [ -f $build_dir/libkest-checked.a ] && [ -n "$sanitisers" ]; then
    mkdir -p "$work"/unbound
    cat >"$work"/unbound/unbound.kest <<'KEST'
module unbound

extern fn Lamp.glow(level: i32)

fn main() -> i32 {
    Lamp.glow(3)
    return 0
}
KEST
    # shellcheck disable=SC2086
    if ! $build_dir/kest emit --c "$work"/unbound/unbound.kest \
            >"$work"/unbound/unbound.c 2>"$work"/why ||
            ! $cc -O0 -g $sanitisers -Iinclude -o "$work"/unbound/host \
                "$work"/unbound/unbound.c $build_dir/libkest-checked.a -lm \
                2>>"$work"/why; then
        echo "    the host for a program with a door it does not provide was \
not built:" >>"$said"
        sed 's/^/        /' "$work"/why | head -5 >>"$said"
        wrong=$((wrong + 1))
    else
        unbound_whole=$(KEST_LIB=lib/ "$work"/unbound/host \
                            "$work"/unbound/unbound.kest 2>&1 </dev/null)
        case "$unbound_whole" in
        *K0606*) ;;
        *)
            echo "    a host without the door its program asks for did not \
say so: $unbound_whole" >>"$said"
            wrong=$((wrong + 1))
            ;;
        esac
        # Walked until three in a row change nothing, which is past the
        # last allocation the run takes: one refusal that changes nothing on
        # its own is a refusal quietly done without, not the end.
        at_one=1
        alike_after=0
        while [ $alike_after -lt 3 ] && [ $at_one -le 100000 ]; do
            unbound_said=$(KEST_LIB=lib/ KEST_REFUSE_AT=$at_one \
                               "$work"/unbound/host \
                               "$work"/unbound/unbound.kest 2>&1 </dev/null)
            unbound_was=$?
            if [ "$unbound_said" = "$unbound_whole" ]; then
                alike_after=$((alike_after + 1))
                at_one=$((at_one + 1))
                continue
            fi
            alike_after=0
            refused_walked=$((refused_walked + 1))
            others=$(printf '%s' "$unbound_said" |
                         grep -o 'K[0-9][0-9][0-9][0-9]' |
                         grep -v -e K0606 -e K0639 -e K0705 | sort -u |
                         tr '\n' ' ')
            case "$unbound_said" in
            *Sanitizer*|*"runtime error"*)
                echo "    the host for a program with a door it does not \
provide died with allocation $at_one refused:" >>"$said"
                printf '%s\n' "$unbound_said" |
                    grep 'runtime error\|ERROR: AddressSanitizer' | head -2 |
                    sed 's/^/        /' >>"$said"
                wrong=$((wrong + 1))
                break
                ;;
            esac
            if [ "$unbound_was" -eq 0 ] || [ -n "$others" ]; then
                echo "    the host for a program with a door it does not \
provide came back $unbound_was with allocation $at_one refused, saying \
${others:-nothing}" >>"$said"
                wrong=$((wrong + 1))
                break
            fi
            at_one=$((at_one + 1))
        done
        if [ "$refused_walked" -eq 0 ]; then
            echo "    no allocation of the host for a program with a door it \
does not provide could be refused" >>"$said"
            wrong=$((wrong + 1))
        fi
    fi
fi

# A file bound to a machine it was not written for, refused when it binds rather
# than run. What it reads of the machine's memory is the build's and not the
# ABI's, how they are written is the release's, what they answer is the
# profile's, and where they stop is a place in the program's text: each of the
# four can move with every name where it was.
cat >"$work"/shaped.kest <<'PROGRAM'
module shaped

fn main() -> i32 {
    return 0
}
PROGRAM
shaped_said="no file written for other shapes was bound"
if ! $build_dir/kest emit --c "$work"/shaped.kest >"$work"/shaped.c \
        2>"$work"/why; then
    echo "    a program of one body could not be written as C" >>"$said"
    wrong=$((wrong + 1))
else
    # The shapes, the version and the profile as no build has them, and then
    # the file as it was written beside the same program under a comment.
    shaped_said="a file written for other shapes, by another \`kest\`, for \
another profile or from another text refused when it binds"
    for other in 's/\(kest_native_from(rt, \)[0-9]*u,/\19999u,/' \
            's/\(kest_native_from(rt, [0-9]*u, "\)/\19/' \
            's/\(kest_native_from(rt, [0-9]*u, "[^"]*", \)[0-9]*u,/\19999u,/' \
            text; do
        cp "$work"/shaped.c "$work"/reshaped.c
        if [ "$other" = text ]; then
            { echo "// Said first."; cat "$work"/shaped.kest; } \
                >"$work"/moved.kest
            mv "$work"/moved.kest "$work"/shaped.kest
        else
            sed "$other" "$work"/shaped.c >"$work"/reshaped.c
        fi
        if ! $cc -O1 -Iinclude -o "$work"/reshaped "$work"/reshaped.c \
                $build_dir/libkest.a -lm 2>"$work"/why; then
            echo "    a file written for another build would not compile:" \
                >>"$said"
            sed 's/^/        /' "$work"/why | head -5 >>"$said"
            wrong=$((wrong + 1))
            continue
        fi
        reshaped=$(cd "$work" && KEST_LIB="$here"/lib/ "$work"/reshaped \
                       "$work"/shaped.kest 2>&1 </dev/null)
        reshaped_was=$?
        case "$reshaped_was $reshaped" in
        "1 error[K0673]"*) ;;
        *)
            echo "    a file written for another build ($other) answered \
$reshaped_was, saying: ${reshaped:-nothing}" >>"$said"
            wrong=$((wrong + 1))
            ;;
        esac
    done
fi

# And room made in a store before it is filled, in both engines: a store filled
# up to the room made for it takes nothing more from the heap, which the host
# reads off its own telemetry from inside the run. The same store filled with
# no room made first has to take something, or the count says nothing. A
# `room` that made no room would still answer every length right, because
# `add` grows the store anyway; this is what tells the two apart.
reserved_said="no room made in a store was held to before it was filled"
cat >"$work"/roomy.kest <<'PROGRAM'
module roomy

extern fn Host.allocations() -> i64

struct Dot {
    x: i32
    y: i32
}

fn filling(world: store<Dot>, many: i32) -> i64 {
    let before = Host.allocations()
    let i = 0
    while i < many {
        add(world, Dot(i, i * 2))
        i += 1
    }
    if len(world) != many {
        return -1
    }
    return Host.allocations() - before
}

fn reserved(many: i32) -> i64 {
    let world: store<Dot> = store(2)
    room(world, many)
    return filling(world, many)
}

fn unreserved(many: i32) -> i64 {
    let world: store<Dot> = store(2)
    return filling(world, many)
}
PROGRAM
cat >"$work"/roomy.c <<'HOST'
#include "kest.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

bool kest_natives_here(KestRuntime *runtime);

static void allocations(KestValue *frame, KestRuntime *runtime,
                        void *context) {
    (void)context;
    KestTelemetry did = {.size = sizeof(KestTelemetry)};
    if (!kest_telemetry(runtime, &did)) {
        kest_native_failed(runtime, "no telemetry");
        return;
    }
    frame[0].integer = (int64_t)did.allocations;
}

// What `entry` answers for thirty, with the C bound or without it, or -2 when
// it did not run.
static long long took(const char *path, bool compiled, const char *entry) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    if (build == NULL || host == NULL ||
        !kest_host_bind(host, "Host.allocations", allocations, NULL) ||
        !kest_host_open(host, "Host.allocations")) {
        fprintf(stderr, "no program or no host\n");
        kest_host_free(host);
        kest_build_free(build);
        return -2;
    }
    KestRuntime *rt = kest_start(build, host, NULL);
    kest_host_free(host);
    if (rt == NULL || (compiled && !kest_natives_here(rt))) {
        fprintf(stderr, "no machine\n");
        kest_runtime_free(rt);
        kest_build_free(build);
        return -2;
    }
    int32_t which = -1;
    kest_entry(rt, entry, &which);
    KestValue slots[8];
    memset(slots, 0, sizeof slots);
    slots[0].integer = 30;
    long long answer = -2;
    if (which >= 0 && kest_call(rt, which, slots, 8)) {
        answer = (long long)slots[0].integer;
    } else {
        kest_report(rt, stderr, KEST_FORM_TEXT);
    }
    kest_runtime_free(rt);
    kest_build_free(build);
    return answer;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: roomy <program>\n");
        return 2;
    }
    long long compiled = took(argv[1], true, "roomy.reserved");
    long long machine = took(argv[1], false, "roomy.reserved");
    long long compiled_grew = took(argv[1], true, "roomy.unreserved");
    long long machine_grew = took(argv[1], false, "roomy.unreserved");
    printf("reserved compiled %lld machine %lld, unreserved compiled %lld "
           "machine %lld\n",
           compiled, machine, compiled_grew, machine_grew);
    return compiled == 0 && machine == 0 && compiled_grew > 0 &&
                   machine_grew > 0
               ? 0
               : 1;
}
HOST
if ! $build_dir/kest emit --c "$work"/roomy.kest >"$work"/roomy-body.c 2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/roomy-body.o \
            "$work"/roomy-body.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/roomy "$work"/roomy.c \
            "$work"/roomy-body.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host filling a store it made room in will not build \
against the C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    roomy=$(KEST_LIB=lib/ "$work"/roomy "$work"/roomy.kest 2>&1 </dev/null)
    if [ $? -ne 0 ]; then
        echo "    a store filled up to the room made for it: \
$(printf '%s' "$roomy" | tr '\n' ' ')" >>"$said"
        wrong=$((wrong + 1))
    else
        reserved_said="a store filled up to the room made for it taking \
nothing more from the heap in both engines, and growing without it"
    fi
fi

# And a budget, which a body in C spends none of, for the doors it shares with
# the machine as well: taking out of the front of a long array, a walk past a
# long row of empty places, and small things made in a heap that is full. The
# machine is stopped in each of them by the same budget.
unspent_said="no compiled body was started under a budget"
cat >"$work"/unspent.kest <<'PROGRAM'
module unspent

fn shifted(many: i32) -> i32 {
    let held: [i32] = array(100000, 1)
    let n = 0
    for i in 0..many {
        n += remove(held, 0)
    }
    return n
}

fn passed(many: i32) -> i32 {
    let held: store<i32> = store()
    for i in 0..40000 {
        add(held, i)
    }
    let last = add(held, 1)
    for r in held {
        if r != last && !remove(held, r) {
            return -1
        }
    }
    let n = 0
    for i in 0..many * 20 {
        for r in held {
            n += 1
        }
    }
    return n / 20
}

fn crowded(many: i32) -> i32 {
    let held: [u8] = array(4000000, u8(1))
    let n = 0
    for i in 0..many * 100 {
        let made: [i32] = array(16, i)
        n += len(made) / 16
    }
    return n / 100 + i32(held[7]) - 1
}
PROGRAM
cat >"$work"/unspent.c <<'HOST'
#include "kest.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

bool kest_natives_here(KestRuntime *runtime);

// What `entry` answers for a thousand under a budget, with the C bound or
// without it, or -2 when it did not run to its end.
static long long under(const char *path, bool compiled, const char *entry,
                       FILE *said) {
    KestBuild *build = kest_build(path, KEST_BUILD_OPTIONS(.library = getenv("KEST_LIB"), .errors = stderr));
    KestHost *host = kest_host_new();
    const KestLimits limits = {.size = sizeof limits,
                               .heap_bytes = 4200000,
                               .fuel = 300000};
    KestRuntime *rt = build == NULL || host == NULL ? NULL
                          : kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
    kest_host_free(host);
    long long answer = -2;
    int32_t which = -1;
    if (rt != NULL && (!compiled || kest_natives_here(rt)) &&
        kest_entry(rt, entry, &which)) {
        KestValue slots[8];
        memset(slots, 0, sizeof slots);
        slots[0].integer = 1000;
        if (kest_call(rt, which, slots, 8)) {
            answer = (long long)slots[0].integer;
        } else {
            kest_report(rt, said, KEST_FORM_TEXT);
        }
    }
    kest_runtime_free(rt);
    kest_build_free(build);
    return answer;
}

int main(int argc, char **argv) {
    static const char *const entries[] = {"unspent.shifted", "unspent.passed",
                                          "unspent.crowded"};
    int wrong = argc < 2;
    for (int i = 0; argc > 1 && i < 3; i++) {
        long long compiled = under(argv[1], true, entries[i], stderr);
        FILE *said = tmpfile();
        long long machine = said == NULL ? 0 : under(argv[1], false, entries[i], said);
        char line[256] = "";
        if (said != NULL) {
            rewind(said);
            if (fgets(line, sizeof line, said) == NULL) {
                line[0] = 0;
            }
            fclose(said);
        }
        if (compiled != 1000 || machine != -2 ||
            strstr(line, "K0659") == NULL) {
            printf("%s compiled %lld machine %lld %s\n", entries[i], compiled,
                   machine, line);
            wrong = 1;
        }
    }
    return wrong;
}
HOST
if ! $build_dir/kest emit --c "$work"/unspent.kest >"$work"/unspent-body.c \
            2>"$work"/why ||
        ! $cc -O1 -Iinclude -DKEST_NO_MAIN -c -o "$work"/unspent-body.o \
            "$work"/unspent-body.c 2>>"$work"/why ||
        ! $cc -O1 -Iinclude -o "$work"/unspent "$work"/unspent.c \
            "$work"/unspent-body.o $build_dir/libkest.a -lm 2>>"$work"/why; then
    {
        echo "    a host with a budget will not build against the C this wrote:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    unspent=$(KEST_LIB=lib/ "$work"/unspent "$work"/unspent.kest 2>&1 </dev/null)
    if [ $? -ne 0 ]; then
        echo "    a budget and what a compiled body does in doors: \
$(printf '%s' "$unspent" | tr '\n' ' ')" >>"$said"
        wrong=$((wrong + 1))
    else
        unspent_said="a budget that stops the machine spent by no compiled \
body"
    fi
fi

# And what a program is not made to carry: a body its `main` cannot get to is
# for a host that asks for it by name, and left out of a build with that
# `main`. One that is only ever called through a value is not one of those, nor
# one that such a body calls. `far` is the machine's to run, for the infinity it
# holds: what is written to hand it a call is there for `alone`, which is left
# out, and the compiler warns of a function nobody uses.
cat >"$work"/lonely.kest <<'PROGRAM'
module lonely

const FAR: [f64; 2] = [1.0 / 0.0, 2.0]

fn far(n: i32) -> i32 {
    return if FAR[n % 2] > 9.0 -> 1 else -> 0
}

fn alone(n: i32) -> i32 {
    let total = far(n)
    for i in 0..n {
        total += i * 3
    }
    return total
}

fn under(n: i32) -> i32 {
    let total = n
    while total > 9 {
        total -= 7
    }
    return total
}

fn valued(n: i32) -> i32 {
    return under(n) + under(n + 1)
}

fn plain(n: i32) -> i32 {
    return n
}

fn main() -> i32 {
    let f = if len("ab") == 2 -> valued else -> plain
    let g = if len("ab") == 2 -> plain else -> far
    return if f(20) + g(1) == 14 -> 0 else -> 1
}
PROGRAM
$build_dir/kest emit --c "$work"/lonely.kest >"$work"/lonely.c 2>/dev/null
# And a program that takes a cosine and no sine has the one alone, with nothing
# for a compiler to warn of, and the other way round.
for angle in cos sin; do
    {
        printf 'module %sonly\n\nimport std.math\n\nfn main() -> i32 {\n' $angle
        printf '    let at = f64(len("ab"))\n'
        printf '    return if math.%s(at) < 2.0 -> 0 else -> 1\n}\n' $angle
    } >"$work"/${angle}only.kest
    $build_dir/kest emit --c "$work"/${angle}only.kest \
        >"$work"/${angle}only.c 2>/dev/null
    alone=$($cc -E -Iinclude "$work"/${angle}only.c 2>/dev/null |
            grep -c '^static inline double \(co\)*sine_of(')
    if [ "$alone" -ne 1 ] ||
            ! $cc -O1 -Wall -Wextra -Werror -Iinclude -o "$work"/angle \
                "$work"/${angle}only.c $build_dir/libkest.a -lm \
                2>"$work"/why ||
            ! KEST_LIB=lib/ "$work"/angle "$work"/${angle}only.kest; then
        {
            echo "    a program that takes \`$angle\` alone has $alone of the two:"
            sed 's/^/        /' "$work"/why | head -5
        } >>"$said"
        wrong=$((wrong + 1))
    fi
done
lonely_said="a body \`main\` cannot get to left to a host that asks for it"
for asked in "main:alone:0" "host:alone:1" "main:valued:1" "main:under:1" \
             "host:under:1"; do
    for_whom=${asked%%:*}
    holds=${asked##*:}
    name=${asked#*:}
    name=${name%:*}
    flag=""
    [ "$for_whom" = host ] && flag=-DKEST_NO_MAIN
    # shellcheck disable=SC2086
    found=$($cc -E $flag -Iinclude "$work"/lonely.c 2>/dev/null |
            grep -c "kest_native_at(rt, .*\"lonely.$name[#\"]")
    if [ "$found" -ne "$holds" ]; then
        echo "    the C for a $for_whom has \`$name\` $found time(s) and not \
$holds" >>"$said"
        wrong=$((wrong + 1))
    fi
done
if ! $cc -O1 -Wall -Wextra -Werror -Iinclude -o "$work"/lonely \
        "$work"/lonely.c $build_dir/libkest.a -lm 2>"$work"/why ||
        ! KEST_LIB=lib/ "$work"/lonely "$work"/lonely.kest 2>>"$work"/why; then
    {
        echo "    a program without what its \`main\` cannot get to:"
        sed 's/^/        /' "$work"/why | head -5
    } >>"$said"
    wrong=$((wrong + 1))
else
    has=$($cc -E -Iinclude "$work"/lonely.c 2>/dev/null |
          grep -c 'kest_native_at(rt, .*"lonely')
    told=$(KEST_LIB=lib/ KEST_NATIVES=1 "$work"/lonely "$work"/lonely.kest \
               2>&1 >/dev/null | sed -n 's/^natives: \([0-9]*\) written.*/\1/p')
    if [ "$has" != "$told" ]; then
        echo "    a program with $has bodies in C says it has ${told:-none}" \
            >>"$said"
        wrong=$((wrong + 1))
    fi
fi

if [ "$wrong" -ne 0 ]; then
    echo "$wrong thing(s) wrong with the C this backend wrote"
    cat "$said"
    exit 1
fi
echo "$both program(s) written here run both ways for the same answer and the \
same words, $fused_said, \
refused where a flag no file can see changes arithmetic, \
$modes_said, $inside_said, $stopped_said, $tag_said, $unmade_said, $handing_said, \
$runpast_said, \
$storeref_said, $ranged_said, \
$runsof_said, $broken_said, \
$deepest_said, $leafless_said, $reserved_said, $unspent_said, \
$lonely_said, \
$refused_walked allocation(s) of a host without its door refused in turn, \
and $shaped_said"
