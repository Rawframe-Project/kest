# Benchmarks

How to take the numbers in `bench/` again, what each script measures, and when the committed results change.

## What is committed

`bench/*.tsv` are the results and `bench/chart-*.svg` the charts drawn from them. Each row carries the date, the commit, the machine and how busy it was, so a number can be compared. They are regenerated when a release changes them, not on every change, and a pull request that regenerates them says so. [Performance](../internals/performance.md) reads them.

Nothing under `bench/` is part of the gate: a duration is not a pass or a fail. The gate runs `bench/families.sh` at its smallest scale only to hold that the instruments still run and fill every row.

## The scripts

| Script | Measures | Writes |
| --- | --- | --- |
| `bench/rivals.sh` | nothing: it fetches Luau, Lua 5.4, LuaJIT, wasm3, daslang and the WebAssembly toolchain at the releases it pins, checks each against its checksum, builds them under `out/rivals` and writes `out/rivals/env.sh` with the variables below | `out/rivals` |
| `bench/compare.sh` | the six workloads (`bodies`, `control`, `graph`, `kernel`, `rules`, `words`) in every mode of Kest and of each comparator found, by processor time and instructions; wasm3 runs the C++ workload compiled to WebAssembly ahead of time | `results.tsv`, drawn as `chart-interpreters.svg` and `chart-engines.svg` |
| `bench/run.sh` | the same workloads in Kest and the languages beside it, best of five; the quick comparison while working | standard output |
| `bench/hosts.sh` | each engine's own C API over the same frame of twenty thousand bodies: a crossing each way, bodies in a 60 fps frame, reload of the Tetris clone, footprint, frame tails under garbage, budget cost, threads | `hosts.tsv`, drawn as `chart-crossing.svg`, `chart-frame.svg`, `chart-footprint.svg`, `chart-tails.svg`, `chart-sandbox.svg`, `chart-threads.svg` |
| `bench/compile.sh` | source to the first line of `main` for the long program `bench/compile/write.py` writes in every language, and one generic used 3,200 ways | `compile.tsv`, drawn as `chart-compile.svg` |
| `bench/luau.sh` | Luau's own benchmarks and five of the Benchmarks Game's from Luau's `tests/shootout`, beside the same work written in Kest (`bench/luau/`): Luau's interpreter and native code, Lua 5.4 and LuaJIT where a test runs on them, Kest's machine and its release engine, every engine once a round | `luau.tsv`, drawn as `chart-luau.svg` |
| `bench/determinism.sh` | one simulation (`bench/determinism/sim`) in every language present, one line per engine and platform | the file `$OUT` names; CI joins them |
| `bench/families.sh` | where the time goes inside Kest, through `bench/measure`: the micro bodies of `bench/micro.kest`, the reference programs, the boundary and a world under pressure | standard output |
| `bench/tails.sh` | one program both ways, the machine and the C backend, with the middle, the tails and the worst | standard output |

`python3 bench/chart.py` redraws every chart from the tables.

## Comparators

Comparators are found, not built, by the scripts that measure: a row whose engine is not given is left out. `bench/rivals.sh` builds the ones a game would embed instead, Luau, Lua 5.4, LuaJIT, wasm3 and daslang, at one release each, so a comparison is taken against the same engines every time:

```sh
sh bench/rivals.sh && . out/rivals/env.sh && sh bench/compare.sh
```

It is run on demand and never by CI: it downloads about 400 MB, most of it the LLVM daslang's `-exe` compiles with, builds five engines, and nothing it makes is a pass or a fail. A release of a rival moves by changing its version and checksum together in `bench/rivals.sh`.

| Variable | Is |
| --- | --- |
| `KEST_LUAU`, `KEST_LUA`, `KEST_LUAJIT`, `KEST_DAS` | the command line of Luau, Lua 5.4, LuaJIT and daslang |
| `KEST_WASM3`, `KEST_WASI_CXX` | wasm3, and the WASI clang++ that compiles a workload's C++ to the module it runs |
| `KEST_CPP` | a C++ compiler, for the native floor in `compare.sh` |
| `KEST_LUA_SRC`, `KEST_LUAJIT_SRC`, `KEST_LUAU_SRC`, `KEST_QJS_SRC` | built source trees, for the hosts `hosts.sh` links against each engine's library |
| `KEST_QJS`, `KEST_CXX`, `KEST_RUSTC` | QuickJS's `qjs`, a C++ compiler and `rustc`, for `compile.sh` |
| `LUAU_BENCH` | Luau's `bench` directory, for `luau.sh` |

