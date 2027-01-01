# Embedding Kest

A host is any C or C++ program that runs Kest: an engine, a tool, a server. It includes `include/kest.h`, links `libkest.a` (which needs only the C library and `-lm`), compiles a program, binds the doors the program asks for, starts a machine and calls into it. This page covers that path; [Host memory](host-memory.md) covers text, lending memory, keeping values between frames and reloading, and [Running untrusted code](untrusted-code.md) covers mods and player scripts. The API reference, generated from the header, is on the documentation site.

## Contents

- [The shape of a host](#the-shape-of-a-host)
- [Doors: what a program asks the host for](#doors-what-a-program-asks-the-host-for)
- [Calling in: frames](#calling-in-frames)
- [Sizing a machine](#sizing-a-machine)
- [When a call fails](#when-a-call-fails)
- [Budgets, cancelling and threads](#budgets-cancelling-and-threads)
- [Versions](#versions)
- [What to pass on with a game](#what-to-pass-on-with-a-game)
- [The example hosts](#the-example-hosts)

## The shape of a host

The program:

```kest
module rules

extern fn Host.write(value: text) no.alloc

fn damage(hp: i32, hit: i32, armour: i32) -> i32 no.alloc deterministic {
    let taken = hit - armour
    if taken < 1 {
        return hp - 1
    }
    return hp - taken
}

fn announce() {
    Host.write("the rules are loaded\n")
}
```

The host:

```c
#include <stdio.h>

#include "kest.h"

// The door the program declares as `extern fn Host.write(value: text)`.
static void write_it(KestValue *frame, KestRuntime *runtime, void *context) {
    (void)runtime;
    (void)context;
    uint32_t length = 0;
    const char *bytes = kest_text_bytes(&frame[0], &length);
    fwrite(bytes, 1, length, stdout);
}

int main(void) {
    KestBuild *build = kest_build("rules.kest", KEST_BUILD_OPTIONS(.errors = stderr));
    if (build == NULL) {
        return 1;
    }
    KestHost *host = kest_host_new();
    if (host == NULL || !kest_host_bind(host, "Host.write", write_it, NULL)) {
        kest_host_free(host);
        kest_build_free(build);
        return 1;
    }
    KestLimits limits = {sizeof(KestLimits), 0, 0, 1024 * 1024, 0};
    KestRuntime *vm = kest_start(build, host, KEST_START_OPTIONS(.limits = &limits));
    if (vm == NULL) {
        kest_build_report(build, stderr, KEST_FORM_TEXT);
        kest_host_free(host);
        kest_build_free(build);
        return 1;
    }
    int32_t announce = -1;
    if (kest_entry(vm, "announce", &announce)) {
        kest_call(vm, announce, NULL, 0);
    }

    int32_t damage = -1;
    KestValue frame[3] = {{.integer = 80}, {.integer = 25}, {.integer = 5}};
    if (kest_entry(vm, "damage", &damage) && kest_call(vm, damage, frame, 3)) {
        printf("hp left: %lld\n", (long long)frame[0].integer);
    } else {
        kest_report(vm, stderr, KEST_FORM_TEXT);
    }
    kest_runtime_free(vm);
    kest_host_free(host);
    kest_build_free(build);
    return 0;
}
```

```sh
cc -std=c11 -Iinclude host.c out/dev/libkest.a -lm -o host && ./host
```

`kest_build`, `kest_build_from` and `kest_held_new` take a `KestBuildOptions` and `kest_start` a `KestStartOptions`, by pointer, or NULL for every setting at its default. Each starts with its own `size`, which a host sets to `sizeof` the struct as its header has it, so a later 1.x release can add a setting at the end and a host built against an older header still works; `KEST_BUILD_OPTIONS(.errors = stderr)` and `KEST_START_OPTIONS(.limits = &limits)` make one with the size filled in and every setting not named at nought. Options of a size the library does not know, with something set past what it reads or more than 4096 bytes past it, are refused with `K0669`, written to the options' `errors`.

C++ has no compound literal for those macros to take the address of, so a C++ host makes its options with `kest_build_options()` and `kest_start_options()`, which answer them with the size filled in and every setting at nought, sets what it wants and hands them over by address. The header declares its functions `extern "C"` itself, so a C++ host includes it as it is:

```cpp
KestBuildOptions options = kest_build_options();
options.errors = stderr;
KestBuild *build = kest_build("rules.kest", &options);
```

The structs a host and the library fill for each other start with a `size` too: `KestLimits`, `KestCounted`, `KestTelemetry` and `KestPause`. Whoever owns the memory sets it to `sizeof` the struct as its header has it, and a door that fills one writes only what both sides know and writes down in `size` how much that was. One smaller than 1.0's is left as the host had it, and the door that would have filled it answers false; limits that size handed to `kest_start` are refused with `K0669`. The other way round, a `KestPause` the library hands a host says in `size` how much of it the library wrote, and a host built against a later header reads a field only where `size` reaches past it.

The objects, and what must outlive what:

| Object | Made by | Freed by | Notes |
| --- | --- | --- | --- |
| `KestBuild` | `kest_build`, `kest_build_from` | `kest_build_free` | the compiled program; read-only once built, and it outlives every machine started from it (`kest_build_free` refuses while machines stand on it) |
| `KestHost` | `kest_host_new` | `kest_host_free` | a list of bound doors; a machine copies it at start, so it may be freed once every machine using it has started |
| `KestRuntime` | `kest_start` | `kest_runtime_free` | a machine: its own stack, heap and report; one build may start many |

`kest_build` takes the path, the standard library directory (`NULL` for the usual search), where to write what stopped the build, the form to write it in, and a ceiling on the bytes compiling may take (0 for none). `kest_build_from` compiles files held in memory, which is how a release binary carries its program. Compiling a large program takes tens of milliseconds and starting a machine from a build takes well under one, so a host that wants many machines compiles once.

The library opens a file with the C library's `fopen`, which on Windows reads a path in the process's code page. A host there that hands it paths in UTF-8, as `kest.exe` does, sets that code page to UTF-8 with an application manifest (`activeCodePage`, Windows 10 version 1903 and later; `cmake/kest.manifest` is the command line's) and calls `setlocale(LC_CTYPE, ".UTF8")`. The character type is all a path needs.

A host may set any locale. The library reads and writes a number with `.` before its fraction whatever the locale says, so a program means and prints the same under `de_DE` as under `C`.

## Doors: what a program asks the host for

A program reaches the outside only through `extern` functions, and a host provides each by name. The part before the dot is a capability: `Host.write` is under `Host`, `Clock.now` under `Clock`. Denying a capability is not binding it. A program that declares a door the host did not bind is refused at `kest_start`, by name, before anything runs.

A host that did not write the program reads what it asks for before deciding: `kest_build_extern(build, i)` walks every door the program can call (from 0 until it answers `NULL`), `kest_build_capability(build, i)` walks the capabilities, and `kest_extern_takes`, `kest_extern_layout` and `kest_extern_gives` say what crosses at each door. A door is bound once; binding a name again is refused. A door nothing in the program calls is not on the list, and the compiler warns about it (`K0506`).

`kest_reaches(build, name, i, &reached, &why)` asks the same of one function: which doors it can reach, itself or through what it calls. A host that gives each entry its own set of doors learns before anything runs that a set lacks one. `KestReached` has the door's name, the file, line and column of a call to it, and the functions on the shortest way there. A call on one branch counts, and a call through a function value counts every function of that type the program makes a value of. Where the program calls a function value, which a host may have handed in, or hands a function to a door, `why.reach` is `KEST_REACH_VALUE` instead of `KEST_REACH_KNOWN`, and that function has to be asked about too. A door that calls back in with `kest_call` reaches what that entry does, which only the host knows. Ask before other threads use the build, and with no breakpoint in it:

```c
KestReached door = {.size = sizeof(KestReached)};
KestReason why;
for (uint32_t i = 0; kest_reaches(build, "puff", i, &door, &why); i++) {
    if (!granted(door.name)) {
        fprintf(stderr, "`puff` asks for `%s` at %s:%u, in `%s`\n", door.name,
                door.file, door.line, door.through[door.through_count - 1]);
    }
}
```

`kest check --reaches puff` prints the same.

A bound function receives the frame: its arguments laid out in slots, which it overwrites with its answer. A door that cannot do what it was asked calls `kest_native_failed(runtime, why)` and returns; the call in the program then fails with the host's words (`K0662`) and whatever the door wrote is not read. It has to return: one that leaves by `longjmp` or by a C++ exception leaves the machine as if it still ran, so nothing can be collected and the machine cannot be freed (`K0613`).

`std.io` and `std.os` declare doors too. `std.math` declares none, so a program that only works things out asks a host for nothing.

## Calling in: frames

`kest_entry(vm, name, &entry)` finds a function once and writes where it is to `entry`; it answers false for a name the program does not define, and is refused (with the copies named in the report) for a name that is several functions. Calls then go by the number. Every door that answers a number which may not exist answers `bool` and writes the number through a parameter, so a host cannot read "none" as a number by forgetting to check. A number belongs to the build it came from, so after a reload a host asks again.

`kest_call(vm, entry, frame, slots)` puts the arguments in the frame and writes the answer over them. A frame is `KestValue` slots, and a value takes one slot per scalar:

- whole numbers and `bool` go through `.integer` (a `bool` is 0 or 1);
- `f32` and `f64` go through `.real` (an `f32` in a slot is a double);
- text is two slots, the bytes and the length; a host reads it with `kest_text_bytes` and hands it in with `kest_text`, which copies the host's bytes onto the machine's heap;
- a struct is its fields in order, a `vec3` is three slots, and an enum is its tag followed by its widest case's slots.

The frame has to be as wide as the larger of what goes in and what comes out; `kest_frame_slots` says how wide. `kest_frame_takes` and `kest_frame_at` say where each argument starts, `kest_frame_layout` and `kest_frame_gives` describe each argument and the answer piece by piece, and `kest_slot_of` says which member of `KestValue` a piece goes through. `kest_frame_fills` and `kest_frame_reads` let a host state what it is about to write or read, one kind for each piece the layouts list (text is one `KEST_L_TEXT` over its two slots), and the machine checks that against the program before the call. A host that only has words (a console, a config file) hands them over with `kest_takes_text` and reads the answer back with `kest_gave_text`.

The machine checks what crosses where it can: a handle or text that did not come from this machine, a handle that is not exactly what `kest_call` or `kest_borrow` gave (an address moved from one, or a piece of text), text whose length slot runs past the end of the text it is in, a tag that is no case of the enum, or a frame too narrow are refused before the call runs. A function value is the number `kest_entry` gave, in one slot through `.integer`; the program calls it only if that function's type is the one the call is written as, where a function type inside it counts only as a function, and only if it keeps the promises that type and the calling function make. Anything else is refused where it is called: `K0657` for a function of another width or other types, `K0623` for a broken promise, `K0609` for a number that is no function. `kest_gave_text` asks the same of the text in the frame it writes out, which the host may have written over since the call (`K0632`). What it cannot check is a bound function that reads more slots than its declaration says.

Calling by name costs a search; calling by number costs about the same as a call inside the program. A host that has many things to process hands a batch in one call (a lent array, see [Host memory](host-memory.md#lending-memory)) rather than calling once per item.

## Sizing a machine

`KestLimits` is its `size` and four numbers: stack slots, call depth, heap bytes and fuel. Zero for the first two means what the program needs, which the machine works out; zero heap means no ceiling; zero fuel means no budget.

`kest_needs(build, &limits, &why)` answers the stack and depth the whole program needs; `kest_needs_of` answers for one function and what it reaches; `kest_needs_from` answers where the machine stands when the program calls into the host, which a host that calls back in from inside a door adds to what that callee needs. A program that can call itself, or calls through a function value, has no least: `why` says which, and the host gives a number of frames, which `kest_bound` and `kest_bound_of` turn into slots. `kest emit` prints the same numbers beside each function. A machine that runs out says what it needed.

The heap is the ceiling a host watching a frame budget sets. Crossing it fails at the line that asked, with how much the program had, how much it asked for and what was growing (`K0617`); the machine itself running out of memory is a different code (`K0605`). `kest_heap_used`, `kest_heap_taken` and `kest_heap_most` read the heap.

## When a call fails

`kest_call` answers `false` when the program faulted (a division by zero, an index past the end, a ceiling crossed, a door that failed, a budget spent), and `kest_report(vm, out, form)` writes what happened: the code, the line and the calls that led there. `kest_build_report` is the same for the build, including warnings a successful build had and why a start was refused. Every diagnostic has the same shape at compile time and at run time, in text or JSON.

A fault is not a rollback. The program's state is whatever the fault left: a body that wrote half the world before faulting leaves half the world written. The machine is not spoiled, and the next call runs on that state. A host holding a world through a failure picks one of three answers on purpose: throw the machine away and start again, restore a save taken before the call, or carry on knowing what it carries on with. No `defer` runs during a fault, so state the host paired through two doors (open, close) may be left open, and the host closes it when a call answers `false`.

A machine keeps the last sixteen diagnostics nobody has read (`KEST_MOST_UNREAD`) and counts the rest.

A game that shows what went wrong itself, and wants no file for it, takes the report through a function of its own. `kest_report_to` hands it the same text a piece at a time, `kest_build_report_to` does that for a build, and `KestBuildOptions` has `write` and `own` for what a build that failed says. A script that is refused in every frame says the same in every frame, so ask what it was first, which allocates nothing, and write only what is new:

```c
KestSaid said;
if (!kest_call(vm, entry, frame, slots) && kest_said(vm, 0, &said)) {
    bool fresh = !seen(said.code, said.file, said.line);
    kest_report_to(vm, fresh ? to_console : NULL, console, KEST_FORM_TEXT);
}
```

With `write` as `NULL` what was said is let go unwritten.

## Budgets, cancelling and threads

`KestLimits.fuel` (or `kest_fuel_set`) is a budget of steps, where a step is a backward jump or a call. Straight code is charged as well, a step for about as much work as one turn of a loop may do, and so is an instruction that does more the more there is: a text join or the filling of an array is a unit for every 64 bytes or elements. **A step buys at most 1,300 instructions of the processor,** and 200 to 400 in most programs, so a budget bounds the work of a program however it is written. The number is for a build of GCC 14 for x86-64; another compiler or processor takes somewhat more or fewer. What a host lends stands beside it: a value is held to its type as it is read from lent memory, which takes longer the more the type holds. `tools/prices.py` holds that number for every kind of code. Writing a number with a fraction as text is 4 units, and up to 32 more where it is very large or very small; nought is none. A program at the ceiling of its heap pays for each search for room in it too, a unit for every 64 bytes the heap holds and every 8 slots on its stack, so where its budget stops it follows the size of a pointer as the ceiling does. A program stops where the next step is paid, which may be between any two lines: what it does to the host's world in two calls can be left after the first. Straight code goes on for at most about 15,000 instructions after the budget is spent, and an instruction runs to its end, so a run may pass its budget by the work of one: going once over a text or an array of the size the heap ceiling lets a program hold. A `push` that has to move its array is not charged for the copy. It is a count and not a duration, so two machines of one release, given the same budget, stop at the same place on every platform. How many steps a program takes is not part of the [deterministic profile](determinism.md#what-a-host-owes): another release may take fewer for the same answers, a release engine spends none, and no program can read what is left. A machine that runs out fails with `K0659`; it is not broken, and a host that gives it more with `kest_fuel_set` can call it again. `kest_fuel_left` reads what is left however a run ended, with its answer, in a fault or by `kest_cancel`, so the difference is what the run took, and `kest_fuel_spend` lets a door charge the program for work it did in C. The cost of checking the budget is too small to measure.

`kest_cancel(vm)` asks a running machine to stop. It is a single store, safe from a signal handler or another thread, and the machine stops at its next step with `K0660`.

A build may be shared by any number of threads. A machine belongs to one thread while it runs: two machines of one build run on two threads at once without seeing each other, but two threads calling into one machine is undefined, and nothing locks. Start machines from any thread. A few calls write the build itself, among them a start that fails, a question about one function by its name and the binding of compiled bodies: `kest.h` lists them all under "Who owns what", with how to keep them apart.

**Stack.** The thread that builds a program needs at most 512 KB of stack in a release build, whatever the source is: how deep a program may go is [bounded](diagnostics.md#limits). That is what another thread has on macOS. A build with sanitizers and no optimization takes up to 4 MB for the deepest programs, so give its thread 8 MB. For WebAssembly, link with `-Wl,-z,stack-size=1048576 -Wl,--stack-first`: the linker gives 64 KB otherwise, over the module's data, and a program that needs more writes over it.

## Versions

`kest_version()` is the version string `kest --version` prints. `KEST_ABI_VERSION` is the shape of the header; a host compares it with `kest_abi_version()` before calling anything else and stops if they differ, because a header and a library from two versions disagree about memory in ways C cannot see. `kest_profile()` names the deterministic profile. `kest_checked()` says whether the library was built with its own checks and sanitizers, which catch host mistakes a release build cannot. See [Versions and editions](editions.md).

## What to pass on with a game

A game that holds the library, or C that `kest emit --c` or `kest build --release` wrote, passes on `LICENSE`, which is Kest's MIT license, and the texts in `LICENSES`: the notices of Sun's fdlibm and of musl, which parts of `std.fdlibm` follow. Both are at the root of every release, and `cmake --install` puts them in `share/licenses/kest`. A file of licenses in the game or a page of its credits is enough. C written from a program that imports `std.math` carries those notices as a comment, for whoever passes the C itself on. Your own scripts, and the C written from them, are yours.

## The example hosts

- `examples/least.c` is the smallest real host: it compiles, binds by name against a table of what it provides, checks each door's layout, sizes the machine from the program and calls. It is meant to be read top to bottom.
- `examples/engine.c` is shaped like a game: it builds a program, asks it for a world, keeps that world between frames, lends its own memory a frame at a time, spends a budget, saves the world and reloads the program under it. `make engine && ./examples/engine`.
- `examples/embed.c` calls every door of the API, including the mistakes a host can make and what each is told. It is the place to look when a door does not behave as this page says.
- `examples/tetris/` and `examples/colony/` are games drawn with raylib; see [Examples](examples.md).
