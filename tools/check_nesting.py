"""Every form that can stand inside a call, inside every way a call is chosen,
as deep as nobody writes it and checked for no more than that much work.

What a call is handed is asked to choose what is called and checked again once
that is chosen. Where the two are not one, each level does the work of the one
inside it twice, and twenty-four levels do sixteen million times the work of
one. Work is what `kest check --work` counts, so this answers the same on every
machine; a form or a way that doubles goes past the ceiling and is named.

And every way a type stands inside a type, held to the bytes a check of it
takes: sixteen deep, which costs little even where it doubles, and then as deep
as a type may be written. One deeper is refused, once.

And the dearest programs as deep as one may be, on the smallest stack the
compiler is promised to fit; and a wide one, which is not deep.

    tools/check_nesting.py KEST
"""
import json
import os
import resource
import subprocess
import sys
import tempfile

DEEP = 24
MOST_WORK = 100000

# How deep a type may be written, and the bytes a check may take of one sixteen
# deep and of one as deep as that: a name is written at every level, so the
# most is with the square of the depth.
DEEPEST_TYPE = 128
MOST_BYTES = {16: 100000, DEEPEST_TYPE - 1: 4000000, DEEPEST_TYPE: 4000000,
              3 * DEEPEST_TYPE: 4000000}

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


# What a type is written inside. A struct that is copied stops sooner, at the
# depth a generic is copied over, and a block is inside nothing.
TYPES = {
    "a run": "[%s]",
    "so many of them": "[%s; 1]",
    "an optional": "%s?",
    "a run of optionals": "[%s?]",
    "what a function takes": "fn(%s)",
    "what a function takes twice over": "fn(i32, %s) -> i32",
    "what a function gives": "fn(i32) -> %s",
    "a reference": "ref<%s>",
    "a store": "store<%s>",
}


