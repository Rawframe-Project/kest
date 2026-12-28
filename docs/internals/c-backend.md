# C backend

[`src/emitc.c`](../../src/emitc.c) writes the IR as C, which the host's compiler turns into the release engine. It is the second reader of the one IR: `lower` writes what the machine dispatches, and this writes what those instructions would have done, so the host's compiler can keep operands and loops in registers. The machine compiles in milliseconds and pays a dispatch per operation; this costs a C compile and pays nothing between operations. Neither replaces the other: the machine is what iteration and reloading want, the C is what a frame budget wants. User-facing use is in [Release builds](../user/release-builds.md).

## What a generated file is

One translation unit per program. It is both a translation and a host of that program:

- every body the backend can write, as a C function over a frame of `KestValue` slots;
- a table binding those bodies to a machine, exported as `kest_natives_here(KestRuntime *)`;
- with no `KEST_NO_MAIN`, a `main` that builds the program from source (or from files carried inside it, for `kest build --release`), binds the natives and runs `main`.

The file reads some of the machine's own memory directly (a run of elements, a standing call and the ledger of calls, which is the first thing a machine holds so that a body that calls reads it without a call of its own), and calls doors that are not in `kest.h`. Those shapes are the build's, not the ABI's: `src/value.h` lists their fields once, the library builds its structs from that list and the backend writes the same list into the file, and the file is bound with `KEST_NATIVE_SHAPES`. So a generated file is linked against the `libkest.a` of the `kest` that wrote it, and those structs may change in any release without moving `KEST_ABI_VERSION`.

Before any body is bound, `kest_native_from` holds the file to the machine by what is written into it: those shapes, the library's version, the `KEST_PROFILE_VERSION`, and `kest_module_text_mark` of the module it was written from, which is everything the machine will run and the text of every file a body is in. Another of any is refused with `K0673`, which says which. The names of the bodies are not enough: a body whose arithmetic changed has the name it had. Nor is what the machine runs: a mended backend writes another body for the same instructions, and a body that stops says where as a place in the text it was written from. The file is written once the module is proved, since the mark is over what the machine will run; a switch that changes that, `KEST_PLAIN` or `KEST_NOOPT`, has to be the same where the file is written and where it runs. `tools/check-c.sh` binds a file wrong in each of the four.

A body that holds something the backend has no C for is named in the file with the reason and left to the machine; compiled bodies call it through a door of its own, so one such body costs only itself. Over the examples and the library every body is written. The one known gap is a constant run of numbers containing an infinity, whose bits cannot be written in a C initializer; two checks keep a body like that on purpose so the door from compiled code into the machine stays exercised.

## Rules the generated C keeps

**Where a slot lives.** A slot is a C local (which the compiler may keep in a register) only when nothing about it can hold a pointer the collector must see and its address is never handed out. Otherwise it lives on the machine's stack, because the collector walks only the machine's stack for roots. Keeping every slot in both places, written through, was tried and bought nothing: what the reads saved, the writes cost.

**Handles in locals.** A handle may sit in a C local only in a body that cannot allocate, read off the declarations of everything it calls. A body that can allocate could be mid-collection while the local holds the only reference.

**Every operand is a named place**, so where a value sits must be the same along every path into an operation. A body whose paths leave different amounts on the stack is refused rather than guessed about. The one exception is the unreachable edge after the last arm of an exhaustive `match`, which is written as a stop.

**Questions proved away.** Where the range walk marked an operation `proved` (see [the compiler](compiler.md)), the question C would ask of it is left out: a cut that always fits is no cut, and a 64-bit sum that never overflows is a plain sum. What is left is written so that it stays defined C even if the proof was wrong: a shift's count masked with `& 63`, and a division or remainder whose divisor of nought divides as one and of minus one is taken apart, all of which a C compiler folds away for a divisor written as a number. A wrong proof is then a wrong number, not undefined behaviour an optimizer could make anything of. The machine asks all of them still, so a program that would stop in one engine stops in the other only if the proof was wrong, which `check-edges.sh` looks for at the edge of every kind of proof.

