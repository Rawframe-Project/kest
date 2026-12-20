# Checking and promises

`types` registers every declaration and resolves names, `check` holds every body to the declarations, and `contract` proves the promises. All three report and recover, so one run says everything wrong with a program.

## Types

[`src/types.c`](../../src/types.c) is what a type is and every name a program declares.

- **Registration.** Every struct, enum, flag set, constant, function and door is registered under its whole module name (`game.render.draw`). Primitives are registered too, including an internal `void` that is looked up by name and cannot be written.
- **Composed types are interned.** An optional, an array, a function type or a copy of a generic is made once and found again, so two `[i32]`s are one type and comparing types is comparing pointers. `check --json` reports `typesMade`.
- **Generic copies** are made the first time a set of types is written and found after that. A copy's name carries its types (`pick#i32,i32`, a struct `Pair<i32, text>`), which is the name hosts see. A copy whose name would be very long is cut for messages at 120 bytes on a character boundary, because a type made of copies of copies can double in name length at each level.
- **Retired names.** A table of library names that went away maps each to what replaced it, so a program using one is told the replacement instead of "unknown name".
- **References** are taken apart the same way as in the machine (`types.h` defines the split), because the type layer hashes a reference by its place alone: the stamp is a process-wide count, and hashing it would make `deterministic` code answer differently on a second machine.
- **Hashing** of values the compiler works out (constants, `hash` folded while compiling) uses the same arithmetic as the machine, in one walk, so a folded hash and a run-time hash agree.

## Check

[`src/check.c`](../../src/check.c) checks every body against the declarations.

**Overloads.** A call is resolved in two passes. The first lets a literal fit any width of its family; if more than one function is left, the second asks with the literal's default type (`i32`, `f32`). Nothing ranks and nothing converts, so the answer is one function or a refusal that lists every candidate, the near misses first (those taking as many arguments, then those agreeing on most of them). The same rule types a bare `let`, written once.

**`x.f(a)`.** Looked for among the file's own functions, then in the module that declared the value's type, then among the builtins, taking the first whose first parameter can be `x`. A file that declares a builtin's name (`len`, `get`, `remove`) adds to it: its own answers for the types it takes and the builtin for the rest.

**Generics.** A generic body is checked once against what its declaration asks of its type parameters (`compares`, `orders`); each copy is then checked against its own types, so a promise can hold for one copy and not another, and a refusal in a copy carries a note at the call that asked for it, with what each type name stood for. A requirement the body never uses is a warning, since it refuses types that would have worked.

**Blocks** are checked where they are written, in the caller's scope, as the body handed to the parameter. A block may only be handed to a `block` parameter and called or handed on there.

**Field walks.** `for name, value in fields(x)` is checked once per field, each with a tree of its own re-parsed from the source (`kest_parse_block_again`) so each copy can record its own types, and each refusal carries the field it was for.

**Contracts.** Each `requires` is checked as a `bool` condition over the parameters. Each `ensures` is checked with one more name, `result`, of the function's result type, which a parameter of that name would hide (`K0318`).

**Resumable bodies.** `resumes p.f` and `wait` are checked here: the parameter is taken and given back, the field is an enum of the program's, no local is in reach of a `wait`, no case is waited at twice, and none of the excluded constructs (`for`, `defer`, an open `scratch`) surround one (`K0368`).

**`scratch` escape.** A value made inside a `scratch` block may not be returned, stored in an outer name or container, or handed to a call beside something older that could keep it (`K0507`). Growing anything older than the block is refused, and a call inside the block that is handed something older must promise `no.alloc`. A `defer` that could grow something older is refused, since it runs before the block's memory goes back.

**What warnings are for.** Warnings are said about the file that was named and not its imports. Lost writes to a parameter's field (`K0346`) are reported only when the function cannot give that type back. An array made with `array()` and filled with `fit` with no `room` or `push` on that name (`K0347`) is reported where it was made, and not when the array was handed elsewhere, since it may come back with room.

