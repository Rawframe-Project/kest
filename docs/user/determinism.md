# Determinism

A replay, a rollback or a lockstep game between two machines needs the same program to compute the same world everywhere. Kest writes that promise down as a versioned profile, `kest-det 14`, and a function promises to keep it with `deterministic`.

The number moves when a release answers a deterministic program differently, and a replay or a save written under the old one may then not come out the same. A `kest.project` names the profile it was written under, and `kest doctor` says when that is not the one this `kest` keeps. Change the line once the replays and saves were looked at.

## Three questions

- **Does the same source mean the same thing?** Yes. Every rule below is the language's, not the C compiler's.
- **Does the same program on one machine do the same thing twice?** Yes. Nothing reads a clock, an address or the environment unless the program asks a host door, and nothing about a run is seeded from outside.
- **Is a run bitwise identical on two platforms?** Yes, for everything in the profile, including `sin`, `cos`, `pow` and `atan2`. CI runs every example on Linux x86-64, Linux arm64, macOS arm64 and Windows x86-64 and fails if any of them prints a different byte.

## The profile

**What a target must be.** Two's complement integers of 8, 16, 32 and 64 bits; IEEE 754 binary32 and binary64 in the default rounding mode (round to nearest, ties to even); 8-bit bytes.

**The mode of the host's thread.** A processor can be told to round another way, to turn numbers below the smallest normal one into nought, or to trap; audio and ray casting libraries do it for speed. On x86-64 and arm64 it does not reach a program: a build and a call work in the profile's mode and give the host's back as they return. A host function runs in the host's own mode, and what it makes of the mode is the host's from then on. One declared `deterministic` runs in the profile's, because what it works out is part of the answer; a trap the host switched on is off there. A clock given to `kest_clock` and a function given to `kest_collected` run in the profile's mode too, and have to leave it as they find it. On any other processor, 32-bit x86 among them, nothing is promised of a thread whose mode was changed: the host keeps it in the one a process starts in.

**Where state comes from.** Every allocation starts as zeros, and no value a program can read comes from an address, a clock or the order files were read in. A reference is the one value that holds something from outside the program (which handout of the process it was), and a program cannot read that: a reference has no text and no number, and it hashes by its place.

**Whole numbers.** A number that leaves its width stops the program at the same operation everywhere; `std.wrapping` wraps at every width, and its narrowing keeps the low bits. Widening a signed number carries its sign. Division truncates toward zero and the remainder takes the left side's sign. Division by zero is a fault, never a value.

**Sets of flags.** A set holds the bits it has names for and no others. `~` flips those bits, and a set made from a number, `State(bits)`, keeps those of its bits and drops the rest, so a set always writes itself as the set it equals.

**Floats.** `f32` arithmetic rounds to `f32` at every step, and a multiply followed by an add is always two roundings: nothing is ever fused into one. Subnormals behave as IEEE 754 says. The two zeros compare equal and hash alike. Every value that is not a number has one set of bits (`0x7FC00000` for `f32`, `0x7FF8000000000000` for `f64`) as far as `bits` and `hash` can see, because processors disagree about the sign of `inf - inf`.

**Whole numbers to floats.** The nearest one, and of two as near the even one, rounded once.

**Floats to whole numbers.** Truncate toward zero, stop at the ends of the width, and give 0 for a value that is not a number, the same while compiling and while running.

**Mathematics.** `sin`, `cos`, `pow`, `atan2`, `exp`, the logarithms and `hypot` in `std.math` are written in Kest out of additions, multiplications and divisions (fdlibm's algorithms, and musl's for `hypot`, in `std.fdlibm`), so they are the same steps on every machine. They are within an ulp of the C library's for ordinary arguments, and `sin` and `cos` within an ulp of the true value however large the angle is. `sqrt` is rounded to the nearest and `floor` and `ceil` are exact, as IEEE 754 says they are.

**Rounding.** `round` in `std.math` is the nearest whole number with a half going up (`round(2.5)` is 3, `round(-2.5)` is -2), for every `f64` and `f32`, a whole number answering itself. It is worked out from `floor` and what is left above it rather than as `floor(value + 0.5)`, whose addition is rounded before `floor` sees it.

**Room.** `fit` answers from the room the program asked for: how many the array was made with, or the most `room(xs, n)` asked for since. What a growth leaves over is the machine's, and no program sees it.

**Order.** An array walks by index, a store by place, text by byte, a range from first to last, and a table in the order its puts and removes left, which the same operations always reproduce.

**Hashing and randomness.** `hash` is FNV-1a from a fixed start for text and fixed arithmetic for everything else, with nothing taken from the run. `std.random` is a source the program holds and seeds; the same seed gives the same numbers everywhere, and none of its functions call the host.

**What is outside.** Clocks, files, the program's arguments and every host door not declared `deterministic`.

## Promising it

```kest
module lockstep

struct Unit {
    x: f32
    vx: f32
}

fn step(u: Unit, dt: f32) -> Unit no.alloc deterministic {
    return Unit(u.x + u.vx * dt, u.vx * 0.98)
}
```

The compiler refuses a `deterministic` function that can reach anything outside the profile, with the path to the call that does. A host asks with `kest_entry_promises(..., KEST_PROMISE_DETERMINISTIC)` before installing a step it means to replay, and writes `kest_profile()` down beside a replay or a save, because a run under another profile is a different run.

## What a host owes

A door the program declares `deterministic` is a promise the host keeps: the same arguments give the same answer on every machine, to the last bit. A host that answers one with its platform's `sinf` has left the profile. Nothing in `std.math` is asked of a host. `examples/determinism.kest` folds every rule above into one number and prints each part, so a platform that disagrees says where.

A budget is not part of the profile. The profile is what a program answers; where a budget stops it is counted in the steps of one release, and the next may take fewer. So peers that run a budget in step, or a host that writes down where one stopped, compare `kest_version()` as well, and a call that was stopped is an answer nobody has: put the world back and give the call more. The same goes for a ceiling on the heap: it is counted in bytes, a byte count follows the size of a pointer, and a program near it can stop on one platform and not on another. Neither gives a program a different answer.

The release engine (`kest build --release`) keeps the profile too. Under `-ffast-math` and `/fp:fast` it refuses to compile, and under flags a file cannot see, such as clang's `-ffp-contract=fast`, it refuses to start (`K0674`). See [Release builds](release-builds.md).
