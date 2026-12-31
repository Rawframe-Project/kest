# Release builds

Kest has two engines for one language. The bytecode machine compiles a program in milliseconds and reloads it while a game runs. The release engine writes the same program as C for the C compiler a game ships with, which runs it several times faster. A program answers the same on both; CI runs every example both ways and compares.

## A single binary

```sh
kest build --release game.kest
./game
```

`kest build --release` writes the program as C, compiles it with the compiler `CC` names (or `cc`, and `cl` on Windows) against the library and `kest.h` found beside the command line, and writes one binary named after the program without `.kest` (with `.exe` on Windows). The library is `libkest.a`, or `kest.lib` for the Windows command line, which MSVC builds. A compiler named `cl` or `clang-cl` is handed MSVC's flags, and any other `cc`'s; on Windows, run it where `cl` is on the path, such as a Developer Command Prompt, and the object `cl` writes beside the C is taken away with it. That name is letters, digits, `.`, `_` and `-`, not starting with `-`, which every shell, `cmd.exe` and file system read the same; a program named otherwise is refused (`K0663`) rather than made into a binary that cannot be moved or run everywhere. The compiler is started directly with its arguments, with no shell between, so a path with a space or a quote in it needs nothing done to it. On Windows a `CC` that names a `.bat` or `.cmd` file is the exception: Windows runs it through `cmd.exe`, which reads `%`, `^` and `&` itself. Such a wrapper still works, and what kest hands it is only the install's paths and the checked release name. A `CC` that is the whole path of a file is that one compiler, spaces and all, as in `C:\Program Files\LLVM\bin\clang.exe`. Any other is split into words at spaces and tabs: the first is the compiler and the rest are flags it is given first, as in `CC="gcc -march=x86-64-v3"`, and a run in double quotes stays one word, as in `CC='"C:/Program Files/LLVM/bin/clang" -g'`. The binary carries every file the program was read from, its modules, the standard library's and the project manifest, and builds from those in memory, so it runs where there is no source and no library. Every word after the binary's name on its command line belongs to the program. A release that cannot be made says why (`K0663`).

**What it needs.** Compiling to C is a choice, and the only part of Kest that needs a C compiler; Kest brings none. A game that ships its source and runs it in the machine needs no compiler anywhere, and gets the same answers more slowly. `kest build --release` makes a binary for the system it runs on, so one for each of three platforms is made on each of them. Whoever plays needs neither compiler nor Kest: the binary has Kest in it and asks for the system's C library, on Linux one no older than its author's and on Windows for nothing beyond Windows.

The binary carries readable source. A game that must not ship readable Kest packs the binary the way it packs its other content; there is no bytecode format to ship instead, by design (see [Versions and editions](editions.md#what-is-not-promised)).

## Inside an engine

An engine with its own `main` and its own doors uses the C directly:

```sh
kest emit --c rules.kest > rules.c
cc -O2 -Iinclude -DKEST_NO_MAIN -c rules.c -o rules.o
```

`rules.c` is one translation unit. Give `-DKEST_NO_MAIN`: without it the file is a program of its own and leaves out every body its `main` cannot get to, which the machine then runs. With it the file exports one function, `bool kest_natives_here(KestRuntime *runtime)`, which binds every compiled body into the build of a machine the engine started. One call is for all machines of that build: on a second one it binds nothing and answers false. The engine builds the same program from source as usual (`kest_build`, `kest_start`), calls `kest_natives_here` on the build's first machine, before another one runs, and from then on calls into compiled bodies through the same `kest_call` and the same frames. A compiled body that calls a door goes through the host's binding as the machine would. Link it against the `libkest.a` of the `kest` that wrote it: the file reads some of the machine's memory directly in shapes that may change in any release.

`kest_natives_here` also answers false and binds nothing when the file is not of this program and this library: written by another release of `kest`, for another determinism profile, or from another text of the program or of the standard library. The report says which, as `K0673`, and `kest_report` prints it. Any edit counts, a comment as much as a number, because a compiled body that stops says where in the text it was written from. Write the C again whenever a source changes, which a build does by itself when the C depends on the sources.

A body the C backend cannot write is named in the file with the reason and stays with the machine, called from the compiled bodies through a door of its own; one such body costs that body and nothing above it. Over the examples and the standard library every body is written. The one thing it does not write today is a constant run of numbers containing an infinity.

`examples/colony` does this: `--native 1` binds its rules as C, and without it the machine runs them from source, which is what a reload needs. The engine can switch between them at a reload.

## Keeping the two engines alike

**Floating point.** The machine rounds a multiply and an add separately. The generated file and the library ask the C compiler to do the same (no floating-point contraction), on processors that have one instruction for both as well, so `-march=native` is safe. Clang told `-ffp-contract=fast` ignores what a file asks for: see the next part.

**Fast arithmetic.** The generated file and the library refuse to compile under `-ffast-math`, `-ffinite-math-only` and `/fp:fast`, and with GCC under the single flags that `-ffast-math` stands for, such as `-freciprocal-math`. They refuse the x87 of 32-bit x86 too, which works a `float` out wider than it is: give GCC and clang `-msse2 -mfpmath=sse` there. Build those two without such flags; the other files of a game may have them.

- **Linked with one,** a program made by GCC or clang on Linux starts with the processor turning every number below the smallest normal one into nought. That does not reach Kest, which works in [a mode of its own](determinism.md#the-profile).
- **What a file cannot see is asked when it runs.** Clang has no name for the single flags, `-ffp-model=fast`, `-ffp-contract=fast` or `-fdenormal-fp-math`. A library built with one of them does not start a machine, and a generated file does not bind, and both say so with `K0674`. They ask only for what those flags change on that processor, so a flag that changes nothing there passes. The library asks it of the file its machine is in, `src/vm.c`: one that is given to another source of Kest alone is not seen, so give Kest's sources one set of flags.

**Promises.** The release engine keeps `no.alloc` and `no.host`. It spends no fuel budget, but it does hear `kest_cancel` at the back of every `while`, so a runaway loop in a release still stops when asked.

**Untrusted code.** A release is for code its author trusts: nothing proves the C a host compiler made the way the verifier proves bytecode. A machine started with `KestStartOptions.untrusted` never enters a compiled body, even one the host linked in. See [Running untrusted code](untrusted-code.md).
