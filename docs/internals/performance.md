# Performance

Where Kest stands against the engines it sits beside, what dominates its cost, what is still open, and the designs that were measured and rejected. The tables and charts are in `bench/`, with the commit, machine and load they were taken at; [Benchmarks](../operations/benchmarks.md) says how to take them again.

## Where it stands

The six workloads and Luau's own benchmarks are of 0.25.0, taken on a Ryzen 9 9950X, in a WSL distribution while the PC was 49 to 61 percent busy with other work. The rivals are Luau 0.751, Lua 5.4.9, LuaJIT 2.1 at b82d612f, daslang 0.6.5, wasm3 0.9.0 and C++. GCC 14.2 built every engine; daslang's ahead-of-time code is LLVM's, and wasm3's modules are clang's. Every engine ran once a round for fifteen rounds and kept its least, so what the neighbours did fell on all of them alike. Read a factor under 1.1 as even. The figures of the boundary, frames, footprint and compiling below are older, from an 8-processor Haswell virtual machine. They are the shape to expect, not a promise for another machine.

Kest runs a program in two ways: its **machine** interprets it, and a **release** compiles it to C. A machine is held against interpreters, a release against engines that make native code. LuaJIT compiles while it runs, which Kest does not and is not meant to; it stands here as a rival all the same.

The two tables of workloads hold the processor time of a whole process, from its start to its end, so what an engine does before the program runs is in it:

- **Kest, both ways,** reads the program and the library, checks them and compiles them to bytecode. A release does so too, because it carries its source. That is 0.3 ms of each number, 1.0 of `words` and 1.4 of `rules`.
- **Luau's native code and LuaJIT** make their machine code in it as well. **Kest's C, daslang's ahead-of-time code and C++** were compiled before, and wasm3 ran modules compiled before; that time is in no number. So the second table favours these by what the others spend on machine code, which was not measured.
- **daslang's interpreter** compiles the modules of its own library at every start, and that is about 25 to 35 ms of each of its numbers: nearly all of `graph` and most of `words`. It runs with `-no-module-cache`; with the cache a program that does nothing takes as long.
- **daslang has no `bodies`:** nobody has written that program for it.

| Milliseconds, the whole process | Kest's machine | Luau | Lua 5.4 | LuaJIT, interpreted | daslang | wasm3 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `kernel` | **18.3** | 34.1 | 36.8 | 31.7 | 61.6 | 43.3 |
| `bodies` | **34.6** | 77.2 | 95.5 | 71.8 | | 45.3 |
| `control` | **24.4** | 50.5 | 47.0 | 37.2 | 69.3 | 29.5 |
| `graph` | **3.25** | 6.18 | 7.42 | 6.11 | 31.9 | 6.26 |
| `words` | **6.33** | 13.6 | 13.8 | 8.13 | 40.6 | |
| `rules` | **119** | 156 | 233 | 160 | 187 | |

| Milliseconds, the whole process | Kest, compiled | Luau, native | LuaJIT | daslang, ahead of time | C++ |
| --- | ---: | ---: | ---: | ---: | ---: |
| `kernel` | 2.97 | 16.7 | 2.69 | 10.3 | **2.61** |
| `bodies` | 6.07 | 38.2 | 21.9 | | **4.63** |
| `control` | 4.42 | 19.5 | 6.37 | 11.2 | **2.77** |
| `graph` | 2.34 | 5.89 | 2.01 | 7.79 | **0.93** |
| `words` | 5.32 | 13.7 | 5.06 | 17.9 | |
| `rules` | 20.9 | 83.0 | 77.3 | 16.2 | |

The C++ of `rules` and `words`, which wasm3 runs too, is being measured again. It copied what the program in Kest does not: every actor with both its bags at each call, and every piece of a text that was split. Without the copies it takes less time than compiled Kest on both, on `rules` by far. Luau's `words` is being measured again too: its two numbers here are of a loop that looked for each comma, and the program splits with Luau's own `string.split` now.

