# Failures

How a function says that what it was asked to do did not happen, and how the compiler holds a caller to looking. A fault, which stops the program, is another thing: see [Diagnostics](diagnostics.md).

## Three shapes

There are no exceptions and no built-in result type. A function that can fail picks one of three shapes, by what the caller can do about it:

- **`T?`** when there is nothing to say beyond "there is none": `get`, `find`, `os.read`, `text.number`.
- **`bool`** when the caller only needs to know whether it worked: `fit`, `table.fit`, `os.write`, and `set` and `remove` on a store, which answer whether the reference still named something. A function whose `bool` says that, rather than answering a question, is marked `fails` after it: `fn save(w: World) -> bool fails`.
- **An enum** when the caller handles different reasons differently. One that says whether something worked is marked `failure` after its name. An enum may take types, `enum Answer<T> failure { Held(T) Trouble(text) }`, and `match` makes the caller answer every case.

None of them stops the program. A fault is reserved for what the machine cannot make sense of.

## Looking at the answer

A call that gives back an optional, an enum marked `failure`, or a `bool` from a function marked `fails` or from `fit`, or from `set` or `remove` on a store, written as a statement on its own, is refused (`K0370`), because it is the commonest way a failure goes unseen. `let _ = ...` drops the answer on purpose. `_` names nothing: it can be written again in the same scope, and a reading of it finds no name.

```kest
module saving

import std.os

enum Saved failure {
    Written(i32)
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
