# The standard library

Every module is Kest source under `lib/std`, compiled with the program each time, so there is no library version to mismatch. `kest doc lib/std/<module>.kest` prints every declaration of a module with its comment, and the reference on the documentation site is generated the same way. Each function is called through its module (`text.trim(line)`) or on a value (`line.trim()`, see [Functions](functions.md#xfa)).

Importing a module compiles all of it and asks the host for every door it declares, whichever functions the program calls. An import nothing writes through is a warning (`K0511`).

## Modules

| Module | What it holds |
| --- | --- |
| `std.io` | `print` (text and a line end) and `write` (text alone), through the host door `Io.write` |
| `std.math` | `min`, `max`, `abs`, `clamp`, `sign`, `lerp`, `isNumber`, `sqrt`, `floor`, `ceil`, `round`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `atan2`, `pow`, `exp`, `log`, `log2`, `log10`, `hypot`, `wrap`, `smoothstep`, and the constants `PI` and `TAU` |
| `std.vec` | `dot`, `length`, `lengthSquared`, `distance`, `distanceSquared`, `direction`, `lerp`, `perpendicular`, `cross` for `vec2`, `vec3` and `vec4` |
| `std.turn` | `Turn`, a rotation as a unit quaternion: `NONE`, `about`, `euler`, `facing`, `ofAxes`, `then`, `settled`, `turned` |
| `std.place` | `Place`, a position in `f64`: `moved`, `between`, `apart`, `distance`; and `Frame`, a place with a turn: `within` |
| `std.text` | reading and writing numbers, searching, trimming, splitting, joining, case, characters; see [Text](text.md#stdtext) |
| `std.table` | `Table<K, V>`, a hash table: `empty`, `set`, `get`, `orElse`, `has`, `remove`, `count`, `keyAt`, `valueAt`, `keysOf`, `fit`, `refill`, `compact` |
| `std.sort` | `by`, `byWith`, `ascending`, `descending` |
| `std.random` | `Source`, a seeded generator: `from`, `next`, `number`, `below`, `between`, `fraction`, `chance`, `one`, `shuffle`; and `drawn`, from two numbers alone |
| `std.hash` | `start` and `join`, to fold several hashes into one |
| `std.wrapping` | `add`, `sub`, `mul`, `neg`, `div`, `shl` and `shr` that wrap at their width, and `toI8` to `toU64`, conversions that keep the low bits |
| `std.bytes` | numbers, truths and text written into and read out of `[u8]`, for saves and records |
| `std.os` | `read`, `write` and `exists` for files, `argCount`, `arg` and `args`, `now` and `millisBetween`, all through host doors |
| `std.decimal` | the `f32` nearest to a spelling, which `text.real` asks where one multiplication does not settle it |
| `std.fdlibm` | the algorithms `std.math` computes sines, cosines, arctangents, powers, exponentials, logarithms and lengths with |

Most functions promise `no.alloc no.host deterministic` where they can; `kest check lib/std/<module>.kest` prints each signature with its promises.

## Notes by module

**`std.math`.** Every function comes in both widths a program works in (`f32` and `f64`, `i32` and `i64`). `asin` and `acos` answer `none` outside -1 to 1. `sqrt` of a negative and `0.0 / 0.0` give `nan`, and a value too large to hold gives an infinity; `math.isNumber(x)` is the test for a value a program can go on with, since `nan` is not equal to itself. `abs` of the smallest `i32` does not fit an `i32`, and stops the program as negating it does. `log`, `log2` and `log10` of nought are an infinity below nought, and of a number below nought `nan`. `wrap(value, around)` answers from nought up to `around` and never `around` itself, where `%` keeps the sign of `value`; `around` is above nought, and the answer is exact however large `value` is. `smoothstep(from, to, value)` runs from 0 to 1, or back again when `from` is the larger, steps from 0 to 1 at `from` when the two are equal, and answers `nan` for a `nan`. All of it is Kest and asks nothing of a host, which is what makes it [deterministic](determinism.md) and lets a `no.host` function call it.

**`std.vec`.** `length`, `distance` and `direction` scale by the largest component before squaring, so they work for any vector whose answer fits an `f32`. `lengthSquared`, `distanceSquared` and `dot` are plain arithmetic and overflow where the squares do; they are for comparing. `direction` answers `none` for a zero vector.

**`std.turn`.** Right-handed, in radians, with `y` up and `-z` ahead. `euler(yaw, pitch, roll)` turns about `y`, then the turned `x`, then the turned `z`; one angle and two noughts is a turn about that axis. `a.then(b)` is `a` and after it `b`, so what a turning thing holds is `held.then(holder)`. `facing(forward, up)` answers `none` where the two are along one line or within a thousandth of a radian of it, where which way the head goes would be rounding: a camera that can look straight up needs another way to tell its head. `about` answers `none` for an axis of no length. `ofAxes(x, y, z)` takes three axes of length one, square to each other and right-handed, and does not check: any other three give what is no turn.

A `Turn` is of length one, and `turned` counts on it. Every `then` rounds, so one carried on from tick to tick drifts, by three thousandths in an hour at sixty a second in one that was measured, and what it turns shrinks or leans by up to four times as much. Carry it on as `t = t.then(step).settled()`, which makes it one again. Four numbers that are no turn (all nought, or one of them infinite or not a number) settle to `NONE`.

**`std.place`.** An `f32` a thousand kilometers from the origin moves in steps of six centimeters, so a wide world keeps where things are in `f64` and everything near them in `vec3`. `a.apart(b)` is the offset from `a` to `b`, taken away in `f64` and then made an `f32`. A `Frame` is what other things are fixed to, and `frame.within(offset)` is where one of them stands:

```kest
import std.io
import std.place
import std.turn

fn main() -> i32 {
    let carriage = place.Frame(place.Place(4000000.0, 120.0, 0.0), turn.euler(1.5707964, 0.0, 0.0))
    let lamp = carriage.within(vec3(0.0, 2.0, -9.0))
    io.print("{lamp.x} {lamp.y}")
    return 0
}
```

**`std.table`.** Keys are anything that compares, structs included. `get` answers `V?`; `orElse(t, k, fallback)` is the lookup with a fallback. Pairs are walked by place, `keyAt(t, at)` and `valueAt(t, at)` for `at` below `count(t)`, without copying. `set` may grow, so a `no.alloc` frame uses `fit`, which writes only where the key already is, after `refill` made room before the frame. A table keeps the room it has held; `t = table.compact(t)` gives it back. A key that is not equal to itself (a `nan`, or a struct holding one) is not stored.

```kest
module stock

import std.io
import std.sort
import std.table

struct Item {
    name: text
    price: i32
}

fn cheaper(a: Item, b: Item) -> bool no.alloc no.host {
    return a.price < b.price
}

fn main() -> i32 {
    let counts: table.Table<text, i32> = table.empty()
    counts.set("apple", 3)
    counts.set("apple", counts.orElse("apple", 0) + 2)
    let items = [Item("rope", 5), Item("lamp", 2), Item("map", 9)]
    sort.by(items, cheaper)
    let prices = [4, 1, 3]
    sort.by(prices, sort.descending)
    io.print("{counts.orElse("apple", 0)} {counts.has("plum")} {items[0].name} {prices[0]}")
    return 0
}
```

```text
5 false lamp 4
```

**`std.sort`.** Sorts in place, allocating nothing, by a function that promises `no.alloc no.host`. `ascending` and `descending` are the usual orders for anything that `orders`; `byWith(xs, context, before)` passes something to the order. A struct has no order of its own, so a sort of structs is always told one.

**`std.random`.** A `Source` is a value the program carries: `source = random.next(source)` before each number. Nothing is global and nothing asks the host, so one seed gives one run on every machine. `shuffle` rearranges an array in place and answers the source it left off at; `one` picks an element or answers `none` for an empty array. `drawn(seed, salt)` carries nothing: it is a number from nought to one that the two always give, for what has to look the same however often and in whatever order it is asked, a tree by its place or a wagon by its number.

```kest
module dice

import std.io
import std.random

fn main() -> i32 {
    let source = random.from(42)
    let total = 0
    for i in 0..3 {
        source = random.next(source)
        total += random.below(source, 6) + 1
    }
    io.print("{total}")
    return 0
}
```

**`std.hash`.** `hash(x)` covers a whole value. To hash some fields of a struct, fold them: `hash.join(hash.join(hash.start, hash(item.id)), hash(item.price))`. Folding with `std.hash` makes two programs that fold the same fields agree.

**`std.wrapping`.** What the operators do when a program means the answer to wrap: a hash, a generator, a checksum, or reading a number's bits. Each answer is the true one cut to the width in two's complement, which is what C's unsigned arithmetic gives, and every function comes for each of the eight whole-number types and keeps every promise. A conversion takes an `i64`, a `u64` or an `i32`; a narrower number widens into one of those without losing anything, so `wrapping.toU8(i64(x))` cuts any whole number to a byte, and `wrapping.toU64(i64(-1))` is 18446744073709551615. `shl` and `shr` take the count less as many widths as it takes to be below one.

```kest
module checksum

import std.io
import std.wrapping

fn main() -> i32 {
    let sum: u32 = 4294967295
    sum = wrapping.add(sum, 2)
    let byte = wrapping.toU8(i64(300))
    let least: i32 = -2147483647 - 1
    io.print("{sum} {byte} {wrapping.neg(least)} {wrapping.mul(least, -1)}")
    return 0
}
```

```text
1 44 -2147483648 -2147483648
```

**`std.bytes`.** Writes numbers low byte first at their own width, floats as their bits, and text with its length, so what is written reads back as exactly itself. A `Reader` reads in order; reading past the end answers zero and marks the reader `short`, so a load reads everything and checks once at the end.

**`std.os`.** Every function is a door the host binds, so a program that imports it runs only under a host that provides files, arguments and a clock; the command line does, and passes the words after `--` as the arguments. `read` answers `none` for a file that is missing, and empty text for an empty file; a zero byte in a file is read like any other, since text carries its length. A file the heap has no room to hold as text is not `none`: the command line refuses the call with `K0662`, as a host does when a door cannot do what it was asked. So is a file, or a standard input read with `Io.read`, of more than 2,147,483,647 bytes, the most a door of the command line or of the host `emit --c` writes reads into one piece of text. `now` is microseconds from an unspecified start; the command line uses a monotonic clock where the platform has one.