Luau's own benchmarks are five of its tests and five of the Benchmarks Game's, from `bench/luau`. This table holds the timed part of each alone, with no start and no compiling in it: the middle of the twenty runs that Luau's harness takes, and the least of those over the fifteen rounds. A blank is a test that does not run on that engine.

| Milliseconds, the timed part | Kest's machine | Luau | Lua 5.4 | Kest, compiled | Luau, native | LuaJIT |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `binary-trees` | 12.7 | **12.1** | 18.7 | 7.56 | 10.5 | **7.16** |
| `fannkuch-redux` | **4.81** | 5.71 | 6.10 | **1.10** | 2.81 | 1.64 |
| `life` | **18.2** | 35.0 | 38.3 | 6.26 | 12.1 | **4.71** |
| `mandel` | **2.38** | 24.0 | 49.2 | **1.65** | 18.5 | 5.44 |
| `matrixmult` | **4.60** | 9.18 | | **2.00** | 4.33 | |
| `n-body` | **8.89** | 15.1 | 19.0 | **0.83** | 4.63 | 1.60 |
| `pcmmix` | **3.07** | 4.45 | | **0.19** | 0.31 | |
| `qsort` | **28.5** | 37.9 | | **10.1** | 26.9 | |
| `spectral-norm` | **4.83** | 5.59 | 8.45 | 0.85 | 1.07 | **0.32** |
| `trig` | **9.06** | 10.7 | | **1.90** | 4.01 | |

- **Machine.** Ahead of Luau's interpreter on the five workloads whose Luau is not being measured again (1.3 to 2.2 times) and on nine of Luau's ten benchmarks (1.2 to 2 times, and 10 on `mandel`). Behind it on `binary-trees`, by 1.05 times. Ahead of Lua 5.4 wherever that runs (1.3 to 2.8 times, and 21 on `mandel`), of LuaJIT's interpreter on every workload, of daslang's on all five with its start in the numbers and on `kernel`, `control` and `rules` without it, and of wasm3 on the four whose C++ is not being measured again.
- **Release.** Ahead of Luau's native code on those five and on all ten (1.3 to 6.3 times, and 11 on `mandel`).
- **Where a release loses.** To LuaJIT's compiler on `spectral-norm` (2.6 times), `life` (1.3), `graph` (1.2), `kernel` (1.1), `binary-trees` and `words` (both under 1.1). To daslang's ahead-of-time compiler on `rules` (1.3). To C++ on all six workloads: from 1.1 times on `kernel` to 2.5 on `graph`, and `rules` and `words` are being measured again.
- **Two of Luau's ten are written closer to Luau's own now** and are being measured again. `binary-trees` made an empty array for each node and pushed two children, where Luau's has one constructor of both. `trig` worked out the place of a transform once, where Luau's does for each of its sixteen numbers.
- **`mandel` wins partly by the language:** a complex number is a value in Kest, where Luau's test makes a table with metamethods for each operation.
- **Crossing the boundary.** A host calling a program is cheaper than in any other engine measured, interpreted or compiled. A program calling its host costs about 28 ns in the machine (17 compiled), where LuaJIT's interpreter takes 25 and its compiled code 28.
- **Frames.** A frame step over an array of value structs is about thirty instructions per entity in the machine. With 5,000 entities making garbage every frame, LuaJIT has the lowest middle frame, 0.20 ms to Kest's 0.38, and Kest the lowest worst-of-a-hundred and lowest worst frame of the engines measured, because the walk is linear in reachable memory and `no.alloc` frames allocate nothing.
- **Budgets.** A fuel budget cost a frame nothing measurable, where Luau's interrupt costs 7 percent of a frame, a hook in LuaJIT's interpreter 36 percent and Lua's hook 125 percent. That was before straight code was charged, in 0.30.0. A runaway loop stops 15 µs after `kest_cancel`, and Lua's 13 µs after its host asks.
- **Threads.** A machine per thread, each with its own world, does 6.8 times the work on eight threads.
- **Footprint.** About 544 KB added to an executable linked with unused sections removed (the compiler and checker come with it; Lua adds 260 KB, LuaJIT 556 KB). A machine holding a frame program is about 26 KB.
- **Compiling.** 107,135 lines to running in 211 ms (Luau 276 ms; Lua, which checks no types, about a quarter of that). A generic used 3,200 ways compiles in 80 ms. Reloading the Tetris clone is 1.7 ms against Lua's 0.5 ms, because a reload checks, proves and compiles every line again.

