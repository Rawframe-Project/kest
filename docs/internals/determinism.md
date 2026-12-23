# Determinism

How the profile in [Determinism](../user/determinism.md) is kept, and what to watch when changing anything that touches arithmetic, iteration order or hashing.

## The arithmetic is the language's

Every operation whose result could differ by platform or compiler is either defined by Kest and implemented the same in the folder, the machine and the C backend, or behind a host door.

- **Integers** are computed in 64-bit slots and narrowed to their declared width after every operation, and a result the width cannot hold stops the program (`K0671`) where it was made. Below 64 bits the arithmetic cannot overflow the slot, so the question is whether narrowing changes the number (`kest_narrow_fits`); at 64 bits `+`, `-`, `*` and unary `-` ask `kest_arith_fits`, which is the compiler's overflow builtins where there are some and written-out bounds elsewhere, and never C's signed overflow (which is undefined). A conversion from a `u64` carries a flag on its width, since a `u64` past the top of an `i64` sits in the slot looking like a negative number that fits. `INT_MIN / -1` stops and its remainder is 0. A shift count at or past the width stops (`K0604`), and the bits a shift moves out, like `~` narrower than a slot, are cut by `wrap`, which cannot fault. The machine, the folder and the C backend ask the same functions, and the folder refuses a constant that overflows (`K0504`). C leaves a question out only where the compiler's range walk proved its answer, so the program goes on in both engines. Wrapping on purpose is `std.wrapping`, written in Kest out of masks and arithmetic that cannot overflow.
- **Float to integer** truncates toward zero, saturates at the width and gives 0 for not-a-number, in one function shared by the folder and the machine, because C's conversion is undefined out of range.
- **`f32`** is rounded to `f32` after every operation even though a slot holds a double. Vectors are their components' single operations.
- **No contraction.** A multiply then an add is two roundings in both engines. The machine never fuses them; the generated C turns contraction off with pragmas, and the one compiler setting that overrides them (clang `-ffp-contract=fast`) is documented as outside the profile.
- **No fast arithmetic.** `src/value.h` and the generated C are an `#error` under `-ffast-math`, `-ffinite-math-only` and `/fp:fast`, under the single flags GCC has a name for, and where `FLT_EVAL_METHOD` says that a number is worked out wider than it is.
- **Not-a-number has one spelling.** `bits` gives `0x7FC00000` for every `f32` NaN and `0x7FF8000000000000` for every `f64` NaN, and `hash` hashes each as that, because x86 and arm64 produce NaNs with different signs from the same operation (`inf - inf`).
- **Zero.** `0.0` and `-0.0` compare equal and hash alike.
- **Spelling a number.** A literal, a number written as text, a number an editor sends and a constant the C backend emits are read and written with `.` before the fraction under every locale, through `kest_real_read` and `kest_real_write` in `src/diag.c`. The C library's `strtod` and `printf` use the decimal point of the host's locale, so under one that writes a comma `1.5` was read as `1`. Reading takes the point out and moves the exponent (`12.5e3` is read as `125e2`), so `strtod` never sees a point. It keeps 800 significant digits and one more that says whether anything after them is not nought, which is past the 767 that can decide a `double`, so a number of any length rounds as `strtod` rounds it. Writing turns whatever `printf` wrote between the digits into `.`, whether that is a comma or a character of two bytes. `check-tables.sh` refuses `strtod`, `atof` and a `printf` conversion of a `double` anywhere else in `src`.

## Mathematics in Kest

`sin`, `cos`, `pow`, `atan`, `atan2`, `exp`, `log`, `log2`, `log10` and `hypot` are fdlibm's algorithms written in Kest, constant by constant, in `lib/std/fdlibm.kest`, so they are the same sequence of additions, multiplications and divisions everywhere. `tan` is a sine over a cosine; `asin` and `acos` are built from `atan2` and a square root. Against glibc they agree to within an ulp for ordinary arguments. Past about 1.6 million the angle is reduced in whole numbers instead, by the bits of two over pi that matter to it, and the answer is within an ulp of the true one up to the largest `f64`. The machine answers a call of the sine or the cosine in one instruction and the generated C writes the same lines where the call is; both take them from `KEST_SINE_PARTS` in `src/value.h`, which is the Kest a line at a time and is held to it by running both. `sqrt`, `floor` and `ceil` are Kest there too, a root a bit at a time, and a call of one is one instruction (`kest_exactly` in `src/value.c`): the target's own root on x86-64, arm64 and WebAssembly, and by hand elsewhere. The build that checks itself takes every root both ways, and `KEST_PLAIN` runs the Kest. No function of `std.math` is a host's door. Moving one across is a change of the profile number wherever the two could answer differently, which for these three they cannot.

## Order and hashing

- Iteration order is defined for every container: arrays by index, stores by place, text by byte, tables in the order their puts and removes left (a deterministic order, not a sorted one).
- `hash` of text is FNV-1a over the bytes from a fixed offset basis, which is the same number a build gives as the mark of a file holding those bytes. Hashes of other types use the compiler's own fixed arithmetic. Nothing is seeded from the run. The same arithmetic is used for folded constants and at run time, in one walk in the type layer.
- `std.hash.join` is the one fold for combining hashes, so two programs folding the same fields agree.
- A reference's stamp comes from a process-wide counter, so it depends on how many places every machine in the process has made. The program cannot see it: references have no text or number, and hash by place. Hashing the stamp would have made a `deterministic` function answer differently on the second machine of a run; that was a real bug once.

## What a program starts with

Every allocation is zeros. No value a program can read comes from an address, a clock, the environment or the order files were read in. The compiler reads files in import order, which is fixed by the source.

## Holding it

- `examples/determinism.kest` exercises every rule (wrapping and narrowing through `std.wrapping`, float to integer, `f32` and `f64` rounding, signed zero, subnormals, NaN, walk order, text hashing, a seeded stream, a table walk, the mathematics and the three doors) and folds each part and the whole into numbers it prints.
- `tools/conformance.sh` runs every example and records what each prints into a trace; CI makes the trace on Linux x86-64, Linux arm64, macOS arm64 and Windows x86-64, and the `agree` job fails if any two differ by a byte.
- `.github/workflows/determinism.yml` runs one simulation in Kest, Lua 5.4, LuaJIT, Luau and JavaScript on the four platforms and charts which languages agree with themselves across machines; it measures other languages and is not part of the gate.
- Any change to arithmetic, NaN handling, hashing or iteration order is a change to what programs observe, which moves the profile number and is named in the changelog.
