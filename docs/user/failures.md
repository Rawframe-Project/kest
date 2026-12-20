# Failures

How a function says that what it was asked to do did not happen, and how the compiler holds a caller to looking. A fault, which stops the program, is another thing: see [Diagnostics](diagnostics.md).

## Three shapes

There are no exceptions and no built-in result type. A function that can fail picks one of three shapes, by what the caller can do about it:

- **`T?`** when there is nothing to say beyond "there is none": `get`, `find`, `os.read`, `text.number`.
- **`bool`** when the caller only needs to know whether it worked: `fit`, `table.fit`, `os.write`, and `set` and `remove` on a store, which answer whether the reference still named something. A function whose `bool` says that, rather than answering a question, is marked `fails` after it: `fn save(w: World) -> bool fails`.
- **An enum** when the caller handles different reasons differently. One that says whether something worked is marked `failure` after its name, and the one case that says it worked is marked `ok` and carries what worked. An enum may take types, `enum Answer<T> failure { ok Held(T) Trouble(text) }`, and `match` makes the caller answer every case.

None of them stops the program. A fault is reserved for what the machine cannot make sense of.

## Looking at the answer

A call that gives back an optional, an enum marked `failure`, or a `bool` from a function marked `fails` or from `fit`, or from `set` or `remove` on a store, written as a statement on its own, is refused (`K0370`), because it is the commonest way a failure goes unseen. So is a `try` on its own whose answer is one of those: `try found(n)` on an `i32??` opens one optional and drops the other. `let _ = ...` drops the answer on purpose. A deferred call is held to the same rule, and `defer let _ = ...` drops its answer. `_` names nothing: it can be written again in the same scope, and a reading of it finds no name.

```kest
module saving

import std.os

enum Saved failure {
    ok Written(i32)
    Refused(text)
}

fn save(path: text, line: text) -> Saved {
    if !os.write(path, line) {
        return Saved.Refused(path)
    }
    return Saved.Written(len(line))
}

fn main() -> i32 {
    let _ = save("kest-saving.txt", "day 1")
    return match save("kest-saving.txt", "day 2") {
        Written(n) -> 0
        Refused(where) -> 1
    }
}
```

`fails` on a function that gives back anything but a `bool` is an error (`K0371`): an optional and an enum marked `failure` say whether it worked already.

The mark goes with the type a name is given. `let g = os.write` keeps it, so a `g(...)` on its own is refused too. A parameter declared as a plain function type has no mark, so a call through it is held only to what its result is.

## Passing a failure on

`try` in front of an answer gives what worked, and when it did not work it gives the failure back from the function it is written in, the way `return` does, running what `defer` put off on the way out:

- **On `T?`** it gives the `T`, and gives back `none` when there is none. The function gives back an optional.
- **On an enum marked `failure`** it gives what the `ok` case carries, and gives back any other case as it is. The function gives back the same enum, or the same enum with other types: `try` on an `Answer<i32>` can give back from a function that gives back `Answer<Spot>`, because the cases that did not work carry the same things in both.
- **On whether a call worked** (the `bool` of a function marked `fails`, or of `fit`) it gives nothing, and gives back `false` when the call did not work. The function is marked `fails` itself.

```kest
module reading

import std.io

enum Read<T> failure {
    ok Got(T)
    Empty
    Unknown(text)
}

fn digit(t: text) -> Read<i32> {
    if t == "" {
        return Read.Empty
    }
    if t == "one" {
        return Read.Got(1)
    }
    if t == "two" {
        return Read.Got(2)
    }
    return Read.Unknown(t)
}

fn doubled(t: text) -> Read<text> {
    let n = try digit(t)
    return Read.Got("{n * 2}")
}

fn shown(r: Read<text>) -> text {
    return match r {
        Got(s) -> s
        Empty -> "empty"
        Unknown(t) -> "no digit {t}"
    }
}

fn main() -> i32 {
    io.print(shown(doubled("two")))
    io.print(shown(doubled("")))
    io.print(shown(doubled("six")))
    return 0
}
```

```text
4
empty
no digit six
```

Where `try` may stand, and what it is held to:

- **Placement.** It is written as the whole of a statement, of a `let`'s value or of a `return`'s, so the way out is never hidden inside other work (`K0372`). In a block it has no function of its own to give back from (`K0367`).
- **Matching the function.** On an answer that is none of the three shapes, or one the function cannot give back, it is refused (`K0373`).
- **The `ok` case.** An enum marked `failure` has exactly one case marked `ok`, and it carries one thing. What its other cases carry does not mention the enum's own types, because those cases are given back as they are (`K0374`).