`bench/families.sh` takes `ROUNDS` and `SAMPLES`; `QUICKLY=1` is the gate's scale and its numbers are not worth comparing.

## The instruments

- `bench/measure`, in every build, is the host with a monotonic clock that keeps every sample and reports the middle, the tails, the worst and the spread. Read it when a number moved; `run.sh` cannot say where a millisecond went.
- `bench/frame`, in every build, is the boundary host: one crossing a frame, one a body, and the same arithmetic in C, all answering one checksum, run once by the machine and once by the generated C.
- `cmake --build --preset dev --target time` prints the frame step, the crossing, a reference read and the inward crossing (`tools/frame.kest`, `tools/crossing.kest`, `tools/reference.kest`, `tools/inward.c`), each with the spread beside it.
- `bench/cpu.py` is what `compare.sh` and `compile.sh` measure with on a machine with no `perf` command, such as a WSL distribution: it opens the two counters `perf stat` reads, the task clock and the instructions retired in user space, on the child itself. Where the kernel will not open them it falls back to the processor time the kernel accounts to the child, which WSL's kernel keeps in ticks, so a short run reads as nothing.
- `KEST_DEEP=1` under `kest-debug` counts every instruction; that count is the same on any machine and says what a change to the compiler took out of a program. It does not say what is left costs: one instruction that names three places takes the processor about ten of its own, and one that works on the top of the stack about seven, so a third fewer instructions is not a third less time.
- **A change for speed is judged by a later run in one machine,** since a game starts a machine once and keeps it. The work is done some twenty times in one process and the middle of the runs counts. The first run is told beside it: it alone pays for memory touched for the first time. A process that does the work once is no measure of either, and the two can disagree: a heap first walked at 2 MB and not at 4 made `words` 8 percent faster in a process of its own and 3 percent slower in every later run.
  - **The machine:** `bench/measure FILE --samples 20` says the first run and the middle of the later ones by the clock, for any program.
  - **A release:** `bench/luau.sh` takes later runs of its ten programs, by the clock. For a release of the six workloads there is nothing in `bench/` yet: the work has to be put in a loop by hand.
  - **In cycles:** `python3 bench/cpu.py --cycles COMMAND` counts a whole process, with its start in it. It says what a change is worth only for a command that does its work many times, as the programs of `bench/luau` do with `time`.
- **What is compared runs in one sitting:** every bench and not only the ones a change aims at, built by gcc and by clang, against the merge before it and the last release, in random order, a few dozen times, by the middle. The least run is luck, since a program moves by several hundredths with where the system and the compiler put its code and its memory, and one that runs where addresses are not made random sees a single such place. Two tables from two days cannot be compared.
- Of the committed tables `luau.tsv` holds later runs, and `results.tsv` whole processes, with the start and the compiling in them.
- `--instructions` in place of `--cycles` counts the processor's own instructions. It is the steadier number and says where to look, but not what a program takes: an instruction can wait for memory, and a machine that ran as many instructions took twice the time for it.
- **The machine's cycles are counted before every release,** on one quiet core, every bench, against the release before it, built by gcc and by clang and by the compiler the archive is built with. A count of instructions and of steps does not replace it: 0.30.0 built by GCC 14 kept its place in the code on the stack, which was taken for the price of another change in the count of instructions and was 6 percent more in cycles.

## Taking them

On the workspace's machine every benchmark goes through the workspace's heavy-job wrapper, and a sitting is taken on a quiet machine where there is one. `compare.sh` and `luau.sh` run every engine once a round and keep each engine's least, so what a neighbour does falls on every engine alike, and both write the load as the rounds began and as they ended. Where no quiet machine is to be had, a sitting like that may be committed, with the load sampled and stated in every table's header and on every chart; a sitting on a busy machine that did not run the engines in turn is retaken rather than kept. `KEST_BENCH_BUSY` names a command whose answer goes in the header beside them, for what the measuring kernel cannot see: a WSL distribution's load is its own, and its Windows host's is not in it. `.github/workflows/determinism.yml` runs `determinism.sh` on every CI platform and writes `bench/determinism.tsv`, drawn as `chart-determinism.svg`.