**A dropped failure.** A statement that is only a call or a `try` is refused (`K0370`) only when its answer says whether it worked. The rule asks the answer's type, not the kind of expression, so a `try` that opens one failure and gives another is held to it as a call is. Such an answer is: an optional, an enum declared `failure`, or a `bool` from a function declared `fails`. The builtin `fit` has no declaration, so the checker marks the call itself (`KestExpr.fails`). The mark is on the type, so a copy of a generic `failure` enum and a generic `fails` function carry it. A deferred call is held to it too, because it runs on the way out of a failure as often as not, and the parser keeps `defer let _ = ` as `KestStmt.drops`, the one way to drop it. It is not part of a function's type as a value, so a `fails` function passes where a plain one is wanted. A call through a name is held to the type that name was given: `let g = os.write` keeps the mark, and a parameter declared as a plain function type has none. `let _` is checked and compiled as the call on its own, and declares no name. `set` and `remove` on a store answer whether the reference still named something, and are marked the same way, because a write through a stale reference that nobody looks at is a stale reference nobody sees.

**`try`.** It is checked where it stands. The statement, `let` and `return` that may hold one set `may_try` for their own value, so one anywhere deeper is refused (`K0372`), and one in a block, which has no function of its own to give back from, is refused (`K0367`). Its operand is checked with nothing expected, because an expected optional would wrap a plain answer into one. What it opens is held to what the function gives back (`K0373`): an optional to an optional, a `fails` bool to a function marked `fails`, and a `failure` enum to the same enum, or the same generic enum over other types. That is sound because a `failure` enum's cases other than `ok` may not mention its type parameters (`K0374`, checked with the rest of the enum's shape where it is declared: one `ok` case, carrying one thing). It gives the optional's element, the `ok` case's payload, or nothing.

**The index.** With `index_names` set (the language server sets it), the checker records what every name resolved to, a name written under its module (`thing.n`), a call settled among overloads and the name of a type wherever it is written (`thing.Point`, `Here(1)`, `thing.Door.Open`) included, each once and at the last word of what was written; hover, definition, references and rename read that index rather than resolving again, so the editor and the compiler cannot disagree.

**Messages.** Most of what a program is told comes from here. A mismatch is always said in one shape (`expected_but`), and where a type mismatch has a known fix the fix is the suggestion: an optional where its value would do says `if let`; a number where text is wanted says to use a hole; a module where a value is wanted names a function under it. A suggestion never offers the word that was written, and never offers a name from a module the file did not import as a spelling.

## Contract

[`src/contract.c`](../../src/contract.c) proves `no.alloc`, `no.host` and `deterministic`.

- **A graph.** The first walk builds a call graph with every call site and every call through a function value; the other promises are proved on that graph instead of walking every body again.
- **Every builtin has an opinion.** `REACHES` lists every builtin the language answers to with whether it reaches the heap and why. A builtin missing from the table would be one the proof says nothing about, so `check-tables.sh` holds this table to the checker's and the compiler's lists of builtins.
- **Judged by body, transitively.** A function defined in the program is judged by what it does; a promise is written only where a host or a function type needs it. A door is judged by what it declares, since its body is not there to read. A call through a function value is judged by the function type's promises; a type that promises nothing is `K0402`, with the fix written into the type. That is sound only because a value never reaches a type that promises more than it does: `kest_type_equal` lets a function value promise more than is wanted, takes what a function's parameters promise the other way, and holds what an array, a store or a reference holds to the same promises, since both sides write into it. For a generic, a call through a parameter's function type is judged by the shape as written, so a promise on a generic nobody instantiated is still proved in the file that made it.
- **The path.** A refusal walks from the promise down to the body that breaks it, as deep as the graph goes, and names every call on the way.
- **`deterministic`** refuses any reach outside the profile, which is a call to a door that is not itself declared `deterministic`.
- **The second proof.** After compiling, the verifier proves the same three promises again over the emitted instructions, using the machine's own table of what each instruction does. If the two proofs disagree, it is reported as a fault in the compiler.
- **Contracts keep all three.** A function's `requires` and `ensures` are a node of the graph of their own, beside the function's, with the function's copy retyped for each copy of a generic. That node keeps `no.alloc`, `no.host` and `deterministic` whatever the function promises, and a contract that breaks one is `K0403`. A fourth walk over the same graph, which only a contract node is held to, refuses a write into anything handed in (`K0404`): an assignment through an array, a store or a reference, a builtin that changes what it is given, or a call through a value, whose type says nothing about writing. Each body's first such write is found by the first walk, so the fourth reads the graph rather than the bodies. A contract is asked on every call, so one that grew the heap, called the host, read past the profile or changed what the caller holds would change what the function it holds does.
- **What was proved anyway.** The walk runs for every function, promised or not, and `check --cost` and `check --json` (`proved`) report what each function reaches and which promises it could make.
