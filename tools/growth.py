#!/usr/bin/env python3
"""Holds the time of compiling to the length of what is compiled.

    growth.py KEST [SHAPE ...]

A program that repeats one shape a thousand times and one that repeats it ten
thousand times are compiled, to the machine's code and to C. What the second
takes may be ten times the first and some more. A stage that goes over
everything before it for each line takes a hundred times, and a program written
to find one could hold the machine that compiles it, which is a player's where a
server sent the program. `--work` bounds what is counted, so what it counts has
to grow as the time does: ten times too.

One is compiled under a ceiling that is passed in the middle of a walk of
walks, which has to end there and not go on to its end.

Some shapes are long in two ways at once, a wide frame or table and many places
that touch it. What is held of those is the memory, which the product of the two
is not to take.

`shapes.py` has many more, for the hand.

Processor time, not the clock's, and the least of three and then of nine when
the first says too much, so that a busy machine does not answer for the
compiler. Each compile has
a limit on its time and its memory.
"""

import json
import os
import subprocess
import sys
import tempfile

import shapes

try:
    import resource
except ImportError:
    resource = None

SHORT = 1000
TIMES = 10
# How many times the time of the short one the long one may take, once what an
# empty program takes is off both.
MOST = 25
# The seconds below which a time is not measured but guessed at.
LEAST = 0.004
SECONDS = 30
BYTES = 2 << 30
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
    "constants": lambda n: listed("", "const C%d: i32 = 2", "\n")(n) + (
        "\nstruct S {\n" + "".join(
            "    a%d: [i32; C%d]\n" % (i, i) for i in range(n))) + MAIN[1:],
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
        f"import by{at}\n" for at in range(n // 20)) + MAIN[2:]}
    for at in range(n // 20):
        files[f"in{at}/one.kest"] = (
            f"module in{at}.one\n\nfn f() {{\n}}\n")
        files[f"by{at}.kest"] = (
            f"module by{at}\n\nimport in{at}.one\n\nfn g() {{\n" +
            "    one.f()\n" * 10 + "}\n")
    return files


SHAPES["files"] = many_files


LINES = 300
NARROW = 2000
WIDER = 4
# How many units of work a second are the least that may be counted, set
# against what ordinary lines count: a tenth of that. What takes longer than it
# counts is a loop that says nothing of itself.
SLOWER = 10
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
# The worst of `shapes.py`, and whether each is refused, which takes as long and
# has to count as much.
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
for worst in WORST:
    OVER[worst] = (lambda name: lambda n, wide: shapes.program(
        name, wide, n * 4))(worst)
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


def limits(room):
    resource.setrlimit(resource.RLIMIT_CPU, (SECONDS, SECONDS))
    try:
        resource.setrlimit(resource.RLIMIT_AS, (room, room))
    except (ValueError, OSError):
        # A system that bounds no address space, which macOS is.
        pass


def compiled(kest, how, path, room=BYTES, right=False, given=0):
    """The seconds it took, and the work it says it did, which is no more than
    was `given`. One that has to be `right` and is refused did neither."""
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    under = ["--work", str(given)] if given else []
    ran = subprocess.run([kest, "emit", how, *under, path],
                         capture_output=True, text=True, preexec_fn=lambda: limits(room),
                         check=False)
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    took = (after.ru_utime + after.ru_stime - before.ru_utime -
            before.ru_stime)
    if ran.returncode < 0 or (
            (right or room == WIDE_BYTES) and ran.returncode != 0):
        return None, None
    work = None
    if how == "--json":
        try:
            work = json.loads(ran.stdout)["work"]
        except (ValueError, KeyError):
            return None, None
    return took, work


def main():
    if resource is None:
        print("growth: nothing here measures what a program took")
        return 0
    kest = os.path.abspath(sys.argv[1])
    asked = sys.argv[2:] or [
        *SHAPES, *WIDE, *OVER, *AFTER]
    failed = 0
    with tempfile.TemporaryDirectory() as room:
        path = os.path.join(room, "growth.kest")

        def least(how, text, times, bytes_given=BYTES, right=False, given=0):
            files = text if isinstance(text, dict) else {"growth.kest": text}
            for name, held in files.items():
                one = os.path.join(room, name)
                os.makedirs(os.path.dirname(one), exist_ok=True)
                with open(one, "w", encoding="utf-8") as out:
                    out.write(held)
            runs = [compiled(kest, how, path, bytes_given, right, given)
                    for _ in range(times)]
            if any(took is None for took, _ in runs):
                return None, None
            return min(took for took, _ in runs), runs[0][1]

        for how in ("--json", "--c"):
            nothing, _ = least(how, BEGINS + ENDS, 5)
            for name in (name for name in asked if name in SHAPES):
                short, long = (SHAPES[name](n) for n in (SHORT, SHORT * TIMES))
                for times in (1, 3, 9):
                    few, little = least(how, short, times + 2)
                    many, much = least(how, long, times)
                    if few is None or many is None:
                        grew = float("inf")
                        continue
                    grew = (many - nothing) / max(few - nothing, LEAST)
                    if grew <= MOST:
                        break
                worked = 0 if not little else much / little
                if grew > MOST or worked > MOST:
                    failed += 1
                    print(f"    `{name}` under `emit {how}`: {TIMES} times as "
                          f"long takes {grew:.0f} times the time and "
                          f"{worked:.0f} times the work")
        for name in (name for name in asked if name in WIDE):
            text = WIDE[name](WIDE_LINES)
            if least("--json", text, 1, WIDE_BYTES)[0] is None:
                failed += 1
                print(f"    `{name}`, {WIDE_LINES} wide and as long, is not "
                      f"compiled in {WIDE_BYTES >> 20} MB")
        for name in (name for name in asked if name in OVER):
            _, narrow = least("--json", OVER[name](LINES, NARROW), 1,
                              right=name not in WRONG)
            slower = float("inf")
            wide = OVER[name](LINES, NARROW * WIDER)
            for times in (1, 3, 5):
                took, wider = least("--json", wide, times,
                                    right=name not in WRONG)
                usual, ordinary = least("--json", SHAPES["index"](LINES * 10),
                                        times)
                if took is None or usual is None:
                    break
                # So many times longer a unit of it takes than one of those.
                slower = (took / wider) / max(usual / ordinary, 1e-9)
                if slower <= SLOWER:
                    break
            if took is None or not narrow or slower > SLOWER or (
                    name not in FLAT and wider < narrow * WIDER * 3 / 4):
                failed += 1
                print(f"    `{name}`, {LINES} lines: {narrow} units of work "
                      f"over {NARROW} wide and {wider} over {WIDER} times "
                      f"that, each {slower:.0f} times as long as one of "
                      "ordinary lines")
        for name in (name for name in asked if name in AFTER):
            slower = float("inf")
            for times in (1, 3, 5):
                took, did = least("--json", AFTER[name](NEAR), times,
                                  given=GIVEN)
                usual, ordinary = least("--json", SHAPES["index"](LINES * 10),
                                        times)
                if took is None or usual is None or did != GIVEN:
                    break
                slower = (took / did) / max(usual / ordinary, 1e-9)
                if slower <= SLOWER:
                    break
            if slower > SLOWER:
                failed += 1
                print(f"    `{name}`, {NEAR} of each, under {GIVEN} units "
                      f"takes {slower:.0f} times as long for each as ordinary "
                      "lines: a walk goes on after the work is out")
    if failed:
        print(f"growth: {failed} shapes take more than their length says")
        return 1
    print(f"{len(asked)} shapes: ten times as long takes at most {MOST} times "
          f"as long to compile, a wide one at most {WIDE_BYTES >> 20} MB, and "
          "what goes over a wide value counts its width")
    return 0


if __name__ == "__main__":
    sys.exit(main())
