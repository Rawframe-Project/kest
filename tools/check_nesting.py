"""Every form that can stand inside a call, inside every way a call is chosen,
as deep as nobody writes it and checked for no more than that much work.

What a call is handed is asked to choose what is called and checked again once
that is chosen. Where the two are not one, each level does the work of the one
inside it twice, and twenty-four levels do sixteen million times the work of
one. Work is what `kest check --work` counts, so this answers the same on every
machine; a form or a way that doubles goes past the ceiling and is named.

    tools/check_nesting.py KEST
"""
import os
import subprocess
import sys
import tempfile

DEEP = 24
MOST_WORK = 100000

TOP = """module nested

import std.math

struct P {
    x: i32
}

struct Box<T> {
    held: T
}

enum Maybe<T> {
    Some(T)
    Nothing
}

struct Rule {
    apply: fn(i32) -> i32
}

fn one(x: i32) -> i32 {
    return x
}

fn two(x: i32) -> i32 {
    return x
}

fn two(x: f32) -> f32 {
    return x
}

fn any<T>(x: T) -> T {
    return x
}

fn with(g: fn(i32) -> i32, x: i32) -> i32 {
    return g(x)
}

fn with(g: fn(f32) -> f32, x: f32) -> f32 {
    return g(x)
}

fn through<T>(g: fn(T) -> T, x: T) -> T {
    return g(x)
}

fn given(x: i32, body: block(i32) -> i32) -> i32 {
    return body(x)
}

fn given(x: f32, body: block(f32) -> f32) -> f32 {
    return body(x)
}

fn hash(p: P) -> u64 {
    return 7
}

fn slice(p: P, from: i32, to: i32) -> text {
    return ""
}

fn maybe(x: i32) -> i32? {
    return x
}

fn maybe(x: f32) -> f32? {
    return x
}

fn chosen(x: i32) -> fn(i32) -> i32 {
    return one
}

fn chosen(x: f32) -> fn(i32) -> i32 {
    return one
}

"""

# How the call around it is chosen. Each takes an `i32` and gives one.
WAYS = {
    "one function": "one(%s)",
    "one of two": "two(%s)",
    "a generic": "any(%s)",
    "a method, one of two": "(%s).two()",
    "a method, a generic": "(%s).any()",
    "a method, a builtin's name": "i32((%s).hash() %% 7)",
    "a builtin whose name the file has": "i32(hash(%s) %% 7)",
    "text of a builtin whose name the file has": 'len(slice("{%s}", 0, 1))',
    "one of two taking a function": "with(one, %s)",
    "a generic taking a function": "through(one, %s)",
    "a function worked out": "with(chosen(%s), 1)",
    "a generic's function worked out": "through(chosen(%s), 1)",
    "one of two taking a block": "given(%s, |b| b)",
    "a function held in a value": "rule.apply(%s)",
    "a function held in a name": "held(%s)",
    "a struct that is copied": "Box(%s).held",
    "a struct": "P(%s).x",
    "one of the library's": "math.max(%s, 1)",
}

# What stands inside it. Each takes an `i32` and gives one; `%d` names what it
# binds by how deep it is, since a name may not be bound again under itself.
FORMS = {
    "the call itself": "%s",
    "a sign": "-(%s)",
    "the right of an operator": "1 + (%s)",
    "the left of an operator": "(%s) + 1",
    "an `if`": "if yes -> %s else -> 2",
    "an `else`": "if yes -> 2 else -> %s",
    "a condition": "if (%s) == 1 -> 1 else -> 2",
    "under an `if let`": "if let a%d = some -> %s else -> 1",
    "what an `if let` asks": "if let a%d = maybe(%s) -> a%d else -> 1",
    "under a case that binds": "match kind {\nSome(a%d) -> %s\nNothing -> 1\n}",
    "what a `match` asks": "match Maybe.Some(%s) {\nSome(a%d) -> a%d\nNothing -> 1\n}",
    "an element": "[%s][0]",
    "one of several elements": "[1, %s, 2][0]",
    "an index": "run[%s]",
    "a hole": 'len("{%s}")',
    "a number made of it": "i32(%s)",
    "a field of what is built": "P(%s).x",
    "a field of a copy": "Box(%s).held",
    "a block": "given(1, |a%d| %s)",
    "the second of two": "math.min(1, %s)",
}


def filled(form, depth, inner):
    parts = form.split("%s")
    made = inner.join(parts)
    return made.replace("a%d", "a%d" % depth)


def program(way, form):
    inner = "1"
    for depth in range(DEEP):
        inner = way.replace("%%", "\0").replace("%s", filled(form, depth, inner))
        inner = inner.replace("\0", "%")
    return (TOP + "fn main() -> i32 {\n    let yes = true\n"
            "    let some: i32? = 1\n    let kind: Maybe<i32> = Maybe.Some(1)\n"
            "    let run = [1, 2, 3]\n    let rule = Rule(one)\n"
            "    let held = one\n    return " + inner + "\n}\n")


def main():
    kest = sys.argv[1]
    wrong = []
    asked = 0
    with tempfile.TemporaryDirectory() as room:
        path = os.path.join(room, "nested.kest")
        for way_name, way in WAYS.items():
            for form_name, form in FORMS.items():
                # What is written over several lines does not go in a hole.
                if "\n" in form and '"{' in way:
                    continue
                with open(path, "w", encoding="utf-8", newline="\n") as out:
                    out.write(program(way, form))
                try:
                    ran = subprocess.run(
                        [kest, "check", "--work", str(MOST_WORK), path],
                        capture_output=True, stdin=subprocess.DEVNULL,
                        timeout=60)
                except subprocess.TimeoutExpired:
                    wrong.append("%s, inside %s: a minute" %
                                 (form_name, way_name))
                    continue
                asked += 1
                said = ran.stderr.decode("utf-8", "replace") + \
                    ran.stdout.decode("utf-8", "replace")
                errors = [line for line in said.splitlines()
                          if line.startswith("error[")]
                if ran.returncode != 0 or errors:
                    wrong.append("%s, inside %s: %s" % (
                        form_name, way_name,
                        errors[0] if errors else "answered %d" %
                        ran.returncode))
    if wrong:
        for one in wrong:
            print(one)
        return 1
    print("%d ways of nesting %d deep, each within %d of work" %
          (asked, DEEP, MOST_WORK))
    return 0


if __name__ == "__main__":
    sys.exit(main())
