# Checks

What runs locally and in CI, what each part holds, and how to run one part on its own.

## Tiers

Every check is a ctest test of the build it runs against, labeled with its tier (`cmake/Tests.cmake`).

| Command | What it runs | Time on a desktop |
| --- | --- | --- |
| `cmake --workflow --preset dev-fast` | the build, then the `fast` label: every example run for its answer, the library resolving, the one form over every Kest file, LF line endings in every committed file, a diagnostic in text and JSON, a fuel budget stopping a loop, the example host, the guide, the regression programs and the conformance trace | about a minute |
| `cmake --workflow --preset dev` | the build, then every test below | several minutes |
| `ctest --preset dev -R fuzzing` | the seeded fuzzer, eight seeds of 400 inputs over each boundary, under the sanitizers | under a minute |

`dev-fast` is the loop while writing a change; `dev` is what passing means, and CI runs it and more on every pull request, so a push needs only the tests its change reaches run first. The pre-push hook (`git config core.hooksPath tools/hooks`) builds nothing: it holds the layout of the C files, LF line endings and every script parsing. On the workspace's machine both go through the workspace's heavy-job wrapper. Each check also runs on its own from the root of the tree (`sh tools/check-c.sh ...`), against `out/dev` or the build `KEST_BUILD` names.

## What the gate holds

The test `gate` (`tools/check.sh`) runs the examples, threads, reload and room steps over the build; every other line is a test of its own, run through `tools/ask.sh`. A check that sweeps many files runs eight at a time, each in a scratch directory it removes:

