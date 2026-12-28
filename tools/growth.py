#!/usr/bin/env python3
"""Holds what compiling takes to the length of what is compiled.

    growth.py KEST [SHAPE ...]

A program that repeats one shape is compiled at three lengths, to the machine's
code and to C, and what is counted is the instructions that ran. Eight times as
many lines more may take eight times the instructions and some more. A stage
that goes over everything before it for each line takes many times that, and a
program written to find one could hold the machine that compiles it, which is a
player's where a server sent the program. `--work` bounds what is counted there,
so what it counts has to grow as the instructions do.

One is compiled under a ceiling that is passed in the middle of a walk of
walks, which has to end there and not go on to its end.

Some shapes are long in two ways at once, a wide frame or table and many places
that touch it. What is held of those is the memory, which the product of the two
is not to take.

`shapes.py` has many more, for the hand.

Instructions and not time, since a busy machine would answer for the compiler.
`valgrind` counts them, so this is skipped where that is missing.
"""

import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

import shapes

try:
    import resource
except ImportError:
    resource = None

# Three lengths of a shape, each past the 256 names a function holds, so that
# all are refused for it or none is. The two steps between them are compared,
# which leaves out what a program of any length takes. The second step is so
# many times as long as the first.
SHORT = 300
TWICE = SHORT * 2
LONG = SHORT * 10
TIMES = (LONG - TWICE) // (TWICE - SHORT)
# How many times the instructions of the first step the second may take.
MOST = 12
SECONDS = 100
# Programs that are counted at once.
BESIDE = 4
# The room a shape long in two ways has, and how long it is.
WIDE_BYTES = 256 << 20
WIDE_LINES = 8000

BEGINS = """module growth

struct At {
    x: i32
    y: i32
}

enum Way {
    left
    right(i32)
}

fn may(a: i32) -> i32? {
    if a > 3 {
        return a
    }
    return none
}

fn main() -> i32 {
    let x = 1
    let y = 2
    let at = At(1, 2)
    let way = Way.right(1)
    let xs = [1, 2, 3]
"""
ENDS = "    return 0\n}\n"


def lines(shape):
    """One long body: `shape` a line, with `%d` the line's number."""
    return lambda n: BEGINS + "".join(
        "    " + shape.replace("%d", str(i)) + "\n" for i in range(n)) + ENDS


def in_a_walk(shape):
    # A long one is past what a jump back reaches, and is refused for it once
    # it has been gone over.
    return lambda n: (BEGINS + "    for i in 0..len(xs) {\n" +
                      "".join("        " + shape + "\n" for _ in range(n)) +
                      "    }\n" + ENDS)


def listed(begins, one, ends, between="\n"):
    return lambda n: ("module growth\n\n" + begins.replace("%n", str(n)) +
                      between.join(one.replace("%d", str(i))
                                   for i in range(n)) +
                      ends)


MAIN = "\n}\n\nfn main() -> i32 {\n    return 0\n}\n"