**A sine and a cosine** are written into the file as C and answered where they are called, with no frame, as the machine answers them in one instruction. Seeing into them, the host's compiler works an angle taken both ways out once. A square root, `floor` and `ceil` are C's own, written there as well: each has one right answer, and `std.fdlibm` has it in Kest. A build that turns the machine's fusions off (`KEST_PLAIN`) makes the calls in both engines. A file that holds any of `std.fdlibm` says fdlibm's and musl's notices in a comment above it.

**Two copies of a walk.** Where a counted walk begins, the C asks once whether every index it will read or write is inside its array. An innermost walk of at most 256 operations is written twice: the first copy runs when every answer is yes and asks nothing of any element, so the host's compiler sees plain loads and stores at a stride it knows; the second asks each element as it reads it and stops where the machine does. Testing the answers at every element instead kept a branch and a cold call beside each access, which cost `pcmmix` 40% of its instructions.

**Floating point.** A multiply and an add stay two roundings. The file sets `#pragma STDC FP_CONTRACT OFF` for clang and `#pragma GCC optimize ("fp-contract=off")` for GCC; MSVC does not contract by default. The file is an `#error` under fast arithmetic and on the x87 where the compiler says so. What a compiler does not say, clang's `-ffp-contract=fast` and single fast flags, the file finds as it is bound, by working out a few numbers those flags change, and is refused with `K0674`.

**Moving values.** Moving a value between memory and slots is written as a walk of the type at compile time, which a C compiler turns into individual loads and stores and sees through a tag `switch`. The machine instead loops over a layout's pieces for every element, which was a third of one benchmark's time.

**Calls.** A call asks the ledger what the machine asks: whether there is a frame to spare and whether the stack has room. Then it writes the call down, which is what a refusal inside it reads to say where it was called from and what the collector walks. A body that cannot stop is asked the same two questions and not written down (`KS_n` is 0): every way out of it answers `true`, so it calls nothing, allocates nothing and crosses into no host, and nothing reads the entry while it runs. Which bodies those are is read off the C once every body is written.

A small body that can stop is run without a word first: no question, nothing written down. It is one that the lowering carries into its caller and that changes nothing (`changes_nothing` in `src/emitc.c`): it reads its arguments and works a number out, with no element, store, door, allocation, call or loop in it. It needs no frame, as the machine gives it none. Where it does not go through, the call is written down and the body is run a second time with `aloud` set, to say why. The second run comes out as the first did, since the first left nothing behind, so the words, the place and the trace are the machine's.

**Promises and budgets.** Compiled bodies keep `no.alloc` and `no.host`. They spend no fuel, but they check the cancel flag at the back of every `while`, so a runaway loop in a release still stops when the host asks, without costing a frame anything measurable. A machine started with `KestStartOptions.untrusted` never enters a compiled body; `tools/check-c.sh` counts the instructions the machine itself ran to prove it.

## Held to the machine

The two engines must answer the same thing. `tools/check-compiled.sh` compiles every example and `tools/check-c.sh` every program it writes itself both ways, with the host's compiler under its strictest warnings, and requires the same output and status; CI runs the same comparison on every platform, and `determinism.kest` folds the profile's rules into one number that both engines must give. `KEST_CSAY=1` makes the backend print what it decided about each body, and `KEST_NATIVES` set in a generated program's environment makes it say how much of the run was compiled code.

## A release binary

`kest build --release` emits the file, writes the program's files (every module read, the library's modules and the manifest) into it as data, compiles it with `CC` (or `cc`) against the `libkest.a` and `kest.h` beside the command line, and the binary builds from those files through `kest_build_from` without touching the disk. It carries readable source by design; there is no bytecode format to ship instead.