def of_types(kest, path, wrong):
    for name, form in TYPES.items():
        level = form.count("[") + form.count("?") + form.count("(") + \
            form.count("<")
        for deep, most in MOST_BYTES.items():
            inner = "i32"
            for _ in range(deep // level):
                inner = form.replace("%s", inner)
            for _ in range(deep % level):
                inner = "[%s]" % inner
            with open(path, "w", encoding="utf-8", newline="\n") as out:
                out.write("fn main() -> i32 {\n    let made: %s = true\n"
                          "    return 0\n}\n" % inner)
            ran = subprocess.run([kest, "check", "--json", path],
                                 capture_output=True,
                                 stdin=subprocess.DEVNULL, timeout=60)
            said = json.loads(ran.stdout.decode("utf-8"))
            codes = [one["code"] for one in said["diagnostics"]
                     if one["severity"] == "error"]
            wanted = ["K0215"] if deep >= DEEPEST_TYPE else ["K0310"]
            took = said["cost"]
            if codes != wanted or took > most:
                wrong.append("a type inside %s, %d deep: %s, in %d bytes" %
                             (name, deep + 1, " ".join(codes), took))
                break


# The smallest stack a thread that compiles may have, and the forms whose walks
# take the most of it, as deep as each may be.
SMALL_STACK = 512 * 1024
DEAREST = {
    "a row of `else if`": "    if yes {\n    }%s\n    return 0" %
                          (" else if yes {\n    }" * 252),
    "a row of `&&`": "    let all = yes%s\n    return if all -> 0 else -> 1" %
                     (" && yes" * 253),
    "a row of calls": "    return 0%s" % (".one()" * 126),
    "a `match` in a `match`": "%s    return 0" %
                              ("".join("match kind {\nSome(a%d) {\n" % one
                                       for one in range(126)) +
                               "}\nNothing {\n}\n}\n" * 126),
    "ten thousand side by side": "    let all = [%s]\n    return len(all) - "
                                 "10000" % ", ".join(["P(1 + 1)"] * 10000),
}


# And a row of generic structs that each hold a run of the next, copied by one
# mention of the first.
ROW = 1000


def row_of_copies():
    return "".join("struct G%d<T> {\n    held: T\n    next: [G%d<T>]\n}\n\n" %
                   (one, one + 1) for one in range(ROW)) + (
        "struct G%d<T> {\n    held: T\n}\n\n"
        "fn first(g: G0<i32>) -> i32 {\n    return g.held\n}\n\n"
        "fn main() -> i32 {\n    return 0\n}\n" % ROW)


# How many functions call one another in a row, which nothing bounds but the
# most a program may have.
CHAIN = 20000


def in_a_row(gives, promises, last):
    """So many functions that each call the next, and what the last does."""
    return "".join("fn step%d()%s%s {\n    step%d()\n}\n\n" % (
        one, gives, promises, one + 1) for one in range(CHAIN)) + (
            "fn step%d()%s%s {\n%s}\n" % (CHAIN, gives, promises, last))


# What a row is refused with, or None for one that is right.
ROWS = {
    "a promise broken at the end of a row of functions": (
        "fn first() no.alloc {\n    step0()\n}\n\n" +
        in_a_row("", "", "    let run = [1]\n    let _ = len(run)\n"),
        "K0401"),
    "a row of functions that each promise": (
        in_a_row("", " no.alloc no.host deterministic", ""), None),
    "a row of functions that end where they began": (
        in_a_row("", " no.alloc", "    step0()\n"), None),
    "a row of functions that reach the heap": (
        in_a_row("", "", "    let run = [1]\n    let _ = len(run)\n"), None),
}
# And how many files import one another in a row.
FILES = 4000


def small_stack():
    resource.setrlimit(resource.RLIMIT_STACK, (SMALL_STACK, SMALL_STACK))


def of_stack(kest, path, wrong):
    programs = {name: TOP + "fn main() -> i32 {\n    let yes = true\n"
                "    let kind: Maybe<i32> = Maybe.Some(1)\n" + body + "\n}\n"
                for name, body in DEAREST.items()}
    programs["a row of copies"] = row_of_copies()
    programs = {name: (body, None) for name, body in programs.items()}
    for name, (body, code) in ROWS.items():
        programs[name] = (body + "\nfn main() -> i32 {\n    return 0\n}\n",
                          code)
    for name, (program_text, code) in programs.items():
        with open(path, "w", encoding="utf-8", newline="\n") as out:
            out.write(program_text)
        for how in ("fmt", "emit", "run"):
            ran = subprocess.run([kest, how, path], capture_output=True,
                                 stdin=subprocess.DEVNULL, timeout=60,
                                 preexec_fn=small_stack)
            said = ran.stderr.decode("utf-8", "replace")
            if code is not None and how != "fmt":
                right = ran.returncode == 1 and "error[%s]" % code in said
            else:
                right = ran.returncode == 0
            if not right:
                wrong.append("%s, in `%s` on %d KB of stack: answered %d%s" % (
                    name, how, SMALL_STACK // 1024, ran.returncode,
                    "".join([", " + line for line in said.splitlines()
                             if line.startswith("error[")][:1])))


def of_files(kest, room, wrong):
    for one in range(FILES):
        with open(os.path.join(room, "file%d.kest" % one), "w",
                  encoding="utf-8", newline="\n") as out:
            out.write("module file%d\n" % one)
            if one + 1 < FILES:
                out.write("\nimport file%d\n" % (one + 1))
    path = os.path.join(room, "files.kest")
    with open(path, "w", encoding="utf-8", newline="\n") as out:
        out.write("module files\n\nimport file0\n\n"
                  "fn main() -> i32 {\n    return 0\n}\n")
    ran = subprocess.run([kest, "check", path], capture_output=True,
                         stdin=subprocess.DEVNULL, timeout=60,
                         preexec_fn=small_stack)
    if ran.returncode != 0:
        wrong.append("%d files in a row, on %d KB of stack: answered %d" % (
            FILES, SMALL_STACK // 1024, ran.returncode))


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
        of_types(kest, path, wrong)
        of_stack(kest, path, wrong)
        of_files(kest, room, wrong)
    if wrong:
        for one in wrong:
            print(one)
        return 1
    print("%d ways of nesting %d deep, each within %d of work, and %d of "
          "nesting a type %d deep and no deeper, and %d of the dearest on "
          "%d KB of stack" % (asked, DEEP, MOST_WORK, len(TYPES), DEEPEST_TYPE,
                              len(DEAREST) + 2 + len(ROWS), SMALL_STACK // 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