## What dominates

- **Moving values on and off the stack.** About half of a frame step's instructions are loads and stores; the arithmetic is a fifth. That is a stack machine, and it is why the fused instructions in [Compiler](compiler.md#lowering) target the commonest pairs. The frame step went from 57 instructions to about 30 through fusions, carried bodies and in-place element access, each measured and kept only if it changed the count without changing any output.
- **A call** is the one thing the machine does that is not one instruction; carrying small bodies removed most calls from frame code.
- **A reference read** costs about twice an index read: the stamp comparison and the optional it answers in. A world of removable entities costs about a sixth of a frame step more than a run of entities that cannot be removed.
- **A crossing into the host** costs a few nanoseconds more than a call inside the program; a crossing in from the host costs less than a turn of a loop. A host processes a batch in one call (a lent array) rather than calling per item.

Instruction counts are taken from the checking build with `KEST_DEEP=1`, which counts every instruction; durations from the `time` target (`cmake --build --preset dev --target time`) (`tools/frame.kest`, `tools/crossing.kest`, `tools/reference.kest` and `tools/inward.c`), which print a spread so a run on a busy machine is recognizable.

## Open

- `rules` compiled is behind daslang's ahead-of-time compiler: a struct read out of an array, handed to a function and written back is copied where daslang changes it in place. The copies around the call were measured and cost nothing to remove; what remains is a body working on an element in the array's bytes, which is a different engine.
- `binary-trees` is the one benchmark where the machine is behind Luau's interpreter: it is allocation, a small array taking two places of the heap and the collector finding each by a hash.
- `spectral-norm` and `life` compiled are behind LuaJIT, and `rules` and `graph` compiled are behind C++ by more than the other workloads.
- A reload costs 1.7 ms because nothing is carried between builds.

## Measured and rejected

- **A register machine.** Built and measured against the stack machine over three shapes of work: 1.35 times slower, because the operand traffic moved into wider instructions rather than going away.
- **A per-instruction budget or count.** A test at the top of the dispatch loop measured at a sixth to a third of the machine's time; a budget is paid in the few places the compiler writes, and counting lives in the checking build.
- **An incremental collector.** Needs a write barrier on every store that could write an address, which untagged slots cannot target and every program would pay.
- **Reference counting.** Paid on every copy by every program for the sake of the ones that churn, and cannot follow interior pointers.
- **A bytecode cache or format.** Compiling a hundred thousand lines takes about 200 ms; a cache would buy less than freezing a format would cost.
- **A release that starts from the checked module.** C that Kest wrote carries its source, and reads, checks, compiles and proves it at each start. The module as constant data in that C would save 0.3 ms in four of the six workloads, 1.0 in `words` and 1.4 in `rules`. The largest games of the Rawframe engine take 4 to 5 ms from source to a proved program, once as they start, and the engine builds from source and not from that C. A second way to make a module would have to be kept right beside the first. It is worth another look when a game ships compiled C, or when a start takes more than 50 ms.
- **A place form for store elements.** Reading an element once, changing several fields and writing it back is faster than resolving the element per field (65 ms against 84 ms over 20,000 elements, four of seven fields changed).
- **Insertion sort in `std.sort`.** Quadratic: 4,000 numbers out of order cost 260 million instructions. `std.sort` sorts with gaps, in place and without recursion, 3.7 times dearer on nearly sorted input and 247 times cheaper on reversed.