- **examples** under the release build, the sanitized build, `KEST_PLAIN` and `KEST_NOOPT`, each answering 0 with the same output; every library module checking; a project built and tested.
- **formatting** (`check-fmt.sh`): every Kest file in the tree is in the one form; the formatter's output parses, means the same, is stable under a second pass, and leaves a file it cannot parse untouched.
- **commands** (`check-commands.sh`): every command over every file, each producing output of the right shape and valid JSON, and every diagnostic code a program can meet asked for by a program written here.
- **tables** (`check-tables.sh`): the lists that must stay in step (see [Development](development.md#source-conventions)), the module order in `tools/modules.txt`, and every diagnostic code being asked for by some check.
- **header** (`check-header.sh`): `kest.h` compiles on its own and a host calling every function links against the library alone. And `examples/embed.c` and `examples/engine.c` hide no name at file scope with a local, which MSVC refuses (C4459) and the hosts' gcc and clang flags do not ask about; the check first holds the compiler's words to a file that does, so words it does not know stop it.
- **declarations** (`check-dead.sh`): every declared function exists and is called from outside its file, and the example hosts reach every public door.
- **backend** (`check-c.sh`): every program compiled to C, built with the host compiler's strictest warnings, answers what the machine answers, and an untrusted machine never enters a compiled body. What the range walk proves is held there too: a program per kind of proof, proved and one step past it, and the fuzzer's `edges` programs (thirty-two from seed 1, or `KEST_EDGE_PROGRAMS` from `KEST_EDGE_SEED`), each built to C with the walk and under `KEST_NOOPT` and held word for word to what the machine prints and stops with.
- **regressions-1** to **-4** (`check-regress.sh`): every program in `test/regress` (a defect that once escaped, each naming it) checks with nothing to say and answers 0 with the same output under the release build, the checking build, the heap walked at every allocation, `KEST_PLAIN`, `KEST_NOOPT` and compiled to C; every program in `test/refused` is refused under both builds with the code its first line names, and in the same words at the same place under `KEST_PLAIN` and `KEST_NOOPT`. Each of the four runs every fourth program, side by side, and names a program as it begins, which is what the log ends with when one is stopped.
- **lends** (`check-lends.sh`), **verifier** (`check-verifier.sh`), **doors** (`check-doors.sh`, `kest hostile` at eight seeds against the engine example under the sanitizers), **ceilings** (`check-ceilings.sh`, every limit met with its number; skipped where `ulimit -v` is not enforced, as on macOS, and `CI` is not set, since its memory ladders cannot be measured there), **work** (`check-work.sh`, compile work is a count, the same on every run; and `check_nesting.py`: every form that can stand inside a call, inside every way a call is chosen, twenty-four deep and within a fixed count, so a new form or a new way is a line in its tables; and the dearest programs as deep as one may be, on the 512 KB of stack a thread that compiles is promised to need at most; and `check_untyped.py`: a value with no type handed to every builtin the compiler lists, which has to end in words), **costs** (`check-costs.sh`, library functions that build text stay linear, containers cost what they should a frame, a `no.alloc` frame allocates nothing), **wasm** (`check-wasm.sh`, skipped rather than failed where clang, a WebAssembly linker or Node is missing and `CI` is not set, as on the Mac; a check that exits 77 is a skip, and `tools/ask.sh` says why). `check-ceilings.sh`, `check-dead.sh` and the gate's promise and reload steps edit files with plain `sed` into a new file and read `nm` names with or without Mach-O's leading underscore, so they run alike on Linux and macOS.
- **guide** (`check_guide.py`): every Kest block in `docs/user` checks with nothing to say, every block followed by its output runs and prints exactly that, and every C host on those pages builds.
- **threads**: four machines started at once and two machines of one build run on two threads under ThreadSanitizer.
- **reload**: every kind of edit a reload must answer, driven through the held doors, ends with either the new program's world or the old one untouched.
- **fuzzing** (`check-fuzz.sh`): a short seeded campaign over every boundary, and the `source` and `edges` programs folding to the same answers with the fusions and the optimizer turned off. It begins no seed after 1,000 seconds (`KEST_FUZZ_SECONDS`) and says how many it ran and which came first, another each day (`KEST_FUZZ_FIRST`). So a slow runner does fewer, and a timeout of the test is a seed that did not come back.
- **conformance** (`conformance.sh`): every example's output and answer, byte for byte the same as `test/conformance.trace`, on every platform.
- **paths** (`check-paths.sh`): a project under a CJK directory inside an emoji one, which no system code page can write, made with `new`, then `check`, `run`, `build` and `test`, a file of it written over by `fmt -w`, and the language server's diagnostics, definition and rename over it, with URIs written as VS Code writes them; and a project reached through a link into `p/nā`, beside a real `p/na` holding a dependency, whose rename keeps to the project. On every platform; on Windows it first refuses a `kest.exe` that carries no manifest setting its code page to UTF-8.
- **numbers** (`tools/numbers.c`): numbers read and written by `src/real.c` are held to `strtod` and `printf`, bit for bit and byte for byte: a table of what is easy to get wrong, every power of two with its neighbours, and a seeded run of any bits, and decimals as they fall. Whole numbers half way between two that a `double` can be, some with a digit up to a thousand places behind them, are held to what they are known to be, since Microsoft's `strtod` drops what is past 768 digits. The text the language writes has to be read back as the number, and no text of fewer digits may be.
- **room**: every check gave back the scratch it took, and the tree is unchanged by running the gate.

Each check prints one summary line when it passes; anything else is a failure with what broke.

## CI

`.github/workflows/ci.yml` runs on every pull request, on every push to `main`, and every night at 00:07 UTC. A new push to a pull request cancels its running CI. A run on `main` already going finishes, and the pushes waiting behind it collapse into the newest, which holds every earlier one, so `main` is checked in full once per batch of pushes; the nightly run and a run started by hand keep groups of their own.

| Job | Runs |
| --- | --- |
| `changes` | decides whether anything beyond documentation changed; the jobs below it skip when nothing did. `docs/user` counts as code, since `check_guide.py` runs its programs |
| `zizmor` | audits every workflow |
| `docs` | the organization's documentation check, at the pinned `.github`: no em dash and no record numbers in any tracked file, comments included, plus the Markdown rules for the pages |
| `site` | builds the documentation site with `tools/build_site.py`, in the CI image |
| `format` | every tracked `.c` and `.h` file against `.clang-format`, with `clang-format --dry-run -Werror` in the CI image, whose clang-format (22.1.5 in `ci-cpp:2026.11.29`) is the reference; format a change the same way with `clang-format -i` in that image |
| `fuzz` | the libFuzzer target through `tools/fuzz_target.sh`: a minute on a pull request, from the committed programs only; ten minutes on `main` and at night, from the kept corpus, which is then minimized and saved from `main`. A finding is reported by its kind alone; its input and the log are sealed with age to the maintainers' key in `tools/fuzz_recipient.txt` and uploaded as `fuzz-sealed`, which only they can open |
| `build` | one cell per CMake preset through the organization's `cpp.yml`, warnings as errors, each running its test preset: `linux-gcc` every test but the C backend, the doors, fuzzing and WebAssembly, with ThreadSanitizer; `linux-clang` the fast tests, the header, the C backend, the doors, fuzzing and WebAssembly; `linux-arm64` the fast tests, the regression programs and the C backend, where every processor fuses a multiply and an add; `macos-clang` the fast tests; `windows-msvc` the conformance trace, the paths no code page has and `numbers`. |
| `build-main` | on `main` and at night only: the seeded fuzzer under the checking build on arm64 (`linux-arm64-fuzz`), which takes ten minutes on that runner, and clang-cl on Windows (`windows-clang-cl`) with the tests of `windows-msvc` |
| `package` | the release archive from the `release` preset on Linux, macOS and Windows, unpacked elsewhere, run, a release of a program made from it with the platform's own compiler (`cl` on Windows) that answers what `kest run` answers and leaves nothing else behind, and a host built against it |
| `games`, `tetris-windows` | the raylib hosts built with warnings as errors and played under Xvfb, the colony run both ways, and a warning planted in each host refused; the Windows zip built |
| `prune-caches` | on `main` and at night only, after `fuzz`, `build` and `build-main`: the organization's `cache-prune.yml` deletes every cache entry of `main` whose key ends in a commit or a run id when a newer entry has the same key up to that ending, so the repository's 10 GB holds the newest ccache of each cell and the newest fuzz corpus instead of one entry per commit |
| `required` | passes when every job above passed or was skipped by `changes`; the ruleset requires this and the pull request title check |

Every workflow sets `permissions: {}` and grants each job what it needs, runs its steps in bash unless a step names another shell (`scorecard.yml` sets no default shell, which Scorecard's publishing rejects), checks out without keeping credentials, and pins every action by commit SHA; Dependabot moves the pins weekly.

Other workflows:

- `pr-title.yml` checks the pull request title against the scopes in `AGENTS.md`.
- `pr-gate.yml` runs every hour and closes an open pull request from outside the organization unless it closes an issue labeled `accepted`.
- `codeql.yml` analyzes the C sources on every pull request, on `main` and weekly, then deletes the trap caches of `main` a newer one replaced, as `prune-caches` does.
- `scorecard.yml` grades the repository's supply chain weekly for the README badge.
- `release.yml` keeps the release pull request and builds a release's files, see [Release](release.md).
- `pages.yml` publishes the playground and the documentation site from `main`.
- `determinism.yml` (run by hand, or when its files change) compares one simulation across languages and platforms.

## Fuzzing

`tools/fuzz.c` is deterministic from a seed: `out/dev/tools/fuzz-debug <seed> <count> <file> <target>` replays exactly the same inputs on any machine, so a finding is a seed and a count. Targets: `source` (bytes and source assembled from language pieces), `handles`, `lends`, `refs`, `text`, `migrate` (a world carried between program versions), `chunks` (compiled bytecode with one operand changed, handed to the verifier and run where it is accepted), `fmt` (the `source` programs that parse clean, formatted and held to what `fmt -w` asks of what it writes: it parses clean, is its own form again and holds the words the file held), `manifest` (manifests made from the lines one holds and broken, each read as a project inside its limits whose every line the manifest holds, or refused with a reason) and `edges` (whole programs about the edges of one integer width, built from the shapes the compiler's range walk learns from, with walks near the top, the bottom and across the middle of the width, and called at the least and most of it; given a directory ending in `/` it keeps them, which is how `check-c.sh` builds them to C). `tools/fuzz-cover.c` is a libFuzzer target over the source boundary that keeps inputs reaching new code (the `fuzz-cover` target of the `linux-clang` preset, then `out/linux-clang/tools/fuzz-cover corpus/ -max_total_time=60`). `tools/fuzz_target.sh` is how CI runs it: with a fresh seed it does not print, writing what it finds and its log under `out/`, and saying only which kind of finding it was and the sanitizer's report, never the input. `tools/oss-fuzz-build.sh` builds it the way OSS-Fuzz does. Every input runs with ceilings on compile memory, work, heap and fuel; a finding is anything other than a program or a diagnostic. A finding becomes a program in `test/regress` or `test/refused`.
