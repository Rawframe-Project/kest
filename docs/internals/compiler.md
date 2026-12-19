# Compiler

`compile` writes each checked function as IR, `lower` writes IR as bytecode, and `value` holds the instruction set both the verifier and the machine read. `emitc` is the other reader of the IR; see [C backend](c-backend.md).

## IR

[`src/ir.h`](../../src/ir.h) is the one statement of what a program means, so that more than one backend reads the same answer. The bytecode lowering and the C backend both read it, and so does any question about where a value came from, so none of them resolves names again or walks the checked tree for meaning.

A body is one concrete function: a generic has one body per set of types. It is a list of operations, each reading the values on top and leaving one; values are consumed innermost first, in the order a walk of the tree makes them, which is what lets a stack backend need no scratch slots. Three things it is not:

- not SSA: a name is a place, and a place is written to;
- not a second checker: everything in it was decided already, and nothing in it refuses a program;
- not a tree: control flow is a branch naming where it lands.

Every place a value lives is written as what reaches it (a local's slots, a field of a field, an element of an array, a place in host memory through an address) rather than an address already worked out, so a backend chooses how to reach it. An element is the array and its index until the moment it is read or written, and one of a fixed run inside an element, at an index worked out while running, carries that index too (`load.elem.run`, `store.elem.run`), so a value worked out between the place and the write, even one that grows that very array, cannot leave the write an address into a block that moved. A run of runs is reached as one run of what the innermost run holds, at one index worked out from all of them; where more than one of them is worked out while running, each is held to its own count first (`in.run`), so a refusal names the index that was outside. A run inside one of another run, each at an index worked out while running, with a field or an index written down between them (`ss[i].xs[j]`), is not one run with the outer, because one of the outer holds more than the inner run: a write copies the inner run out of the one of the outer it is in, writes into the copy and writes the copy back, which is how a read of one already went. Inside an element the copy is taken after the value written is worked out, because working it out may have written the element. In a local, `load.slots` and `store.slots` say how many slots of one they read or write, which is fewer than the stride for a field of one. Names are kept beside the slots they own, for the debugger and anything else asking a body about itself.

[`src/compile.c`](../../src/compile.c) writes the bodies. What the checker allowed and the compiler cannot write is reported as a fault in the compiler, never written as something that means something else. The compile-time limits (names in a function, nested loops, `break`s, `defer`s, `scratch` nesting, the 65535-byte jump distance, 65536 doors) are defined here in one place, each a diagnostic with the number in it.

### What compiling decides

- **Constants are folded where they are declared**, once, and every use reads the result; a constant costs one instruction where it is used. The folder also works out arithmetic on constants in bodies (`0 - 1`, `x * 4` with `x` a constant) and a hash of literal text. `emit --json` reports per function how many values were folded into its chunk.
- **Generic copies** are compiled from one body per set of types, and `emit --json` counts the copies and their bytes.
- **Functions that take blocks** are compiled into each call site, and the block into each place it is called.
- **Small range walks are written out.** A `for` over a range between two numbers written where it stands, of four turns or fewer, with a small body that does not assign to the count, is compiled as the body once per turn with the count as a constant in each. `for way in 0..4` over four neighbours costs no backward jumps and no fuel.
- **Contracts are asked where they hold.** Every `requires` is a branch at the start of the body, and of each place a function that takes a block is written out, that jumps past a `broken` when the condition holds. Every `ensures` is asked after the `defer`s at each `return`, with `result` bound to a slot holding what is given back, at each `wait`, with `result` bound to what it resumes from, and where a body that gives nothing ends. `broken` stops the program with `K0670`, at the condition.
- **A walk's name is the count** when nothing in the body assigns to it, which saves a copy per turn; when something does, the walk keeps its own count and the write only lasts the turn.

## Lowering

[`src/lower.c`](../../src/lower.c) reads one body at a time and decides only which instructions, how wide a jump is, and which pairs of instructions are worth writing as one. It decides nothing about meaning.

**Fused instructions.** A stack machine pays a dispatch per instruction, so the commonest sequences are written as one: a load followed by a constant (`x + 1`, `i < n`), two loads of adjacent slots as one wide load (a struct built from locals), a comparison and the jump that reads it, arithmetic and the store that takes its answer, an index and the store or field read after it (one bounds check instead of an address round trip), a local or a constant as the right side of arithmetic. Each fusion is a peephole over the last instruction written, refused when anything points between the two. A fused instruction keeps the origin of the part of it that can refuse, so an index past the end of `let one = all[at]` is said at the index, as it is with the two apart.

**Carried bodies.** A small function is written into its caller at the call instead of called: its instructions with its slots moved above the caller's, its constants added to the caller's, the arguments stored where a call would have put them, and every `return` a jump to the end. Only bodies that cannot loop or call and spend no budget are carried (arithmetic, cuts, comparisons, constants, locals and forward jumps), so fuel still bounds what it bounded. Some of that can stop the program: the checked forms of `+`, `-`, `*`, unary `-` and `narrow`. Where one is carried, the body it is written into keeps a range (`KestCarriedRange`: where in its code the carried body is, which function it is, and where the call was written), and a stop from inside the range is said as the call would have said it, with the call as one more place on the way in. C writes a carried body as a function of its own, given no frame where the machine carries it. One that can stop is the exception: it gets a frame, so that the stop says the call. That frame is not counted against how deep calls may nest, because the machine gives it none, and the frames are allocated with room for one more. So what a program prints does not depend on what was carried or on which engine ran it. `check-commands.sh` holds the machine to what `KEST_PLAIN` prints, and `check-c.sh` holds C to the machine's whole diagnostic. A body holding such a range is not carried again, because one range stands for one call. A frame step that calls two small helpers costs the same as one with the helpers written out by hand.

**Holding optimizations to meaning.** `KEST_PLAIN=1` turns off what lowering does (fusions and carried bodies) and `KEST_NOOPT=1` turns off what compiling does to a body (written-out walks and the other IR rewrites). The gate runs every example with each switch and requires the same output, `check-regress.sh` requires every program in `test/refused` to be refused in the same words at the same place, and the fuzzer compares the two, which is how every transformation is held to keeping a program's meaning.

## The instruction set

[`src/value.c`](../../src/value.c) holds one table of every instruction: its name, its operands and widths, what it takes from and gives to the operand stack, and whether it reaches the heap or the host. The verifier, the disassembler (`kest emit`), the second promise proof and the machine all read it, and `check-tables.sh` holds the names to the opcode enum in `value.h`. An instruction added without saying whether it allocates stops the build, because the proof asks the table and a missing answer is an error.

There are 227 instructions. Operands are one or two bytes; jumps carry a two-byte forward distance, which is the 65535-byte limit. Each chunk keeps, beside every byte of code, four bytes saying where in the source it came from, which is what a runtime error's line and caret are read from.

## Measuring the compiler

Every command reports `cost` (bytes compiling asked for), `held` (bytes still held when done), `working` (memory the backends and verifier used and gave back), `askings` (how many times the arena was asked) and `work` (units of work, which `--work` bounds). Tokens and trees are given back where the last stage reading them ends, so a finished build holds about half of what compiling asked for. A program of 600 modules (165 KB of source) compiles in under 100 ms; most of the cost of a small program is the standard library it imports, since an import compiles the whole module.

Nothing is carried between builds: a reload compiles everything again. That was measured to be fast enough that a cache would not be worth a format.
