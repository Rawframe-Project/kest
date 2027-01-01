# Changelog

All notable changes to this project are recorded here, grouped as Added, Changed, Fixed, Removed and Security. The project uses [Semantic Versioning](https://semver.org/). Before 1.0.0, any minor release may change the language, the C API, the ABI and the JSON the command line writes; each entry says what a program or a host has to do about it.

## [0.30.3](https://github.com/Rawframe-Project/kest/compare/v0.30.2...v0.30.3) (2027-01-01)


### Changed

* **backend:** run a body of up to sixteen values without a word ([#787](https://github.com/Rawframe-Project/kest/issues/787)) ([70b63f2](https://github.com/Rawframe-Project/kest/commit/70b63f2614030880e39215e3ef7dfc20b960e9ab))
* **vm:** keep the stack apart from the loops in the page ([#786](https://github.com/Rawframe-Project/kest/issues/786)) ([04901c2](https://github.com/Rawframe-Project/kest/commit/04901c2886e597cfbfcd7a8d3bb4efe9c5458709))

## [0.30.2](https://github.com/Rawframe-Project/kest/compare/v0.30.1...v0.30.2) (2027-01-02)

**Programs compiled to C are faster where structs hold handles and where they keep their things in stores, and the Windows archive's interpreter is 1.4 times as fast.** Nothing else changes: a program answers the same and takes the same steps.

### Faster

- **Reading through a reference in compiled C** ([#784](https://github.com/Rawframe-Project/kest/pull/784)). The C looks the place up itself, as it does an element of an array. It asks what the library asked: whether the place is there, is live, and is still the one the reference was made for. `graph`, which walks along references, takes 45 percent fewer cycles with GCC 14 and 49 with Clang 20. Each place that reads through a reference is mostly 30 to 130 bytes longer for it.
- **Structs that hold texts, arrays or references, in compiled C** ([#782](https://github.com/Rawframe-Project/kest/pull/782)). Only what the collector looks for stays in memory; the numbers beside it may be in registers now. With GCC `rules` takes 17 percent fewer cycles than in 0.30.0, `spectral-norm` 15 and `life` 9, and `fannkuch` takes 3 percent more. The mean of 18 programs is 2 percent fewer with GCC and with Clang.
- **The Windows archive is built by clang-cl** ([#781](https://github.com/Rawframe-Project/kest/pull/781)). Built by `cl`, the interpreter took 41 percent more time. The archive needs nothing that it did not need before, and a host that `cl` builds links with its library, whichever runtime the host uses. On every change, all the tests that run on Windows are run with both compilers.
- **Values a host lends that hold a `bool`, a set or an optional** ([#778](https://github.com/Rawframe-Project/kest/pull/778)). Of such a value only the slots that could hold something wrong are looked at when it is read, and how many other lends are open no longer counts. Going through such an array takes 336 instructions an element where it took 381, and 337 where it took 1,132 with fifty other lends open.

**How it was tried.** All suites, on every platform. 3,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 533 run as they do without their blocks, 2,467 are refused, none is wrong. 12,000 random programs that read what a host lends, under the address and undefined behaviour sanitizers, and 200 random programs compiled to C by two compilers with a collection at every allocation: none is wrong. One program reads and writes through every kind of reference that no longer names what it did. The cycles by the middle of 18 to 45 rounds in random order, on a machine that was not quiet.

### What to do when taking it

- **Generate your C again.** C written by another release is refused with `K0673`, as always.
- **On Windows, with the archive's library:** nothing. If you build Kest yourself with Visual Studio, `windows-clang-cl` is the preset that makes the faster interpreter.

The ABI 6, the profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.30.1.

## [0.30.1](https://github.com/Rawframe-Project/kest/compare/v0.30.0...v0.30.1) (2027-01-01)

**The interpreter takes about 6 percent less time in the Linux x86-64 archive, and wherever GCC builds it for x86-64.** Nothing else changes: a program answers the same and takes the same steps.

### Fixed

- **The machine holds its place in the code in a register again** ([#776](https://github.com/Rawframe-Project/kest/pull/776)). GCC on x86-64 had put it on the stack, where every instruction loads it and stores it back. It was so in the Linux x86-64 archive, which GCC 13 builds, since 0.27.1, and in a build of your own by GCC 14 since 0.30.0. Over 18 programs the interpreter now takes 5.9 percent fewer cycles than 0.30.0 built by GCC 13.3, and 6.1 built by GCC 14.2. The archives for macOS and for Windows, which other compilers build, did not have this, and neither had programs compiled to C. A test reads the loop of every build by GCC now, and of the archive.
- **The files of an archive are dated a day before its commit** ([#772](https://github.com/Rawframe-Project/kest/pull/772)). The Windows archive held the time of its build in UTC without saying so, so its files were some hours in the future west of there, and a build tool built them again and again.

**How it was tried.** All suites, on every platform. 3,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 517 run as they do without their blocks, 2,483 are refused, none is wrong. The cycles in one sitting for each compiler, in random order, 19 and 13 rounds, by the middle of the runs, on a machine that was not quiet.

### What to do when taking it

Nothing beyond the usual: generate your C again, since C written by another release is refused with `K0673`.

The ABI 6, the profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.30.0.

## [0.30.0](https://github.com/Rawframe-Project/kest/compare/v0.29.2...v0.30.0) (2027-01-01)

**A budget of steps now bounds the work of any program.** Straight code is charged as well as jumps and calls, and a step buys at most 1,300 instructions of the processor in a build of GCC 14 for x86-64. If you run programs that somebody else wrote under a budget, take this release and set that budget again. `KEST_ABI_VERSION` stays 6, and what a program answers does not change.

### Changed

- **Straight code is charged as well as jumps and calls** ([#761](https://github.com/Rawframe-Project/kest/pull/761)). Every instruction has a weight, the compiler writes a payment where a way through a body would owe more than a step, and the verifier refuses a body without it. Programs take more steps, mostly 1 to 3 times as many: 17 of the longer benches and examples take 1.4 times as many together.
- **A program may stop between any two lines** when its budget ends or its host asks it to, and not only where it goes round or calls. The machine is whole at each of those places.
- **The remainder of two floats and writing one as text are charged by the work they do** ([#760](https://github.com/Rawframe-Project/kest/pull/760)), and so are values that are written, hashed or compared, arrays and stores that are made, and searches in a text.
- **A program that lives at the ceiling of its heap** pays for each walk of it by what the heap holds and by what stands on its stack ([#764](https://github.com/Rawframe-Project/kest/pull/764)).
- **A heap that is mostly handles is walked less often** ([#764](https://github.com/Rawframe-Project/kest/pull/764)) and may hold up to five times what is live before a walk. A ceiling stops it at the same size, and a heap under 4 MB sees no difference.

### Faster

- **Many small values** ([#754](https://github.com/Rawframe-Project/kest/pull/754), [#759](https://github.com/Rawframe-Project/kest/pull/759)): `binary-trees` takes 16 percent fewer instructions than with 0.29.2. Under a ceiling on memory, which an engine sets, the heap is as fast as without one.
- **Comparing texts** reads eight bytes at a time ([#761](https://github.com/Rawframe-Project/kest/pull/761)), and `array(n, value)` copies what is filled, not element by element ([#764](https://github.com/Rawframe-Project/kest/pull/764)).
- **Lending and finding a function** take about the same time however many types and functions a program has ([#770](https://github.com/Rawframe-Project/kest/pull/770)). `kest_borrow` and `kest_entry` went over all of them: with 5,000 types a lend takes 49 nanoseconds and not 29,000.
- Against that stands the charge for straight code: 1.6 percent more instructions in the mean of 18 benches, 1.9 with a budget, and 3.5 in the one that pays most.

### Fixed

- **`kest_heap_allow(runtime, 0)` takes a ceiling away from the whole heap** ([#752](https://github.com/Rawframe-Project/kest/pull/752)). The last one stayed in force.
- **What a host reads of a budget after a run is what the run took, however it ended** ([#768](https://github.com/Rawframe-Project/kest/pull/768)). After a fault, a door that failed or `kest_cancel`, `kest_fuel_left` said up to 1,023 steps less than there were, so a small budget looked spent. A run that a compiled body or a door calls inside another takes its steps from what is really left, too.
- **A generic function can be handed to a struct whose field is called at once** ([#756](https://github.com/Rawframe-Project/kest/pull/756)), as in `Rule(same).apply(3)`. A right program was refused.
- **The comparison with C++ and Luau is fair now** ([#763](https://github.com/Rawframe-Project/kest/pull/763)). The C++ of `rules` and `words` copied what Kest does not, so the page said that compiled Kest is closer to C++ than it is.

**How it was tried.** All suites. 32,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 5,727 run as they do without their blocks, 26,273 are refused, none is wrong. 250,000 programs with a mistake or more in them: the compiler gets to the end of each. 2,200 random programs under 88,000 ceilings on work and memory: none is wrong. 616 programs stopped at up to 400 places each, twice over: the machine is whole after every stop, and runs the program to the same answer. 94 kinds of line priced with room and in the least room each runs in: none buys more than 1,264 instructions a step.

### What to do when taking it

- **A host that gives a budget:** look at each one that was set by hand. Programs take mostly 1 to 3 times as many steps as before, so one that ran close to the end of its budget stops sooner. The games and mods of the Rawframe engine take 1.0 to 1.5 times as many.
- **A host that reads `kest_fuel_left` after a refusal:** it says what was not spent now, where it mostly said less or nothing. Ask the code of the refusal whether the budget ended (`K0659`), and `kest_cancelled` whether the host stopped it.
- **A host whose program changes its world in two calls:** be ready for the first without the second, as with any other fault.
- **A host that works out a program's share of memory and may come to nothing:** say 1 to `kest_heap_allow`, since 0 takes the ceiling away.
- **Generate your C again.** C written by another release is refused with `K0673`, as always. Compiled bodies take no steps, as before.

The ABI 6, the profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.29.2.

## [0.29.2](https://github.com/Rawframe-Project/kest/compare/v0.29.1...v0.29.2) (2027-01-01)

**If your game or tool compiles Kest source that somebody else wrote, take this release.** `KEST_ABI_VERSION` stays 6, and a program that is right changes nothing.

### Fixed

- **A generic type that holds itself is refused in every order of asking** ([#747](https://github.com/Rawframe-Project/kest/pull/747)), with `K0319`. Beside the check that refuses it, a second one asks every type of a program whether it stands after what it holds ([#746](https://github.com/Rawframe-Project/kest/pull/746)).
- **A `bool` or an optional that says neither 0 nor 1, handed over in slots, is refused** ([#744](https://github.com/Rawframe-Project/kest/pull/744)), and so is an enum's tag past 32 bits. A door's answer gets `K0652` or `K0650` and a call's argument `K0636`, each with the slot and the number. They went into the program before.
- **Refusing a program that copies a generic past a ceiling takes about a third less memory** ([#749](https://github.com/Rawframe-Project/kest/pull/749)): 72 MB for one of 1.8 KB that took 108.

### Faster

- **Built with `clang-cl`, the machine runs programs in 15 percent less time** ([#750](https://github.com/Rawframe-Project/kest/pull/750)), the mean of 19 benchmarks on a PC in use. `words` gains most with 27 percent less; `frame`, a run of 9 ms, took 2 percent more. Such a build took the `switch` that is meant for `cl`. The archives here are built by other compilers and run as they did.

**How it was tried.** All suites. 32,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 5,851 run as they do without their blocks, 26,149 are refused, none is wrong. 250,000 programs with one to three mistakes in them: the compiler gets to the end of each. 2,200 random programs under 88,000 ceilings on work and memory: none is wrong. The 368 `.kest` files of the library, the examples, the tests, the benchmarks and the Rawframe engine are told the same words as by 0.29.1.

### What to do when taking it

- **A host that fills slots itself:** write 0 or 1 for a `bool` and for whether an optional holds something. A call or an answer with anything else is refused now.
- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The ABI 6, the profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.29.1.

## [0.29.1](https://github.com/Rawframe-Project/kest/compare/v0.29.0...v0.29.1) (2026-12-31)

**If your game or tool runs Kest programs that somebody else wrote and counts on `KestLimits.fuel` to end them, take this release.** A budget now pays for all the work that one instruction does. `KEST_ABI_VERSION` stays 6, and a program changes nothing.

### Fixed

- **A budget is charged for all the work of an instruction** ([#741](https://github.com/Rawframe-Project/kest/pull/741)), a unit for 64 bytes or elements beside the step, wherever that work follows what the program holds. One that has not enough left is refused with `K0659`, as before.
- **`find` takes a time that follows the two lengths added,** whatever the texts are made of.

An instruction still runs to its end. So a run can pass its budget by the work of one, which is going once over a text or an array of the size your heap ceiling lets a program hold, and `kest_cancel` is heard after it. [Untrusted code](https://github.com/Rawframe-Project/kest/blob/main/docs/user/untrusted-code.md) says too how a door of yours charges for its own work.

**The cost:** up to 2.0 percent more instructions of the machine over 19 benchmarks, most of them under 1.

**How it was tried.** All suites. Every instruction of the machine is in one test, which asks each whose work a program can choose to be stopped by a small budget. 32,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 5,842 run as they do without their blocks, 26,158 are refused, none is wrong. 250,000 programs with one to three mistakes in them: the compiler gets to the end of each. 2,200 random programs under 88,000 ceilings on work and memory: none is wrong. `find` was held to a plain search over 37 million random texts, with no difference. The `.kest` files of the Rawframe engine and its largest game, 105 that compile alone, compile as before.

### What to do when taking it

- **A host that gives a budget:** a program that goes over a lot in one instruction may stop sooner than it did. Look at the budgets you give by what `kest_fuel_left` says after a run.
- **A host whose doors do work that follows what they are handed:** charge it with `kest_fuel_spend(runtime, bytes)`.
- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The ABI 6, the profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.29.0.

## [0.29.0](https://github.com/Rawframe-Project/kest/compare/v0.28.0...v0.29.0) (2026-12-31)

**If your game or tool compiles Kest source that somebody else wrote, take this release.** A wrong program that declares one name as two kinds of type could end the compiler or make it read memory that is not its own. `KEST_ABI_VERSION` stays 6, and a program changes nothing.

### Fixed

- **A type is filled in by its own declaration alone** ([#738](https://github.com/Rawframe-Project/kest/pull/738), [#737](https://github.com/Rawframe-Project/kest/issues/737)). A program that declares one name twice, as a `struct` and as a `flags` for instance, was refused with `K0304` and has always been. But the second declaration was put into the type of the first, and what the compiler asked of that type afterwards was wrong. That is the fault above. The program is refused as before, and now nothing else goes wrong. Such a program was never run.
- **A world is not begun while a reload goes on** ([#731](https://github.com/Rawframe-Project/kest/pull/731)). **Breaking.** `kest_held_begin` called from a function that `save` or `restore` calls, or from `options->write` during a reload, is refused with `K0636`. It answered true before, and where the reload went through, the world it had begun was lost without a word.
- **A reload asks about every entry again after `save`** ([#727](https://github.com/Rawframe-Project/kest/pull/727)). One that the host called for the first time from inside `save` could be missed, and the reload went through although the new program had no such entry.
- **The C of a program gives no warning for a function it has no use for** ([#736](https://github.com/Rawframe-Project/kest/pull/736), [#739](https://github.com/Rawframe-Project/kest/pull/739)), with GCC or Clang and `-Wall -Wextra`.

### Changed

- **`kest build --release` leaves out what the program's `main` cannot get to** ([#736](https://github.com/Rawframe-Project/kest/pull/736)). `import std.math` for one square root compiled all of the module. On a PC with GCC 14, the middle of five:

  | program | 0.28.0 | 0.29.0 |
  | --- | ---: | ---: |
  | one square root | 836 ms | 88 ms |
  | `queue` | 530 | 174 |
  | `camera` | 1,231 | 421 |
  | `rules` | 847 | 400 |
  | `ordering` | 1,621 | 1,168 |

  An engine that builds the C with `-DKEST_NO_MAIN`, as the page on release builds says, has every function as before.
**For who works on Kest:** the longest job of a request took 293 seconds in its first run with the changes and 532 in the last without them ([#729](https://github.com/Rawframe-Project/kest/pull/729), [#732](https://github.com/Rawframe-Project/kest/pull/732) to [#735](https://github.com/Rawframe-Project/kest/pull/735)), and 3,000 programs that are nearly right are among them.

**How it was tried.** All suites. 28,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone, 4,000 of them on a Mac: 5,023 run as they do without their blocks, 22,977 are refused, none is wrong. 310,000 programs with one to three mistakes in them: the compiler gets to the end of each. 2,200 random programs under 88,000 ceilings on work and memory: each is refused in words or is the whole program. 2,200 random programs of small functions compiled to C beside the library that checks itself: each gives the answer, or the words, that `kest run` gives. The build that checks itself now stops at the first thing a sanitizer finds; before, it printed undefined behavior and went on. The published archives for Linux x86-64 and arm64, Windows and macOS arm64 are unpacked and run after the release, by `published.yml`.

### What to do when taking it

- **A host that begins a world in `save`, `restore` or `options->write`:** begin it after `kest_held_reload` has answered.
- **A host that builds the C of a program without `-DKEST_NO_MAIN` and calls functions by name:** add it. Without it, what `main` does not get to runs in the machine, with the same answers and more slowly.
- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The ABI 6, the profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.28.0.

## [0.28.0](https://github.com/Rawframe-Project/kest/compare/v0.27.1...v0.28.0) (2026-12-29)

**Build your host again, and look at how it calls a held program.** `KEST_ABI_VERSION` is 6. If your host uses `kest_held_begin` or `kest_held_call`, read "What to do" below. A host that uses neither has only to be built again, and a program changes nothing.

### Fixed

- **A held call gives the whole answer or refuses** ([#725](https://github.com/Rawframe-Project/kest/pull/725), [#724](https://github.com/Rawframe-Project/kest/issues/724)). **Breaking.** `kest_held_call` wrote one slot of what an entry answered and dropped the rest without a word. Text is two slots, so a host got its bytes with a length that was whatever lay beside them. Such a call is now refused with `K0636`, and the new `kest_held_call_into` writes the whole answer into as many slots as the host has.
- **A held call holds the number of values to what the entry takes** (the same request). **Breaking.** With one value too few the program saw nought, and one too many was dropped. `kest_held_begin` and `kest_held_call` refuse both with `K0636`.
- **A held call says why a name is refused** (the same request). A name that two functions share, or that none has, was answered false with nothing said. It is now said with `K0615` or `K0624`.
- **A reload is no longer refused for an entry that was called before `kest_held_begin`** (the same request). It was remembered as it stood without a world, and the new program could not fit that.
- **What a host calls by agreement is held to its type** ([#726](https://github.com/Rawframe-Project/kest/pull/726)). **Breaking.** `save` gives `[u8]` and takes the world, `restore` takes `[u8]`, and an entry called with `kest_held_call` takes the world first or nothing. Each is asked before the call and refused with its reason. A reload before `kest_held_begin` is refused too, where `save` was asked for a world of noughts. **If you load programs you did not write with `kest_held_new`, take this release.**
- **A release is made when `CC` is a path with a space in it** ([#723](https://github.com/Rawframe-Project/kest/pull/723), [#722](https://github.com/Rawframe-Project/kest/issues/722)). Windows keeps `cl.exe` under `C:\Program Files`, and `kest build --release` cut that path at the space. The path of a file is now one compiler, spaces and all.
- **The checking build says it when compiled C stands in more frames than a machine has** ([#710](https://github.com/Rawframe-Project/kest/pull/710)), with `K0655` and both numbers. No program does; it is a check for a fault of the compiler. A release build does not change.

**How it was tried.** All suites. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,367 run as they do without their blocks, 19,633 are refused, none is wrong. 2,200 random programs under 88,000 ceilings on work and memory: each is refused in words or is the whole program. 2,200 random programs of small functions that call one another, some with 33 to 40 arguments, compiled to C beside the library that checks itself: each gives the answer, or the words, that `kest run` gives. 14 held programs with a wrong `save`, `restore` or entry, under the sanitizers: each is refused with its reason. The published archives for Linux x86-64 and arm64, Windows and macOS arm64 are unpacked and run after the release, by `published.yml`.

### What to do when taking it

- **Build the host again.** One built against ABI 5 that compares `KEST_ABI_VERSION` with `kest_abi_version()`, as it should, stops there.
- **An entry that gives text, a struct or anything else of more than one slot:** call `kest_held_call_into(held, "title", NULL, 0, answer, 2)` in place of `kest_held_call`, with as many slots as it gives. Hand NULL as `answer` where you do not want it; that is as before.
- **Values handed to `kest_held_begin` and `kest_held_call`:** hand as many slots as the entry takes after the world. Text is two.
- **`save`, `restore` and the entries you call:** declare them as the page on host memory shows, `save(w: World) -> [u8]` and `restore(saved: [u8]) -> World`, with the world first in every entry. A `save` that gives `[bool]`, or an entry that takes another struct with the same fields, ran before and has to change.
- **`kest_held_reload`:** call `kest_held_begin` first.
- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The profile `kest-det 14`, the JSON schema 4 and the edition 2026 are as in 0.27.1.

## [0.27.1](https://github.com/Rawframe-Project/kest/compare/v0.27.0...v0.27.1) (2026-12-28)

**Take this release if you compile Kest to C and have a function that takes more than 32 numbers, one by one or in structs.** A right program could end without a word.

### Fixed

- **A compiled program no longer ends without a word for a function of many arguments** ([#704](https://github.com/Rawframe-Project/kest/pull/704), [#703](https://github.com/Rawframe-Project/kest/issues/703)). It took a function with more than 32 argument slots, a small one that calls it and cannot stop the program, and a third that calls the small one more than once. A number is one slot, a text two, and a struct as many as its fields. Built by `kest build` or from `kest emit --c`, such a program ended with 1 and printed nothing. `kest run` ran it right. A fault after such a call was silent for the same reason. A host that compiles nothing to C was not touched. Seen in 0.26.0 and 0.27.0, the two it was tried on.
- **A program of too many types is told so** ([#707](https://github.com/Rawframe-Project/kest/pull/707), [#706](https://github.com/Rawframe-Project/kest/issues/706)). A program may hold values of 65,536 types. One with more is refused with `K0502` and that number, but some were told that memory had run out (`K0639`).

**How it was tried.** All suites. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,392 run as they do without their blocks, 19,608 are refused, none is wrong. 2,200 random programs under 88,000 ceilings on work and memory: each is refused in words or is the whole program. 2,200 random programs of small functions that call one another, some with 33 to 40 arguments, compiled to C beside the library that checks itself: each gives the answer, or the words, that `kest run` gives. The published archives for Windows, Linux x86-64 and macOS arm64 are unpacked and run after the release; the one for Linux arm64 is not.

### What to do when taking it

- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The profile `kest-det 14`, the ABI version 5, the JSON schema 4 and the edition 2026 are as in 0.27.0.

## [0.27.0](https://github.com/Rawframe-Project/kest/compare/v0.26.0...v0.27.0) (2026-12-28)

**Take this release if you compile Kest source you do not trust, or if your scripts have functions that call each other in a ring.** Some sources made the compiler write past its own memory, and a right program with such a ring could be stopped for want of stack. Some things are refused that were not: see "What to do".

### Security

- **Some sources made the compiler write past the end of its own lists** ([#701](https://github.com/Rawframe-Project/kest/pull/701), [#700](https://github.com/Rawframe-Project/kest/issues/700)). This matters to whoever compiles source they do not trust, a server's mods or a downloaded game among it: the limits a host gives on memory and work did not stop it. An ordinary program could meet it too, and could then be compiled wrong. No program of the engine's games did. In 0.26.0 and before.
- **A call depth of 4,294,967,295 is refused** ([#699](https://github.com/Rawframe-Project/kest/pull/699), [#698](https://github.com/Rawframe-Project/kest/issues/698)). Before, a 32-bit host, WebAssembly among them, wrote past its memory. Only the host chooses this number, never a program. In 0.26.0 and before.
- **A host that compiles source it does not trust could be held for seconds** ([#695](https://github.com/Rawframe-Project/kest/pull/695), [#694](https://github.com/Rawframe-Project/kest/issues/694), [#697](https://github.com/Rawframe-Project/kest/pull/697)). Some walks of a build took the square of what they went over and counted none of it, so the ceiling on work a host gives did not hold them: finding the column of many mistakes on one long line, and the walks of a program's calls, for rings, for calls through a value and for what reaches the host. A source of 240 KB took 3.6 seconds and one of 1.1 MB took 6.7; both take less than 0.2 now. Nothing was read or written wrongly. In 0.26.0 and before.

### Fixed

- **A right program is no longer stopped with `K0602` for a ring of calls** ([#697](https://github.com/Rawframe-Project/kest/pull/697), [#696](https://github.com/Rawframe-Project/kest/issues/696)). Where functions call each other in a ring, a machine is sized from a bound, unless the host gives the sizes. A function on two rings could be missed, and with a wide frame the machine was far too small: `kest run` stopped such a program a few hundred calls deep. `kest_bound`, `kest_bound_of` and `kest_bound_from` gave the same small number. In 0.26.0 and before. Two rarer cases of the same are mended with it ([#699](https://github.com/Rawframe-Project/kest/pull/699), [#698](https://github.com/Rawframe-Project/kest/issues/698)): frames that add up past 32 bits, and a small function compiled to C at the last frame a bound allows.
- **Writing C for a wide struct takes as long as the struct is** ([#692](https://github.com/Rawframe-Project/kest/pull/692), [#691](https://github.com/Rawframe-Project/kest/issues/691)). It took the square of its fields. For one of 3,000 arrays `kest emit --c` runs 88 million processor instructions where it ran 196. The C is the same.
- **A program of more than 65,536 functions, or of values of more types than that, is refused** ([#701](https://github.com/Rawframe-Project/kest/pull/701)). An instruction has no more room for the number, and a call went to another function.

### Changed

- **A call by name never chooses a generic function among several of that name** ([#688](https://github.com/Rawframe-Project/kest/pull/688), [#687](https://github.com/Rawframe-Project/kest/issues/687)). It nearly never did, and the error now says so. In one shape it did and the compiler ended in a fault of its own (`K0505`). In another it was accepted only because two type names were spelled alike, and that is refused now. `x.f(a)` is as it was.
- **A generic that asks for copies of itself without end is refused at once** ([#686](https://github.com/Rawframe-Project/kest/pull/686), [#684](https://github.com/Rawframe-Project/kest/issues/684)). After 256 copies of one function from within its own copies (`K0378`), in 5 milliseconds where it took 100 to 150. An editor asks at every key.

**How it was tried.** All suites. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,373 run as they do without their blocks, 19,627 are refused, none is wrong. 2,200 random programs under 88,000 ceilings on work and memory: each is refused in words or is the whole program. 1,000 random programs with a ring of calls and small functions inside each other, compiled to C and run in exactly the stack `kest_bound_of` gives: 999 ran, and one needed a frame more, in the machine too. The published archives for Windows, Linux x86-64 and macOS arm64 are unpacked and run after the release; the one for Linux arm64 is not.

### What to do when taking it

- **If you stored a number from `kest_bound`, `kest_bound_of` or `kest_bound_from`,** ask again. A machine sized while it starts needs nothing.
- **If a generic function calls a name that a generic one and others have,** and both spelled their type name alike, it is refused now with `K0329`. What ran there was the function that is not generic. To keep that answer, write the calling function for the types it is used with, or hand it the function: `twice<T>(x: T, put: fn(T) -> i32)`. Giving the generic a name of its own and calling that runs the generic instead, which is another answer.
- **If a generic function asks for more than 256 copies of itself and still ends,** such as one of six types that hands them on in every order, it is refused now with `K0378`. None is known.
- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The profile `kest-det 14`, the ABI version 5, the JSON schema 4 and the edition 2026 are as in 0.26.0.

## [0.26.0](https://github.com/Rawframe-Project/kest/compare/v0.25.1...v0.26.0) (2026-12-27)

**Take this release if you build your game's scripts with `kest build --release` or `kest emit --c`.** Since 0.14.0 a loop that reads an array and a table of constants together could write C that no C compiler takes, with "redefinition of kr_...". It builds now. New is a question a host can ask: which of its functions one function of the program can reach.

### Added

- **`kest_reaches`: which host functions a function can reach** ([#666](https://github.com/Rawframe-Project/kest/pull/666), [#649](https://github.com/Rawframe-Project/kest/issues/649)). Asked of a build, before a machine is started. For each it gives the name, the line of a call to it and the functions on the shortest way there. A host that gives each entry its own set of functions can see at load that a set lacks one. `kest check --reaches NAME` prints the same, and `--json` has it as `reaches`. It says what may be called, not what will be: a call on one branch counts.

### Fixed

- **A release builds where a loop reads an array and a table of constants** ([#679](https://github.com/Rawframe-Project/kest/pull/679), [#681](https://github.com/Rawframe-Project/kest/issues/681)). Such a loop is written twice in the C, and the table was written with each of the two under one name. The machine ran these programs right. In every release from 0.14.0 to 0.25.1.

### Changed

- **The C of a large table compiles fast** (the same request, [#678](https://github.com/Rawframe-Project/kest/issues/678)). A table of 256 values or more was a line of C for each value, and is one table and one copy now. For 32,768 values gcc 14 takes 1.8 seconds where it took 27, and clang 20 takes 0.2 where it took 56. The program is faster as well: a function that copies such a table and changes it takes 10 to 80 percent fewer cycles. Smaller tables are written as before.

**How it was tried.** All suites. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,376 run as they do without their blocks, 19,624 are refused, none is wrong. 2,200 random programs under 88,000 ceilings on work and memory: each is refused in words or is the whole program. The C of 239 programs was compared with that of 0.25.1: one is written otherwise, for its large table.

### What to do when taking it

- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The profile `kest-det 14`, the ABI version 5, the JSON schema 4 and the edition 2026 are as in 0.25.1.

## [0.25.1](https://github.com/Rawframe-Project/kest/compare/v0.25.0...v0.25.1) (2026-12-27)

**Take this release if your engine starts machines of one build on several threads at once.** In every version before it the first of them race. Until you have it, start one machine before the others, or call `kest_needs` on the build before you share it.

### Fixed

- **The first machines of a build may start on any threads at once** ([#669](https://github.com/Rawframe-Project/kest/pull/669), [#668](https://github.com/Rawframe-Project/kest/issues/668)), as the header always said they may. The first start took a walk of the whole program and wrote its answer into the build, with nothing between two threads that were first together. The build takes the walk itself now, and a start only reads it. Since v0.0.1.
- **The bounds of a program that needs no slot are right** (the same request). Where a program calls itself and no function of it needs a slot, `kest_bound` and `kest_bound_of` answered that there was no room to work it out, and `kest_bound_from` that nothing reaches the host.
- **A build with no memory left for that walk is refused and says so** (the same request). It was handed over, and its machines got the usual sizes without a word.
- **A build that runs out says only that** ([#661](https://github.com/Rawframe-Project/kest/pull/661)). Where the memory ended at a warning, the warning was reported as an error ([#662](https://github.com/Rawframe-Project/kest/issues/662)). Where the work ended while a loop was tried written out, a program within the limits was refused with `K0502` as well ([#663](https://github.com/Rawframe-Project/kest/issues/663)).
- **The notices of fdlibm and musl go with Kest** ([#672](https://github.com/Rawframe-Project/kest/pull/672), [#665](https://github.com/Rawframe-Project/kest/issues/665)). Parts of `std.fdlibm` follow the two, and their notices were missing from the archive and from the C that Kest writes. They are in the folder `LICENSES` now, which `cmake --install` puts in `share/licenses/kest` with `LICENSE`, and in a comment of that C.

### Changed

- **`kest.h` lists every call that writes a finished build,** under "Who owns what", with how to keep them apart. New in it: `kest_natives_here` binds the compiled bodies once for all machines of a build, so call it on the first machine and before another one runs.
- **Checking a `match` inside a `match` takes 1 KB less of the stack** for each ([#658](https://github.com/Rawframe-Project/kest/pull/658)).

**How it was tried.** All suites. Four threads that start the first machines of a build at once, under the thread sanitizer: a race in three runs of three with 0.25.0, none with this. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,387 run as they do without their blocks, 19,613 are refused, none is wrong. 2,200 random programs, each built under 40 ceilings on work and memory: each is refused in words or is the whole program.

### What to do when taking it

- **Pass the new notices on.** A game that ships Kest's library, or C that Kest wrote, needs the texts of `LICENSES` beside `LICENSE`. This holds for the versions you shipped before as well. [Embedding Kest](https://github.com/Rawframe-Project/kest/blob/main/docs/user/embedding.md#what-to-pass-on-with-a-game) says it in short.
- **Generate your C again.** C written by another release is refused with `K0673`, as always.

The profile `kest-det 14`, the ABI version 5, the JSON schema 4 and the edition 2026 are as in 0.25.0.

## [0.25.0](https://github.com/Rawframe-Project/kest/compare/v0.24.1...v0.25.0) (2026-12-27)

**Take this release if a `match` of yours has more than 33 arms, or matches two enums together in more than 33 ways.** In every version before it such a `match` can run a second arm without a word. The determinism profile moves to 14 for it: read the end before you load replays or saves.

### Fixed

- **Exactly one arm of a `match` runs, however many there are** ([#653](https://github.com/Rawframe-Project/kest/pull/653), [#652](https://github.com/Rawframe-Project/kest/issues/652)). From the 33rd arm on, every arm but the last ran on into the arms after it, and so an `else` ran too. The machine and the compiled program both did it. With every case written out and no `else` the program stopped with `K0670`, and with arms that give a value it was refused with `K0410`. The fault was there since v0.0.1.
- **Three limits that ended without a word are gone** (the same request). They refused right programs: a function that takes a block and more than 15 other things, a block that takes more than 16, and a `match` of 16 cases by 16 that ends in `else, else`.
- **An editor shows the mistakes of a program with nine files or more** ([#660](https://github.com/Rawframe-Project/kest/pull/660), [#659](https://github.com/Rawframe-Project/kest/issues/659)). Where a file could not be parsed, `kest lsp` told the editor that it is clean, and the file that imports it too. `kest check` was right. Since v0.0.4.
- **Two modules whose names end alike may have a function of one name** ([#637](https://github.com/Rawframe-Project/kest/pull/637), [#655](https://github.com/Rawframe-Project/kest/issues/655)). A right program with `a.util` and `b.util` was refused with `K0325`.
- **A warning for an import that nothing writes is at its own line** (the same request). Where one module was imported more than once, every warning pointed at the last.
- **The program on the first page of the README compiles** ([#654](https://github.com/Rawframe-Project/kest/pull/654)), and the checks run it from now on.

### Security

- **A ceiling on work holds the time it stands for** ([#637](https://github.com/Rawframe-Project/kest/pull/637), [#636](https://github.com/Rawframe-Project/kest/issues/636)). The compiler went over imports, functions, types and long names without counting them, and some walks went on after the ceiling was passed. A script of 240 KB took more than 12 seconds under a ceiling that others use up in half a second. Every such walk counts now, and ends where the work does. The slowest of 102 shapes of programs takes 0.4 seconds under 2,000,000 units.

**How it was tried.** All suites. A build that counts every step of the compiler, over 1,930 programs with long lists, each under 12 ceilings: nothing long is left that is not counted or goes on after the ceiling. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,302 run as they do without their blocks, 19,698 are refused, none is wrong.

### What to do when taking it

- **Replays and saves written under `kest-det 13`.** A program whose matches have 33 arms or fewer, an `else` counted, answers as before, and what it wrote is still good. Where one has more, a replay may come out otherwise and a save may hold what the wrong arm did. Look at those, then change the profile's line in `kest.project`.
- **Look at your ceiling on work.** The same script counts more than before: 0.4% for the middle one of our own programs and less than 3.5% for nine of ten, and 54% for the one that gained most. Take `kest_build_work` of your largest script and leave several times that.

The profile is `kest-det 14`. The ABI version 5, the JSON schema 4 and the edition 2026 are as in 0.24.1. C written by another release is refused with `K0673`, as always: generate it again.

## [0.24.1](https://github.com/Rawframe-Project/kest/compare/v0.24.0...v0.24.1) (2026-12-27)

**Take this release if you compile scripts that others wrote.** In every version before it a small script could end the process that compiles it, or keep the compiler busy for hours. Nothing has to be changed to take it, unless you set a ceiling on memory to the last byte: see the end.

### Security

- **A script can no longer end the process that compiles it** ([#651](https://github.com/Rawframe-Project/kest/pull/651), [#650](https://github.com/Rawframe-Project/kest/issues/650)). It could in three places, and each such program is refused now:

  | Where | What leads there | Since |
  | --- | --- | --- |
  | a `for` over an array of structs | the script alone, or a ceiling | v0.0.1 |
  | a `try` on an enum marked `failure` | a ceiling on work or memory that ends the build there, or a machine with no memory left | v0.12.0 |
  | the proof over the bytecode | the same | v0.23.0 |

- **Thousands of functions that call one another in a row, or of files that import one another, no longer use up the stack** ([#646](https://github.com/Rawframe-Project/kest/pull/646), [#645](https://github.com/Rawframe-Project/kest/issues/645)). That ended the process too, from 2,000 functions on where a thread has 512 KB, which the page on untrusted code promises to be enough. The code was there since v0.0.1. 20,000 functions and 4,000 files in a row compile on 512 KB now.

- **A few functions that call one another no longer keep the compiler busy for hours** ([#643](https://github.com/Rawframe-Project/kest/pull/643), [#642](https://github.com/Rawframe-Project/kest/issues/642)). Where one of them broke a promise such as `no.alloc`, the compiler went over every way that leads there. Fifteen functions were enough, and a ceiling on work did not stop it. The code was there since v0.0.1.

- **A function that nobody has checked is no longer compiled** ([#648](https://github.com/Rawframe-Project/kest/pull/648), [#647](https://github.com/Rawframe-Project/kest/issues/647)). Under a ceiling on memory the checker could stop early without the build seeing it. The verifier refused every such program that was found, with `K0410`, so none of them ran. Now the build says that the memory ran out.

**How it was tried.** All suites. 916 programs under ceilings on work and memory with the sanitizers, among them every kind of statement inside every other and functions at the limits of the language: none crashes. 24,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 4,302 run as they do without their blocks, 19,698 are refused, none is wrong.

### What to do when taking it

- **Update soon where scripts come from outside.** An older version is only safe if it compiles them in a process of its own, with a limit on the processor's time.
- **A ceiling on memory that was set to the last byte needs a little more:** 0.12% for the middle one of 54 programs, 1.1% at the most. Working out what a machine needs takes 37 bytes for each function where it took 21.
- **A test that compares the words of a broken promise** may see other calls named, since they are the fewest now that lead to what breaks it, and `K0402` where it saw `K0401`.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.24.0. C written by another release is refused with `K0673`, as always: generate it again.

## [0.24.0](https://github.com/Rawframe-Project/kest/compare/v0.23.3...v0.24.0) (2026-12-26)

**Take this release if a function of your host calls the program again with `kest_call` before it returns.** Two faults are closed by which a script could then read memory that was given back. Such a host has something to look at: see the end. A host that never calls back in, and every script, goes on as it is.

### Security

- **What a host's function has the program make from inside a `scratch` block no longer goes too soon** ([#606](https://github.com/Rawframe-Project/kest/pull/606), [#601](https://github.com/Rawframe-Project/kest/issues/601)). A script opens a `scratch` block and calls a function of the host's, and that calls the program again. What the program made then was given back at the end of the block, also where it had been put into the world. The world then named memory that the next thing made was written over.

  Now all that such a call makes lasts as long as what it is put into. A text of the block's is copied where it is handed over. An array or a store of the block's is refused with `K0675`, since the function called may put it where it outlasts the block.

- **A host's function that promises `no.alloc` is always held to it** ([#630](https://github.com/Rawframe-Project/kest/pull/630), [#629](https://github.com/Rawframe-Project/kest/issues/629)). One that broke the promise by calling back into the program was not found out where a collection in between gave back as much as was taken. By reading, a body compiled to C could then go on with what had been given back. Nothing is collected while such a function runs now, and each time it takes something it is stopped with `K0631`.

### Changed

- **A collection can run while a `scratch` block is open,** when the heap is full or when what is made outlasts the block. 10,000 calls from inside one block that each throw a text of 768 bytes away filled a heap of 64 MB before, and take 1.4 MB.

**How it was tried.** All suites. 12,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 2,172 run as they do without their blocks, 9,828 are refused, none is wrong. Each that runs is run once more with a collection at every allocation, in blocks too, which is new.

Of random programs whose host calls the program again from inside a block, 8,194 more, 6,135 of them before #630 was in: 891 run and 7,303 are refused, none is wrong. 610 of them hold an array of the block's over a collection. An earlier form of this change, which was never released, fell over on 6 of 300 such programs.

### What to do when taking it

Look only at functions of your host that call `kest_call`, `kest_held_call` or `kest_held_begin` before they return, and only where a script may call them inside `scratch`:

| What your function does there | What happens now | What to do |
| --- | --- | --- |
| hands an array or a store of the block's to a function that puts something into what is older, further in, or into what your host kept | `K0675`, also where it is only read | hand it the text and the numbers, or call after the block |
| answers such a call with an array or a store of the block's | `K0675` | answer with text and numbers, or with an array from before the block |
| answers it with text of the block's, and promises `no.alloc` | `K0675` | declare it without `no.alloc`, or answer with text from before the block |
| hands text of the block's to such a function, and promises `no.alloc` | `K0631`: the copy counts | declare it without `no.alloc` |
| still keeps something of the block with `kest_keeps` when the block ends | `K0675` at the end of the block | let go of it before |
| promises `no.alloc`, and calls back into what needs room while the heap is full | `K0605`, and no collection | make room before, or declare it without `no.alloc` |

**Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.23.3. By the rule for a promise that let a program read memory given back, the mend holds in every edition.

## [0.23.3](https://github.com/Rawframe-Project/kest/compare/v0.23.2...v0.23.3) (2026-12-26)

**The ceiling on compiling holds for wide values now, and some right programs with `scratch` that were refused are taken.** If you compile scripts that somebody else wrote and bound them by `KestBuildOptions.work`, take this release. No script and no host has to change, but look at that ceiling once: see the end.

### Fixed

- **The count of work sees how wide a value is** ([#625](https://github.com/Rawframe-Project/kest/pull/625), [#624](https://github.com/Rawframe-Project/kest/issues/624)). A line that moves an array or a struct takes the time of its width to compile, and `KestBuildOptions.work` and `--work` counted the line alone. So a small file could take minutes under a ceiling that a host had set for it. Thirty-two slots of a wide value count as a unit now, and a unit takes about as long everywhere.
- **Moving a wide struct out of a `match` case took the square of its fields.** 300 such lines with a struct of 8,000 fields took several seconds, and take 0.1.
- **Right programs with a `scratch` block that were refused are taken** ([#608](https://github.com/Rawframe-Project/kest/pull/608), [#614](https://github.com/Rawframe-Project/kest/issues/614), [#613](https://github.com/Rawframe-Project/kest/issues/613)). Of 6,000 random programs, 6 that 0.23.2 refused with `K0507` or `K0411` are taken now, and none that it took is refused. One shape was a call that is handed a list of lists of lists with an older array in it, puts what it makes two deep into that and gives back what is in it. The other was a `match` arm that no run takes, in an enum of more than 23 cases, that takes a list out of its case and pushes it on.
- **A function that reads more than 256 enum types is refused in words** ([#617](https://github.com/Rawframe-Project/kest/pull/617), [#609](https://github.com/Rawframe-Project/kest/issues/609)). It is `K0502`, a limit, and says to split the function. It was said to be a fault in the compiler. Small functions are called where writing them into their caller would have passed that limit.
- **The verifier finds out a body that says less than it does.** Both the compiler and the verifier prove that nothing leaves a `scratch` block. In a few shapes the verifier took the compiler's word for what a function does. The compiler was right in all of them, and no program was found that got through, so this mends the second proof and not a hole. Nobody can hand Kest a compiled program: it has no such format.

**How it was tried.** All suites. 12,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 2,101 run as they do without their blocks, 9,899 are refused, none is wrong. 5,067 programs that are wrong for certain, in which a call or a body puts one array in two places, are refused by each judge alone. Of those, 181 were asked again with each single thing that a function says of itself taken away, 11,861 times, and none got through.

### Known

- **What a host's function has the program make from inside a block goes with the block** ([#601](https://github.com/Rawframe-Project/kest/issues/601)). You are touched only if a function of yours calls the program again with `kest_call` before it returns, and a script calls that function inside `scratch`. Until a release mends it, do not call back in while a block is open, or let nothing of what that call makes or is handed be kept.
- **Some right programs with `scratch` are still refused,** where a function gives back a value that holds two lists of one type and a block puts something older into one of them. Make the value in the block itself, which is taken.

### What to do when taking it

- **Look at your ceiling on work.** Most scripts count what they did, or a few in a hundred more. One that holds arrays or structs of 32 slots and more in variables counts more: a line that moves an array of 30,000 bytes counts about 6,600 units, where an ordinary line counts about 25. Take `kest_build_work` of the largest of your own scripts, and leave several times that.
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.23.2.

## [0.23.2](https://github.com/Rawframe-Project/kest/compare/v0.23.1...v0.23.2) (2026-12-26)

**Take this release, whatever version you are on, if you run programs or mods that somebody else wrote.** 0.23.1 closed one way by which a script can read and write memory that a `scratch` block has given back, and left one like it open, which this one closes.

### Security

- **An array that is twice in what a call gives back is one array** ([#619](https://github.com/Rawframe-Project/kest/pull/619), [#618](https://github.com/Rawframe-Project/kest/issues/618)). Every release from 0.0.1 to 0.23.1 takes this, and has to refuse it:

  ```kest
  struct Two {
      rows: [[text]]
      more: [[[text]]]
  }

  fn bothRows() -> Two {
      let rows: [[text]] = array()
      return Two(rows, [rows])
  }

  fn step(old: [text], n: i32) {
      scratch {
          let two = bothRows()
          push(two.more[0], old)
          let one = two.rows[0]       // this is `old`
          one[0] = "made {n} here"    // refused with K0507 now
      }
  }
  ```

  After the block `old[0]` is memory that the next block writes over. It takes a function that gives back one array it made in two places at once, one of them a field or the value itself and the other further in, called in a `scratch` block, and an array older than the block that is put into it. If you cannot take this release, let such a function give the array back in one place.

  **A right program can be refused with it,** since the proof goes by types and not by which list is which: where a function gives back a tree, as `[Node]` with a `[Node]` in each node, and the block puts something older into one list of it and something of its own into another. Make the tree in the block itself, which is taken.

**How it was tried.** One new array in two of ten places, by ten ways of a call, in both orders: 2,000 programs. 0.23.1 takes 100 of them, each with memory given back. This release refuses all 2,000, by the compiler and by the verifier alone. All suites, and 24,000 random programs with `scratch` blocks, each judged by both alone: 4,709 run as they do without their blocks, 19,291 are refused, none is wrong. They make such calls now, which they did not before.

### Known

- **What a host's function has the program make from inside a block goes with the block** ([#601](https://github.com/Rawframe-Project/kest/issues/601)). You are touched only if a function of yours calls the program again with `kest_call` before it returns, and a script calls that function inside `scratch`. Until a release mends it, do not call back in while a block is open, or let nothing of what that call makes or is handed be kept.
- **Some right programs with `scratch` are refused by 0.23.1 and by this release, 3 of 881 random right ones** ([#614](https://github.com/Rawframe-Project/kest/issues/614)): where a call is handed a list of lists of lists with an older array in it, puts what it makes two deep into that and gives back what is in it. Write its lines in the block itself. The notes of 0.23.1 said 3 of 5,000, which counted programs that were not judged and ones that are wrong.

### What to do when taking it

- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.23.1.

## [0.23.1](https://github.com/Rawframe-Project/kest/compare/v0.23.0...v0.23.1) (2026-12-26)

**Take this release, whatever version you are on, if you run programs or mods that somebody else wrote:** in every release before it a script can read and write memory that a `scratch` block has given back. If you took 0.22.0 or 0.23.0, some right programs with `scratch` were refused besides, and are taken again.

### Security

- **What a call makes, puts away and gives back is one array** ([#616](https://github.com/Rawframe-Project/kest/pull/616), [#615](https://github.com/Rawframe-Project/kest/issues/615)). Every release from 0.0.1 to 0.23.0 takes this, and has to refuse it:

  ```kest
  fn addRow(all: [[[text]]]) -> [[text]] {
      let row: [[text]] = array()
      push(all, row)
      return row
  }

  fn step(names: [text], n: i32) {
      scratch {
          let all: [[[text]]] = array()
          let row = addRow(all)
          push(row, names)
          let again = all[0][0]       // this is `names`
          again[0] = "made {n} here"  // refused with K0507 now
      }
  }
  ```

  After the block `names[0]` is memory that the next block writes over. It takes a function that gives back what it put away, called in a `scratch` block, and an array older than the block that is put into that. The same went for what is given back in a struct, an optional or an enum. If you cannot take this release, let such a function give back nothing, and read the row from where it was put.

  A few right programs are refused with it, 3 of 5,000 random ones: where a call is handed a list of lists of lists with an older array in it, puts what it makes two deep into that and gives back what is in it. Write its lines in the block itself. [#614](https://github.com/Rawframe-Project/kest/issues/614) is to tell those apart.

### Fixed

- **An enum goes into an array that a function was handed, whichever case it is** ([#612](https://github.com/Rawframe-Project/kest/pull/612), [#611](https://github.com/Rawframe-Project/kest/issues/611)). In a program with a `scratch` block anywhere, this was refused with `K0411`, "a fault in the compiler":

  ```kest
  enum Said {
      nothing
      line(text)
  }

  fn put(all: [Said], n: i32) {
      let one = if n > 0 -> Said.line("made {n}") else -> Said.nothing
      push(all, one)
  }
  ```

  0.23.0 refuses it where a case of the enum carries a text and only a run knows which case is pushed, and also where the enum has a case with an array but the value is none of those. 0.22.0 refuses some of these, such as an enum that is a parameter, and 0.21.0 and before none. If you cannot take this release, push in each arm, where the case is known: that is taken by both.

- **An enum may stand in a case of another, in a fixed run and in a constant** ([#566](https://github.com/Rawframe-Project/kest/pull/566), [#564](https://github.com/Rawframe-Project/kest/issues/564), [#565](https://github.com/Rawframe-Project/kest/issues/565), [#568](https://github.com/Rawframe-Project/kest/issues/568)). 0.17.0 to 0.23.0 refuse some of these with `K0411`, where the enum carries a text, and a `match` on a case of more than 64 slots. The verifier also took bytecode here that no compiler writes, which read a number as an address. No source reaches that.

- **One of several functions promises what all of them do** ([#595](https://github.com/Rawframe-Project/kest/pull/595), [#591](https://github.com/Rawframe-Project/kest/issues/591)). `if c -> quiet else -> put` was held to what `quiet` promises, though the place it goes to wants less, and the other way round it was taken.

- **A reload asks the new program for every function that the host has called** ([#610](https://github.com/Rawframe-Project/kest/pull/610), [#599](https://github.com/Rawframe-Project/kest/issues/599)). One that was called for the first time out of `save` or `restore` was not asked for. If the new program has none of that name, the reload was said to have worked, and the next call ran another function.

**How it was tried.** All 29 suites, and 30,000 random programs with `scratch` blocks, each judged by the compiler and by the verifier alone: 6,571 run as they do without their blocks, 23,429 are refused, none is wrong. They reach what a call made both ways now, which they did not before: without this mend 18 of the first 3,000 read memory given back. They did not show the refused enum either, because their one enum had an array in every case with a text. Each makes an enum of its own now, out of numbers, texts, arrays, structs and other enums, and 0.23.0 refuses every one of the first 400.

### Known

- **What a host's function has the program make from inside a block goes with the block** ([#601](https://github.com/Rawframe-Project/kest/issues/601)). You are touched only if a function of yours calls the program again with `kest_call` before it returns, and a script calls that function inside `scratch`. Until a release mends it, do not call back in while a block is open, or let nothing of what that call makes or is handed be kept.

### What to do when taking it

- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.23.0.

## [0.23.0](https://github.com/Rawframe-Project/kest/compare/v0.22.0...v0.23.0) (2026-12-25)

**Take this release, whatever version you have, if your game goes on after a call was refused, and above all if it runs scripts that somebody else wrote.** In every release before this one two mistakes in a script can end the whole process.

### Security

- **A refusal inside a `scratch` block no longer crashes the process** ([#603](https://github.com/Rawframe-Project/kest/pull/603), [#602](https://github.com/Rawframe-Project/kest/issues/602)). All 44 releases from 0.0.1 to 0.22.0 have this, each of them tried. You are touched if your host takes reports (`kest_report`) and goes on with the same machine, and a script may use `scratch`:
  1. a script opens a `scratch` block, at any time;
  2. a call is refused, such as for an index past the end, and the host takes the report;
  3. a later call is refused inside a `scratch` block, and the process ends with a segmentation fault.

  The machine kept its list of open blocks where the words of a report are written. There is no way round it but this release, or scripts without `scratch`.

- **An array that the host lends inside a block outlasts the block** ([#605](https://github.com/Rawframe-Project/kest/pull/605), [#604](https://github.com/Rawframe-Project/kest/issues/604)). You are touched if a function of yours calls `kest_borrow` and a script calls that function inside `scratch`. The machine then wrote and read memory it had given back: the lend could not be ended, and the next one could be written over the program's own values.

### Added

- **A report without a file** ([#598](https://github.com/Rawframe-Project/kest/pull/598), [#597](https://github.com/Rawframe-Project/kest/issues/597)). `kest_report_to` and `kest_build_report_to` hand what was said to a function of yours, a piece at a time. On Windows a report went through a real file, which now and then took seconds. `kest_said` gives the code, the sentence and the place of each thing said and allocates nothing, so a game can count a mistake it has seen before and let it go:

  ```c
  KestSaid said;
  if (!kest_call(vm, entry, frame, slots) && kest_said(vm, 0, &said)) {
      bool fresh = !seen(said.code, said.file, said.line);
      kest_report_to(vm, fresh ? to_console : NULL, console, KEST_FORM_TEXT);
  }
  ```

  `KestBuildOptions` has `write` and `own` for what a build that failed says.

- **The verifier proves by itself what a block lets out** ([#585](https://github.com/Rawframe-Project/kest/pull/585), [#575](https://github.com/Rawframe-Project/kest/issues/575)). Until now that was the compiler's word alone. Both have to agree now before a program runs.

### Fixed

- **A block may build a graph of its own** ([#592](https://github.com/Rawframe-Project/kest/pull/592), [#587](https://github.com/Rawframe-Project/kest/issues/587)). Writing into an array of structs that the block itself had made was refused with `K0507`.
- **A program may have more than 256 enum types** ([#600](https://github.com/Rawframe-Project/kest/pull/600), [#569](https://github.com/Rawframe-Project/kest/issues/569)). It was refused with `K0411`, said as a fault of the compiler. Now that is what one function may take apart.
- **A mistake in a generic function is said once** ([#596](https://github.com/Rawframe-Project/kest/pull/596), [#573](https://github.com/Rawframe-Project/kest/issues/573)) and not again for each copy. Where only some copies are wrong, the first is named and the others are counted.
- **A held program stands while it is called.** `kest_held_free` and `kest_held_reload` from inside one of its own calls are refused. They freed what the call went on to read.

**How it was tried.** 24,000 random programs of blocks, judged by the compiler and by the verifier, each working alone: 5,044 run and answer what they do without their blocks, 18,956 are refused, and none is wrong. The crash and the lend above are in no program of that kind, since it takes a host that goes on after a report. Both have a host of their own among the tests now, and everything that a machine takes while it runs was gone through for a third of the kind: [a table](https://github.com/Rawframe-Project/kest/issues/604#issuecomment-8074625820) says what it is and who still points there.

### Known

- **What a host's function has the program make from inside a block goes with the block** ([#601](https://github.com/Rawframe-Project/kest/issues/601)). Releases before this one have it too. You are touched only if a function of yours calls the program again with `kest_call` before it returns, and a script calls that function inside `scratch`. A text that the second call puts into the world is on memory that the block gives back. Until a release mends it, do not call back in while a block is open, or let nothing of what that call makes or is handed be kept.

### What to do when taking it

- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.
- **If your host writes `KestBuildOptions` out field by field,** a compiler that warns of missing fields names the two new ones. `KEST_BUILD_OPTIONS(...)` does not.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.22.0.

## [0.22.0](https://github.com/Rawframe-Project/kest/compare/v0.21.0...v0.22.0) (2026-12-25)

**Take this release if you run 0.21.0 with a program that uses `scratch`, or with Kest that somebody else wrote.** 0.21.0 takes some programs that read memory given back, and never ends on some others. 0.20.0 is no way out: it compiles the second kind and refuses most of the first, but has the faults that 0.21.0 mended.

### Security

- **A `scratch` block can no longer write into an older array through what a call gave back** ([#584](https://github.com/Rawframe-Project/kest/pull/584), [#583](https://github.com/Rawframe-Project/kest/issues/583)). 0.21.0 has this. After `step`, a name in the world was a text on memory that the block had given back:

  ```kest
  fn step(world: store<Hero>, n: i32) {
      scratch {
          setRows(rowsOf(world, ["mine {n}"]), "made {n} here")
      }
  }
  ```

  `rowsOf` gives back a new list of `mine` and of arrays out of the world, and `setRows` writes a text into each. A program may be touched where all of these hold:
  - a function gives back an array out of something that it was handed, by itself or in something new;
  - it is called in a `scratch` block, or in a function that such a block calls, with something from before the block;
  - what it gave back is written into, there or by another call.

  0.20.0 refuses `step`. It takes a function that gives back what is two in, `return all[0][0]`, as 0.21.0 does, and so does 0.18.0. A program without `scratch` was never touched.

- **A call through one of two functions is no longer judged as a call of the first** ([#590](https://github.com/Rawframe-Project/kest/pull/590), [#589](https://github.com/Rawframe-Project/kest/issues/589)). In a program whose host hands over arrays that it kept, a block could put what it made into one of those. 0.21.0 refuses that where a function does it by itself, and took it here. 0.18.0 and 0.20.0 take it wherever it is done:

  ```kest
  let f = if c -> quiet else -> put      // `put` writes into what the host kept
  f("made {n} here")
  ```

  The same for functions in a list. A host that hands over no array with text or arrays in it is not touched.

### Breaking

- **A block that writes what it made into something a call gave back is refused** with `K0507`, where that may hold an array or a store from before the block. 0.20.0 refused most of it. That takes in some programs that did no wrong. Write into the older thing outside the block, or copy into the block what the call is to work on.

- **A call through a value that may be one of several functions is judged by the type,** as one through a parameter is: `let f = if c -> saveA else -> saveB`, or a function out of a list.
  - Where a block hands such a call what it made, and the host hands over arrays it kept, that is refused with `K0507`. Write out both calls, or say `no.host` in the type.
  - The type does not say `fails`. `try f(w)` is refused with `K0373`: write `if !f(w) { return false }`. And `f(w)` on a line of its own is no longer refused with `K0370`, so look at what it gives.

### Fixed

- **The compiler ends where arrays hold one another** ([#588](https://github.com/Rawframe-Project/kest/pull/588), [#586](https://github.com/Rawframe-Project/kest/issues/586)). 0.21.0 has this, and 0.18.0 to 0.20.0 do not: on some programs with a `scratch` block in which two values hold one another, a tree with a way back up, `kest check` never ended, and a bound on the compiler's work did not end it.

### Changed

- **A promise that the second of two functions breaks is said at the line,** with `K0402`. It came out as a fault of the compiler.
- **A call in a block is judged by argument** ([#581](https://github.com/Rawframe-Project/kest/pull/581), [#578](https://github.com/Rawframe-Project/kest/issues/578)). 0.21.0 refused this, since the world has an older `[text]`:

  ```kest
  scratch {
      let found: [text] = array()
      gather(world, found)      // for name in world.names { push(into, name) }
  }
  ```

  Which of its arguments a function puts things into is read off its body and those of the functions it calls, and only those have to be the block's.
- **`K0507` shows two more places for a call:** the older argument, and the line of the function that puts something into it.

**How it was found.** The verifier is to prove over the bytecode, by itself, what the compiler proves over the source. The one that does ([#575](https://github.com/Rawframe-Project/kest/issues/575)) is written and comes with a later release. Run beside the compiler of 0.21.0 it disagreed with it on the first of these, and what was looked at then showed the other two. The random programs of blocks have the shapes of all three now. On this release the two judges agree on 24,000 of them, each working alone.

### What to do when taking it

- **Run `kest check` on every program with a `scratch` block.**
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The profile is `kest-det 13`, the ABI version 5, the JSON schema 4 and the edition 2026, all as in 0.21.0.

## [0.21.0](https://github.com/Rawframe-Project/kest/compare/v0.20.0...v0.21.0) (2026-12-25)

**Take this release if a program of yours uses `scratch`, or if you compile Kest that somebody else wrote.** A `scratch` block could leave an older array on memory that the block had given back, and a long file could hold the compiler for seconds.

### Security

- **A `scratch` block no longer leaves anything on memory it gave back** ([#574](https://github.com/Rawframe-Project/kest/pull/574), [#571](https://github.com/Rawframe-Project/kest/issues/571)). In 0.17.0 through 0.20.0 this printed another value's text:

  ```kest
  let names: [text] = ["first", "second"]
  scratch {
      let all = [names]
      all[0][0] = "made {n} here"
  }
  // ... another block makes some text ...
  io.print(names[0])     // printed "other 0 199"
  ```

  A program is touched where a block reaches an older array or store through something it made itself: a list, a struct, an enum or an optional that holds the older one. It could be grown there, or be given what the block made. Such a program answers rightly now, or is refused with `K0507`.
- **Compiling takes the time of the file's length** ([#558](https://github.com/Rawframe-Project/kest/pull/558)). Several stages went over everything before them for each line, so ten times the lines took a hundred times as long, and a server could hold a player's machine with a file it sends. 10,000 lines of `x = y` and `y = x` in one function took 19 thousand million instructions of the processor, and take 202 million. What is still a walk through a list is counted as work, so a ceiling on work bounds the time of it. Programs compile to the code they did.

### Breaking

- **A block refuses some programs it took** ([#574](https://github.com/Rawframe-Project/kest/pull/574)). Two shapes do that:
  - *What is read back out of a list the block made may not leave the block,* also where it was there before. Take it from where it was: `best = world.names[at]`, and not `best = found[at]`.
  - *A call that puts something into a container may not be handed an older one of that type beside the block's,* though it only reads the older one. `gather(world.names, found)` is refused, and so is `gather(world, found)` where `world` has a `[text]`. Write its lines in the block itself:

    ```kest
    scratch {
        let found: [text] = array()
        for name in world.names {
            push(found, name)
        }
    }
    ```

  The edition stays 2026. A mend of a promise that let a program read memory given back holds in every edition, since under an old one the hole would have to stay open.
- **The profile is `kest-det 13`** ([#572](https://github.com/Rawframe-Project/kest/pull/572)), for the answer put right below.

### Fixed

- **A run in an array's element is read after its index is worked out** ([#572](https://github.com/Rawframe-Project/kest/pull/572), [#570](https://github.com/Rawframe-Project/kest/issues/570)). In `xs[2].run[f(...)]`, where `f` was handed `xs` inside an enum, an optional or a struct and grew it, the read went to the place the array had left, and gave an old value. `xs[2].grid[j][f(xs)]` was read before `f` ran. Some right programs of this kind were refused with `K0411`.
- **A promise is held under `try` by `kest check` too** ([#572](https://github.com/Rawframe-Project/kest/pull/572)): a call under `try` that allocates, in a body that promises `no.alloc`, was said only by a build.
- **`kest check` and the editor say every error a build says** ([#577](https://github.com/Rawframe-Project/kest/pull/577), [#576](https://github.com/Rawframe-Project/kest/issues/576)). A block that lets something out (`K0507`) and a body past a limit (`K0502`) were said only by `run` and `build`. It takes 1 to 3 milliseconds more on a file of a thousand lines.

### Changed

- **More right programs with `scratch` are taken** ([#574](https://github.com/Rawframe-Project/kest/pull/574)). An older array may be grown in a block, and stands when the block ends. A call is judged by what its body does, and no longer by whether it promises `no.alloc`. Of 3,000 random programs of blocks in blocks 968 run rightly, where 364 did.
- **Ordinary programs compile faster** ([#558](https://github.com/Rawframe-Project/kest/pull/558)). 100,000 lines take 29% fewer instructions, and one generic function used at 3,200 types 75% fewer.
- **What may have been meant by a wrong name** is said for the first 64 of them in a build. Every wrong name is still reported.

### What to do when taking it

- **Run `kest check` on every program with a `scratch` block.** What is refused says what to write instead.
- **Look at replays and saves, and write `kest-det 13`** in every `kest.project` that names a profile. Only a program that reads a run in an array's element by an index that changes the array answers otherwise.
- **Leave room in a ceiling on work.** The count is a little higher, and `kest check` counts the compiling too.
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The ABI version is 5, the JSON schema 4 and the edition 2026, all as in 0.20.0.

## [0.20.0](https://github.com/Rawframe-Project/kest/compare/v0.19.0...v0.20.0) (2026-12-24)

**Take this release.** Two kinds of program could answer wrongly in every release before it, on every platform, without a word: one that assigns a parameter, and one where a name in a function is a constant's, a module's or another function's too.

### Fixed

- **A parameter assigned from another name was read as that name everywhere in its body** ([#560](https://github.com/Rawframe-Project/kest/pull/560), [#559](https://github.com/Rawframe-Project/kest/issues/559)). This gave `b` back whatever it was asked, so `least(1, 5)` was 5:

  ```kest
  fn least(a: i32, b: i32) -> i32 {
      if b < a {
          a = b
      }
      return a
  }
  ```

  The machine and the C were wrong alike, from v0.0.1 to v0.19.0. A program is touched where all of these hold:
  - a parameter, or a field of one, is assigned from another name (`a = b`), in one place of its body;
  - it is read before that place, or where the assignment was passed over: under an `if`, in a loop;
  - neither holds a reference, a text or an array.

  Assigning a number or a sum was right, and so was an assignment that comes before every read. Nothing in the standard library, the examples or the benchmarks was touched.
- **A name in a function that a constant has too was read as the constant** ([#562](https://github.com/Rawframe-Project/kest/pull/562), [#561](https://github.com/Rawframe-Project/kest/issues/561)). With `const N: i32 = 5` in the module, this gave 6 whatever it was asked:

  ```kest
  fn more(N: i32) -> i32 {
      return N + 1
  }
  ```

  A program is touched where a parameter, a `let`, or a name that a `for`, a `match` or an `if let` binds is also the name of a constant, and stands in a sum, a product, a conversion or an index, or has a field or an element read from it. `return N` alone was right. Some right programs were refused as well: `xs[N]` was held to the constant's value and said to be out of range (`K0315`). Read the wrong way like it, and right now:
  - a field of a local with the name of a module that has a constant so called: `math.PI` of a local `math`;
  - a field with the name a case of its own type has;
  - a function handed in under a name that is taken, `hash`, `math.abs`, a struct's or one of the file's: the call was of the other one, or refused;
  - a call beside a number of the same name, `let twice = 0` and `twice(n)`, with two such functions in the file;
  - `x.f(a)` in a generic used with several types, where the file declares a function with one of the language's own names, such as `hash` or `len`: the copy for one type called what the copy before it did. With `hash(n: i32)` in the file, `x.hash()` of an `i64` answered with that one, and nothing was said; an array of another type was refused (`K0411`).
- **Building with clang-cl** ([#548](https://github.com/Rawframe-Project/kest/pull/548)). The library, the command line and the C that Kest writes build with it.

**How the search went on.** The machine and the generated C are written from the same body, so holding one to the other could not show either. Random programs are now written in Python too and held to what Python answers, with the compiler's rewriting and without. They write names from names by every way there is to write one, and most of their names are a constant's too. With 0.19.0 none of the first 150 got through: 59 answered wrongly and 91 were refused. All are right now, and so were more than 7,000 others on x86-64 and arm64, more than 400 of them as C.

### Changed

- **An index written more than once is worked out once** ([#556](https://github.com/Rawframe-Project/kest/pull/556)). `grid[y * width + x]` read and written in one turn is one product and one sum in the machine. It stops where it did, and spends the same fuel. A loop that reads two arrays at such indexes runs 18% fewer instructions, and takes 11% less time on x86-64 and 6% less on an Apple M5 Pro. No benchmark is slower.

### What to do when taking it

- **Look at replays and saves, and write `kest-det 12`** in every `kest.project` that names a profile. A game with neither of the two answers as it did.
- **Rename a name in a function that hid nothing and does now.** After `let math = r * 2.0`, `math.PI` is refused (`K0307`), and beside a parameter `len` that is a function, `len(xs)` is that function.
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.
- **If you write a machine's `stack_slots` yourself,** a function may want up to 16 slots more. A host that asks `kest_needs` is told.
- **If you cannot take it now,** copy a parameter into a `let` and assign that, and give no name in a function a spelling that a constant, a module, a type or a function has.

The profile is `kest-det 12`. The ABI version (5), the JSON schema (4) and the edition (2026) are what they were.

## [0.19.0](https://github.com/Rawframe-Project/kest/compare/v0.18.0...v0.19.0) (2026-12-24)

**This release mends wrong numbers that 0.18.0 gives without a word.** They come from a few ways of writing a number down, and no diagnostic told of them. So take it soon, and read the next part. It also makes sums of floats and small arrays faster: a program that lives on them takes up to 23% less time in the machine on arm64, and about as much fewer cycles on x86-64.

### Wrong numbers, mended

- **A value written where an optional is wanted** ([#550](https://github.com/Rawframe-Project/kest/pull/550)). It was worked out as the optional and not as what the optional holds:
  - `-x` as an `f32?` or an `f64?` negated the bits of the number: 1.5 came out as -3.0, and `-0.5` as -8.0.
  - `0.1` as an `f32?` kept the bits of an `f64`. The machine and the generated C could even answer differently.
  - `~5` as a `u8?` was `18446744073709551610`.
  - A `-` that has to stop, as of the least `i8`, did not.
  - An array such as `[0.5, 0.25]` as a `[f32]?` did not build at all, with `K0411` or `K0505`.

  It happened in a `let`, an argument, a `return`, a field and any other place with an optional type. A value that was put into a variable of its own type first was right.
- **What is worked out while compiling** ([#551](https://github.com/Rawframe-Project/kest/pull/551)):
  - `~` of a written `u8`, `u16` or `u32`: `let a = ~u16(13213)` held `18446744073709538402` and not 52322. `~` of a variable was right.
  - `<`, `<=`, `>` and `>=` of two `u64` in a `const`, once one of them is 2^63 or above: the largest `u64` was not greater than 1.
  - Text with a nought byte, compared in a `const`: `"a\0b" == "a\0c"` was true.
- **`f32(n)` of an `i64` or a `u64`** ([#551](https://github.com/Rawframe-Project/kest/pull/551)). It was rounded twice, everywhere, and next to half way between two `f32` gave the one beside the nearest: 18014399583223809 became 18014398509481984 and not 18014400656965632. Only numbers of 2^53 and above can be hit.
- **An `f32` next to half way between two** ([#549](https://github.com/Rawframe-Project/kest/pull/549)). It was rounded twice and could be the one beside the nearest: `1.0000001788139343` is one such. `text.real` could be off for long spellings, so a number out of a document and the same one in a source file could differ. Both give the nearest now.
- **A number of more than 768 digits, on Windows** ([#549](https://github.com/Rawframe-Project/kest/pull/549)). Its last bit could be another than on Linux, because Microsoft's C library drops what comes after. Kest reads and writes numbers itself now, alike everywhere.

**How far the search went.** The machine and the generated C were held to each other before, and that says nothing where both give the same wrong number. Now each answer is held to one reckoned outside Kest, in whole numbers and fractions: every operator and conversion over the borders of every type, 25,683 of them, as a constant, in the machine and as compiled C, and 3,000 random programs that work one expression out in thirteen places where a value can stand. None is wrong any more. The verifier refused each of the arrays above before it ran, so none of this was a way into memory.

### What to do when taking it

- **Look at replays and saves, and write `kest-det 11`** in every `kest.project` that names a profile. The profile moves because of the numbers above. A game that wrote none of them answers as it did.
- **If you build with clang and flags of your own, look at them.** With `-fdenormal-fp-math=preserve-sign`, C written by 0.18.0 can answer wrong bits without a word: a program that halves the constant `1e-310` prints nought, and the machine the right number. Numbers that small, under about `2.2e-308`, are the ones it loses.
- **Take these flags off Kest's sources and off the C it writes:** `-ffp-contract=fast`, `-ffp-model=fast`, `-fdenormal-fp-math` and the single flags of the `-ffast-math` group, such as `-fno-honor-nans`. A library built with one that changes its arithmetic does not start a machine now, and such C does not bind; both say so with `K0674` ([#544](https://github.com/Rawframe-Project/kest/pull/544)). Every other file of a game may keep them, and `-march=native` is safe.
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.
- **If you write a machine's `stack_slots` yourself and call `text.real`,** give it 30 slots more. A host that asks `kest_needs` is told.

The profile is `kest-det 11`. The ABI version (5), the JSON schema (4) and the edition (2026) are what they were.

### Beside Lua and Luau

0.18.0 stands beside this release, from the same sitting; tables of two releases cannot be compared. Less is better. Each figure is the middle of all rounds, with the engines in random order in each. Bold is where this release is behind: the machine against Lua and Luau's interpreter, compiled Kest against Luau's native code. Luau is 0.747 at `-O2`, Lua 5.4.9. A dash is a bench that engine does not run.

**arm64:** Apple M5 Pro, macOS, Kest built by Apple clang 21.0.0. Milliseconds, fifteen rounds, at a load between 2 and 4. The first ten benches are Luau's own, timed inside the program; the last six are the time of the whole process.

The machine:

| bench | Lua | Luau | machine, 0.18.0 | machine, 0.19.0 |
| --- | ---: | ---: | ---: | ---: |
| `binarytrees` | 14.9 | 11.8 | 11.9 | 11.1 |
| `fannkuch` | 5.01 | 5.89 | 4.21 | 4.15 |
| `life` | 29.4 | 30.1 | 17.6 | 17.6 |
| `mandel` | 42.5 | 22.1 | 2.10 | 2.07 |
| `matrixmult` | - | 7.28 | 4.49 | 3.75 |
| `nbody` | 15.0 | 11.4 | 9.23 | 7.47 |
| `pcmmix` | - | 2.76 | 3.01 | **3.01** |
| `qsort` | - | 44.7 | 24.5 | 24.7 |
| `spectralnorm` | 6.89 | 3.43 | 4.84 | **3.74** |
| `trig` | - | 7.06 | 6.98 | 7.03 |
| `kernel` | 29.9 | 59.9 | 16.6 | 16.1 |
| `control` | 35.6 | 37.7 | 22.7 | 22.6 |
| `graph` | 6.80 | 8.15 | 3.71 | 3.61 |
| `words` | 14.2 | 13.0 | 5.52 | 5.65 |
| `rules` | 185 | 181 | 99.7 | 101 |
| `bodies` | 69.6 | 89.6 | 34.6 | 30.3 |

Compiled:

| bench | Luau native | compiled, 0.18.0 | compiled, 0.19.0 |
| --- | ---: | ---: | ---: |
| `binarytrees` | 8.95 | 6.96 | 6.34 |
| `fannkuch` | 2.33 | 1.03 | 1.04 |
| `life` | 11.1 | 6.62 | 6.61 |
| `mandel` | 15.2 | 0.29 | 0.29 |
| `matrixmult` | 3.59 | 1.20 | 1.19 |
| `nbody` | 3.84 | 0.83 | 0.84 |
| `pcmmix` | 0.25 | 0.16 | 0.16 |
| `qsort` | 22.8 | 9.03 | 8.93 |
| `spectralnorm` | 0.58 | 0.27 | 0.27 |
| `trig` | 2.71 | 1.51 | 1.51 |
| `kernel` | 13.9 | 2.32 | 2.31 |
| `control` | 14.7 | 3.98 | 3.94 |
| `graph` | 5.81 | 2.33 | 2.33 |
| `words` | 12.4 | 4.56 | 4.63 |
| `rules` | 61.3 | 18.8 | 18.9 |
| `bodies` | 28.9 | 5.77 | 5.79 |

**x86-64:** AMD Ryzen 9 9950X, Linux under WSL 2, Kest built by clang 20.1.2 and by gcc 14.2.0. Millions of cycles of the whole process outside the kernel, fifteen rounds. It is cycles and not time because the PC was in use, by builds and other programs, at a load between 5 and 8.

The machine:

| bench | Lua | Luau | clang, 0.18.0 | clang, 0.19.0 | gcc, 0.18.0 | gcc, 0.19.0 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 3481 | 2228 | 2643 | **2468** | 2445 | **2364** |
| `fannkuch` | 1113 | 970 | 756 | 772 | 826 | 810 |
| `life` | 7192 | 5868 | 3167 | 3133 | 3318 | 3262 |
| `mandel` | 8894 | 4254 | 404 | 402 | 403 | 398 |
| `matrixmult` | - | 1654 | 875 | 812 | 1024 | 856 |
| `nbody` | 3480 | 2429 | 1782 | 1373 | 1715 | 1474 |
| `pcmmix` | - | 767 | 669 | 626 | 667 | 717 |
| `qsort` | - | 6556 | 4622 | 5047 | 4928 | 5000 |
| `spectralnorm` | 1551 | 878 | 1010 | 832 | 1031 | 832 |
| `trig` | - | 1917 | 1484 | 1561 | 1507 | 1579 |
| `kernel` | 271 | 244 | 103 | 119 | 119 | 115 |
| `control` | 333 | 314 | 165 | 170 | 176 | 170 |
| `graph` | 49.0 | 33.6 | 18.7 | 19.5 | 19.5 | 17.7 |
| `words` | 85.4 | 74.9 | 31.0 | 27.6 | 28.4 | 29.2 |
| `rules` | 2215 | 1406 | 822 | 812 | 781 | 884 |
| `bodies` | 758 | 636 | 294 | 247 | 262 | 239 |

Compiled:

| bench | Luau native | clang, 0.18.0 | clang, 0.19.0 | gcc, 0.18.0 | gcc, 0.19.0 |
| --- | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 1935 | 1593 | 1583 | 1588 | 1580 |
| `fannkuch` | 434 | 189 | 180 | 177 | 191 |
| `life` | 2082 | 1048 | 1148 | 1142 | 1224 |
| `mandel` | 3354 | 207 | 204 | 252 | 248 |
| `matrixmult` | 766 | 303 | 294 | 293 | 294 |
| `nbody` | 871 | 179 | 184 | 184 | 182 |
| `pcmmix` | 108 | 34.5 | 33.2 | 35.1 | 43.3 |
| `qsort` | 4568 | 1897 | 1659 | 1831 | 1769 |
| `spectralnorm` | 174 | 95.4 | 87.2 | 131 | 130 |
| `trig` | 848 | 400 | 410 | 407 | 408 |
| `kernel` | 108 | 15.0 | 11.3 | 14.0 | 18.2 |
| `control` | 121 | 30.6 | 30.6 | 29.3 | 30.2 |
| `graph` | 30.2 | 8.38 | 8.76 | 11.7 | 11.3 |
| `words` | 75.9 | 22.9 | 23.9 | 21.6 | 22.3 |
| `rules` | 674 | 146 | 146 | 132 | 150 |
| `bodies` | 278 | 38.3 | 43.2 | 36.4 | 34.9 |

- **On arm64 the machine is behind Luau's interpreter on two of sixteen,** `pcmmix` and `spectralnorm`, by 9% each, where 0.18.0 was behind on three and on `spectralnorm` by 41%. It is ahead of Lua 5.4 on every bench there.
- **What gained most there:** `spectralnorm` takes 23% less time, `nbody` 19%, `matrixmult` 17%, `bodies` 13% and `binarytrees` 7%, and compiled `binarytrees` 9%. Nothing is slower by more than 3%.
- **On x86-64 it is behind on one,** `binarytrees`, by 11% with clang and 6% with gcc, where 0.18.0 was by 19% and 10%. On `spectralnorm`, where 0.18.0 was behind by 15% and 17%, it is ahead by 5% with either compiler.
- **What gained most there,** with clang and with gcc: `nbody` takes 23% and 14% fewer cycles, `spectralnorm` 18% and 19%, `bodies` 16% and 9%, `matrixmult` 7% and 16%.
- **Compiled Kest is ahead of Luau's native code** on all sixteen, on both processors and with every compiler tried.
- **What is slower than in 0.18.0, on x86-64,** each by 41 runs of it alone: `qsort` in the machine built by clang, by 7%, and `fannkuch` and `bodies` compiled by gcc, by 11% and 7%. The two compiled ones run the same instructions as before, which lie elsewhere: moved by 16 bytes at a time within a cache line, the same `fannkuch` takes 177 to 198 million cycles in either release.
- **The shorter benches of the x86-64 tables swing,** since the PC was in use: compiled `kernel` with gcc and `pcmmix` with gcc look 30% and 23% slower there and are within 3% of 0.18.0 in 41 runs alone. `kernel` in clang's machine, which 0.18.0 had made slower, takes 8% fewer cycles than in 0.18.0 by the same count ([#538](https://github.com/Rawframe-Project/kest/issues/538)).
- `agents`, the seventeenth bench, has no counterpart in the other languages, and is where it was on arm64, within 2%.

### Breaking

- **The profile is `kest-det 11`,** for the wrong numbers above.
- **A build whose flags change its arithmetic is refused as it starts** ([#544](https://github.com/Rawframe-Project/kest/pull/544)). 0.18.0 refused the flags a compiler has a name for as it compiles. clang has none for the others, so a machine works out seven small pieces of arithmetic as it starts, and compiled C as it is bound, and each comes out otherwise under one of these flags. A flag that changes nothing on that processor passes. A flag given to another source of Kest than `src/vm.c` alone is not seen, so give them all one set.

### Changed

- **A number is written in a sixth of the time or less** ([#549](https://github.com/Rawframe-Project/kest/pull/549)), in a hole of a string and everywhere else: 95 nanoseconds where it took 632, for a number like `9999.5`. Reading one takes as long as before, but for the very smallest there are, and `text.real` is slower next to half way between two `f32` and for very large and small numbers.
- **`std.decimal`** is a new module of the library, which `text.real` asks for the spellings that are hard to settle. A program has no need to import it.
- `kest call` takes an argument as small as `1e-310`, and refuses `nan(0x1)`.
- **A sum of floats changes its variable where it is** ([#544](https://github.com/Rawframe-Project/kest/pull/544)). A loop that adds up the products of two arrays takes four instructions of the machine a turn where it took six, and one that adds up an array three where it took four. It is so in `f64` and in `f32`. The product is rounded before it is added, as before.
- **A small place is cleared without a call** ([#545](https://github.com/Rawframe-Project/kest/pull/545)). Most places the heap hands out are the head of an array or a few elements, and for those the call took longer than the writing. A program that makes many small arrays gains by it.
- **clang keeps the address of the machine's table of instructions in a register** ([#544](https://github.com/Rawframe-Project/kest/pull/544)). It did or did not by what else had changed, and where it did not, every instruction was one longer.

## [0.18.0](https://github.com/Rawframe-Project/kest/compare/v0.17.2...v0.18.0) (2026-12-24)

This release makes the machine much faster on arm64, 31% less time over seventeen benches and 59% less on the best of them, and it closes two ways in which a program could answer other bits without a word: a compiler told that arithmetic may be fast, and a host's thread told to round or flush. Both change what some hosts see, so read the next part.

What to do when taking it:

- **Take `-ffast-math` and its kin off Kest.** The library and the C that `kest emit --c` writes refuse to compile under `-ffast-math`, `-ffinite-math-only` and `/fp:fast`, with GCC under the single flags of that group, and on the x87 of 32-bit x86, where `-msse2 -mfpmath=sse` is the way out ([#533](https://github.com/Rawframe-Project/kest/pull/533)). Every other file of a game may keep them. In CMake: `set_source_files_properties(game.c PROPERTIES COMPILE_OPTIONS -fno-fast-math)`.
- **Look at your host functions declared `deterministic`.** They are called in the mode the profile is worked out in: rounding to the nearest, flushing nothing, with no trap the host switched on. What one makes of that mode is dropped when it returns ([#540](https://github.com/Rawframe-Project/kest/pull/540), [#543](https://github.com/Rawframe-Project/kest/pull/543)). Every other host function runs in the host's own mode, as before.
- **Look at replays and saves of a host that changed its thread's mode,** by `fesetround`, by a library that flushes small numbers, or by linking with `-ffast-math`. A program there answers what it answers everywhere else now. On any other host no answer changes.
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.

The ABI version (5), the JSON schema (4), the deterministic profile (`kest-det 10`) and the edition (2026) are what they were: the profile did not count a host with a changed mode before, so nothing it promised has moved.

### Beside Lua and Luau

0.17.2 stands beside this release, from the same sitting; tables of two releases cannot be compared. Less is better. Each figure is the middle of all rounds, with the engines in random order in each. Bold is where this release is behind: the machine against Lua and Luau's interpreter, compiled Kest against Luau's native code. Luau is 0.747 at `-O2`, Lua 5.4.9. A dash is a bench that engine does not run.

**arm64:** Apple M5 Pro, macOS, Kest built by Apple clang 21.0.0. Milliseconds, fifteen rounds, at a load between 2 and 5. The first ten benches are Luau's own, timed inside the program; the last six are the time of the whole process.

The machine:

| bench | Lua | Luau | machine, 0.17.2 | machine, 0.18.0 |
| --- | ---: | ---: | ---: | ---: |
| `binarytrees` | 16.0 | 12.4 | 14.4 | **12.5** |
| `fannkuch` | 5.27 | 6.30 | 7.67 | 4.42 |
| `life` | 30.7 | 31.7 | 27.9 | 18.4 |
| `mandel` | 45.4 | 22.9 | 4.38 | 2.20 |
| `matrixmult` | - | 7.51 | 5.42 | 4.70 |
| `nbody` | 15.9 | 11.9 | 11.0 | 9.79 |
| `pcmmix` | - | 2.88 | 3.35 | **3.17** |
| `qsort` | - | 47.1 | 43.4 | 25.8 |
| `spectralnorm` | 7.11 | 3.55 | 5.22 | **5.05** |
| `trig` | - | 7.33 | 8.06 | 7.27 |
| `kernel` | 30.6 | 64.1 | 43.1 | 17.6 |
| `control` | 37.2 | 39.4 | 39.4 | 23.6 |
| `graph` | 7.11 | 8.81 | 6.23 | 3.98 |
| `words` | 14.8 | 13.9 | 6.51 | 5.95 |
| `rules` | 196 | 194 | 172 | 105 |
| `bodies` | 73.1 | 96.1 | 71.6 | 36.1 |

Compiled:

| bench | Luau native | compiled, 0.17.2 | compiled, 0.18.0 |
| --- | ---: | ---: | ---: |
| `binarytrees` | 9.34 | 7.27 | 7.34 |
| `fannkuch` | 2.45 | 1.08 | 1.09 |
| `life` | 11.8 | 6.89 | 6.89 |
| `mandel` | 15.8 | 0.30 | 0.30 |
| `matrixmult` | 3.77 | 1.27 | 1.27 |
| `nbody` | 4.08 | 0.87 | 0.87 |
| `pcmmix` | 0.25 | 0.17 | 0.17 |
| `qsort` | 23.8 | 9.55 | 9.57 |
| `spectralnorm` | 0.60 | 0.28 | 0.28 |
| `trig` | 2.87 | 1.57 | 1.56 |
| `kernel` | 14.5 | 2.57 | 2.51 |
| `control` | 15.5 | 4.29 | 4.32 |
| `graph` | 6.33 | 2.51 | 2.49 |
| `words` | 12.9 | 4.86 | 4.93 |
| `rules` | 64.7 | 19.8 | 19.9 |
| `bodies` | 30.9 | 6.35 | 6.39 |

**x86-64:** AMD Ryzen 9 9950X, Linux under WSL 2, Kest built by clang 20.1.2 and by gcc 14.2.0. Millions of cycles of the whole process outside the kernel, eleven rounds. It is cycles and not time because the PC was in use, by builds and other programs, at a load between 4 and 9.

The machine:

| bench | Lua | Luau | clang, 0.17.2 | clang, 0.18.0 | gcc, 0.17.2 | gcc, 0.18.0 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 3935 | 2508 | 2774 | **2906** | 2828 | **2699** |
| `fannkuch` | 1240 | 1023 | 862 | 839 | 842 | 842 |
| `life` | 7536 | 6344 | 3301 | 3365 | 3492 | 3447 |
| `mandel` | 10295 | 4535 | 581 | 414 | 420 | 424 |
| `matrixmult` | - | 1886 | 956 | 992 | 1046 | 1055 |
| `nbody` | 4067 | 2581 | 1741 | 1796 | 1761 | 1777 |
| `pcmmix` | - | 815 | 711 | 707 | 729 | 695 |
| `qsort` | - | 6759 | 6070 | 4648 | 5210 | 5119 |
| `spectralnorm` | 1693 | 945 | 1126 | **1116** | 1214 | **1247** |
| `trig` | - | 2148 | 1687 | 1675 | 1647 | 1665 |
| `kernel` | 330 | 260 | 127 | 130 | 126 | 128 |
| `control` | 336 | 334 | 173 | 177 | 173 | 171 |
| `graph` | 62.3 | 42.8 | 26.9 | 22.5 | 24.5 | 24.5 |
| `words` | 115 | 91.5 | 40.5 | 39.6 | 37.6 | 37.1 |
| `rules` | 3050 | 2421 | 888 | 876 | 841 | 891 |
| `bodies` | 1047 | 742 | 315 | 312 | 297 | 301 |

Compiled:

| bench | Luau native | clang, 0.17.2 | clang, 0.18.0 | gcc, 0.17.2 | gcc, 0.18.0 |
| --- | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 2236 | 1863 | 1914 | 1931 | 1879 |
| `fannkuch` | 460 | 191 | 194 | 181 | 182 |
| `life` | 2261 | 1209 | 1193 | 1341 | 1312 |
| `mandel` | 3623 | 206 | 208 | 253 | 255 |
| `matrixmult` | 799 | 304 | 307 | 298 | 299 |
| `nbody` | 878 | 199 | 193 | 199 | 186 |
| `pcmmix` | 109 | 36.2 | 35.0 | 44.5 | 44.1 |
| `qsort` | 4848 | 1911 | 2047 | 1962 | 1946 |
| `spectralnorm` | 177 | 98.9 | 95.5 | 135 | 133 |
| `trig` | 971 | 432 | 438 | 430 | 442 |
| `kernel` | 119 | 15.3 | 15.1 | 18.3 | 19.0 |
| `control` | 124 | 30.9 | 31.1 | 29.8 | 30.4 |
| `graph` | 31.0 | 9.24 | 8.92 | 12.1 | 11.8 |
| `words` | 87.9 | 29.8 | 30.7 | 28.8 | 29.3 |
| `rules` | 929 | 171 | 164 | 165 | 163 |
| `bodies` | 360 | 47.2 | 47.7 | 43.9 | 44.3 |

- **The machine is behind on three of sixteen on arm64,** `spectralnorm` by 42%, `pcmmix` by 10% and `binarytrees` by 1%, where it was behind on seven. It is ahead of Lua 5.4 on every bench there now.
- **On x86-64 it is behind on two,** `binarytrees` and `spectralnorm`, with either compiler, as before.
- **Compiled Kest is ahead of Luau's native code** on all sixteen, on both processors and with every compiler tried.
- **What is slower than in 0.17.2:** the machine built by clang on x86-64, on `kernel` and `nbody`. The table says 3% for each; 41 runs of those two alone say 12% and 7%. They do the same work as before, and what changed is where their instructions lie in the processor's cache ([#538](https://github.com/Rawframe-Project/kest/issues/538)). With GCC and in compiled code nothing is slower by more than the figures swing.
- `agents`, the seventeenth bench, has no counterpart in the other languages. The machine takes 37% less time for it on arm64.

### Breaking

- **Fast arithmetic is refused** ([#533](https://github.com/Rawframe-Project/kest/pull/533)). Under it a C compiler may reorder a sum, drop a minus nought and take it that every number is one, and two peers of one game drift apart. clang has no name for the single flags of the group and for `-ffp-model=fast`, so those still build, and are as wrong; the page on release builds names them.
- **A program works its numbers out in one mode whatever the host's thread is in** ([#540](https://github.com/Rawframe-Project/kest/pull/540)), on x86-64 and arm64, in the machine and in compiled code. A call and a build take the profile's mode on where the thread has another, and give the host's back on every way out. Numbers are read from text and written as text in it too. On 32-bit x86 and other processors nothing is promised of a thread whose mode was changed. It costs 1 to 2 ns at each call of a host function on x86-64 and under 1 ns on an M5 Pro; one declared `deterministic` pays a few cycles more on x86.

### Fixed

- **A host finds its own rounding again** after a function declared `deterministic` that changed it ([#543](https://github.com/Rawframe-Project/kest/pull/543)).

### Changed

- **A jump on a comparison is a branch** ([#536](https://github.com/Rawframe-Project/kest/pull/536)). clang had made a choice between two addresses of it, and the next instruction then waited for what was compared, at every jump. On an M5 Pro `mandel`, `kernel` and `bodies` take 42 to 45% fewer cycles by this alone, `qsort` 36%, `rules` and `agents` 29%, and `kernel` no longer swings from run to run. On x86-64 built by clang `mandel` takes about 30% fewer, `graph` and `qsort` about 15 to 25%.
- **An operand is read as one number** ([#537](https://github.com/Rawframe-Project/kest/pull/537)) on arm64, where clang had made two reads of it. `kernel` takes another 26% fewer cycles there, `control`, `fannkuch`, `life` and `rules` 16%.

## [0.17.2](https://github.com/Rawframe-Project/kest/compare/v0.17.1...v0.17.2) (2026-12-23)

This release is about speed again: the same programs, the same answers. Over seventeen benches on x86-64 the machine takes 13% fewer cycles than 0.17.1 built with clang and 10% fewer built with gcc, and compiled Kest 15% and 13% fewer. On arm64 the machine takes 5% less time and compiled Kest 19% less. A few benches are slightly slower; they are named below.

What to do when taking it:

- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.
- **A host that binds `Math.sqrt`, `Math.floor` or `Math.ceil`** may stop. `std.math` asks a host for none of them any more ([#518](https://github.com/Rawframe-Project/kest/pull/518)); binding them does nothing.
- **Budgets** go further, since a program takes fewer steps. What a budget pays for is what it was.

A host that keeps to its declarations sees no answer change. The ABI version (5), the JSON schema (4), the deterministic profile (`kest-det 10`) and the edition (2026) are what they were.

### Beside Lua and Luau

0.17.1 stands beside this release, from the same sitting. **The tables of two releases cannot be compared:** they come from different days and different loads. This one also counts in another way than the last, by the middle of all rounds and not by the least, with the engines in random order in each round.

Less is better. Bold is where this release is behind: the machine against Luau's interpreter, compiled Kest against Luau's native code. Luau is 0.747 at `-O2`, Lua 5.4.9. A dash is a bench that engine does not run.

**x86-64:** AMD Ryzen 9 9950X, Linux under WSL 2, Kest built by clang 20.1.2 and by gcc 14.2.0. Millions of cycles of the whole process outside the kernel, nine rounds. It is cycles and not time because the PC was in use, with a load between 2 and 9: time swung by half, cycles by a few hundredths.

The machine:

| bench | Lua | Luau | clang, 0.17.1 | clang, 0.17.2 | gcc, 0.17.1 | gcc, 0.17.2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 4425 | 2673 | 3150 | **3042** | 2899 | **2877** |
| `fannkuch` | 1255 | 1026 | 913 | 858 | 920 | 844 |
| `life` | 7998 | 6375 | 4169 | 3349 | 4260 | 3613 |
| `mandel` | 10346 | 4519 | 813 | 580 | 733 | 420 |
| `matrixmult` | - | 2136 | 1407 | 994 | 1525 | 1110 |
| `nbody` | 4225 | 2614 | 2246 | 1736 | 2109 | 1801 |
| `pcmmix` | - | 823 | 726 | 734 | 788 | 740 |
| `qsort` | - | 7097 | 6363 | 5993 | 5556 | 5413 |
| `spectralnorm` | 1691 | 938 | 1142 | **1132** | 1224 | **1250** |
| `trig` | - | 2046 | 1689 | 1672 | 1737 | 1666 |
| `kernel` | 331 | 264 | 162 | 123 | 150 | 131 |
| `control` | 360 | 339 | 191 | 182 | 208 | 181 |
| `graph` | 62.0 | 45.2 | 26.1 | 25.9 | 25.0 | 25.0 |
| `words` | 118 | 96.6 | 43.0 | 41.5 | 38.3 | 39.0 |
| `rules` | 4186 | 2918 | 989 | 937 | 956 | 970 |
| `bodies` | 1240 | 1043 | 552 | 319 | 327 | 308 |

Compiled:

| bench | Luau native | clang, 0.17.1 | clang, 0.17.2 | gcc, 0.17.1 | gcc, 0.17.2 |
| --- | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 2315 | 2057 | 1939 | 1894 | 1965 |
| `fannkuch` | 451 | 209 | 191 | 207 | 180 |
| `life` | 2344 | 1440 | 1196 | 1508 | 1381 |
| `mandel` | 3629 | 322 | 209 | 343 | 252 |
| `matrixmult` | 810 | 315 | 307 | 317 | 301 |
| `nbody` | 925 | 490 | 196 | 569 | 195 |
| `pcmmix` | 112 | 37.0 | 36.6 | 46.4 | 45.5 |
| `qsort` | 5096 | 2122 | 2061 | 1996 | 2034 |
| `spectralnorm` | 175 | 222 | 101 | 172 | 133 |
| `trig` | 954 | 447 | 435 | 456 | 433 |
| `kernel` | 118 | 14.8 | 15.7 | 20.8 | 18.6 |
| `control` | 126 | 34.5 | 31.6 | 31.0 | 30.9 |
| `graph` | 31.4 | 9.46 | 9.63 | 12.2 | 12.2 |
| `words` | 94.5 | 32.0 | 31.3 | 30.0 | 29.4 |
| `rules` | 1842 | 205 | 178 | 191 | 174 |
| `bodies` | 450 | 51.1 | 52.2 | 57.2 | 45.4 |

**arm64:** Apple M5 Pro, macOS, Kest built by Apple clang 21.0.0. Milliseconds, eleven rounds, at a load between 2 and 8. The first ten benches are Luau's own, timed inside the program; the last six are the time of the whole process.

| bench | Lua | Luau | machine, 0.17.1 | machine, 0.17.2 | Luau native | compiled, 0.17.1 | compiled, 0.17.2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 15.5 | 12.4 | 14.2 | **14.4** | 9.35 | 7.23 | 7.25 |
| `fannkuch` | 5.28 | 6.30 | 8.07 | **7.66** | 2.46 | 1.14 | 1.10 |
| `life` | 30.6 | 31.7 | 30.8 | 27.9 | 11.8 | 7.45 | 6.94 |
| `mandel` | 44.9 | 23.1 | 5.21 | 4.40 | 15.9 | 1.14 | 0.30 |
| `matrixmult` | - | 7.57 | 6.64 | 5.46 | 3.79 | 1.27 | 1.27 |
| `nbody` | 15.7 | 12.0 | 12.4 | 11.1 | 4.08 | 1.99 | 0.87 |
| `pcmmix` | - | 2.88 | 3.36 | **3.36** | 0.25 | 0.17 | 0.17 |
| `qsort` | - | 47.5 | 44.9 | 43.5 | 23.9 | 10.0 | 9.47 |
| `spectralnorm` | 7.13 | 3.62 | 5.28 | **5.22** | 0.60 | 0.76 | 0.28 |
| `trig` | - | 7.27 | 8.08 | **8.05** | 2.87 | 1.59 | 1.56 |
| `kernel` | 31.5 | 64.5 | 43.5 | 43.1 | 14.7 | 2.67 | 2.75 |
| `control` | 37.5 | 39.7 | 42.0 | **39.8** | 15.8 | 4.68 | 4.52 |
| `graph` | 7.13 | 8.99 | 6.58 | 6.37 | 6.53 | 2.61 | 2.60 |
| `words` | 14.8 | 13.8 | 6.52 | 6.66 | 13.2 | 4.92 | 4.96 |
| `rules` | 194 | 194 | 174 | 174 | 65.0 | 21.1 | 20.0 |
| `bodies` | 72.3 | 96.3 | 77.1 | 72.2 | 31.4 | 6.64 | 6.44 |

`bodies` is new: four thousand bodies of `f32` and `i32` over a map of tiles. Each language does the same work and gives the same checksum, each in its own way: Kest reads a body out and writes it back whole, Lua and Luau write the fields that changed. `agents`, the seventeenth bench, has no counterpart in the other languages.

- **Compiled Kest is ahead of Luau's native code** on all sixteen benches, on both processors and with every compiler tried. 0.17.1 was behind on `spectralnorm`, on arm64 and on x86-64 built with clang.
- **The machine is ahead of Luau's interpreter** on fourteen of sixteen on x86-64, with either compiler, and on ten on arm64, where `control` is level.
- **Where the machine is behind Luau's interpreter:** `binarytrees` and `spectralnorm` on both processors, and on arm64 `fannkuch`, `pcmmix` and `trig`. These five are what the next release looks at.
- **Against Lua 5.4** the machine is behind on `fannkuch`, `kernel` and `control` on arm64, and on none on x86-64.
- **What is slower than in 0.17.1:** on arm64, over 101 runs of each, the machine takes 4% more cycles for `kernel` and 3% more for `words`. Compiled `kernel` takes 3% more time on arm64 and 7% more cycles on x86-64 built with clang. Everything else is within 4% of what it was, or faster.

### Fixed

- **The root, the floor and the ceiling are Kest's own** ([#518](https://github.com/Rawframe-Project/kest/pull/518)). A host that bound something else than the declaration said gets the right answers now. Functions that promise `no.host` may call them now, and what is built on them: `round`, `asin`, `acos` and `hypot`, and the lengths, directions and turns of `std.vec`, `std.turn` and `std.place`.
- **A function value that a host makes** of a function the program never uses as one runs, where it could be refused with `K0633` and called the compiler's fault ([#521](https://github.com/Rawframe-Project/kest/pull/521), [#522](https://github.com/Rawframe-Project/kest/pull/522)). It has the room the machine was given, as every call.

### Changed

- **A struct of `f32` and `i32` fields** ([#527](https://github.com/Rawframe-Project/kest/pull/527)), which is what most of a game is kept in, is read and written by short loops and not by a walk of its fields. `bodies`, a new bench of four thousand of them over a map of tiles, takes 13% fewer instructions with clang and 8% with gcc in the machine.
- **An element that is moved whole** ([#525](https://github.com/Rawframe-Project/kest/pull/525)), an `i32` or a struct of whole words, is moved without asking what it is. `kernel` takes 16% and 12% fewer, `nbody` 9% and 6%.
- **A cell of a grid** ([#520](https://github.com/Rawframe-Project/kest/pull/520)) is read by one instruction that knows how wide it is: `matrixmult` takes 30% and 28% fewer, `life` 23% and 17%.
- **A call of a host's function** ([#521](https://github.com/Rawframe-Project/kest/pull/521)) takes 83 instructions with clang and 91 with gcc, where it took 162 and 161.
- **A small call in compiled code** ([#526](https://github.com/Rawframe-Project/kest/pull/526)) is written down only when it stops: `spectralnorm` takes 46% and 35% fewer, `agents` 9% and 6%.
- **Compiled code keeps an `f32` as a `float`** ([#528](https://github.com/Rawframe-Project/kest/pull/528)), asks `i32` of a real once, and writes the size of an element as a number: with gcc `bodies` takes 18% fewer, `fannkuch` 12%, `matrixmult` 11%.
- **`f32` arithmetic in a machine built with clang on x86-64** ([#529](https://github.com/Rawframe-Project/kest/pull/529)) no longer waits for its operands to reach memory. `bodies` takes 38% fewer cycles, and 28% with clang-cl on Windows.
- **The words of an element** ([#532](https://github.com/Rawframe-Project/kest/pull/532)) are moved one at a time in a machine built with clang, which had joined two of them and waited for both. On x86-64 `kernel` takes 20% fewer cycles than in 0.17.1, where it took 12% fewer before.
- **The root, the floor and the ceiling** ([#518](https://github.com/Rawframe-Project/kest/pull/518)) cross to no host: `mandel` takes 47% fewer instructions in the machine and 70% fewer in compiled code, `nbody` 23% and 67%, with clang.
- **Ten instructions of the machine are gone** ([#524](https://github.com/Rawframe-Project/kest/pull/524)) with nothing in their place.

## [0.17.1](https://github.com/Rawframe-Project/kest/compare/v0.17.0...v0.17.1) (2026-12-23)

This release is about speed: the same programs, the same answers, fewer instructions. Over sixteen benches the machine runs 17% fewer instructions than 0.17.0 built with clang and 15% fewer built with gcc, and C written by `kest emit --c` 6% and 5% fewer.

What to do when taking it:

- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.
- **If you walk a program's functions with `kest_entry_name`,** expect names that end in ` known ` and a number. They are copies of a function made for the function it is handed ([#498](https://github.com/Rawframe-Project/kest/pull/498)). `kest_entry` and `kest_entry_of` answer as before.
- **Budgets** go further, since a program takes fewer steps. What a budget pays for is what it was.

Nothing a program answers changes. The ABI version (5), the JSON schema (4), the deterministic profile (`kest-det 10`) and the edition (2026) are what they were.

### Beside Lua and Luau

Milliseconds, the least of the rounds, less is better. Every engine ran once in a round, one after another. Bold is where Kest is behind: the machine against Luau's interpreter, compiled Kest against Luau's native code. Luau is 0.747 at `-O2`, Lua 5.4.9. A dash is a bench that engine does not run. The first ten are Luau's own benches, timed inside the program; the last five are the time of the whole process, reading the program included.

**x86-64:** AMD Ryzen 9 9950X, Linux under WSL 2. Kest built by clang 20.1.2 and by gcc 14.2.0. Five rounds, beside a C++ build that took six of the processor's sixteen cores.

| bench | Lua | Luau | machine, clang | machine, gcc | Luau native | compiled, clang | compiled, gcc |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 20.3 | 14.4 | **17.9** | **19.7** | 12.0 | 10.5 | 10.4 |
| `fannkuch` | 7.88 | 6.24 | 5.84 | 6.12 | 3.01 | 1.25 | 1.24 |
| `life` | 43.1 | 38.9 | 24.8 | 26.3 | 13.6 | 8.06 | 7.77 |
| `mandel` | 53.6 | 27.5 | 5.71 | 4.47 | 21.7 | 2.18 | 2.33 |
| `matrixmult` | - | 11.0 | 7.75 | 8.97 | 4.81 | 2.37 | 2.39 |
| `nbody` | 21.2 | 16.9 | 14.4 | 13.3 | 5.12 | 2.49 | 2.80 |
| `pcmmix` | - | 4.90 | 3.77 | 3.77 | 0.33 | 0.18 | 0.22 |
| `qsort` | - | 45.9 | 44.7 | 36.7 | 32.5 | 11.6 | 11.8 |
| `spectralnorm` | 9.20 | 6.29 | 5.87 | **6.38** | 1.16 | 1.05 | 0.75 |
| `trig` | - | 12.9 | 10.1 | 10.3 | 4.63 | 2.24 | 2.20 |
| `kernel` | 46.8 | 40.9 | 21.7 | 22.8 | 18.5 | 3.08 | 3.15 |
| `control` | 50.1 | 56.7 | 32.7 | 29.7 | 23.7 | 5.53 | 5.16 |
| `graph` | 8.11 | 7.27 | 4.91 | 3.93 | 6.45 | 2.11 | 2.87 |
| `words` | 15.3 | 15.8 | 8.21 | 8.04 | 15.3 | 6.74 | 6.79 |
| `rules` | 309 | 191 | 134 | 133 | 102 | 28.4 | 23.5 |

**arm64:** Apple M5 Pro, macOS. Kest built by Apple clang 21.0.0. Nine rounds, beside a shader compiler on one core, and at the end two tests and the system's indexing on three.

| bench | Lua | Luau | machine | Luau native | compiled |
| --- | ---: | ---: | ---: | ---: | ---: |
| `binarytrees` | 14.8 | 11.8 | **13.5** | 8.97 | 6.87 |
| `fannkuch` | 5.00 | 5.89 | **7.64** | 2.33 | 1.05 |
| `life` | 29.5 | 30.2 | 29.1 | 11.1 | 7.14 |
| `mandel` | 43.4 | 22.3 | 4.82 | 15.3 | 1.12 |
| `matrixmult` | - | 7.26 | 6.45 | 3.61 | 1.21 |
| `nbody` | 15.1 | 11.5 | **11.7** | 3.87 | 1.91 |
| `pcmmix` | - | 2.77 | **3.24** | 0.25 | 0.16 |
| `qsort` | - | 44.9 | 41.9 | 23.0 | 9.54 |
| `spectralnorm` | 6.89 | 3.38 | **5.09** | 0.58 | **0.76** |
| `trig` | - | 7.11 | **7.83** | 2.71 | 1.53 |
| `kernel` | 29.7 | 60.4 | 37.7 | 13.7 | 2.24 |
| `control` | 35.4 | 37.8 | **38.7** | 14.8 | 4.09 |
| `graph` | 6.81 | 8.18 | 5.40 | 5.75 | 2.32 |
| `words` | 13.9 | 13.0 | 6.00 | 12.1 | 4.61 |
| `rules` | 181 | 180 | 162 | 61.3 | 20.3 |

- **Compiled Kest is ahead of Luau's native code** on all fifteen benches on x86-64, with either compiler, and on fourteen on arm64. The one is `spectralnorm`, where the record of a small call is written at every turn ([#511](https://github.com/Rawframe-Project/kest/issues/511)).
- **The machine is ahead of Luau's interpreter** on fourteen of fifteen on x86-64 built with clang and on thirteen built with gcc, and on eight on arm64.
- **Where the machine is behind Luau's interpreter:** `binarytrees` on both processors with every compiler, `spectralnorm` on x86-64 built with gcc, by 1.5%, and on arm64 `spectralnorm` by half, `fannkuch`, `pcmmix`, `trig`, `control` and `nbody`. The arm64 processor runs both engines at nearly the same number of instructions a cycle, so there the time follows how many there are. A third of ours only move values. Naming their places in the instruction instead was tried, and did not pay ([#510](https://github.com/Rawframe-Project/kest/issues/510)), so the next release looks at what single instructions cost.
- **Against Lua 5.4** the machine is behind on `fannkuch`, `kernel` and `control` on arm64, and on none on x86-64.

### Changed

- **A function handed to another by its name** ([#498](https://github.com/Rawframe-Project/kest/pull/498)), as in `sort.by(xs, ascending)`, is known inside it. The call through the parameter becomes an ordinary one, and a short body is written into the loop. `qsort` takes 24% fewer instructions in the machine and about half in compiled code.
- **A piece of text or a whole word read out of an array** ([#513](https://github.com/Rawframe-Project/kest/pull/513)) by two locals is copied by an instruction that knows what it is. `qsort` takes another 13% fewer.
- **Real arithmetic on locals** ([#499](https://github.com/Rawframe-Project/kest/pull/499), [#512](https://github.com/Rawframe-Project/kest/pull/512)) and a local written into another take fewer instructions: `mandel` 15% and 7% fewer with clang, `nbody` 5% with the second.
- **Two values stored at once** ([#514](https://github.com/Rawframe-Project/kest/pull/514)), as a struct of two fields, go without a loop: `mandel` 7% and `spectralnorm` 6% fewer with clang.
- **`i8` to `u32` made of a real** ([#502](https://github.com/Rawframe-Project/kest/pull/502), [#509](https://github.com/Rawframe-Project/kest/pull/509)) is compiled to C without a branch, so mixing sound past the ends of sixteen bits costs no wrong guesses. `pcmmix`, compiled, takes a third of its time.
- **Arrays of a few wide elements take less memory** ([#501](https://github.com/Rawframe-Project/kest/pull/501)). The first `push` makes room for four elements wider than four bytes, not eight. `agents` holds 18.0 MB at its most where it held 24.4.
- **The machine's loop** ([#505](https://github.com/Rawframe-Project/kest/pull/505), [#507](https://github.com/Rawframe-Project/kest/pull/507)) carries less from one instruction to the next, and reaches each by one way. Every program gets some of it.

## [0.17.0](https://github.com/Rawframe-Project/kest/compare/v0.16.0...v0.17.0) (2026-12-23)

This release bounds how deep a program may nest, so that no source ends the compiler for want of stack, lets a generic give back what a function gives that gives nothing, and takes away the one way a `deterministic` program could answer from where the machine put its memory.

**Take it soon if you compile programs other people wrote,** in an editor, on a server, in a client or in a browser: what the entries under Security mend is in 0.16.0 and earlier.

What to do when taking it:

- **Run `kest check` over your programs.** The deepest of 3,571 real Kest files nests 24 deep, and the bound is 256, so written code passes. A generated sum of more than some 250 terms does not: write a `let` every 200 terms.
- **Look for generics handed a function that gives nothing.** One that would hold what it gives, as a `[T]`, a `T?` or a field, is refused with `K0356`. One that runs it goes on, and may now say `return run()`.
- **Look for arrays filled with `fit`.** It answers from the room the program asked for, with `array(n, v)` or `room(xs, n)`. A program that filled by `push`, cleared and then used `fit` had what the growth left over: ask for the room. `kest check` points at the local arrays that need it (`K0347`), and says nothing of one handed to a function, nor of a field or a parameter: look at those yourself.
- **Write `profile kest-det 10` in `kest.project`** once the replays and saves were looked at. A `deterministic` program answers differently only if it used `fit` that way.
- **Generate C again.** Write every file of `kest emit --c` with this release and build it against this library. A file written by another release is refused with `K0673`.
- **If you link `kest.wasm`'s sources into a module of your own,** give it a stack of 1 MB, first in memory: `-Wl,-z,stack-size=1048576 -Wl,--stack-first`.
- **If a thread of yours compiles,** it needs 512 KB of stack, and more in a build with sanitizers. [Embedding](https://github.com/Rawframe-Project/kest/blob/main/docs/user/embedding.md#budgets-cancelling-and-threads) has the numbers.

The ABI version (5), the JSON schema (4) and the edition (2026) are what they were. The deterministic profile is `kest-det 10`.

### Security

- **A long chain in the source ended the compiler** ([#493](https://github.com/Rawframe-Project/kest/pull/493)). `x.f().f()`, `1 + 1 + 1` and `else if` after `else if` are trees as deep as they are long, and nothing bounded them: on Windows a chain of 508 calls ended `kest emit` without a word. So did 20,000 structs that each hold the next, and a long row of generic ones. Any source could end a language server, an editor or a client that compiles what it downloaded. Each is `K0215` or compiles now.
- **`kest.wasm` could write over its own memory** ([#493](https://github.com/Rawframe-Project/kest/pull/493)). It had 64 KB of stack above its data, and 24 calls in one another went past it: some programs trapped, one was told of an error it does not have. It has 1 MB now, placed so that running out is a trap and never a write.
- **A generic enum that names a case twice crashed the compiler** ([#496](https://github.com/Rawframe-Project/kest/pull/496)), where a case after it carries something. It is refused with `K0303`, as an enum that takes no types was. A generic struct that names a field twice no longer gets false errors after that one.

### Breaking

- **A body or a constant is at most 256 deep** ([#493](https://github.com/Rawframe-Project/kest/pull/493)), and is refused with `K0215` past that. An operator, a field and an `else if` count one and everything else that holds another two: a sum of some 250 terms, or a chain or a nest of 127 calls. A function that takes a block counts in the body it is written into. Give a piece a name with a `let` or a function of its own.
- **At most 128 values are held in one another by value, and a type is at most 128 deep** ([#493](https://github.com/Rawframe-Project/kest/pull/493)), also one nobody wrote, as `let b = [a]` over and over makes it. Hold a value through a `[T]` or a `ref<T>`.
- **What would hold a value of nothing is refused** ([#494](https://github.com/Rawframe-Project/kest/pull/494)) with `K0356`, also where no such value is ever made: `maybe(quiet)` with a `fn quiet()` and a `fn maybe<T>(run: fn() -> T) -> T?`. Let the function give a value, or write a generic that does not hold it.
- **`fit` answers from the room a program asked for** ([#504](https://github.com/Rawframe-Project/kest/pull/504)): how many the array was made with, or the most `room(xs, n)` asked for since. It answered from what a growth had left, which follows the size of a pointer, so a browser and a server could part ways in a `deterministic` function.

### Added

- **`return run()` where `run` gives nothing** ([#494](https://github.com/Rawframe-Project/kest/pull/494)), in a function that gives nothing. So one `fn once<T>(run: fn() -> T) -> T` serves a function that gives a value and one that does not.

### Fixed

- **A generic handed something that gives nothing** ([#494](https://github.com/Rawframe-Project/kest/pull/494)), as `Box(quiet())` or `list(quiet)`, ended in `K0505`, which says the compiler is at fault. The error is `K0356` now and names the place, and the call that asked for it.
- **A long answer under `--room`** ([#495](https://github.com/Rawframe-Project/kest/pull/495)). `kest call` and `kest profile` had some kilobytes to write it in, whatever `--room` said, and refused a longer one with `K0658`. They write it out of all that the program did not use. Where the machine itself has no memory left, they say `K0639`.
- **A budget stops at the same place on every platform** ([#504](https://github.com/Rawframe-Project/kest/pull/504)), as the guide says. A `push` was charged for a copy where its array had to move, which follows the layout of the heap. It is not charged for one now, so a program that pushes goes further on the same budget.
- **The pages on budgets** ([#500](https://github.com/Rawframe-Project/kest/pull/500)): how many steps a program takes is no part of the deterministic profile. Two machines of one release stop at the same place; another release may take fewer steps.

## [0.16.0](https://github.com/Rawframe-Project/kest/compare/v0.15.0...v0.16.0) (2026-12-23)

This release compiles generic types in any order and generic trees, gives 3D games turns, places far from the origin and draws that need no generator, refuses compiled C that does not belong to the program beside it, and stops the source of a program from taking all the memory of a machine or writing outside the compiler's own.

**Take it if you have a struct with no fields in an array, or a generic that holds what a function gives.** Before this release both could write past their room in an ordinary program, on every platform: the first two entries under Security. AddressSanitizer stops both programs in 0.15.0, run by the machine and compiled to C, and neither in this release.

**If `K0505` stopped you,** a program with generic types is the likely reason: a type declared below the one that uses it, a tree such as `struct Node<T> { v: T, below: [Node<T>?] }`, or a generic enum in a field. They compile now, whatever the order.

**Take it soon if you compile programs other people wrote,** in an editor, on a server or in a client: what the entries under Security mend is in 0.15.0 and, by its source, in earlier releases.

What to do when taking it:

- **Write C again after every edit.** Write every file of `kest emit --c` again with this release, and from now on whenever a source file changes, a comment included. An older file, or one of another text, is refused as it binds: `kest_natives_here` answers `false` and the report says why, as `K0673`. A build that lists the `.kest` files of the program and of the library as what the C depends on does this by itself.
- **Turns read from left to right.** If a game has a rotation of its own and moves to `std.turn`, look at the order: `a.then(b)` is `a` and after it `b`, about the axes of the world. Where `times(a, b)` was the product of quaternions, it is `b.then(a)`. What a turning thing holds is `held.then(holder)`.
- **Settle a turn that is carried on.** A turn kept from tick to tick drifts from length one, and stretches what it turns. Write `t = t.then(step).settled()`.
- **Say what happens along `up`.** `turn.facing(forward, up)` gives a `Turn?`, and it is `none` where the two are along one line or within a thousandth of a radian of it. A camera that can look straight up needs another way to tell its head, such as the turn it had before.
- **Write `profile kest-det 9` in `kest.project`** once the replays and saves were looked at. One case changes: a value whose text would be longer than 2,147,483,647 bytes stops the program with `K0630`, where a 64-bit build made a text longer than `len` can say. A game that writes no such text computes what it did.

The ABI version (5), the JSON schema (4) and the edition (2026) are what they were.

### Security

- **An array of a struct with no fields was written past its room** ([#482](https://github.com/Rawframe-Project/kest/pull/482)). `[Nothing(), Nothing()]` has places of one byte, and each was written as eight, over whatever stood beside the array. Whoever marks things with an empty struct meets it.
- **A generic that holds what a function gives was written past its room** ([#482](https://github.com/Rawframe-Project/kest/pull/482)) over a function that gives nothing: `struct Pair<T> { a: T, b: T }` in the answer of `fn pairs<T>(run: fn() -> T)`, called with a `fn quiet()`.
- **The source of a program could make the compiler write outside its memory** ([#482](https://github.com/Rawframe-Project/kest/pull/482)). The size of a type was added in 32 bits, so 65,538 fields of 65,535 bytes each passed for a legal value, and `kest emit` or a host's build wrote past the room it had made. Enums that each hold the one before them twice did the same, or did not end, and comparing two of a struct that contains itself ran out of stack. Whoever compiles a program somebody else wrote is reached: an editor, a server, a client that plays downloaded games or mods. Sizes are added in 64 bits now, and each is refused where it is declared.
- **An array of an optional struct in a field made the compiler write outside its memory** ([#482](https://github.com/Rawframe-Project/kest/pull/482)), wherever the struct is declared: `struct Bag { maybes: [Piece?] }` with a `Piece` of three fields. It was then refused with `K0505`. It compiles now.
- **On a 32-bit build a program could write outside what it was given** ([#484](https://github.com/Rawframe-Project/kest/pull/484)). The room for a very large array, store or text came out small there. Whoever runs Kest as WebAssembly is reached, inside the module's own memory; 64-bit builds are not. It is refused now, with `K0605` or `K0630`.
- **A file of a few hundred bytes could take all the memory of a machine** ([#479](https://github.com/Rawframe-Project/kest/pull/479)). With a function type that takes a function type, `fn(fn(fn(...)))`, every level doubled the time and the memory of `kest check` and of the language server: 24 levels took 1.5 seconds, and 100 had taken 34 GB when it was ended. 127 levels take 94 KB now. A long run of `?` after a type overflowed the stack.

### Breaking

- **A type written more than 128 deep is refused** with `K0215`, as an expression is ([#479](https://github.com/Rawframe-Project/kest/pull/479)). Give a piece of it a name with a `struct`.
- **The types of a program are at most 1,048,576 values and cases together,** with every one written out, and are refused with `K0327` past that ([#482](https://github.com/Rawframe-Project/kest/pull/482)). What gets there is an enum two of whose cases hold another, twenty times over, or sixteen structs that each hold a `[u8; 65535]`: hold the inner one once, or as a `[T]` or a `ref<T>`.
- **A text longer than 2,147,483,647 bytes is refused** ([#484](https://github.com/Rawframe-Project/kest/pull/484)). A program that writes a value as such a text stops with `K0630`, and `kest_gave_text` answers false for one, where a 64-bit host was given it. A host that calls it takes false as a refusal and reads `K0630` in the report.
- **A type that ends in `>>` ends its line** ([#487](https://github.com/Rawframe-Project/kest/pull/487)). What belongs to it, a `{`, a `=`, `fails`, `resumes` or a promise, has to begin on the same line, as after any other type. And in `f(x<a, y<b>>(n))` the first `<` needs a space before it, or it is read as a name with its types. Run `kest fmt -w` before you update: it writes both so. A tool that breaks lines by `kest lex --json` finds `carries` false on `>>` now.

### Added

- **`std.turn`** ([#475](https://github.com/Rawframe-Project/kest/pull/475)): `Turn`, a rotation as a unit quaternion in `f32`, with `NONE`, `about(axis, angle)`, `euler(yaw, pitch, roll)`, `facing(forward, up)`, `ofAxes(x, y, z)`, `then`, `settled` and `turned`. It is right-handed, in radians, with `y` up and `-z` ahead.
- **`std.place`** ([#475](https://github.com/Rawframe-Project/kest/pull/475)): `Place`, a position in `f64`, with `moved`, `between`, `apart` and `distance`, for a world larger than an `f32` holds. `apart` gives a `vec3`, which is what to draw from. A `Frame` is a place and a turn together, and `frame.within(offset)` is where a wheel, a lamp or a seat of it is.
- **`random.drawn(seed, salt)`** ([#475](https://github.com/Rawframe-Project/kest/pull/475)): a number from nought up to one from two numbers and nothing else, the same for the same two. What is drawn for one tree does not move when another is added.
- **A method on a constant of another module** ([#476](https://github.com/Rawframe-Project/kest/pull/476)), `turn.NONE.then(other)`, and on its fields and elements. Such a call was refused.
- **An error that names the function to write** ([#476](https://github.com/Rawframe-Project/kest/pull/476)). `x.sqrt()` on a number is refused as before, since `x.f(a)` looks in the file and in the module that declared the type of `x`. It now says that `math.sqrt(...)` takes one.

The new example `examples/carriage.kest` shows all three on a train four thousand kilometers from the origin.

### Fixed

- **A type declared below the one that uses it, or under a handle, could get the wrong size** ([#482](https://github.com/Rawframe-Project/kest/pull/482)). `struct Bag { maybes: [Piece?] }`, a generic over a type declared further down, a tree `struct Node<T> { v: T, below: [Node<T>?] }` and a generic enum in a field were refused with `K0505` or lost their cases. They compile now. Whoever moved declarations around to get past `K0505` can put them back.
- **A field below one whose type ends in `>>` was refused** ([#487](https://github.com/Rawframe-Project/kest/pull/487)): `a: ref<Box<i32>>` took the end of its line with it, and `K0201` came at the next field.
- **A type that is too big could be accepted** ([#482](https://github.com/Rawframe-Project/kest/pull/482)) where it was made inside an argument of an overloaded or generic call. It is refused with `K0327` now.
- **A `T?` that is too big is an error at each place that writes it,** as a `[T; N]` was, and no longer only at the first ([#482](https://github.com/Rawframe-Project/kest/pull/482)). Whoever counts the errors of such a program sees more of them; none is accepted or refused that was not.
- **Compiled C bound to a program it was not written from** ([#473](https://github.com/Rawframe-Project/kest/pull/473)). The place and the name of each body decided it, so after an edit, a new release or a new standard library the old arithmetic ran beside the new program with nothing said. The file now carries the release, the determinism profile and a mark of the program's text, and is held to them.
- **A module could not be used in a file that has a function of its name** ([#476](https://github.com/Rawframe-Project/kest/pull/476)): `math.max(a, b)` beside a `fn math`, or `turn.facing(a, b)` beside a `fn turn`. Where the file has a function that takes that function first, `math.over(3)` is still a method on it, as before.
- **A false second error** ([#476](https://github.com/Rawframe-Project/kest/pull/476)) where an argument of a refused call is an `if`, a `match` or an array whose parts each needed a type.
- **`kest call` and `kest profile` could end with nothing said** ([#484](https://github.com/Rawframe-Project/kest/pull/484)) where `--room` left no place for a long answer or for the list of functions. They end with `K0658` and a failure now. Known and still open ([#490](https://github.com/Rawframe-Project/kest/issues/490)): with any `--room` an answer has some kilobytes, so a longer one is refused even under `--room 64M`; without `--room` it is written.

## [0.15.0](https://github.com/Rawframe-Project/kest/compare/v0.14.0...v0.15.0) (2026-12-22)

This release makes `kest check` answer at once where some ordinary programs took seconds or minutes, and puts right three more things a program meets early: `kest fmt -w` on Windows, the first draws from a random seed, and an error that pointed far from the line to change. It adds the mathematics games were writing for themselves.

**Programs that were slow to check, in every release before this one** ([#470](https://github.com/Rawframe-Project/kest/pull/470)):

- **Calls inside calls, and methods in a chain,** where the name has several functions or is a generic. Each one more doubled the time or worse: 14 methods of one generic took 1.2 seconds, 16 took 9, and 18 more than a minute. All of them take under a tenth of a second now.
- **A mistyped name inside such calls.** Inside 14 of them it was reported with 24,575 errors, and now with 15.
- **A generic that asks for thousands of copies of itself,** which is refused. Its body's own warnings were said again for every copy, 163,851 of them in 66 seconds for one program. Each is said once now, and the refusal comes in under half a second. What is about one copy is still said, with which copy.
- **Names nothing declares in a generic that is copied thousands of times.** One of 20 lines, `test/refused/lostcopies.kest`, took 23 seconds with the 0.14.0 released for Windows and takes one.
- **A host that gives compiling a ceiling on its work** now has it kept in all of these. The checker went on past it before.

What to do when taking it:

- **Generate C again.** Write every file of `kest emit --c` again with this release, and build it against this library. A file written by 0.14.0 still binds here and nothing refuses it, and its compiled `random.from` gives the old draws while the profile says `kest-det 8`. Two peers, one with the old file, would part with nothing said.
- **Look at replays and saves.** The determinism profile is `kest-det 8`. A `deterministic` program answers differently only if it seeds `std.random`: the same seed gives other draws. Two peers in lockstep both need this release. `kest doctor` now says when a `kest.project` names another profile; change its `profile` line once the replays and saves were looked at. A project coming from 0.13 should also read what 0.14.0 says about `kest-det 7`.
- **Run `kest check` over code that is not built yet.** It refuses a few calls of a generic that it passed before, listed under Fixed. No program that ran is among them: none of them could be compiled.

The ABI version (5), the JSON schema (4) and the edition (2026) are what they were.

### Added

- **`exp`, `log`, `log2`, `log10`, `hypot`, `wrap` and `smoothstep` in `std.math`, with `PI` and `TAU`** ([#464](https://github.com/Rawframe-Project/kest/pull/464)). Each function comes in `f32` and `f64`, and answers the same bits on every platform.
  - `1.0 - math.exp(-rate * dt)` is how much of the way to go in a step of `dt` seconds to arrive as fast at any frame rate. The new example `examples/easing.kest` shows it.
  - `wrap(value, around)` keeps a heading within a turn, below nought too, however many turns away the value is. From nought up the answer is exact, and below nought it is rounded once. `smoothstep` between two equal ends is a step.
  - `exp`, the logarithms and `hypot` were within an ulp of the true value wherever they were asked, and `hypot` does not overflow where the length itself fits.
- **`kest doctor` says when a project names another deterministic profile** ([#463](https://github.com/Rawframe-Project/kest/pull/463)). It is no fault, so the exit status does not change. Under `--json` the project gains `profileSame`: `true`, `false`, or `null` where it names none.
- **A warning, `K0514`, for `f64(1.0 / 3.0)`** ([#466](https://github.com/Rawframe-Project/kest/pull/466)), which divides in `f32` and then widens what is left. `f64(1.0) / 3.0` divides in `f64`. The answer itself is what it was.

### Fixed

- **`kest fmt -w` never wrote a file on Windows** ([#463](https://github.com/Rawframe-Project/kest/pull/463)). Every file answered `K0706`, "could not be written".
- **The first draws from a small seed were not random** ([#467](https://github.com/Rawframe-Project/kest/pull/467)). Every seed from 1 to 1,000 drew under a hundredth first, and the second draw was the seed times a sixteenth, so a game that seeds by a level and draws once got the same thing every time. `random.from` now spreads the seed first.
- **A number that became an `f32` far from where an `f64` was wanted** ([#466](https://github.com/Rawframe-Project/kest/pull/466)). After `let quarter = 1.57`, the error stood only at the call that refused `quarter`. It now also shows the `let` and how to write it: `let quarter: f64 = ...`. The same for whole numbers.
- **`step(at, 1.0 / 30.0)` found no function where `at` is an `f64`** ([#466](https://github.com/Rawframe-Project/kest/pull/466)) and there is a `step` for each width. Where nothing else fits, a number made of nothing but literals now takes its type from the call, as a bare `30.0` did. A call that found its function finds the same one.
- **A word of the language used as a name** ([#466](https://github.com/Rawframe-Project/kest/pull/466)), such as a field called `none`, is now said to be one.
- **`kest check` accepted some programs that nothing could compile** ([#470](https://github.com/Rawframe-Project/kest/pull/470)), and `kest run` and `kest emit` then said `K0505`, a fault in the compiler. All of them call a generic, and each is refused by `kest check` now, with the error that is meant. With `fn both<T>(a: T, b: T) -> T`:
  - `both(missing, true)`: `missing` is an unknown name (`K0306`).
  - `both(none, none)`, `both([], [])`, `both(none, 1)`: `none` and `[]` have no type there (`K0322`, `K0320`). Give each value a name and its type first, `let nothing: i32? = none` and `let one: i32? = 1`, and call it with those.
  - `both(less, less)`, where `less` is a generic too: it is called and not named (`K0362`).
  - `let p: Pair<text, text> = made(1)`, where `made` gives a `Pair<text, i32>`: the error shows both types (`K0310`).
- **A call that is refused also says what is wrong inside its arguments** ([#470](https://github.com/Rawframe-Project/kest/pull/470)), so one run of `kest check` shows both.

### Changed

- **The machine reads a cell of a grid and writes an element in fewer steps** ([#459](https://github.com/Rawframe-Project/kest/pull/459)). In instructions the machine takes, built with Clang 20, against the commit before the last change in 0.14.0, which touched only sines of far angles: `matrixmult` 34% fewer, `life` 33%, `fannkuch` 21%, `control` 10%. A program that does neither runs as it did; `graph`, the most against, takes 0.16% more. Compiled C does not change.

## [0.14.0](https://github.com/Rawframe-Project/kest/compare/v0.13.1...v0.14.0) (2026-12-22)

This release puts right two ways a call through a function value could go to the wrong place, and both are reasons to upgrade. A host that handed a program a function of another type could have it entered and read memory it should not. And a generic struct built over a function, `Box(first)` and then `Box(second)`, called the first one whatever its field held, and said nothing. It also makes the sine and the cosine of a very large angle true, and makes compiled programs faster.

What has to be done about it:

- **Generate C again.** A file written by `kest emit --c` with 0.13 does not link, or is refused when it binds, against this library. Write it again with this release.
- **Look at replays and saves.** The determinism profile is `kest-det 7`. A `deterministic` program answers differently if it built generic structs over functions, took the sine, cosine or tangent of an angle past about 1.6 million, or read a number of more than 308 digits with `text.real`. Two peers in lockstep both need this release. `kest` does not yet say when a `kest.project` names another profile, so look at the line by hand.
- **Write the promise where one is asked for.** Assigning a function that promises less than its place asks is now refused (`K0310`).

`KEST_ABI_VERSION` (5), the JSON schema (4) and the edition are those of 0.13.1.

### Security

- **A host could have a function entered as a type it is not** ([#445](https://github.com/Rawframe-Project/kest/pull/445)), in 0.13.1 and earlier releases. A call through a function value asked how many slots the function takes and gives, and not what is in them. A host that wrote the index of a function taking `[i32]` where a program calls an `fn(i32) -> i32` had it entered, and the number was read as an array, at the address the number names. Both engines did it.
  - The call is now held to the whole type it is made as, and refused with `K0657`, "takes and gives other things in them".
  - It is also held to the promises of that type, not only to those of the body calling: a function that allocates, handed over where `fn(i32) -> i32 no.alloc` is called, is refused with `K0623`.
  - Only a host that hands the program a function could reach it: one that writes a function's index into a frame, or gives one back from a door. What a program makes a value of already has the type it is called as. A host that hands over a function of the type the program asks for sees no change.

### Fixed

- **A generic struct over a function called the wrong function** ([#448](https://github.com/Rawframe-Project/kest/pull/448)), in 0.13.1. A type parameter was bound to the first function itself, not to its type, and every later struct of that type shared its copy. With one field the program ran and answered wrongly; with more it stopped with a fault in the compiler's own output. Each now calls the function its field holds. A replay or a save written under `kest-det 6` by a program that did this may not come out the same.
- **A function value in an optional, or given back by a generic copy, now builds** ([#448](https://github.com/Rawframe-Project/kest/pull/448)). It passed `kest check` and then stopped the compiler with `K0505`, `K0504`, `K0410` or `K0407`. [Functions](https://github.com/Rawframe-Project/kest/blob/main/docs/user/functions.md) shows how to write one that may not be there.
- **Assigning a function was held to its place the wrong way round** ([#448](https://github.com/Rawframe-Project/kest/pull/448)). One promising nothing could be written into a field promising `deterministic`, and one promising more than its place asks was refused. The first is now `K0310` and the second is accepted.
- **The sine, the cosine and the tangent of a very large angle** ([#457](https://github.com/Rawframe-Project/kest/pull/457)). Past about 1.6 million they drifted from the true value, and further out they left -1 to 1: `sin(2^64)` answered -3.27e31. The sine and the cosine are now within an ulp of the true value up to the largest `f64`. Nearer angles answer the same bits as before. A replay or a save written under `kest-det 6` that took one of these angles may not come out the same.
- **Valid programs the compiler refused as its own fault** (`K0411`):
  - an enum inside an enum, taken apart by `match` or `try` ([#452](https://github.com/Rawframe-Project/kest/pull/452));
  - the last arm of a `match` over an enum of more than 24 cases, when what it carries is not a number ([#452](https://github.com/Rawframe-Project/kest/pull/452));
  - a local written into an array made in a `scratch` block and used after the block ([#449](https://github.com/Rawframe-Project/kest/pull/449));
  - an `if` or a `match` giving one of two functions that differ only in what their own function parameters or results promise ([#441](https://github.com/Rawframe-Project/kest/pull/441)).
- **`kest check` hung on a generic copied over a pair of what it was given** ([#439](https://github.com/Rawframe-Project/kest/pull/439)). A copy over a type written with more than 4,096 types is now refused with `K0377`.
- **A held reload and a struct laid out like the world** ([#451](https://github.com/Rawframe-Project/kest/pull/451)). A door giving such a struct was taken to give the world, so a reload that grew the world was refused over it, and one where the door came to give the world itself was let through. The first is now taken and the second refused.
- **Counts past what a text or a store holds, from C changed by hand** ([#451](https://github.com/Rawframe-Project/kest/pull/451)). They could overflow and read outside the text. They are now refused or answered as nothing there. C as the compiler writes it never hands one over.
- **`text.real` answered `none` for more than 308 digits** whose exponent brings them back into range ([#435](https://github.com/Rawframe-Project/kest/pull/435)). It answers the number now, which a replay or a save written under `kest-det 6` may show.
- **A sine at the deepest frame calls may nest to** stopped a compiled program with `K0602` where the machine answered ([#450](https://github.com/Rawframe-Project/kest/pull/450)). Both answer.
- **The verifier let a tag move without what its case carries** ([#443](https://github.com/Rawframe-Project/kest/pull/443)), in a chunk edited by hand. No program, host or generated file could hand one over.
- **Tools:** `kest fmt` keeps every comment in a signature above the function ([#440](https://github.com/Rawframe-Project/kest/pull/440)); `kest doc` prints a whole signature when a comment in it holds a `{` ([#434](https://github.com/Rawframe-Project/kest/pull/434)); and `kest dap` no longer leaks the session before when an editor launches again ([#433](https://github.com/Rawframe-Project/kest/pull/433)).

### Changed

- **Compiled programs are faster** ([#437](https://github.com/Rawframe-Project/kest/pull/437), [#450](https://github.com/Rawframe-Project/kest/pull/450)). A call reads the machine's ledger in place, one that cannot stop leaves no record of itself, a counted walk whose indexes were all proved inside asks nothing of each element, and a sine is worked out where it is written. Instructions taken by the compiled program, clang 20 and gcc 14:
  - The calls, walks and sines of #450 take 74% and 72% off `trig`, 40% off `pcmmix` with both, 22% and 20% off `control`, 18% and 24% off `matrixmult`, and 10% and 15% off `fannkuch`.
  - The ledger of #437 had already taken 25% off `trig`, 14% off `mandel` and 6 to 7% off `binary-trees`.
  - `kernel` takes 24% more with clang, which now writes its walk without branches, in about the same time. No other benchmark takes over 0.3% more.
  - A generated file is 1 to 17% longer.

## [0.13.1](https://github.com/Rawframe-Project/kest/compare/v0.13.0...v0.13.1) (2026-12-20)

This release makes a hot reload hold each door the host calls to the types it takes and gives. It closes gaps in the verifier that only a chunk made by hand could reach, and keeps the formatter from moving comments out of empty blocks, block ends and signatures. Nothing the compiler writes changes. `KEST_ABI_VERSION` (5), the JSON schema (4), the determinism profile (`kest-det 6`) and the edition are those of 0.13.0, and `test/conformance.trace` is the same.

### Fixed

- **A hot reload took a door that now takes or gives another type** ([#424](https://github.com/Rawframe-Project/kest/pull/424)). `kest_held_reload` held each door the host had called only to how many slots it took after the world. So a door whose parameter or result went from `i32` to `f32`, from `[i32]` to `[f64]`, or to a function promising less was reloaded, and the host went on writing and reading the same bits as the other type. The same held anywhere inside a struct's fields or an enum's cases. A door is now held to every type reachable from what it takes after the world and what it gives. A door that gave the world is held to giving the new world. Such a reload is refused with "takes something other than it took" or the new "gives something other than it gave", and the running machine is kept. Following those types takes memory. When there is none, `kest_held_call` fails before the call the first time it meets a door, and a reload is refused with the new "there was no room to ask what `…` takes".
- **A hot reload refused a world that grew** ([#424](https://github.com/Rawframe-Project/kest/pull/424)). The width a door took after the world was counted in arguments, less the world's slots. Once a field was added to the world, every door taking anything after it was refused although nothing it took had changed. It is now counted in slots.
- **`kest fmt` moved some comments away from what they were written about** ([#423](https://github.com/Rawframe-Project/kest/pull/423)). Three places were affected:
  - A comment in an empty `if` or `else` block was lifted above the `if`.
  - One after the last statement of a `scratch` or bare `{ }` block came out after the block.
  - One inside a signature broken over lines came out at the top of the body.
  
  Each now stays where it was written, or above the `fn` for a signature. A file holding one of them formats differently from 0.13.0.
- **The verifier could let a crafted chunk break a promise through a function value** ([#421](https://github.com/Rawframe-Project/kest/pull/421)), in 0.13.0 and earlier releases.
  - **What a crafted chunk could do.** A body promising `no.alloc`, `no.host` or `deterministic` is proved to keep the promise across a call through a function value by the type the value is called as. That type was compared with what the value held by shape alone, so a chunk made by hand could hold a function promising nothing as one promising `deterministic`. It could do this through an argument, a field, an element, a generic copy, two ways meeting, a write that said it wrote another type, a push onto an array of functions, or a handle to one.
  - **What still stopped it.** The machine refused a call breaking `no.alloc` or `no.host` with `K0623`. A call breaking `deterministic` ran, which the next item is about.
  - **Who could reach it.** No host could hand 0.13.0 such a chunk. Every program is built from source, and the compiler never wrote one. Only an edit of a build's memory behind the API reached it, as the fuzzer makes one. It was the defense in depth behind the compiler, not a way in, so it asks for no upgrade sooner than any release does.
  - **The fix.** The verifier now holds every function value to the promises of the type it is held as, with `K0405` or `K0411`. Crafted chunks in `tools/check-verifier.sh` show each route refused.
- **A host could hand a `deterministic` body a function that is not, and the call ran** ([#421](https://github.com/Rawframe-Project/kest/pull/421)), in 0.13.0 and earlier releases. A host that writes a function's index into a frame, as an argument a body calls through, is checked at the call, and that check asked about `no.alloc` and `no.host` but not `deterministic`. A body promising `deterministic` that took `fn(i32) -> i32 deterministic` therefore called whatever the host handed it, and its promise held only for what the compiler wrote. The call is now refused with `K0623`, which names `deterministic`, as it already was for the other two. A host that did this now gets a refusal where the call used to run.
- **The verifier let a crafted host call or run of slots through** ([#421](https://github.com/Rawframe-Project/kest/pull/421)), on the same terms: no host could hand one over. A call into the host is now held to handing over and taking back exactly the widths its declaration says (`K0410`), and a run of slots with no rows is refused (`K0408`).

### Changed

- **A diagnostic at a `scratch` statement spans the whole block** ([#423](https://github.com/Rawframe-Project/kest/pull/423)), as one at a loop already did. These are the `no.alloc` refusal of a scratch and `K0502` for scratches nested too deep. The code, message, line and column are the same; the JSON `length` and an editor's underline now cover the block.

## [0.13.0](https://github.com/Rawframe-Project/kest/compare/v0.12.1...v0.13.0) (2026-12-20)

This release makes the heap faster, and lets a host say how much a machine is handed before it first walks its heap. Measured from 0.12.1 in instructions, `binary-trees` takes a third fewer in the machine and 43% fewer compiled, and `agents`, a world that makes garbage every frame, 5% and 15% fewer. It also stops two generics that asked for copies without end from hanging `kest check`. The new setting is added at the end of `KestStartOptions`, so a host built against 0.12 keeps working unchanged. Two things it will notice. A machine started with no setting now waits for 4 MB rather than 1 MB before it walks, so a program with a small heap holds up to about 3 MB more. And an empty array takes no place on the heap and a growing one takes its place's whole width at once, so what `kest_heap_used` and the pauses `kest_collected` reports count differs for a program that makes small or empty arrays. `KEST_ABI_VERSION` (5), the JSON schema (4), the determinism profile (`kest-det 6`) and the edition are those of 0.12.1, and `test/conformance.trace` is the same: every program prints and answers what it did.

### Added

- **`KestStartOptions.walk_floor`** ([#420](https://github.com/Rawframe-Project/kest/pull/420)): how many bytes a machine may hand out before it first walks its heap on its own, and the least it waits after each walk.
  - Nought means `KEST_WALK_FLOOR`, which is 4 MB; it was a fixed 1 MB. A small heap that makes and drops a great deal walked once a megabyte: `binary-trees` walked 32 times, and now walks 8 and takes 9% fewer instructions.
  - A host running many small machines, or one short of memory, sets less. Less than `KEST_LEAST_WALK_FLOOR` (64 KB) is refused with `K0672` in the build's report, and no machine starts.
  - When a walk happens is never something a program can read.

### Fixed

- **A generic that asked for itself over a bigger type hung `kest check`** ([#417](https://github.com/Rawframe-Project/kest/pull/417)): `fn f<T>(x: T)` calling `f([x])`, for one, asked for copies without end. A type more than 32 deep is now refused where it is asked for (`K0375`), and so is a program making more than 16,384 copies of generics, functions and structs together (`K0376`). Each is said once. The largest program in the compile benchmark makes 3,200.
- **A refused program's later errors could change from one run to the next** ([#417](https://github.com/Rawframe-Project/kest/pull/417)). A call to a generic over a type the checker had already refused looked for an existing copy to reuse. A refused type agrees with every type, so it took whichever copy its place in a table reached first, and that place depended on addresses. What was said after the first error could then differ between two runs of the same command. Such a call is now not copied or looked up at all, since its error has been said.
- **The door compiled code makes a store reference through read past the store** ([#418](https://github.com/Rawframe-Project/kest/pull/418)) when handed a place the store never had. A loop over a store never hands it one, so no program compiled from source did; C changed by hand after `kest emit --c` could. Such a place now stops with `K0604`.

### Changed

- **The heap is faster** ([#415](https://github.com/Rawframe-Project/kest/pull/415), [#419](https://github.com/Rawframe-Project/kest/pull/419), [#420](https://github.com/Rawframe-Project/kest/pull/420)):
  - An empty array shares one block until something is pushed onto it.
  - A growing array takes the whole width of its place at once.
  - The collector asks the heap about each value once, not twice.
  
  In instructions, from 0.12.1, built with clang 20:

  | | machine | compiled |
  | --- | ---: | ---: |
  | `binary-trees` | 524.4M → 346.9M (-33.9%) | 432.8M → 246.9M (-43.0%) |
  | `agents` | 4,212.8M → 4,000.9M (-5.0%) | 2,263.2M → 1,918.2M (-15.2%) |
  | `words` | 124.0M → 119.6M (-3.6%) | 91.3M → 86.8M (-4.9%) |

  No other benchmark moves by as much as one percent. A take still searches for its place in the order it did, which the program alone decides, and `fit` answers as it did.

## [0.12.1](https://github.com/Rawframe-Project/kest/compare/v0.12.0...v0.12.1) (2026-12-20)

This release closes a hole through which a program could read and write memory its own `scratch` block had already given back, so a host that runs programs it does not trust should take it. It also fixes compiled code that wrapped where the machine stops, valid calls through a function value that were refused, a broken promise that reached the compiler before it was refused, and two parts of the standard library at their edges, and it compiles large programs faster. A correct program runs and answers as it did: `KEST_ABI_VERSION` (5), the JSON schema (4), the determinism profile (`kest-det 6`) and the edition are those of 0.12.0, and `test/conformance.trace` is the same.

### Security

- **Memory from a `scratch` block could outlive it inside an enum** ([#396](https://github.com/Rawframe-Project/kest/issues/396)), in 0.12.0 and earlier releases. Inside `scratch { }`, a call could be handed an array or a store from outside, wrapped in a case of an enum. That call could grow it, or put memory from the block in it. When the block closed, that memory was given back while the array from outside still pointed into it. Reading the array read freed memory, and writing it (`xs[i] = v`, `push`) wrote into memory a later block would hand out again: a release build could crash. An array or a store handed over directly, or in a struct or an optional, was already refused; one in an enum's case is now refused the same way, with `K0507`. The verifier checks it too, as defense in depth. A program refused now was never correct: what it read and wrote was memory it no longer had.

### Fixed

- **Compiled code could wrap where the machine stops** ([#398](https://github.com/Rawframe-Project/kest/issues/398)), since 0.11.2. The range walk that takes proved overflow checks out of C took `a % b`, when `b` is the least `i64`, to stay from two above the least `i64` to one below the most, where it can be anything from one above the least to the most. So `r - 2` or `r + 1` on such a remainder wrapped silently in a release build, where `kest run` and `KEST_NOOPT=1` stop with `K0671`. Compiled code now stops there too.
- **A valid call through a function value was refused** ([#399](https://github.com/Rawframe-Project/kest/issues/399)), in 0.12.0 and earlier releases. A function value taking an enum whose cases carry something, called as `f(shape)`, made the verifier refuse the compiler's own output with `K0411`, so the program would not build. It builds and runs now. No program ran wrongly: it did not run.
- **A promise broken inside what is called** ([#400](https://github.com/Rawframe-Project/kest/issues/400)), such as `make().cb()` in a function that promises `no.alloc`, `no.host` or `deterministic`, passed `kest check`, and the build then stopped with the compiler fault `K0405`. It is now refused where it is written, with `K0401`. No program that broke its promise ever ran: the check of the compiled code caught it.
- **`std.table` and `std.bytes` at their edges** ([#401](https://github.com/Rawframe-Project/kest/issues/401)):
  - `table.compact` of an empty table, or `table.refill(t, 0)`, left the table with no slots, and the next `get`, `has`, `set` or `remove` stopped with a division by nought (`K0601`). Both now keep room.
  - `table.refill` with less room than the table holds dropped entries from its index. It now keeps room for at least what the table holds.
  - `bytes.take` of a count past what is left stopped with an overflow when the count was near the most an `i32` holds, and a negative count moved the reader back. Both now mark the reader short and answer -1.

### Changed

- **Compiling large programs is faster** ([#402](https://github.com/Rawframe-Project/kest/issues/402), [#403](https://github.com/Rawframe-Project/kest/issues/403)). A program of 107,135 lines takes a quarter fewer instructions to compile, and one generic used 3,200 ways nearly half. The bytecode, the C and the diagnostics are the same bytes.

## [0.12.0](https://github.com/Rawframe-Project/kest/compare/v0.11.3...v0.12.0) (2026-12-20)

This release makes a failure something a program has to look at. A call that answers whether it worked can no longer be written on its own and forgotten, and `try` passes a failure on to the caller in one word. **That is a breaking change:** a program that dropped such an answer is now refused where it is written, and has to look at the answer or say it drops it with `let _ = `. Below 1.0 a break lands in place, so the edition stays 2026. `KEST_ABI_VERSION` (5), the JSON schema (4) and the determinism profile (`kest-det 6`) are unchanged: a host built against 0.11 keeps working without a change, and every example prints and answers what it did in 0.11.3, so `test/conformance.trace` is the same. It also closes a hole in the verifier's check of the compiler's own output, which no host could reach (see Fixed).

### ⚠ BREAKING CHANGES

- **A dropped failure is refused** (`K0370`). A call written as a statement on its own is refused when its answer says whether it worked:
  - an optional (`T?`);
  - an enum marked `failure`;
  - a `bool` from a function marked `fails`.

  Already marked: `os.write`, `Host.fileWrite`, `table.fit`, `text.fitting`, `text.fittingNumber` and the builtin `fit`. A plain `bool` and an unmarked enum are not refused. The help says what to look with. ([#385](https://github.com/Rawframe-Project/kest/pull/385))

  **To migrate,** look at the answer, pass it on with `try`, or drop it on purpose:

  ```kest
  if !os.write(path, line) {
      return Saved.Refused(path)
  }
  let _ = os.write(backup, line)
  ```

  `_` now names nothing. It can be written again in the same scope and is never warned about as unread. A program that read a variable called `_` is refused with `K0306`, and has to give it a name.
- **`set` and `remove` on a store are held too.** Both answer whether the reference still named something, so `set(store, r, v)` or `remove(store, r)` written on its own is refused (`K0370`). Look at the answer, or write `let _ = ` in front. `remove` on an array gives back the element and is unchanged. ([#393](https://github.com/Rawframe-Project/kest/pull/393))
- **So is `defer`.** A deferred call whose answer says whether it worked is refused (`K0370`), since nothing can look at it on the way out. Write `defer let _ = remove(npcs, a)`, or defer a function of your own that looks. `let _ = ` is the one `let` a `defer` takes: any other name is refused with `K0210`. ([#395](https://github.com/Rawframe-Project/kest/pull/395))
- **`try` is a keyword.** A program using `try` as a name is refused (`K0201`), and has to rename it. `failure`, `fails` and `ok` mean something only where they stand, so they stay free as names. ([#391](https://github.com/Rawframe-Project/kest/pull/391))

No Kest file in this tree used `_` or `try` as a name, and every drop the rules found in it now looks or says `let _ = `.

### Added

- **`try` passes a failure on to the caller.** In front of an answer it gives what worked. When the answer did not work, `try` gives the failure back from the enclosing function, the way `return` does, and runs what `defer` put off. ([#391](https://github.com/Rawframe-Project/kest/pull/391))

  | `try` on | gives | gives back | the function must give back |
  | --- | --- | --- | --- |
  | `T?` | the `T` | `none` | an optional |
  | an enum marked `failure` | what its `ok` case carries | the other case, unchanged | the same enum, or the same generic enum over other types |
  | the `bool` of a call marked `fails`, or of `fit` | nothing | `false` | `bool fails` |

  ```kest
  enum Read<T> failure {
      ok Got(T)
      Empty
      Unknown(text)
  }

  fn doubled(t: text) -> Read<text> {
      let n = try digit(t)
      return Read.Got("{n * 2}")
  }
  ```

  `try digit(t)` gives the `i32` that `Got` carries, or gives back `Empty` or `Unknown(t)` from `doubled` as they are, though `doubled` answers a `Read<text>`.

  `try` is the whole of a statement, a `let`'s value or a `return`'s value, so the way out is never hidden inside other work (`K0372`). A `try` in a block, which has no function of its own to give back from, is refused (`K0367`). An answer of another shape, or one the function cannot give back, is refused with `K0373`.
- **`failure` and `fails` say which answers are failures.** `enum E failure { ... }` marks an enum whose value says whether something worked, and a copy of a generic one carries the mark. `fn save(w: World) -> bool fails` marks a `bool` that does. ([#385](https://github.com/Rawframe-Project/kest/pull/385), [#391](https://github.com/Rawframe-Project/kest/pull/391))
  - A `failure` enum marks exactly one case `ok`, carrying one value, which `try` gives. A failure case may not mention the enum's type parameters, so it passes unchanged between `E<T>` and `E<U>` (`K0374`).
  - `fails` on anything but a `bool` is refused (`K0371`).
  - Two function types that differ only in `fails` are one type.
- **`kest check` shows the marks.** Its listing prints `failure`, `fails` and `ok`. Its JSON gives every function a `fails` field, every enum a `failure` field and every case an `ok` field, beside the fields that were there. The `signature` hash of a function changes only where `fails` is written: those of the five standard functions marked above move.
- **Editors.** The grammar colours `try`, and the language server offers it.

### Fixed

- **The verifier could hold a crafted chunk to the wrong case**, in 0.11.3 and earlier releases. Where a constant 0 met a constant enum tag at a join, the join kept the tag's value and forgot the 0. A chunk made by hand could put tag 0 and case 0's payload on one way and tag 5 on the other, and it was then accepted as making case 5. What case 0 carries was read as what case 5 carries, for example text read as an address. No host could hand 0.11.3 such a chunk. Every program is built from source, and the verifier checks the compiler's own output, which never made this join. Only an edit of a build's memory behind the API reached it, as the fuzzer makes one. What it opened was the defense in depth behind the compiler, not a way in, so it asks for no upgrade sooner than any release does. #394 joins a 0 as what it is: a number keeps its value only where that value is 0, and a tag can be case 0 as well. A crafted chunk in `tools/check-verifier.sh` shows it refused. ([#394](https://github.com/Rawframe-Project/kest/pull/394))

  Two more forms of the same join were never in a release. In each, an arm for case 0 was not walked, though the 0 way took it:
  - a tag's set of cases that kept case 0 out, on main from #390 until #394;
  - an exact case, which never left #394's branch.

  #394 closes both, and a crafted chunk shows each refused.

Three valid programs were refused as a fault in the compiler (`K0411`) by the bytecode verifier, in both engines unless run with `KEST_PLAIN=1`:
- **An enum value whose tag equals the length of a text written just before it**, as `Answer.Trouble("hi")` with `Trouble` case 2. ([#388](https://github.com/Rawframe-Project/kest/pull/388))
- **Two cases of one enum made on two ways that meet**, then read out by a `match`. Any small function giving back different cases on different returns did this once carried into its caller. The compiler now writes, beside each value it makes, which case it is, and the verifier checks that claim before using it. ([#390](https://github.com/Rawframe-Project/kest/pull/390))
- **A `match` arm for case 24 or later** of an enum with more than 24 cases, where later cases carry different kinds in one slot. Each later case is now read on its own. ([#392](https://github.com/Rawframe-Project/kest/issues/392), [#394](https://github.com/Rawframe-Project/kest/pull/394))

Also:
- **Every file is kept LF**, and a file committed with CR endings is refused by the gate. ([#386](https://github.com/Rawframe-Project/kest/pull/386))

## [0.11.3](https://github.com/Rawframe-Project/kest/compare/v0.11.2...v0.11.3) (2026-12-19)

This release makes the machine faster at two things every frame does: checking `i32` arithmetic for overflow, and moving a struct of 64-bit fields between an array and a function's locals. What a program prints and answers, every stop and where it is said, and the words of every diagnostic, are the same as in 0.11.2, in both engines. Programs compiled to C are unchanged: `kest emit --c` writes the same bytes as 0.11.2 for every benchmark. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 6`), the edition (2026) and the JSON the command line writes (schema 4) are unchanged.

### Changed

- **An `i32` overflow check takes no indirect jump.** Each checked `+`, `-`, `*` and narrowing conversion asked which width it was in a switch, and clang and gcc both wrote that switch as a table of jumps: an indirect branch of its own on every checked operation, beside the dispatch. `i32`, the width a whole number is unless it says otherwise, is now asked about first, so its check is a compare and a sign extension. The other widths are checked as before, and every answer is the same. ([#383](https://github.com/Rawframe-Project/kest/pull/383))
- **A struct that is one run of 64-bit words is copied, not walked.** Reading an element out of an array or a store, and writing it back, followed the layout's walk for every value: a call, a loop over its steps and a switch on each. A struct laid out as nothing but whole words from its first byte, such as one whose fields are all `i64`, `u64`, `f64`, text or references, is now copied a word at a time. A struct holding a narrower number or an enum, or anything else not laid out in whole words, is moved as before. ([#384](https://github.com/Rawframe-Project/kest/pull/384))

  Instructions run in the machine, against 0.11.2, on the same benchmark files:

  | program | clang 20 | gcc 14 |
  | --- | ---: | ---: |
  | `bench/kernel` | −33.4% | −26.3% |
  | `bench/control` | −9.6% | −10.7% |
  | `bench/luau/life` | −6.7% | −8.7% |
  | `bench/graph` | −5.6% | −5.3% |
  | `bench/rules` | −4.7% | −4.7% |
  | `bench/luau/trig` | −4.2% | −6.0% |
  | `bench/luau/qsort` | −2.7% | −3.9% |
  | `bench/agents` | −2.3% | −1.9% |
  | `bench/determinism/sim` | +1.8% | −0.7% |

  One program runs more under clang: `bench/determinism/sim`, by 1.8%. Its arithmetic is `i64`, which now asks one question more before the switch.

  Against Luau 0.747 with its native code generator, in processor time, best of 11 (clang 20):

  | program | 0.11.2 | 0.11.3 | Luau, native | 0.11.2 ÷ Luau | 0.11.3 ÷ Luau |
  | --- | ---: | ---: | ---: | ---: | ---: |
  | `bench/kernel` | 23.6 ms | 16.9 ms | 13.9 ms | 1.70 | 1.22 |
  | `bench/control` | 28.8 ms | 26.6 ms | 17.8 ms | 1.62 | 1.49 |
  | `bench/rules` | 144.4 ms | 142.3 ms | 74.5 ms | 1.94 | 1.91 |

  Most of what is left on `bench/rules` is moving structs that hold enums, which this does not reach. Reading and writing only the fields a body uses is the next step ([#381](https://github.com/Rawframe-Project/kest/issues/381)).

### Fixed

- **The benchmarks are in the one form, and the fast tests check that they stay so.** `bench/micro.kest` had a line `kest fmt` would change. ([#380](https://github.com/Rawframe-Project/kest/pull/380))

## [0.11.2](https://github.com/Rawframe-Project/kest/compare/v0.11.1...v0.11.2) (2026-12-19)

This release takes back part of what overflow checks cost a program compiled to C, and fixes where `kest fmt` puts a comment written in an arm. What a program prints and answers, and the words of every diagnostic, are the same as in 0.11.1, in both engines. One place a diagnostic points moves: the column the machine names for a stop in arithmetic fused into its store, as described under Fixed. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 6`), the edition (2026) and the JSON the command line writes (schema 4) are unchanged.

### Changed

- **C leaves out the overflow checks it can prove never fail.** When the compiler writes C, a range walk runs over each function first. It learns from walk counts and their limits, comparisons on the way, remainders, masks and shifts, lengths, and what a function compiled earlier gives back. Where it proves that a `+`, `-`, `*`, unary `-`, narrowing conversion, divisor or shift count cannot go wrong, C asks nothing about it.
  - The machine is unchanged. It still asks every question, so its instruction counts are what they were.
  - **A wrong proof never causes undefined behaviour.** It gives a wrong number in C and nothing worse. Every element still checks its index. What C writes for a proved operation stays defined whatever the numbers are: a proved shift's count is masked to 63, and a proved division or remainder treats a divisor of nought as one and takes minus one apart, so it can trap on neither.
  - The walk is held to the machine in the gate and the fuzzer. Every program is compiled to C with it and with `KEST_NOOPT`, and both must answer and stop exactly as the machine does. A case per kind of proof sits at the edge, proved and one step past it.
  - `kest run` and `kest emit` cost what they did. `kest emit --c` costs up to 9.6% more to compile (a 20,000-line program).

  Instructions run by the generated C, against the last build before 0.11.0's overflow checks (447c9f74) and 0.11.1. "Left" is how much of what the checks still cost in 0.11.1 is left in 0.11.2, where they cost more than 1%:

  | program | before the checks | 0.11.1 | 0.11.2 | vs 0.11.1 | left |
  | --- | ---: | ---: | ---: | ---: | ---: |
  | **gcc 14** | | | | | |
  | `bench/control` | 108,820,462 | 134,352,826 | 119,352,252 | −11.2% | 41% |
  | `bench/determinism/sim` | 224,261,313 | 276,441,031 | 257,891,374 | −6.7% | 64% |
  | `bench/luau/trig` | 218,030,636 | 244,708,661 | 234,097,813 | −4.3% | 60% |
  | `bench/rules` | 518,873,871 | 593,020,767 | 585,436,728 | −1.3% | 90% |
  | `bench/luau/life` | 203,727,813 | 240,785,311 | 237,561,359 | −1.3% | 91% |
  | `bench/luau/pcmmix` | 90,915,089 | 60,757,076 | 59,473,594 | −2.1% | |
  | **clang 20** | | | | | |
  | `bench/control` | 104,684,715 | 116,478,442 | 121,478,497 | +4.3% | 142% |
  | `bench/determinism/sim` | 231,982,526 | 276,609,157 | 276,034,046 | −0.2% | 99% |
  | `bench/luau/trig` | 221,513,768 | 231,693,029 | 231,675,188 | −0.0% | 100% |
  | `bench/rules` | 518,656,808 | 602,070,593 | 582,783,024 | −3.2% | 77% |
  | `bench/luau/life` | 203,792,491 | 222,965,672 | 222,849,606 | −0.1% | 99% |
  | `bench/luau/pcmmix` | 96,232,475 | 65,989,635 | 58,890,764 | −10.8% | |
  | `bench/graph` | 35,010,162 | 28,710,878 | 27,722,524 | −3.4% | |

  The rest move by less than 1.2%, either way. Most of the checks' cost is still there in most programs. The questions left are about numbers the walk cannot bound: running sums, values read from elements and from fields.

  One program got slower: `bench/control` under clang, by 4.3%. With a proved cut to `i32` left out, clang does the `%` that follows in 64 bits. Writing proved `i32` arithmetic in `int32_t` is the follow-up. ([#377](https://github.com/Rawframe-Project/kest/pull/377))

### Fixed

- **`kest fmt` keeps every comment in the arm it was written in.** The first block of an `if` chain took every comment of the arms after it, and so did the first block arm of a `match`. That included a comment at the head of an `else`, one written after `} else {`, and one inside a later arm's body. They came out in the arm before, reading as being about it. Each block now closes at the line of its own `}`. A comment written after `} else {` belongs to the arm the `else` opens. A file whose arms hold comments formats differently, so run `kest fmt -w` on it once. ([#378](https://github.com/Rawframe-Project/kest/pull/378), fixes [#373](https://github.com/Rawframe-Project/kest/issues/373))
- **A stop in arithmetic fused into its store is said at the arithmetic.** For an indented `i = i + 1` that stops, the machine said column 9, the local being written. `KEST_PLAIN` and C said column 13, where `i + 1` begins. All three now say 13. A host reading a report's column for such a stop sees the corrected one. ([#377](https://github.com/Rawframe-Project/kest/pull/377))

## [0.11.1](https://github.com/Rawframe-Project/kest/compare/v0.11.0...v0.11.1) (2026-12-19)

This release takes back what overflow checks cost the machine in 0.11.0, and part of what they cost through C. What a program prints, and the words of every diagnostic, are the same as in 0.11.0, in both engines. The exception is a program that runs at the edge of how deep calls may nest or how much stack there is: where it stops with `K0602` can move, both ways, as described under Changed. A host that fixes those limits itself, rather than taking the slots and frames a build measures, should check a recursive program against them again. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 6`), the edition (2026) and the JSON the command line writes are unchanged.

### Changed

- **Small functions whose arithmetic can stop the program are written into their callers again.** In 0.11.0, a function holding a checked `+`, `-`, `*`, unary `-` or narrowing conversion was always called, because a stop inside it would have been reported without the call. Such a function is now carried into its caller, as small functions were before 0.11.0. A stop inside it is said exactly as the call would have said it, with "`f` was called here".
  - Both limits are where they were in 0.10, and either can move a `K0602` relative to 0.11.0:
    - **Call depth.** A carried function takes no frame. A program that stopped with `K0602` ("calls nest more than N deep") only because such a call was made from the deepest frame allowed now runs on.
    - **Stack.** A carried function's slots join its caller's frame. A recursion that carries one at every level takes more stack than in 0.11.0, so `K0602` ("this call wants more than the N slots of stack there are") can now come where 0.11.0 ran on. That is most likely under a host's own stack limit.
  - A carried function that can stop and calls `sin` or `cos` is still called, because C makes that call where the machine answers it in place.

  Instructions run in the machine, against 0.11.0:

  | program | 0.11.0 | 0.11.1 | |
  | --- | ---: | ---: | ---: |
  | `bench/agents` | 149,031,551 | 137,550,207 | −7.7% |
  | `bench/rules` | 101,289,919 | 93,549,024 | −7.6% |
  | `bench/determinism/sim` | 68,240,743 | 66,540,743 | −2.5% |
  | `bench/micro` | 159,847 | 155,847 | −2.5% |

  `bench/agents` and `bench/rules` are now below where they were before 0.11.0 (140,949,550 and 94,478,028). The calls they make are back to 0.10's.

  Through C, the type test every store and array door makes is now always inlined, where the compiler used to decide that build by build. `bench/agents` runs 9.6% fewer instructions than in 0.11.0, `bench/graph` 8.7%, `bench/rules` 4.6% and `bench/luau/trig` 4.4%. The rest are lower or within 0.3%, except `bench/luau/qsort` at +0.9%, which is in the door for a call through a function value, compiled differently in this build. ([#374](https://github.com/Rawframe-Project/kest/pull/374))

Range analysis, which drops a check that can be proved never to fail, follows in a later release.

## [0.11.0](https://github.com/Rawframe-Project/kest/compare/v0.10.3...v0.11.0) (2026-12-19)

This release adds contracts and makes a whole number that does not fit stop the program. **That is a breaking change:** a program that relied on whole numbers wrapping now stops where it used to carry on, and has to say it means to wrap through the new `std.wrapping`. Two functions of the standard library also give a different answer to a program that never stops: `random.between` over a span past the top of an `i32`, and the `bytes` readers given a count past 2^31 - 1 (see Fixed). A replay that calls either that way differs. `KEST_PROFILE_VERSION` moves from 5 to 6 (`kest-det 6`), because what a deterministic program observes changed. `KEST_ABI_VERSION` (5), the JSON schema (4) and the edition (2026) are unchanged, so a host built against 0.10 keeps working without a change.

### ⚠ BREAKING CHANGES

- **A whole number that does not fit stops the program** (`K0671`, "this does not fit in `T`"), in the machine and in C alike. This covers:
  - `+`, `-`, `*` and unary `-` past either end of the type;
  - `MIN / -1`;
  - a conversion to a type that cannot hold the number: `u8(300)`, `u64(-1)`, a `u64` past the top of an `i64`.

  A shift count at or past the width of its type, or below nought, stops it too (`K0604`), for `<<` and `>>` alike; the bits a shift moves out are still dropped. `MIN % -1` is 0, since that fits. A constant that does any of this is refused where it is written (`K0504`). A program that means to wrap says so: `wrapping.add(x, 1)`, `wrapping.toU8(i64(n))`. ([#371](https://github.com/Rawframe-Project/kest/pull/371))

### Added

- **`requires` and `ensures` on functions**, asked on every call in both engines. A condition that does not hold stops the program with `K0670` at the condition, with the call beneath it. A contract only reads: whatever it reaches keeps `no.alloc`, `no.host` and `deterministic` (`K0403`), and it may not write into what it was handed (`K0404`). New codes: `K0218`, `K0219`, `K0403`, `K0404` and `K0670`. ([#367](https://github.com/Rawframe-Project/kest/pull/367))
- **`std.wrapping`**, written in Kest and keeping every promise. It has `add`, `sub`, `mul`, `neg`, `div`, `shl` and `shr` for all eight whole-number types, and `toI8` … `toU64` from an `i64`, a `u64` or an `i32`. `examples/wrapped.kest` runs every one of them. ([#371](https://github.com/Rawframe-Project/kest/pull/371))

### Changed

- **`std.fdlibm` reads a double's high word without a call into `std.wrapping`**, with the same bits. Through C this takes back most of what overflow checks cost the library's mathematics: `bench/determinism/sim` runs 34% fewer instructions than it did with #371 alone, and `bench/luau/trig` 19% fewer. The C backend also marks the doors that say a program stopped as cold. ([#372](https://github.com/Rawframe-Project/kest/pull/372))

### Fixed

- **`random.between(s, from, to)` returned `from` every time when `to - from` was past the top of an `i32`**, for example `between(s, -2000000000, 2000000000)`. The span wrapped negative and `below` answered 0. The span is now worked out in 64 bits, and the call returns a number spread across the range. ([#371](https://github.com/Rawframe-Project/kest/pull/371))
- **The `bytes` readers moved backwards on a count past 2^31 - 1.** `readBytes`, `readI32s`, `readF32s` and `readText` wrapped such a count negative, moved the reader back without marking it short, and returned an empty run. They now mark the reader short. ([#371](https://github.com/Rawframe-Project/kest/pull/371))
- **`kest fmt` dropped the brackets around a unary operator's operand**, so `-(a + b)` was written as `-a + b`, which is a different program. `check-fmt.sh` now formats hundreds of generated bracketed expressions and holds each to the same tree. ([#370](https://github.com/Rawframe-Project/kest/pull/370))

### What overflow checks still cost

Instructions run at this release (5c1764f6) against main just before #371 (447c9f74). The machine column is `KEST_DEEP=1 out/dev/kest-debug run <file>`; the C column is callgrind's count for `kest emit --c <file>` built with `cc -O2` against the same tree's `libkest.a`. Each tree runs its own binaries over its own library, and `bench/micro.kest` is #371's in both, since the old one overflows.

| program | machine | through C |
| --- | ---: | ---: |
| `bench/determinism/sim` | +8.7% | +24.7% |
| `bench/control` | unchanged | +23.7% |
| `bench/rules` | +7.2% | +21.6% |
| `bench/luau/life` | unchanged | +18.2% |
| `bench/luau/trig` | unchanged | +17.1% |
| `bench/agents` | +5.7% | +5.2% |
| `bench/graph` | unchanged | +1.6% |
| `bench/micro` | −7.3% | +1.0% |
| `bench/luau/qsort` | +0.4% | +0.9% |
| `bench/words`, `luau/matrixmult`, `frame`, `kernel` | unchanged | +0.2% or less |
| `bench/luau/pcmmix` | −1.8% | −33.2% |

In the machine, almost all of it is small bodies that are now called instead of written into their caller, because they hold a check. Through C, it is the checks themselves.

Two changes follow:
- **Carried faults.** A body that can stop the program can be carried into its caller, and a stop inside it is said the way the call would have said it. Measured on its branch, the machine runs `bench/agents` in 137.6M instructions and `bench/rules` in 93.5M, below the 140.9M and 94.5M before #371.
- **Range analysis.** A check that can be proved never to fail is dropped, in both engines. It is aimed at the C numbers above and at the comparisons with Luau in #300–#302.

## 0.10.3 (2026-12-19)

This release brings the project's own checks back to passing, and updates the actions that check and publish the project. No program or host has to change. The language, what is refused and every code stay as they were. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 5`), the edition (2026) and the JSON the command line writes are unchanged.

### Changed

- **Actions updated:**
  - the organization's shared workflows and the docs check, from 0.0.57 to 0.0.68;
  - CodeQL, which runs on `github/codeql-action` 4.39.5.

  ([#352](https://github.com/Rawframe-Project/kest/pull/352))

### Fixed

- **The Windows package check failed on the current runner image.** The windows-2025 runner image stopped carrying `unzip`. Because of that, the check that unpacks the Windows package and runs what is inside it failed on every run from 2026-12-15. The check now unpacks the package with Windows' own `tar`. The package itself is unchanged. ([#364](https://github.com/Rawframe-Project/kest/pull/364))

## 0.10.2 (2026-12-05)

This release corrects the suggestion under five kinds of `K0314` refusal, and updates the actions that check and publish the project. No program or host has to change. What is refused and every code stay as they were. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 5`), the edition (2026) and the JSON the command line writes are unchanged.

### Changed

- The release workflow runs on `actions/create-github-app-token` 3.4.0 and `anchore/sbom-action` 0.24.4. CodeQL and Scorecard run on `github/codeql-action` 4.39.4 and `ossf/scorecard-action` 2.6.0. ([#307](https://github.com/Rawframe-Project/kest/pull/307))

### Fixed

- **Arithmetic was given a suggestion written for an order.** `+`, `-`, `*`, `/` and `%` on a struct, an enum, an array or a `bool` are refused with `K0314`, as before. So is `%` on a vector. The suggestion under the refusal was the one written for an order: write a comparison function for two of the struct, or walk two arrays and compare what they hold. The order suggestions now go only with `<`, `<=`, `>` and `>=`, and arithmetic on those types is refused with no suggestion. ([#348](https://github.com/Rawframe-Project/kest/pull/348))

## 0.10.1 (2026-12-05)

This release fixes:

- a held world that crashed or was refused past a piece of text;
- a resume that answered the wrong call or wrote past a narrow frame;
- the words of the frame doors' refusals;
- a type written under the whole of its module.

No host has to change. A program that writes a type under the whole of its module, such as `shop.stock.Crate`, is now refused in every edition, because the documentation never allowed it. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 5`), the edition (2026) and the JSON the command line writes are unchanged.

### Fixed

- **A behaviour that contradicted the documentation, fixed in every edition** (`docs/user/editions.md`). A file writes what another module declares through the last part of the module's name, such as `stock.Crate`, and a value written whole was already refused. A type written under the whole of its module, such as `shop.stock.Crate`, was not:
  - With the module imported, it compiled, and `K0511` said to take the import out.
  - Without the import, `K0325` said to import `shop`, a module that does not exist.

  It is now refused with `K0301`. The suggestion names the last part to write and, where the module is not imported, the import to write. A program that wrote a type this way writes the last part instead. ([#345](https://github.com/Rawframe-Project/kest/pull/345))
- **A held world with a piece of text in it was read one slot early past the text.**
  - `kest_held_run` read the text's length as a run handle, and the host crashed.
  - The world's memory was kept slot by slot, past the text one slot early. Text the program made and a handle an enum case carries were never kept at all. A collection between calls gave that memory back, and the next `kest_held_call` was refused with `K0636`.

  Every slot of a held world is now kept, and each piece is read where it is. ([#334](https://github.com/Rawframe-Project/kest/pull/334))
- **`kest_resume` answered for the wrong call, or into too small a frame.**
  - After a bound function had called back into the program before the stop, it answered what the call back in had answered. It now answers the outer call's.
  - It copied an answer into a frame narrower than the answer and answered `true`. That frame is now refused with `K0611`, as `kest_call` refuses it, and the machine stays stopped. ([#339](https://github.com/Rawframe-Project/kest/pull/339))
- **The frame doors' header and refusals said slots where they count pieces.** `kest_frame_fills` and `kest_frame_reads` take one kind for each piece of a layout, and a piece of text is one kind over two slots. `kest.h` said one kind a slot, and the `K0634` refusals called pieces slots. The header and the refusals now say pieces, and a wrong kind is named with the slot its piece starts at: "`i32` in slot 2, piece 1". What a host passes and what is accepted do not change. ([#336](https://github.com/Rawframe-Project/kest/pull/336), [#340](https://github.com/Rawframe-Project/kest/pull/340))
- **The gate's checks failed on macOS for reasons that had nothing to do with the library.**
  - They now edit with `sed` in a form BSD's sed reads, and read Mach-O's `nm`.
  - `wasm` and `ceilings` are skipped where their tools are missing, or where `ulimit -v` limits nothing, unless `CI` is set. ([#342](https://github.com/Rawframe-Project/kest/pull/342))

## 0.10.0 (2026-12-04)

This release fixes three refusals that said too little or said it in the wrong place, and makes reading source and narrow arithmetic faster. No program or host has to change, though a host that lends an optional with a presence byte other than 0 or 1 is now refused where it was not. `KEST_ABI_VERSION` (5), the determinism profile (`kest-det 5`), the edition and the JSON the command line writes are unchanged.

### Added

- `bench/rivals.sh` fetches Lua 5.4.9, Luau 0.747, wasm3 0.9.0 and wasi-sdk 34.0, checks each against a pinned checksum before anything in it runs, and builds them under `out/rivals`. `bench/compare.sh` runs wasm3 beside Kest, and `bench/cpu.py` measures processor time where `perf` is missing. ([#304](https://github.com/Rawframe-Project/kest/pull/304))

### Changed

- Reading source steps straight past printable ASCII, tabs and line ends instead of looking each byte up. Getting a 107,135-line program to `main` takes 11.7% fewer instructions, and reading it drops from 20.6 ms to 14.3 ms. ([#306](https://github.com/Rawframe-Project/kest/pull/306))
- Arithmetic on numbers narrower than a slot stays inside the machine's loop. `bench/control` runs 18% faster and `bench/rules` 5%. ([#308](https://github.com/Rawframe-Project/kest/pull/308))

### Fixed

- Build options more than 4096 bytes longer than this library reads made `kest_build`, `kest_build_from` and `kest_held_new` answer NULL with nothing said, even with `errors` set. They are now refused with `K0669` written to the options' `errors`, as options only a little too long already were. ([#298](https://github.com/Rawframe-Project/kest/pull/298))
- An index past the end, read straight into a local or handed to a call (`let one = all[at]`, `weighed(all[at])`), was reported at the `let` or the call by the default machine, and at the index under `KEST_PLAIN=1`, under `KEST_NOOPT=1` and in compiled C. Every engine now reports it at the index, and so does `K0668` for a lent element read the same way. ([#319](https://github.com/Rawframe-Project/kest/pull/319))
- A lent optional whose presence byte is neither 0 nor 1 was read as holding its value. Both engines now stop the program with `K0668` where it is read: "an optional here says whether it holds something with 2, which is neither nought nor one". ([#317](https://github.com/Rawframe-Project/kest/pull/317))

## 0.9.0 (2026-11-29)

This release settles the shape of the C API for 1.0. Every host that embeds Kest changes. `KEST_ABI_VERSION` moves from 4 to 5. The language, the determinism profile (`kest-det 5`), the edition and the JSON the command line writes are unchanged. [Migrating a host](#migrating-a-host-to-090) below lists every change a host makes.

### Changed

- **Breaking:** Nine doors answer `bool` and write their answer through a last parameter: `kest_entry`, `kest_entry_of`, `kest_gave_text`, `kest_stopped`, `kest_stopped_in`, `kest_came_from`, `kest_next_at`, and the two stack doors now named `kest_stack_entry` and `kest_stack_ip`. They used to answer -1 when refused. On false the parameter is still written: -1 for an entry, which `kest_call` refuses, and 0 for an offset or a length. A NULL parameter answers false, except for `kest_stopped`, which takes NULL so a host can ask only whether the machine stopped. Offsets are `uint32_t`. ([#288](https://github.com/Rawframe-Project/kest/pull/288))
- **Breaking:** `kest_build`, `kest_build_from`, `kest_held_new` and `kest_start` take an options struct by pointer, `KestBuildOptions` (`library`, `errors`, `form`, `room`, `work`) or `KestStartOptions` (`limits`, `untrusted`). They used to take these settings as arguments. NULL means every setting at its default. `KEST_BUILD_OPTIONS(.errors = stderr)` and `KEST_START_OPTIONS(.limits = &limits)` make options in C with the size filled in. ([#294](https://github.com/Rawframe-Project/kest/pull/294))
- **Breaking:** These structs now start with a `size`: the options, `KestLimits` and `KestCounted`, `KestTelemetry` and `KestPause`, which a host and the library fill for each other. Whoever owns the memory sets it to `sizeof` the struct, so a 1.x release can add a field at the end and a host built against an older header still works.
  - Options or limits handed in are read as far as the library knows. If something is set past what this library reads, they are refused with the new `K0669`: written to `errors` for a build, or into the build's report for `kest_start`.
  - A struct a door fills is filled only as far as both sides know, and `size` is set to how far that was. One smaller than 1.0's is left as it was, and `kest_counted` and `kest_telemetry` answer false.
  - `KestCounted.heap` and `.most` are `uint64_t`, so `KestCounted` has the same fields on 32-bit and 64-bit, and `KestStartOptions.untrusted` is a 64-bit word. None of these structs ends in padding.

  ([#294](https://github.com/Rawframe-Project/kest/pull/294), [#295](https://github.com/Rawframe-Project/kest/pull/295), [#296](https://github.com/Rawframe-Project/kest/pull/296))
- **Breaking:** A stopped machine's stack is read through the `kest_stack_` doors, and a call's frame keeps `kest_frame_`. `kest_frames_deep`, `kest_frame_in`, `kest_frame_ip`, `kest_frame_slot`, `kest_frame_name`, `kest_frame_wide`, `kest_frame_at_address`, `kest_frame_written` and `kest_frame_text` are now `kest_stack_depth`, `kest_stack_entry`, `kest_stack_ip`, `kest_stack_slot`, `kest_stack_name`, `kest_stack_wide`, `kest_stack_by_address`, `kest_stack_written` and `kest_stack_text`. ([#296](https://github.com/Rawframe-Project/kest/pull/296))
- **Breaking:** `KestLayout` holds `pieces`, `count`, `slots`, `size`, `align` and `tagged`, plus `own`, an opaque pointer to the machine's part. A host's copy of a layout answers `kest_case_of` and `kest_layout_mark` as the original does, for as long as the build lasts. A layout a host fills in itself, with `own` NULL, gets a mark of 0 and no case. ([#293](https://github.com/Rawframe-Project/kest/pull/293), [#295](https://github.com/Rawframe-Project/kest/pull/295))
- **Breaking:** C written by `kest emit --c` binds only to the library of the `kest` that wrote it. A file written by another build is refused when it binds, rather than run. ([#292](https://github.com/Rawframe-Project/kest/pull/292))

### Added

- A C++ host includes `kest.h` as it is: the header declares its functions `extern "C"` itself, and a host that still wraps the include in `extern "C"` compiles too. `kest_build_options()` and `kest_start_options()` return options with the size filled in and every setting at zero. They are for C++, which has no compound literal for the macros to take the address of, and they work in C as well. ([#295](https://github.com/Rawframe-Project/kest/pull/295))

### Removed

- **Breaking:** `kest_build_within` and `kest_start_untrusted` are gone. Their settings are `KestBuildOptions.work` and `KestStartOptions.untrusted`. ([#294](https://github.com/Rawframe-Project/kest/pull/294))
- **Breaking:** `KestRun`, `KestCall`, `KestLedger` and `KEST_RUN_IS` leave `kest.h`. They were the C backend's own, and the library and the C it writes share them privately. ([#292](https://github.com/Rawframe-Project/kest/pull/292))
- **Breaking:** `KestLayout.type`, `.by_the_type`, `.any_value` and `.walk` leave the public struct. ([#293](https://github.com/Rawframe-Project/kest/pull/293))

### Migrating a host to 0.9.0

1. **Builds and machines.**
   - `kest_build(path, library, errors, form, room)` → `kest_build(path, KEST_BUILD_OPTIONS(.library = library, .errors = errors, .form = form, .room = room))`. Leave out what is NULL or 0, and pass NULL when every setting is.
   - `kest_build_from(files, count, library, errors, form, room)` → `kest_build_from(files, count, KEST_BUILD_OPTIONS(...))`.
   - `kest_build_within(path, library, errors, form, room, work)` → `kest_build(path, KEST_BUILD_OPTIONS(..., .work = work))`.
   - `kest_held_new(path, library, host, errors)` → `kest_held_new(path, host, KEST_BUILD_OPTIONS(.library = library, .errors = errors))`.
   - `kest_start(build, host, &limits)` → `kest_start(build, host, KEST_START_OPTIONS(.limits = &limits))`. `kest_start(build, host, NULL)` is unchanged.
   - `kest_start_untrusted(build, host, &limits)` → `kest_start(build, host, KEST_START_OPTIONS(.limits = &limits, .untrusted = true))`.
2. **Doors that answer `bool`.** Declare the variable the answer used to go into, pass its address last, and test the `bool`:
   - `entry = kest_entry(rt, name)` → `kest_entry(rt, name, &entry)`.
   - `entry = kest_entry_of(rt, name, at)` → `kest_entry_of(rt, name, at, &entry)`.
   - `length = kest_gave_text(rt, entry, frame, out, room)` → `kest_gave_text(rt, entry, frame, out, room, &length)`, where `length` is a `size_t`.
   - `at = kest_stopped(rt)` → `kest_stopped(rt, &at)`, or `kest_stopped(rt, NULL)` to ask only whether it stopped.
   - `entry = kest_stopped_in(rt)` → `kest_stopped_in(rt, &entry)`.
   - `offset = kest_came_from(rt, entry, at)` → `kest_came_from(rt, entry, at, &offset)`.
   - `next = kest_next_at(rt, entry, at)` → `kest_next_at(rt, entry, at, &next)`.
   - `entry = kest_frame_in(rt, deep)` → `kest_stack_entry(rt, deep, &entry)`.
   - `at = kest_frame_ip(rt, deep)` → `kest_stack_ip(rt, deep, &at)`.

   Offsets and `at` are `uint32_t`, and entries are `int32_t`.
3. **Renamed stack doors**, with the same arguments:
   - `kest_frames_deep` → `kest_stack_depth`
   - `kest_frame_slot` → `kest_stack_slot`
   - `kest_frame_name` → `kest_stack_name`
   - `kest_frame_wide` → `kest_stack_wide`
   - `kest_frame_at_address` → `kest_stack_by_address`
   - `kest_frame_written` → `kest_stack_written`
   - `kest_frame_text` → `kest_stack_text`
4. **Sized structs.**
   - `KestLimits limits = {slots, depth, heap, fuel}` → `{sizeof(KestLimits), slots, depth, heap, fuel}`.
   - A `KestLimits` handed to `kest_needs`, `kest_needs_of`, `kest_needs_from`, `kest_bound`, `kest_bound_of`, `kest_bound_from` or `kest_allowed`, a `KestCounted` handed to `kest_counted`, and a `KestTelemetry` handed to `kest_telemetry` each have `size` set first: `KestCounted counted = {.size = sizeof(KestCounted)}`. One left at `size` 0 is not filled.
   - `KestCounted.heap` and `.most` are `uint64_t`, so print them with `PRIu64` or a cast, not `%zu`.
   - A `KestPause` the library hands over says in `size` how much it wrote. A host built against a later header reads a field only where `size` reaches past it.
5. **Layouts.** Read only `pieces`, `count`, `slots`, `size`, `align` and `tagged`. Copy a `KestLayout` by value when you need to, as long as the build it came from lasts.
6. **C written by `kest emit --c`.** Write it again with this release's `kest`, and link it against this release's library.
7. **C++ hosts.**
   - `#include "kest.h"` needs no `extern "C"` around it.
   - Make options with `KestBuildOptions options = kest_build_options(); options.errors = stderr; kest_build(path, &options);`, and the same with `kest_start_options()` for `kest_start`.
   - Make limits with `KestLimits limits = {sizeof(KestLimits), 0, 0, heap, fuel};`, or with `KestLimits limits = KestLimits(); limits.size = sizeof limits;` and then set the fields.

## 0.8.1 (2026-11-29)

### Fixed

- `kest lsp` completion offers each function and constant the way the open file writes it: the file's own names bare, and an imported module's behind the name it was imported as (`math.min`). It offered every name under its module's whole name, so `m.twice` for a file's own function and `std.math.min` for an imported one (warned about with `K0511`), and also offered names the file cannot reach: `std.math.Math.sqrt`, a door only `std.math` may call, and the names of modules the file does not import. A name shared by several functions is offered once, where it was offered once for each. ([#276](https://github.com/Rawframe-Project/kest/pull/276))
- `kest lsp` sends an empty list of diagnostics for a buffer the editor closes. It sent nothing, so a mistake typed into a buffer that was closed without saving stayed in the editor against a file whose saved copy does not have it. ([#278](https://github.com/Rawframe-Project/kest/pull/278))

## 0.8.0 (2026-11-27)

### Changed

- **Breaking:** `math.round` of an `f64` answers the nearest whole number, a half going up, where it answered `floor(value + 0.5)` with the addition rounded before `floor` saw it. `math.round(0.49999999999999994)` answers `0` where it answered `1`; an odd whole number past 2^52, such as `4503599627370497.0`, answers itself where it answered the even number above it; and `math.round(-0.0)` is `-0.0` where it was `0.0`. `math.round(2.5)` is still `3` and `math.round(-2.5)` is still `-2`, and `math.round` of an `f32` is unchanged. A `deterministic` program sees the new answers, so the determinism profile is `kest-det 5` (`kest_profile()`): a replay or a save written under `kest-det 4` that rounds an `f64` may not play back the same. ([#261](https://github.com/Rawframe-Project/kest/pull/261))
- **Breaking:** A function value can no longer be held as a type that promises more than it does. A function taking a `fn() no.alloc` held as one taking any `fn()` (`let loose: fn(fn()) = careful`), and a `[fn() no.alloc]` handed where a `[fn()]` is wanted, are refused with `K0310`. The checker accepted both, so a `no.alloc`, `no.host` or `deterministic` function could be handed a function that broke its promise, and the machine stopped the program at that call with `K0623`, calling it a fault in the compiler. A store and a reference are held to the same promises as what they hold, like an array. The other way round now compiles where it was refused: a function taking any `fn()` may be held as one taking a `fn() no.alloc`. ([#269](https://github.com/Rawframe-Project/kest/pull/269))

### Fixed

- Two functions of one name that differ only in a promise on a function they take, such as `take(step: fn() no.alloc)` and `take(step: fn())`, are two functions whichever is written first. With the promising one first, the second was refused with `K0304` ("`take` is already declared"). A call with a function that keeps the promise matches both and is refused with `K0329`; a call with one that does not picks `take(step: fn())`. Named where a function type is wanted, as in `let f: fn(fn()) -> i32 = take`, the name is the one whose type is exactly that one. ([#271](https://github.com/Rawframe-Project/kest/pull/271))

## 0.7.0 (2026-11-05)

### Changed

- **Breaking:** A program reads and writes one of a fixed run at an index worked out while running where the run is inside one of another run at an index written down, inside an element of an array (`boxes[0].ss[1].xs[j]`). The verifier refused it under every build and switch as a fault in the compiler, with `K0411` ("`load.at` at 102 reads layout 0 at 24 bytes into what an address is at, which has no such field there"): with `struct S { tag: i32; xs: [i32; 4] }`, `struct Box { ss: [S; 2] }`, `boxes` holding one `Box` of `S(1, [1, 2, 3, 4])` and `S(2, [5, 6, 7, 8])` and `j` worked out while running as 2, a program printing `boxes[0].ss[1].xs[j]`, writing 9 there and printing `boxes[0].ss[1].xs[2]` now prints `7` and `9`. A run of runs with its first index written down (`bs[0].grid[1][j]`) is the same case. Nothing the verifier accepted before changes, and no instruction the compiler writes changes. ([#254](https://github.com/Rawframe-Project/kest/pull/254))
- **Breaking:** A program writes one of a run of runs at indexes worked out while running, in a local and inside an element of an array, and writes one of a run in a local at such an index with an operator or into a field of one. Each was refused under every build and switch as a fault in the compiler, with `K0505` ("this assigns to something that is not a place, which the checker allowed"): with `struct P { x: i32; y: i32 }`, `grid: [[i32; 3]; 2]` holding `[[1, 2, 3], [4, 5, 6]]`, `xs: [i32; 3]` holding `[1, 2, 3]`, `ps: [P; 2]` holding `[P(1, 2), P(3, 4)]`, and `i` and `j` worked out while running as 1 and 2, `grid[i][j] = 9`, `xs[i] += 5` and `ps[i].y = 9` were each refused, and printing `{grid[1][2]} {xs[1]} {ps[1].y}` after them now prints `9 7 9`. Where more than one index is worked out while running, each is held to its own count, so an index past its run is refused with `K0604` naming that index and that run's count ("index 3 is outside 3 of them"), in every engine and in a body compiled to C. `kest emit` writes one new instruction, `in.run`, and `load.slots` and `store.slots` carry how many slots of one of the run they read or write. A program that compiled before compiles to the same instructions, with `load.slots` and `store.slots` each two bytes wider. ([#256](https://github.com/Rawframe-Project/kest/pull/256))
- **Breaking:** A program writes one of a run that is a field of one of another run, each at an index worked out while running (`ss[i].xs[j] = 9`), in a local and inside an element of an array, with `=` or an operator. Each was refused under every build and switch as a fault in the compiler, with `K0505` ("this assigns to something that is not a place, which the checker allowed"): with `struct S { tag: i32; xs: [i32; 4] }`, `ss: [S; 2]` holding `S(1, [1, 2, 3, 4])` and `S(2, [5, 6, 7, 8])`, and `i` and `j` worked out while running as 1 and 2, `ss[i].xs[j] = 9` followed by printing `ss[1].xs[2]` now prints `9`. An index past its run is refused with `K0604` and that run's count. Inside an element, a write whose right-hand side writes the same element, or grows the array, keeps what the right-hand side wrote. A program that compiled before compiles to the same instructions. ([#257](https://github.com/Rawframe-Project/kest/pull/257))

## 0.6.0 (2026-11-04)

### Changed

- **Breaking:** A program reads one of a fixed run inside an element of an array at an index worked out while running, wherever the run sits in the element. When the run was not the element's first field, the program was refused under every build and switch as a fault in the compiler, with `K0505` ("this leaves the stack 1 deep and a statement leaves it as it found it"): with `struct Row { tag: i32; count: [i32; 3] }`, a function returning `rows[k].count[at]` did not compile, and now, with `rows` holding `Row(7, [10, 20, 30])`, it answers 30 for `k` 0 and `at` 2. The same held for a run of `bool` and for a run inside a struct inside the element. A program that compiled before compiles to the same instructions. ([#246](https://github.com/Rawframe-Project/kest/pull/246))
- **Breaking:** A program writes one of a fixed run inside an element of an array at an index worked out while running, with `=`, `+=`, `-=`, `*=` or `/=`. Every such write was refused as a fault in the compiler, with `K0505` ("this assigns to something that is not a place, which the checker allowed"), whichever field the run was; only a run held in a local could be written at such an index. With `struct Row { count: [i32; 3] }`, `rows` holding `Row([10, 20, 30])` and `at` worked out while running as 1, `rows[0].count[at] = 99` followed by `rows[0].count[at - 1] += 5` now leaves the run `15 99 30`. An index past the run is refused with `K0604` ("index 3 is outside 3 of them"), the sentence a run in a local gets, in every engine and in a body compiled to C. A write whose right-hand side grows the array is written into the array as it is after it grew. `kest emit` writes these as two new instructions, `load.elem.run` and `store.elem.run`. A program that compiled before compiles to the same instructions. A run of runs written at two indexes worked out while running (`grid[i][j] = 9`) is still refused, in a local as well as in an element ([#249](https://github.com/Rawframe-Project/kest/issues/249)). ([#250](https://github.com/Rawframe-Project/kest/pull/250))
- A `bool`, or a set of flags, read through an address worked out before the read (`load.at`) is looked at only when the address is in memory a host lent, as a read that knows its array already was. Every such read was looked at, of the machine's own memory too. Nothing a program or a host sees changes: every read refused before is refused with the same line. A program reading `rows[k].cells[i]` 800,000 times from a `[Row]` of 1000 `struct Row { cells: [bool; 4] }` it filled itself runs in 131,499,448 instructions where it took 162,700,128, under `perf stat -e instructions:u` with the program and commands the pull request gives. ([#247](https://github.com/Rawframe-Project/kest/pull/247))

## 0.5.0 (2026-11-04)

### Changed

- **Breaking:** `kest lsp` and `kest dap` read a `\u` escape that is half of a UTF-16 pair with no other half as U+FFFD (`EF BF BD`). They wrote the three bytes UTF-8 would use for that number, `\ud800` as `ED A0 80`, which spell no character: an editor holds its buffer as UTF-16 and can send a lone half this way, and the language server then published `K0107` ("the byte `0xed` starts no character") once for each of the three bytes, while the file the same editor saves, with U+FFFD in the half's place, checks with nothing to say under `kest check`. A buffer with a lone half now checks, and under `kest dap` a lone half in a path or an expression reads as U+FFFD. A whole pair, and every other `\u` escape, is read as before. ([#233](https://github.com/Rawframe-Project/kest/pull/233))
- **Breaking:** A set of flags is held to the bits it has names for. `~` on a set flips only those bits, where it flipped every bit of its width, and `S(bits)` keeps only those bits, where it kept every bit it was given; either made a set that wrote itself as a set it did not equal. With `flags S: u8 { A B }`, `u8(S(u8(255)))` and `u8(~S())` answer 3 where they answered 255, `S(u8(12))` is `S()` where it held 12, and `~S() == S.A | S.B` is true where it was false, in every engine and compiled to C. `~` on a whole number, and a set with a name for every bit of its width, answer as before. A `deterministic` program observes this, so the profile moves from `kest-det 3` to `kest-det 4`. ([#238](https://github.com/Rawframe-Project/kest/pull/238))
- **Breaking:** A program that reads a `bool` that is not nought or one, or a set of flags with a bit none of its names cover, out of memory a host lent is refused with `K0668` where it reads it, as a tag with no case is refused with `K0651`. It went on with a value that was neither: with `flags Mood: u8 { Hungry Tired }` and a lent `[Sense]` of `struct Sense { up: bool; mood: Mood }`, a host writing 2 into `up` had `if senses[0].up` take its branch while `senses[0].up == true` was false, and writing 255 into `mood` had `u8(senses[0].mood)` answer 255, a `Mood` that wrote itself as `Mood.Hungry | Mood.Tired` and was not equal to it. Each read now stops with "`bool` here holds 2, which is neither true nor false" or "`Mood` here holds 255, which has bits it has no names for". A body compiled to C refuses with the same code and the same sentence. A lend whose bytes are values of their types, and a program reading its own memory, answer as before. ([#239](https://github.com/Rawframe-Project/kest/pull/239))
- **Breaking:** `kest hostile` hands a door that takes a set of flags one of four, chosen by the seed: the empty set, every flag the set names, one flag, or some of them. It wrote the empty set every time, so a door that went wrong on a flag was never handed one: for a door `Engine.felt(m: Mood)` with `flags Mood: u8 { Hungry Tired }`, seeds 1 to 8 wrote 64 calls of it, and every one was `Engine.felt(Mood())`. The same file and seed now write a different program wherever a door takes a set; a file with no such door is written as before, byte for byte. ([#243](https://github.com/Rawframe-Project/kest/pull/243))

## 0.4.0 (2026-11-04)

### Changed

- **Breaking:** `kest fmt` keeps the brackets around a block that gives a value (`|x| value`) wherever it is an operand: before a call, a field or an index, after a unary operator, and inside a binary operator. It dropped them and wrote a different expression while answering 0: `(|| 41 + 1)()` came out as `|| 41 + 1()`, a block giving a call, and `(|| c + 1) * 2` as `|| c + 1 * 2`; where that form was not stable, `fmt` refused the file as a fault in the formatter. None of these blocks compile (`K0367`), so no program that runs changes, but `fmt` now writes different bytes for a file holding one. A block in braces, and a block handed to a function as an argument, are written as before. ([#227](https://github.com/Rawframe-Project/kest/pull/227))

### Fixed

- `kest_held_begin` and `kest_held_call` refuse an `args` of NULL with a count above nought, answering false and writing `K0636` to `errors` with the door as the host named it ("`step` was handed 2 values and no address to find them at"). They copied `count` values from NULL and crashed the host. Values handed with an address are copied exactly as before. ([#225](https://github.com/Rawframe-Project/kest/pull/225))

## 0.3.0 (2026-11-03)

### Changed

- **Breaking:** `kest_gave_text` holds the text it writes out to the text it is in, as `kest_call` does for text handed in. It copied as many bytes as the frame's length slot said, from wherever its address slot pointed, asking only that the address was not NULL: a host that wrote 64 into the length of two bytes of text had 64 copied, and the checked build stopped on a read of poisoned memory; with -1 it read 4095 bytes. A frame whose text has an address that is not the machine's, or a length past the text there, now answers -1 with `K0632` ("slot N of the frame holds text with L in its length slot, which the text there cannot be, so it is not what `f` gave back"), and no room to list the program's own text answers -1 with `K0605`. What a call left in the frame is written out exactly as before. ([#215](https://github.com/Rawframe-Project/kest/pull/215))
- **Breaking:** `kest_text` refuses a length past 2,147,483,647 bytes, the most `len` counts, with `K0630` and the number, before a byte is read. A host that handed 2,147,483,648 bytes over had them taken, and the program's `len` answered 2147483648, which no `i32` holds; at 4,294,967,295 bytes the room asked for the copy wrapped to nought and the refusal said `K0605` "out of memory". Text of 2,147,483,647 bytes or fewer is taken exactly as before. ([#216](https://github.com/Rawframe-Project/kest/pull/216))

### Fixed

- `kest_takes_text` refuses a NULL among its words with `K0635` naming the word, before any word is read and with nothing written into the frame. A list with a hole in it crashed the host: in the reader for a number, in `strlen` for text. ([#219](https://github.com/Rawframe-Project/kest/pull/219))
- `kest_build_from` refuses a file with no path, the first or any after it, with `K0701` ("file N of the M a build was handed has no path", counted from nought) and answers NULL. A missing path after the first crashed the host at the first import, and one on the first file was said as a build handed no files. ([#221](https://github.com/Rawframe-Project/kest/pull/221))
- Seven doors answer a NULL name or path instead of crashing the host. `kest_entry` and `kest_entry_of` answer -1. `kest_borrow` with no `element` answers a lend with nothing in it and `K0610`. `kest_build_layout` answers nought. `kest_build`, `kest_build_within` and `kest_held_new` with no `path` answer NULL with `K0701` ("a build handed no path has no program to read") written to `errors`. ([#222](https://github.com/Rawframe-Project/kest/pull/222))

## 0.2.0 (2026-11-03)

### Changed

- **Breaking:** Text a host hands to `kest_call`, or a door answers with, is held to the text its address is in: what the heap place was asked for, or the program's own text it was cut from. Its length slot was never asked about, and the program read as many bytes as it said. `fn echo(t: text) -> text { return "{t}!" }`, called with two bytes of text said to be 200, copied 200 bytes, and the checked build stopped on a read of poisoned heap memory; four bytes said to be 12 read what a value before them left in the place, and the program's own text said to be longer read on into whatever the compiler wrote after it. A length past the text, or below nought, is now refused with `K0636` going in and `K0652` coming back ("takes text in slot N with L in its length slot, which the text there cannot be"); a negative length was taken before and the program stopped with `K0630`. Text cut short is read as before, and text whose length fits is taken exactly as before. ([#205](https://github.com/Rawframe-Project/kest/pull/205))
- **Breaking:** When the machine has no room to list the program's own text, the first time some crosses back, the call is refused with `K0605` (no room) and `kest_runtime_ran_out` counts it. It was refused with `K0636`, or `K0652` for a door's answer, as though the host's length ran past the text. ([#212](https://github.com/Rawframe-Project/kest/pull/212))
- **Breaking:** `os.read`, under the command line and in a release binary, answers a file's text when the file holds a zero byte, where it answered `none`, which is what a missing file answers: a program could not read back what it had just written. A zero is a character of text and `Io.read` already handed it over. A path holding a zero still names no file. ([#210](https://github.com/Rawframe-Project/kest/pull/210))

## 0.1.7 (2026-11-03)

### Fixed

- A handle a host hands to `kest_array_length`, `kest_lend_ends` or `kest_call`, or answers with from a door, has to be exactly what `kest_call` or `kest_borrow` gave: the front of an array or store header. Anything else in the machine's heap was read as a header. Text made with `kest_text` and beginning with the four bytes of an array's tag (`"RRAKAAAABBBBCC\001CDDDDDDDDEEEEEEEE"`) was an array 1094795585 long with room for 1111638594 to `kest_array_length`, a lend `kest_lend_ends` answered true for, and, handed to `kest_call` for a `[u8]` or answered from a door, stopped the host with a segmentation fault; a handle moved by one byte was read from the middle of a header. A call in or a door's answer with one is now refused with `K0636` or `K0652` ("an address of this machine's where no handle begins"), `kest_array_length` answers 0, and `kest_lend_ends` answers false with `K0637`. A handle the machine gave is answered exactly as before. ([#202](https://github.com/Rawframe-Project/kest/pull/202))

## 0.1.6 (2026-11-03)

### Fixed

- A function is not carried into its caller when the two frames, or the two stacks, would come to more than 65535 slots together; it is called instead, which is the same answer. The caller's frame was given the sum less 65536, and the verifier refused the body as a fault in the compiler: with `C` a constant of type `[[[bool; 25]; 25]; 40]` (25000 slots), a `fn copied` that copies its argument into a local and returns it, and `main` holding `C` and `copied(C)`, the program was refused under `kest` and `kest-debug`, by `kest emit` and by `kest build --release` with `K0408` ("`store.n` at 15 names slot 50000 of the 34464 there are"), and ran only under `KEST_PLAIN=1`. A program that never comes near 65535 slots compiles exactly as before. ([#200](https://github.com/Rawframe-Project/kest/pull/200))
- The verifier ends its walk of a body whose operand stack reaches all 65535 slots it may be given. A place reached at that depth was taken for a place not reached yet and walked again: a chunk of `load.n 0, 65535` and a `loop` onto itself, with room for 65535 slots, was still being walked by `kest_module_prove` after a minute, where the same chunk one slot shallower is refused at once with `K0411`. It is now refused with `K0411` too. A body whose stack stays under 65535 slots is walked exactly as before. ([#197](https://github.com/Rawframe-Project/kest/pull/197))

## 0.1.5 (2026-11-03)

### Fixed

- A shape holding a struct with no fields is moved, read and handed over with that struct as the one slot it is laid out as. It was walked as no slots, so everything after it was found one slot early. A `struct After { e: Nothing; n: i64 }` pushed into an array and read back had `n` as 0 where it was 42, in both engines and compiled to C, and nothing was said; the same held behind a `[Nothing; 3]` or a `Nothing?`, and an enum behind one was read back as a tag with no case (`K0651`), though the program wrote it. A host asking `kest_case_of` about the tag behind one was told it had no cases, and a host handing over a value with text behind one, filled correctly, was refused with `K0636`. A value with no such struct in it is moved exactly as before. ([#194](https://github.com/Rawframe-Project/kest/pull/194))

## 0.1.4 (2026-11-02)

### Fixed

- A function whose constant values come to more than 65536, counting every element of a table it reads, is refused with `K0502` and the number. Past that, an instruction naming one of them wrapped to the start of the function's values and read another, and nothing was said: a function reading two different tables of type `[[[bool; 32]; 32]; 32]` and then returning `7` answered 0, and a loop the compiler unrolls, two turns over one such table, counted 3 where the answer is 2. A function is not carried into one whose values it would take past the limit; it is called instead. A function within the limit compiles exactly as before. ([#190](https://github.com/Rawframe-Project/kest/pull/190))
- A `[T; N]` copied through a generic function's signature, when a call settles what `T` is, is held to the 65535 bytes and slots a value may be, and one too big is refused with `K0327` at the call. Its size wrapped to nought: with `D` of 32768 bytes, pushing `two(D, D)` of `fn two<T>(a: T, b: T) -> [T; 2]` twice into a `[[T; 2]]` wrote past the end of the array's element, and a release `kest` aborted with `double free or corruption`. A literal laid out as a `[T; N]` too big is refused at the literal. A program whose `[T; N]`s fit is laid out exactly as before. ([#186](https://github.com/Rawframe-Project/kest/pull/186))
- A function whose names hold more than 65535 slots at once, or which works on more than 65535 slots of values at once, is refused with `K0502` and the number, at the name or value that takes it past. It was refused with `K0505`, as a fault in the compiler, or with `K0408`, with a number that is not what it holds: `let both = [C, C]`, with `C` of 32768 slots, was said to leave -32768 slots of stack. A function within the limit compiles exactly as before. ([#187](https://github.com/Rawframe-Project/kest/pull/187))
- A function refused for one of the compiler's limits (`K0502`) is told that and nothing else. What came after was said as the compiler's own fault (`K0505`), and the body was handed to the backend, which refused it too and stopped the build: a piece of text with 65537 holes was said as `K0502`, `K0505` and `K0639`, as though the build had run out of memory. A function within every limit compiles exactly as before. ([#192](https://github.com/Rawframe-Project/kest/pull/192))

## 0.1.3 (2026-11-02)

### Fixed

- A program holding an optional whose size comes to more than 65535 bytes or slots, such as `Big?` for a struct `Big { xs: [i64; 8191] }` of 65528 bytes, is refused with `K0327`. Its size wrapped to nought: a struct holding one was laid out with its fields over each other, and pushing `none` twice into a `[Big?]` wrote past the array's element, so a release `kest` could abort with `double free or corruption`. A program whose optionals fit is laid out exactly as before. ([#183](https://github.com/Rawframe-Project/kest/pull/183))
- A host that reloads a held program which does not build is told the first error line and its place whole in `kest_held_reload`'s `said`, where it was told at most 511 bytes of the line, cut inside a name and with no place after it, however much room it gave. A `said` too short for the line is cut where a whole character ends. ([#176](https://github.com/Rawframe-Project/kest/pull/176))
- A refusal at a host crossing is said whole in both engines. A host's own words in `K0662`, from `kest_native_failed`, and a door's name in `K0654` and `K0631` were cut at 160 bytes, possibly inside a character. ([#173](https://github.com/Rawframe-Project/kest/pull/173))
- A function value a host hands in that is of another shape (`K0657`) or does not keep the caller's promise (`K0623`) is refused with the function's whole name and what it takes and gives, in both engines, where a long name was cut at 160 bytes and the rest of the sentence lost. A frame a body compiled to C finds wrong at a crossing is said whole too, where it was cut at 200 bytes. ([#180](https://github.com/Rawframe-Project/kest/pull/180))
- A body `kest emit --c` writes that reads an enum out of memory a host wrote or lent, and finds a tag with no case, says `K0651` in the machine's words, whole and with the machine's suggestion after it. An enum name longer than 56 bytes cut the sentence short, possibly inside a character, while the machine said it whole. ([#181](https://github.com/Rawframe-Project/kest/pull/181))
- `K0333` names each of the first eight combinations a `match` leaves unanswered whole, however long its cases' names are. A long name was cut to fit 128 bytes, so the message named a case the enum does not have, and the combinations after it were counted as "more". ([#175](https://github.com/Rawframe-Project/kest/pull/175))
- `K0329` says what a call passed and what each candidate takes whole. A long type name was cut at 256 bytes and the names after it left out. ([#177](https://github.com/Rawframe-Project/kest/pull/177))
- When an import is missing in a project, the suggestion under `K0701` lists every `source` directory of the project whole. A list longer than 512 bytes stopped inside a path, with no closing backtick and the directories after it left out. ([#178](https://github.com/Rawframe-Project/kest/pull/178))
- `kest debug`'s `locals` and the debug adapter's `variables` show a local holding text whole. Text of more than 253 bytes was cut short, with no closing quote, nothing to say there was more, and possibly half a character at the end. ([#179](https://github.com/Rawframe-Project/kest/pull/179))

## 0.1.2 (2026-11-02)

### Fixed

- A host that builds on two threads at once has each build answer what it would alone. One flag for the whole process said whether any arena had run out, so a build with all the room it needed was refused with `K0639` because a build on another thread ran out, and a language server's unsaved buffers and the lexer's last token room were shared by every build in the process. ([#130](https://github.com/Rawframe-Project/kest/pull/130))
- A host's `kest_entry` and `kest_entry_of` find a function by the name its file writes in a program whose module is named in 252 bytes or more, where they answered -1. ([#156](https://github.com/Rawframe-Project/kest/pull/156))
- A program whose `module` line names a module of 256 bytes or more checks like any other. A method call such as `p.get()` was refused with `K0307` though `get` is declared in the file, a call qualified with the file's own module was not found, and `kest check --json` listed every declaration as under no module (`"module":null`). ([#148](https://github.com/Rawframe-Project/kest/pull/148), [#155](https://github.com/Rawframe-Project/kest/pull/155))
- A project, and the standard library, are found under a path longer than about 1,000 bytes. A project there was not found, so an import from one of its `source` directories was refused as if there were no project; `kest doctor` said the library was not found, a file using `io` without importing it got no hint, and `kest release` said `kest.h` and the archive were not there. A run that ran out of memory while looking for the library says `K0639`, where it could take a library from somewhere else. ([#131](https://github.com/Rawframe-Project/kest/pull/131), [#137](https://github.com/Rawframe-Project/kest/pull/137))
- `kest new` refuses with `K0667`, before making anything, a name that is not UTF-8, has a control character in it, or has a directory longer than 255 bytes. A name with a line break wrote more lines into the manifest, a name with `"` or `\` made `--json` answer JSON that does not parse, and a name of about 200 bytes or more left empty directories behind and came back 1 without a word. A name with a control character or a byte that is not UTF-8 is now refused where a project was made. ([#129](https://github.com/Rawframe-Project/kest/pull/129))
- `--room`, `--fuel` and `--work` refuse a negative amount, which was read as one just under 2^64: `kest run --fuel -100` ran with no step limit. A script that passed a negative amount is now refused. ([#141](https://github.com/Rawframe-Project/kest/pull/141))
- `kest call` and a host handing words over with `kest_takes_text` read a whole number the way the language writes one. `010` is 10, where it was 8; a `u64` word up to 18446744073709551615 is read, where anything past 2^63-1 was refused with `K0624`; and `+5` and ` 5` are refused. ([#160](https://github.com/Rawframe-Project/kest/pull/160))
- `std.os`'s `read`, `write` and `exists` answer for no file when the path holds a zero byte, in `kest` and in the host `emit --c` writes into a release. The path was cut at the zero, so `os.write("keep.txt\0.other", ...)` wrote `keep.txt`. ([#150](https://github.com/Rawframe-Project/kest/pull/150))
- JSON that `--json`, `kest lsp` and `kest dap` write holds a byte that is not UTF-8 as `\ufffd`, where it wrote the byte raw and a reader refused the whole answer: `kest check --json` on a file named `bad\377.kest` could not be decoded. Text that was UTF-8 is written as before. ([#146](https://github.com/Rawframe-Project/kest/pull/146))
- A diagnostic that cuts a long list of names, or the source line under it, cuts where a character ends, so the text output stays UTF-8. ([#158](https://github.com/Rawframe-Project/kest/pull/158))
- `kest lsp` and `kest dap` read a header line of any length, where a line of 512 bytes or more could end the header early, stopping the server, or be read as another `Content-Length`. They read a client's numbers as JSON writes them: an `id` of `1e300` is answered with the id it came with, where the answer held `-9223372036854775808`, and `inf`, `NaN`, `0x10`, `+1` and `txyz` are not read as numbers or as `true`. ([#136](https://github.com/Rawframe-Project/kest/pull/136), [#143](https://github.com/Rawframe-Project/kest/pull/143))
- `kest debug` reads a command of any length, so `break <path>:<line>` with a path longer than about 500 bytes sets the breakpoint, where it ran the rest of the path as another command and the program ran past the line. `break` refuses a line that is not a plain line number: `break 3x`, `break +3` and `break 4294967299` each set a breakpoint at line 3. ([#139](https://github.com/Rawframe-Project/kest/pull/139), [#152](https://github.com/Rawframe-Project/kest/pull/152))
- On Windows, the directory walk under the language server's rename keeps the reason `_findfirst` gave when it fails, so a directory that is not there is not reported as one that cannot be read, or the other way round. ([#169](https://github.com/Rawframe-Project/kest/pull/169))

## 0.1.1 (2026-11-01)

### Fixed

- A call with more than sixteen arguments is checked like any other. A function value of seventeen parameters was refused as the wrong type (`K0310`) or called with the wrong count (`K0309`); a generic function, struct or enum with more than sixteen fields or arguments could not tell what its type parameter was (`K0343`); and an overloaded name called with more than sixteen arguments had nothing that took them (`K0329`). ([#115](https://github.com/Rawframe-Project/kest/pull/115))
- Every function of a name is tried, however many share it. Past the sixteenth or the thirty-second, a call or a method call was refused with `K0329`, `kest call` could not call it (`K0624`), and it was not found when named as a value. A second function taking the same parameters as one past the thirty-second was accepted, so one of the two could never be called; it is now refused with `K0304`. ([#119](https://github.com/Rawframe-Project/kest/pull/119))
- A `match` whose subjects make 2^32 combinations or more is refused with `K0333`, as too many, and the message says "at least 4294967295 combinations". The count wrapped at 2^32: four enums of 256 cases made no combinations at all, so a `match a, b, c, d` with a single arm was accepted as answering every one and returned that arm's value for all of them. A program like that is now refused. ([#121](https://github.com/Rawframe-Project/kest/pull/121))
- A real literal of 64 characters or more reads as its value, where it read as `0.0` without a word: `1.5` followed by seventy zeros was `0.0`. Every shorter literal reads the same bits as before. ([#124](https://github.com/Rawframe-Project/kest/pull/124))
- `kest call` on a name several functions share makes the machine big enough for the function it chose, not for the first of that name: with `count()` and `count(a0, a1, a2)` in one file, `kest call file.kest count 1 2 3` was refused with `K0602` before it ran. ([#118](https://github.com/Rawframe-Project/kest/pull/118))
- `kest parse --json` counts what a string's holes hold in `nodes`: a file returning `len("{s + s}")` and one returning `len("{s}")` both had 8. Only files with holes count differently. ([#116](https://github.com/Rawframe-Project/kest/pull/116))

## 0.1.0 (2026-10-31)

### Fixed

- In `kest lsp`, renaming a name another module declares edits every file of the project that names it, the declaring file included, in one edit, instead of the open file alone, which left the program naming something nothing declared. A rename that cannot be made whole is refused with a message rather than made in part: a name from the standard library or from outside the project, a file naming it outside the project (a file reached through a link out of the project counts as outside), a file in no project (add a `kest.project`), a project that does not build or that there was no room to read. A reference list is refused too when the checker had no room to note every use. A local is still renamed in its own file. ([#97](https://github.com/Rawframe-Project/kest/pull/97))
- **Breaking:** on Windows, `kest` reads and writes every path in UTF-8, so a file or directory whose name has a character outside the system's code page (a CJK or emoji directory, `nā`) is found, built and renamed in like any other, where it named another file or none. A project reached through a link into such a directory was taken for another directory, and a rename could count that directory's files as the project's. This needs Windows 10 version 1903 or later. On an older Windows, `kest` reads paths in the system's code page as before and refuses a rename that would edit another file. `kest lsp` reads a URI with a drive letter as VS Code writes it (`file:///c%3A/x`), where it read the path as `/c:/x`, and writes `file:///C:/x` back instead of `file://C:/x`. A Windows host that hands the library UTF-8 paths sets the same code page with a manifest of its own, as `embedding.md` says. ([#102](https://github.com/Rawframe-Project/kest/pull/102))
- A host that sets a locale with another decimal point (`de_DE`, `fr_FR`, `ps_AF`) has numbers read and written as in the C locale. Under a decimal comma the lexer read `1.5` as `1` and `0.1` as `0`, every number was printed with a comma and a `.0` after it (`0,001.0`), and `emit --c` and `build --release` wrote constants such as `0x1,8p+0`, which is not C; the editor tools' JSON reader, the debugger, the disassembler and two of the machine's messages did the same. A host may now set any locale. Nothing changes in the C locale. ([#105](https://github.com/Rawframe-Project/kest/pull/105))
- In `kest lsp`, rename and references answer when asked from where a local, a parameter or a function is declared, as they do from a use, instead of answering `null` and `[]`. References put the declaration first when the request asks for it with `includeDeclaration`. A declaration nothing uses still gets no answer. ([#106](https://github.com/Rawframe-Project/kest/pull/106))
- `kest build --release` works with the Windows `kest.exe`. It links `kest.lib`, which the MSVC build and the Windows archive hold, where it looked for `libkest.a` and refused with `K0663`; it runs `cl` when `CC` is not set and hands `cl` or `clang-cl` MSVC's flags; it names the release after the last `/` or `\`, so `examples\math.kest` makes `math`; and it leaves no `.obj` behind. A release made on Windows writes the same bytes as `kest run` and as every other platform, with `\n` line ends instead of `\r\n`, and keeps a multiply and an add two roundings under MSVC as under Clang and GCC. ([#107](https://github.com/Rawframe-Project/kest/pull/107))

## 0.0.4 (2026-10-29)

### Fixed

- In a project whose `kest.project` cannot be read as one (a name it does not know, an edition it does not know, more `source` lines than it reads), `check`, `run`, `build`, `test` and the rest say `K0709` with what is wrong and come back 1, instead of passing over the manifest to the directory above, reading the program in the first edition, saying `K0649`, or running no tests and coming back 0. `kest lsp` shows it at the start of the open file, and shows a build that ran out of memory there as the command line says it. A program in a project whose manifest has a mistake in it is now refused where it ran before. ([#59](https://github.com/Rawframe-Project/kest/pull/59))
- In the playground the monotonic clock is `performance.now()`, never going below what it last answered, instead of the wall clock in whole milliseconds; the processor-time clocks are the monotonic one, and any other clock is refused with `EINVAL`. ([#61](https://github.com/Rawframe-Project/kest/pull/61))
- `Host.fileRead`, `Io.read`, `Host.arg` and `Engine.name` refuse with `K0662` when the heap has no room for the text they hand a program, instead of handing back an empty piece the machine refused with `K0652`, as text a broken host made up. `Host.fileRead` with no room to read the file refuses rather than answering `none`, and a length past 32 bits is refused rather than cut. The host `emit --c` writes does the same in `Host.arg` and `Host.fileRead`. ([#65](https://github.com/Rawframe-Project/kest/pull/65))
- A backslash at the end of a line or of the file ends a string unterminated (`K0101`), or a byte (`K0106`), instead of reading the line break, or a byte past the end of the file, as an escape (`K0103`); `lex --json` no longer writes a byte past the end of the file. A string or byte ends at `\r\n` as it does at `\n`, without a `K0109` for the carriage return. ([#67](https://github.com/Rawframe-Project/kest/pull/67))
- A NUL byte, and every other control character but tab, line feed and carriage return, is refused with `K0108` instead of ending the file where it stood: `check` passed over everything after a NUL, and `fmt -w` and the language server's formatting deleted it. `fmt` writes nothing, and the language server's formatting answers no edit, unless what the formatter wrote holds the same words as the file. A file holding such a control character is now refused where it was read. ([#70](https://github.com/Rawframe-Project/kest/pull/70))
- `kest test` with no room to list a project's tests, `kest build --release` with no room for the release's name or the compiler's words, and `tick` with no room for its events say `K0639` and come back 1, instead of running some of the tests and passing, making nothing and coming back 0, or saying `K0663` or `K0621`. ([#71](https://github.com/Rawframe-Project/kest/pull/71))
- `kest_held_reload` says there was no room when the host has none for the copies, frames and lists it keeps, instead of saying `save` did not answer bytes or `restore` would not make a world. A held world with no room to watch its files answers `kest_held_changed` with true, where it never noticed an edit again. ([#72](https://github.com/Rawframe-Project/kest/pull/72))
- `kest lsp` shows a module the open file reaches that does not build, with its first mistake, on the line that imports it or on the import it is reached through, and sends that module's own file what is wrong with it, and an empty list once a build reads it clean. Files are named to the editor from the root, the standard library's included when `KEST_LIB` or the path `kest` was started by is relative. ([#74](https://github.com/Rawframe-Project/kest/pull/74))
- `Host.fileRead` and `Io.read`, in the command line and in the host `emit --c` writes, refuse a read of more than 2,147,483,647 bytes (`KEST_MOST_READ`) with `K0662` and the number. On a host whose sizes are 32 bits wide, as the playground's are, the buffer's size wrapped there and the read wrote past it. A program reading a file of 2 GiB or more is now refused on every host. Reading a program from the standard input, and `kest hostile`'s read, say `K0639` at that size. ([#76](https://github.com/Rawframe-Project/kest/pull/76))
- A machine that cannot get its ground says `K0639` and frees what it made, instead of running and refusing the program's first value with `K0605` ("the program has used 0 bytes and this asked for 0 more"). ([#79](https://github.com/Rawframe-Project/kest/pull/79))
- `/*` is refused with `K0112`, a code of its own; `K0106` means only a byte with no closing quote. The message and the suggestion are the same. ([#80](https://github.com/Rawframe-Project/kest/pull/80))
- A `scratch { }` block whose lists the host would not grow says how many bytes they asked for, by the machine and not a ceiling, instead of "asked for 0 more". ([#81](https://github.com/Rawframe-Project/kest/pull/81))
- `kest_held_reload` says there was no room to call `save` whenever the machine ran out during the call: a second reload refused for the same size as the first used to say `save` did not answer bytes. A call refused for call depth or stack slots (`K0602`) counts as no room too, so a `save` stopped by depth is no longer blamed on the program. ([#82](https://github.com/Rawframe-Project/kest/pull/82), [#88](https://github.com/Rawframe-Project/kest/pull/88))
- In `kest lsp`, go to definition and references reach a name written under the module it came from (`thing.n()`, `thing.c`, the standard library's `math.min(1, 2)`), a call settled among overloads, a function of several named as a value (the one its type settles on), and the name of a type wherever it is written (`let h: Here`, `Here(1)`, `thing.Point`, `thing.Door.Open`). References list each use once, where a use in a generic's body or a constant's type was listed once for every time it was read. ([#89](https://github.com/Rawframe-Project/kest/pull/89), [#95](https://github.com/Rawframe-Project/kest/pull/95))
- What a string's hole holds after its value is refused with `K0201` ("expected the end of the hole"), where it was dropped without a word: `"[{s:4}]"` printed `[7]` for an `s` of 7, and `fmt` refused the file as a fault in the formatter. A program with something after a hole's value is now refused. ([#93](https://github.com/Rawframe-Project/kest/pull/93))

## 0.0.3 (2026-10-28)

### Fixed

- A machine that cannot get its heap arena, or the bookkeeping its program needs, says `K0639`; `K0638` is said only for the stack or frames a host picked. A host that saw `K0638` for a missing heap arena sees `K0639` instead. `emit` and every build no longer hand on a module whose proof could not start, `emit --c` and `build --release` free the C writer's scratch memory when compiling stops partway, and `hostile`, `new`, `doctor`, `lsp` and `dap` say `K0639` when their own memory cannot be made, instead of `K0701`, `K0605` or nothing. ([#30](https://github.com/Rawframe-Project/kest/pull/30))
- `kest lsp` answers every request. A message that is not JSON is answered with `-32700` and no id; one there was no memory to hold, or whose answer could not be written, with `-32603` and `K0639`, under its own id when that is a number or a plain name of at most 64 characters. `kest dap` says a message it could not read in the debug console and refuses a request whose response could not be written. A `Content-Length` of 2^64 - 1 no longer reads past the end of a buffer. ([#31](https://github.com/Rawframe-Project/kest/pull/31))
- `lsp` and `dap` refuse a message nested more than 64 deep and say the limit, instead of running out of stack and crashing. ([#34](https://github.com/Rawframe-Project/kest/pull/34))
- A build that runs out of memory while naming a local says `K0639` instead of crashing the compiler. ([#37](https://github.com/Rawframe-Project/kest/pull/37))
- A host that starts a machine with a door missing (`K0606`) no longer prints freed memory in the build report when memory runs short; the report says `K0639`. ([#38](https://github.com/Rawframe-Project/kest/pull/38))
- `check` and `emit` hand on their listing, and `call --json` its `needs`, only when it is whole. With no room for a part they used to print `?` for a type (and a different `signature` under `--json`), or leave lines out, and come back 0; now the run says `K0639`, and under `--json` the listing's fields are `null`. This holds on every target, the WebAssembly build the playground runs included. ([#40](https://github.com/Rawframe-Project/kest/pull/40), [#42](https://github.com/Rawframe-Project/kest/pull/42), [#44](https://github.com/Rawframe-Project/kest/pull/44))
- `fmt`, `parse`, `lex`, `check` and `run` say `K0639` (`K0658` under `--room`) and come back 1 when reading a file runs out of memory, instead of saying the file could not be read (`K0701`), or printing nothing and coming back 0. ([#48](https://github.com/Rawframe-Project/kest/pull/48))
- A function that `resumes` is no longer read as one that does not when memory runs short: `fmt` and `fmt -w` no longer drop `resumes c.at`, `parse` keeps it, and the checker and the compiler no longer blame the program with `K0368` or `K0505`. ([#49](https://github.com/Rawframe-Project/kest/pull/49))
- In a project, a manifest there was no room to read says `K0639` (`K0658` under `--room`) instead of being taken for no manifest, which made an import from one of its sources say `K0701`. ([#51](https://github.com/Rawframe-Project/kest/pull/51))
- `fmt --json` no longer hands an editor an edit that replaces the changed bytes with `""` when memory runs short, which deleted that part of the file on save. `lex --json` no longer writes `""` for a token or comment it had no room to copy or leaves out `comments`, and `lex` no longer drops every comment from its listing; each says `K0639` instead. Under `--json`, a span that holds a NUL byte is now written whole, with the byte as `\u0000`, where it used to be cut off at that byte. `lex --json`'s `cost`, `held` and `askings` now count the comment list: one allocation more, which is what `lex` takes. ([#52](https://github.com/Rawframe-Project/kest/pull/52))

### Changed

- A build in a project reads its manifest once instead of twice, and a `--room` ceiling counts it once. Under a ceiling, a manifest line with a name kest does not know can now be refused as no room rather than as an unknown name. ([#54](https://github.com/Rawframe-Project/kest/pull/54))

## 0.0.2 (2026-10-27)

### Fixed

- `kest build --release` starts the C compiler directly with an argument list instead of through `sh` or `cmd.exe`, so no path has to be quoted for a shell; on Windows a `CC` naming a `.bat` or `.cmd` file is still run by `cmd.exe`, as Windows runs every batch file. `CC` is split into words at spaces and tabs, the first naming the compiler and the rest passed as flags before kest's own; a run in double quotes stays one word, so a compiler under `C:/Program Files` can be named. A compiler that refuses and a compiler that is not there both still give `K0663`. ([#21](https://github.com/Rawframe-Project/kest/pull/21))
- Under `--json`, `doc` now writes a schema 4 object with `schema`, `diagnostics` and `errors`; `hostile` writes one object with `file`, `seed`, `calls`, `unmakeable` and the written file as `text` instead of ignoring the option; and `debug --json` is refused with `K0649`, pointing at `dap`. The command-line docs name the commands that report `cost` and `work`. ([#23](https://github.com/Rawframe-Project/kest/pull/23))
- `doc` writes its page whole or not at all: running out of memory partway through no longer leaves half an object before the refusal, and `doc` honours `--room`. Output with enough room is unchanged. ([#25](https://github.com/Rawframe-Project/kest/pull/25))
- `fmt`, `lex` and `parse` are refused cleanly when a file's arena cannot be made, instead of crashing, and `fmt` running out of memory now says `K0639` in text and in `--json` rather than reporting a fault in the formatter or nothing at all. ([#27](https://github.com/Rawframe-Project/kest/pull/27))

## 0.0.1 (2026-10-27)

The first release: a statically typed language for the gameplay half of a game, a bytecode machine an engine embeds through one C header, and a C backend for release builds.

### Added

- The language, edition 2026: integers and floats at every width with defined wrapping, `text`, structs, fixed runs, arrays, stores and references, enums that carry values, sets of flags, optionals, vectors, generics, function values, blocks, `defer`, `match`, working memory with `scratch`, and bodies that wait between frames.
- Promises the compiler proves over every body a function reaches: `no.alloc`, `no.host` and `deterministic`, the last under the `kest-det` profile 3, which gives the same bits on Linux on x86-64 and arm64, macOS on arm64 and Windows on x86-64.
- The embedding API in `include/kest.h` (ABI 4): building a program, machines with ceilings on stack, call depth, heap and steps, doors a program calls into its host, lending host memory, worlds kept across frames, and reloading a program under a running world.
- A mode for code nobody trusts: only the doors a host opens, a verifier over every compiled module, and ceilings refused in words.
- The command line: `check`, `run`, `call`, `tick`, `emit`, `fmt`, `lex`, `parse`, `profile`, `new`, `build`, `test`, `doc`, `doctor`, `hostile`, `debug`, `lsp` and `dap`, with `--json` output (schema 4) from the commands that check, run, build and format a program.
- `kest build --release` and `kest emit --c`, which write a program as C for a release build that answers what the machine answers.
- A release build's name is the program's base name and may use letters, digits, `.`, `_` and `-`, not starting with `-`; any other name is refused with `K0663` before anything is written. Every path in the compiler's command is quoted for the shell, and a long `CC` or a deep install is never cut short.
- The standard library in `lib/std`, written in Kest.
- A VS Code extension with the language server and the debugger, and a playground that runs the command line in the browser.
- Release archives for Linux on x86-64 and arm64, macOS on arm64 and Windows on x86-64, and a source archive.
