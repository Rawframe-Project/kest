# Kest

A statically typed language for the gameplay half of a game: a compiler, a bytecode machine and a C backend in one C11 library that needs only libc. An engine embeds it through `include/kest.h`; the `kest` command line is one host among several. [docs/internals/overview.md](docs/internals/overview.md) is the map of the pipeline. Tests, documentation and pull requests follow the [repository standard](https://github.com/Rawframe-Project/.github/blob/main/docs/repository-standard.md).

It never compromises on:

1. **Every input ends in an answer or a diagnostic.** No source, bytecode, handle or lend crashes, hangs or reads memory it should not, in any build. Every allocation can fail, and failing is a diagnostic.
2. **Promises are proved.** `no.alloc`, `no.host` and `deterministic` hold over every body a function reaches, in both engines.
3. **The same bits everywhere,** interpreted and compiled to C, on every platform.
4. **Fast inside a frame.** A change that adds instructions to frame code needs a reason.
5. **Libc and nothing else.** No dependency, no global mutable state but the reference stamp counter, no allocator or thread the host did not hand over.

## Commands

```sh
cmake --preset dev && cmake --build --preset dev   # configure once into out/dev, then build
cmake --workflow --preset dev-fast   # build and the fast tests, about a minute
cmake --workflow --preset dev        # build and every test, several minutes
ctest --preset dev -R gate           # one test; `ctest --preset dev -N` lists them
sh tools/check-verifier.sh           # any one check, from the root after a build
out/dev/kest-debug run file.kest     # the checking, sanitized build
out/dev/kest fmt -w file.kest        # the one form; the fast tests refuse any other
```

CI is the full check: before a push, build and run the tests the change reaches. Format C with the CI image's clang-format. [checks.md](docs/operations/checks.md) says what each check holds.

## What no check will tell you

- **Before a change to `src/`,** read [development.md](docs/operations/development.md#source-conventions): the source conventions, and how a diagnostic, an instruction, a builtin or an API door is added. A `switch` over a listed enum has no `default`, so that a new case is a compile error until it is handled.
- **Fuzzing in CI** runs only through `tools/fuzz_target.sh`, which hides the seed and a finding's input and seals both to the maintainers' key for the one upload, `fuzz-sealed`. Never print one, upload a corpus or a crash unsealed, or restore the corpus cache on a pull request.
- **Headless games.** `tetris` and `colony` under Xvfb run forever without `--frames`.
- **Benchmark results** (`bench/*.tsv`, `bench/chart-*.svg`) change only with a release that changes them, from a quiet machine or from a sitting that ran every engine once a round, with the load stated.
- **Instructions.** One row in `src/value.c` describes an instruction to the verifier, the promise proof, the disassembler and the C backend. Never special-case an opcode elsewhere.
- **Diagnostics.** A code is never reused for another meaning, a compiler fault is said only through `kest_diags_fault`, and the compiler never stops at the first error.
- **Versions,** each move named in the changelog: `KEST_ABI_VERSION` when a compiled host could see the change; `KEST_JSON_SCHEMA` when a JSON field changes meaning, goes, or joins a list a reader was told was complete; `KEST_PROFILE_VERSION` when anything a deterministic program observes changes, a wrong answer put right included; `KEST_EDITION` when an existing program notices a change of the language. release-please alone moves the library version.
- **Determinism.** Arithmetic, NaN spelling, hashing and iteration order are implemented once and shared by the folder, the machine and the C backend. Mathematics is Kest in `lib/std/fdlibm.kest`; only `sqrt`, `floor` and `ceil` are host doors.
- **Asserts are for compiler bugs,** diagnostics for a program's mistakes. A function that can fail returns a status, never a sentinel.
- **The standard library** is written in Kest: each function with every promise it can keep, and in both widths where its module has both.
- **Keywords.** A word becomes one only when a program using it as a name would be ambiguous.

## Testing

- A defect gets a program that shows it: a self-checking one in `test/regress`, or one in `test/refused` whose first line names its code. `tools/check-regress.sh` runs it in every mode. A reduced fuzz finding goes there too.
- After a change meant to alter an example's output, run `sh tools/conformance.sh out/dev/kest test/conformance.trace` and say so in the pull request.
- An optimization shows an instruction count (`KEST_DEEP=1` under `kest-debug`) or a benchmark, and changes no output under any switch.
- Do not add checks that break the tree on purpose to see another check catch it.

## Pull requests

Scopes: `lexer`, `parser`, `checker`, `promises`, `compiler`, `verifier`, `vm`, `heap`, `backend`, `api`, `reload`, `cli`, `fmt`, `lsp`, `debugger`, `doc`, `std`, `examples`, `playground`, `editors`, `bench`, `fuzz`, `build`, `tools`.

A change an existing program or host can notice says so in the body and names the version it moves, or why none does.