SHAPES = {
    "sum": lines("x += 1"),
    "copy": lines("x = y\n    y = x"),
    "field": lines("at.x = at.y"),
    "index": lines("xs[x * 2 + 1] = xs[x * 2 + 1] + 1"),
    "names": lines("let v%d = 1"),
    "if": lines("if x < y && y < 3 {\n        x += 1\n    }"),
    "if let": lines("if let n = may(x) {\n        y = n\n    }"),
    "match": lines("match way {\n        left { x += 1 }\n"
                   "        right(n) { x += n }\n    }"),
    "while": lines("while x < 9 {\n        if x == 4 {\n            break\n"
                   "        }\n        x += 1\n    }"),
    "for": lines("for i in 0..len(xs) {\n        x += xs[i]\n    }"),
    "written out": lines("for i in 0..4 {\n        x += i\n    }"),
    "read in a walk": in_a_walk("x += xs[i]"),
    "written in a walk": in_a_walk("xs[i] = xs[i] + 1"),
    "wrong names": lines("let v%d: i32 = nowhere%d"),
    "functions": listed("", "fn f%d(a: i32) -> i32 {\n    return a + %d\n}\n",
                        "\nfn main() -> i32 {\n    return f1(1)\n}\n"),
    "parameters": listed("fn f(\n", "    a%d: i32", ") {" + MAIN, ",\n"),
    "fields": listed("struct S {\n", "    a%d: i32", MAIN),
    "cases": lambda n: listed("enum E {\n", "    a%d", "\n}\n")(n) + (
        "\nfn main() -> i32 {\n    let e = E.a1\n    match e {\n" + "".join(
            "        a%d { return %d }\n" % (i, i) for i in range(n)) +
        "    }\n}\n"),
    "blocks": lines("scratch {\n        let a%d = [\"x{x}\"]\n"
                    "        a%d[0] = \"y{x}\"\n    }"),
    "in a block": lambda n: (
        "module growth\n\nfn main() -> i32 {\n    let ts = [\"a\"]\n"
        "    let n = 1\n    scratch {\n" + "".join(
            "        let a%d = [ts]\n        push(a%d, [\"b{n}\"])\n" % (i, i)
            for i in range(n)) + "    }\n    return n\n}\n"),
    "functions that put": lambda n: "module growth\n\n" + "".join(
        "fn f%d(ts: [text]) {\n    f%d(ts)\n}\n\n" % (i, i + 1)
        for i in range(n)) + (
            "fn f%d(ts: [text]) {\n    ts[0] = \"m{len(ts)}\"\n}\n\n"
            "fn main() -> i32 {\n    scratch {\n        let ts = [\"a\"]\n"
            "        f0(ts)\n    }\n    return 0\n}\n" % n),
    "functions that give back": lambda n: "module growth\n\n" + "".join(
        "fn f%d(ts: [text]) -> [text] {\n    f%d(ts)[0] = \"m{len(ts)}\"\n"
        "    return f%d(ts)\n}\n\n" % (i, (i + 1) % n, i * 7 % n)
        for i in range(n)) + (
            "fn main() -> i32 {\n    scratch {\n        let _ = f0([\"a\"])\n"
            "    }\n    return 0\n}\n"),
    "lists of its own": lambda n: listed(
        "struct Node {\n", "    a%d: [Node]", "\n}\n")(n) + (
            "\nfn f(n: Node) -> i32 no.alloc {\n    return len(n.a1)\n}\n"
            "\nfn main() -> i32 {\n    let all: [Node] = array()\n"
            "    let n = 1\n    scratch {\n        for one in all {\n"
            "            n += f(one)\n        }\n    }\n    return n\n}\n"),
    # An array in each slot of what is handed over and of what takes it.
    "slots of a call": lambda n: (
        "module growth\n\nfn put(rows: [[[text]]; %d], x: [[text]; %d]) {\n"
        "    push(rows[0], x[1])\n}\n\n"
        "fn both(rows: [[[text]]; %d], x: [[text]; %d]) {\n"
        "    put(rows, x)\n    put(rows, x)\n}\n\n"
        "fn main() -> i32 {\n    let n = 1\n    scratch {\n"
        "        n = len(\"{n}\")\n    }\n    return n\n}\n"
        % ((n * 4 // 5,) * 4)),
    "calls with much": lambda n: (
        "module growth\n\nstruct Node {\n    names: [text]\n"
        "    next: [Node]\n}\n\nfn step(f: fn(%s), x: [Node]) {\n%s}\n\n"
        "fn main() -> i32 {\n    let n = 1\n    scratch {\n"
        "        n = len(\"{n}\")\n    }\n    return n\n}\n"
        % (", ".join(["[Node]"] * 250),
           ("    f(" + ", ".join(["x"] * 250) + ")\n") * (n // 20))),
    "promises in a chain": lambda n: "module growth\n\n" + "".join(
        "fn step%d() no.alloc {\n    step%d()\n}\n" % (at, at + 1)
        for at in range(n)) + "fn step%d() no.alloc {\n}\n%s" % (n, MAIN[2:]),
    # None of which has an end to how deep it calls.
    "a ring of calls": lambda n: "module growth\n\n" + "".join(
        "fn step%d() {\n    step%d()\n}\n" % (at, (at + 1) % n)
        for at in range(n)) + MAIN[2:],
    # Each is refused, and where it stands is far into one line.
    "refused on one line": lambda n: "module growth\n\nfn f(" + ", ".join(
        ["a: i32"] * n) + ") {" + MAIN,
    "constants": lambda n: listed("", "const C%d: i32 = 2", "\n")(n) + (
        "\nstruct S {\n" + "".join(
            "    a%d: [i32; C%d]\n" % (i, i) for i in range(n))) + MAIN[1:],
}


# What is looked at of the calls of a program before a machine is made for it,
# which `emit` does not do and `run` does.
RUN = {
    "calls through a value": lambda n: "module growth\n\n" + "".join(
        "fn step%d(f: fn()) {\n    f()\n}\n" % at for at in range(n)) + (
            "fn ends() {\n}\n\nfn main() -> i32 {\n    step0(ends)\n"
            "    return 0\n}\n"),
    "calls back into a ring": lambda n: "module growth\n\n" + "".join(
        "fn step%d(go: bool) {\n    if go {\n        step%d(false)\n%s"
        "    }\n}\n" % (at, (at + 1) % n, "        step0(false)\n" * 24)
        for at in range(n)) + (
            "\nfn main() -> i32 {\n    step0(true)\n    return 0\n}\n"),
}


# What is long in two ways at once: the lines, and what each one goes over.


def wide(shape):
    begins = "fn f(a: [u8; %d], b: [u8; %d], x: i32) -> i32 {\n    let y = x\n"
    return lambda n: ("module growth\n\n" + begins % (n, n) +
                      ("    " + shape + "\n") * n + "    return y\n}" +
                      MAIN[2:])


def table(count, held, shape):
    """`shape` a line, beside a constant `T` of `count` runs as long."""
    return lambda n: wide(shape)(n).replace(
        "\n\nfn f", "\n\nconst T: %s = %s\n\nfn f" % (
            count.replace("%n", str(n)),
            held.replace("%n", "[" + ", ".join(["1"] * n) + "]")), 1)


WIDE = {
    "a wide frame": wide("if y < 3 {\n        y += 1\n    }"),
    "an element of a wide one": wide("a[y] = b[x]"),
    "a table": table("[i32; %n]", "%n", "y += T[5]"),
    "a table of tables": table("[[i32; %n]; 2]", "[%n, %n]", "y += T[1][5]"),
}


# What goes over a wide value at every line. The time that takes is the length
# times the width, so the count of work has to be too, or no ceiling on it
# holds for a program made of such lines.


def over(shape, held="u8", more=""):
    return lambda n, wide: (
        "module growth\n\nfn g(a: [%s; %d]) {\n}\n\n"
        "fn f(a: [%s; %d], b: [%s; %d], xs: [[%s; %d]], x: i32) {\n%s}%s" % (
            *(held, wide) * 4, "".join(
                "    " + shape.replace("%d", str(at)) + "\n"
                for at in range(n)), MAIN[2:]))


def fields(count):
    return "".join("    f%d: u8\n" % at for at in range(count))


def in_a_case(shape):
    """A struct of `wide` fields that a case carries, moved out of it."""
    return lambda n, wide: (
        "module growth\n\nstruct Big {\n%s}\n\nenum Way {\n    bare\n"
        "    has(Big)\n}\n\nfn f(e: Way, big: Big) {\n    let a = big\n"
        "    match e {\n        bare {\n        }\n        has(b) {\n%s"
        "        }\n    }\n}%s" % (fields(wide), (
            "            " + shape + "\n") * n, MAIN[2:]))


def of_rows(slots):
    """A run of rows of `slots` each, read and written by an index."""
    return lambda n, wide: (
        "module growth\n\nstruct Row {\n%s}\n\n"
        "fn f(a: [Row; %d], b: [Row; %d], x: i32) {\n    let c = a\n%s}%s" % (
            fields(slots), wide // slots, wide // slots,
            "    c[x] = b[x]\n" * n, MAIN[2:]))


def a_field_of(n, wide):
    """A field far into an element, written in place."""
    return ("module growth\n\nstruct Big {\n%s}\n\nfn f(xs: [Big]) {\n%s}%s" %
            (fields(wide), "    xs[0].f%d = 1\n" % (wide - 1) * n, MAIN[2:]))


def among_many(n, wide):
    """Arrays handed over in a program with as many types of them."""
    kinds = "".join("struct S%d {\n    x: i32\n}\n\nfn g%d(a: [S%d]) {\n}\n\n" %
                    (at, at, at) for at in range(wide // 8))
    return ("module growth\n\n" + kinds + "struct Row {\n    xs: [S%d]\n}\n\n"
            "fn g(a: [Row; %d]) {\n}\n\nfn f(a: [Row; %d]) {\n%s}%s" % (
                wide // 8 - 1, wide // 8, wide // 8, "    g(a)\n" * n, MAIN[2:]))


def many_files(n):
    """Files whose modules have one last part and one function, each called by
    the file that imports it."""
    files = {"growth.kest": "module growth\n\n" + "".join(
        f"import by{at}\n" for at in range(n // 4)) + MAIN[2:]}
    for at in range(n // 4):
        files[f"in{at}/one.kest"] = (
            f"module in{at}.one\n\nfn f() {{\n}}\n")
        files[f"by{at}.kest"] = (
            f"module by{at}\n\nimport in{at}.one\n\nfn g() {{\n" +
            "    one.f()\n" * 10 + "}\n")
    return files


SHAPES["files"] = many_files


LINES = 150
NARROW = 2000
WIDER = 4
# How many times the instructions of a unit of ordinary lines one may take. What
# takes more than it counts is a loop that says nothing of itself.
DEARER = 6
OVER = {
    "moved": over("a = b"),
    "read and written by an index": over("a[x] = b[x]"),
    "handed over": over("g(a)"),
    "taken out and put back": over("if let v%d = pop(xs) {\n"
                                   "        push(xs, v%d)\n    }"),
    "beside a block": over("scratch {\n        let v%d = [\"{x}\"]\n"
                           "        push(v%d, \"a\")\n    }", "[text]"),
    "taken out of a case": in_a_case("a = b"),
    "rows by an index": of_rows(31),
    "a field in place": a_field_of,
    "arrays of many types": among_many,
}
# The worst of `shapes.py`, and whether each is refused, which takes as much and
# has to count it.
WORST = {
    "functions of one name": False,
    "functions of one name as a value": False,
    "methods of one name": False,
    "functions of one name that take much": False,
    "functions that share a place": False,
    "imports": False,
    "a lost name behind imports": True,
    "a lost name in copies": True,
    "a field with a long name in copies": True,
    "a local with a long name in copies": True,
}
# Those where each function of a name is held against all the others, which is
# the square of how many: a quarter as many say as much.
SQUARES = ("functions of one name", "functions of one name as a value",
           "methods of one name", "functions of one name that take much")
for worst in WORST:
    OVER[worst] = (lambda name: lambda n, wide: shapes.program(
        name, wide // 4 if name in SQUARES else wide, n * 4))(worst)
WRONG = [worst for worst, refused in WORST.items() if refused]
# Those whose lines do not take longer for it.
FLAT = ("a field in place",)


def near_names(n):
    """As many names in another file as this one imports, and one that is
    nearly each of them: what it may have been is asked of every import, once
    for every name."""
    return {
        "growth.kest": "module growth\n\n" + "import std.math\n" * n +
        "import names\n\nfn main() -> i32 {\n    return nearly_a_name_x()\n}\n",
        "names.kest": "module names\n\n" + "".join(
            f"fn nearly_a_name_{at}() {{\n}}\n" for at in range(n))}


# How long it is, and the units it is given, which are what reading it takes
# and a little of what comes after.
NEAR = 16000
GIVEN = 400000
AFTER = {"near names behind imports": near_names}


def bounded():
    try:
        resource.setrlimit(resource.RLIMIT_AS, (WIDE_BYTES, WIDE_BYTES))
    except (ValueError, OSError):
        # A system that bounds no address space, which macOS is.
        pass


def compiled(kest, how, text, counts=True, right=True, given=0):
    """The instructions of compiling a program and the work it says it was, or
    None where it did not end or is refused and has to be `right`. Without
    `counts` it runs by itself, in a wide one's room, and has no instructions.
    With units `given` it is to do no more work than that.
    """
    files = text if isinstance(text, dict) else {"growth.kest": text}
    with tempfile.TemporaryDirectory() as room:
        for name, held in files.items():
            path = os.path.join(room, name)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as out:
                out.write(held)
        counter = ["valgrind", "--tool=cachegrind", "--cache-sim=no",
                   "--cachegrind-out-file=/dev/null"] if counts else []
        try:
            ran = subprocess.run(
                [*counter, kest, *(["run"] if how == "run" else ["emit", how]),
                 *(["--work", str(given)] if given else []),
                 os.path.join(room, "growth.kest")],
                capture_output=True, text=True, timeout=SECONDS, check=False,
                preexec_fn=None if counts else bounded)
        except subprocess.TimeoutExpired:
            return None
    if ran.returncode < 0 or (right and ran.returncode != 0):
        return None
    took = re.search(r"I\s+refs:\s+([\d,]+)", ran.stderr)
    if counts and took is None:
        return None
    work = 0
    if how == "--json":
        try:
            work = json.loads(ran.stdout)["work"]
        except (ValueError, KeyError):
            return None
    return int(took.group(1).replace(",", "")) if counts else 0, work


def longer(kest, name, how):
    """What is wrong with how one of `SHAPES` or `RUN` grows, or None."""
    shape = RUN[name] if how == "run" else SHAPES[name]
    took = [compiled(kest, how, shape(n), right=how == "run")
            for n in (SHORT, TWICE, LONG)]
    under = "run" if how == "run" else f"emit {how}"
    if None in took:
        return f"`{name}` under `{under}` is not compiled"
    grew, worked = ((long - twice) / max(twice - short, 1)
                    for short, twice, long in zip(*took))
    if max(grew, worked) <= MOST:
        return None
    return (f"`{name}` under `{under}`: {TIMES} times as many lines more "
            f"take {grew:.1f} times the instructions and {worked:.1f} times "
            "the work")


def wider(kest, name):
    """What is wrong with the memory of one of `WIDE`, or None."""
    if compiled(kest, "--json", WIDE[name](WIDE_LINES), counts=False):
        return None
    return (f"`{name}`, {WIDE_LINES} wide and as long, is not compiled in "
            f"{WIDE_BYTES >> 20} MB")


def counted(kest, name, nothing, ordinary):
    """What is wrong with what one of `OVER` counts, or None."""
    right = name not in WRONG
    narrow, wide = (compiled(kest, "--json", OVER[name](LINES, width),
                             right=right)
                    for width in (NARROW, NARROW * WIDER))
    if narrow is None or wide is None:
        return f"`{name}`, {LINES} lines, is not compiled"
    dearer = (wide[0] - nothing) / wide[1] / ordinary
    if dearer <= DEARER and (
            name in FLAT or wide[1] >= narrow[1] * WIDER * 3 / 4):
        return None
    return (f"`{name}`, {LINES} lines: {narrow[1]} units of work over "
            f"{NARROW} wide and {wide[1]} over {WIDER} times that, each "
            f"{dearer:.1f} times the instructions of one of ordinary lines")


def ended(kest, name, nothing, ordinary):
    """What is wrong with where one of `AFTER` ends, or None."""
    did = compiled(kest, "--json", AFTER[name](NEAR), right=False, given=GIVEN)
    if did is None or did[1] != GIVEN:
        return f"`{name}` under {GIVEN} units does not end at them"
    dearer = (did[0] - nothing) / did[1] / ordinary
    if dearer <= DEARER:
        return None
    return (f"`{name}`, {NEAR} of each, under {GIVEN} units takes "
            f"{dearer:.1f} times the instructions of ordinary lines for each: "
            "a walk goes on after the work is out")


def main():
    if platform.system() != "Linux" or shutil.which("valgrind") is None:
        print("growth: nothing here counts the instructions of a program")
        return 1 if platform.system() == "Linux" and os.environ.get("CI") else 77
    kest = os.path.abspath(sys.argv[1])
    asked = sys.argv[2:] or [*SHAPES, *RUN, *WIDE, *OVER, *AFTER]
    nothing = compiled(kest, "--json", BEGINS + ENDS)[0]
    lines_of = compiled(kest, "--json", SHAPES["index"](LINES * 10))
    ordinary = (lines_of[0] - nothing) / lines_of[1]
    # Before the threads: a child of one of several is bounded at its risk.
    wrong = [wider(kest, name) for name in asked if name in WIDE]
    with ThreadPoolExecutor(BESIDE) as beside:
        asks = [beside.submit(longer, kest, name, how)
                for name in asked if name in SHAPES
                for how in ("--json", "--c")]
        asks += [beside.submit(longer, kest, name, "run")
                 for name in asked if name in RUN]
        asks += [beside.submit(counted, kest, name, nothing, ordinary)
                 for name in asked if name in OVER]
        asks += [beside.submit(ended, kest, name, nothing, ordinary)
                 for name in asked if name in AFTER]
        wrong = [said for said in
                 [*wrong, *(ask.result() for ask in asks)] if said]
    for said in wrong:
        print(f"    {said}")
    if wrong:
        print(f"growth: {len(wrong)} shapes take more than their length says")
        return 1
    print(f"{len(asked)} shapes: {TIMES} times as many lines more take at most "
          f"{MOST} times the instructions to compile, a wide one at most "
          f"{WIDE_BYTES >> 20} MB, and what goes over a wide value counts its "
          "width")
    return 0


if __name__ == "__main__":
    sys.exit(main())
