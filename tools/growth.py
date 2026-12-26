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

Some shapes are long in two ways at once, a wide frame or table and many places
that touch it. What is held of those is the memory, which the product of the two
is not to take.

Processor time, not the clock's, and the least of three when the first says too
much, so that a busy machine does not answer for the compiler. Each compile has
a limit on its time and its memory.
"""

import json
import os
import subprocess
import sys
import tempfile

try:
    import resource
except ImportError:
    resource = None

SHORT = 1000
TIMES = 10
# How many times the time of the short one the long one may take, once what an
# empty program takes is off both.
MOST = 25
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


def limits(room):
    resource.setrlimit(resource.RLIMIT_CPU, (SECONDS, SECONDS))
    try:
        resource.setrlimit(resource.RLIMIT_AS, (room, room))
    except (ValueError, OSError):
        # A system that bounds no address space, which macOS is.
        pass


def compiled(kest, how, path, room=BYTES):
    """The seconds it took, and the work it says it did."""
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    ran = subprocess.run([kest, "emit", how, path], capture_output=True,
                         text=True, preexec_fn=lambda: limits(room),
                         check=False)
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    took = (after.ru_utime + after.ru_stime - before.ru_utime -
            before.ru_stime)
    if ran.returncode < 0 or (room == WIDE_BYTES and ran.returncode != 0):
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
    asked = sys.argv[2:] or list(SHAPES) + list(WIDE)
    failed = 0
    with tempfile.TemporaryDirectory() as room:
        path = os.path.join(room, "growth.kest")

        def least(how, text, times, bytes_given=BYTES):
            with open(path, "w", encoding="utf-8") as out:
                out.write(text)
            runs = [compiled(kest, how, path, bytes_given)
                    for _ in range(times)]
            if any(took is None for took, _ in runs):
                return None, None
            return min(took for took, _ in runs), runs[0][1]

        for how in ("--json", "--c"):
            nothing, _ = least(how, BEGINS + ENDS, 5)
            for name in (name for name in asked if name in SHAPES):
                short, long = (SHAPES[name](n) for n in (SHORT, SHORT * TIMES))
                for times in (1, 3):
                    few, little = least(how, short, times + 2)
                    many, much = least(how, long, times)
                    if few is None or many is None:
                        grew = float("inf")
                        continue
                    # What takes less than this is not measured but guessed at.
                    grew = (many - nothing) / max(few - nothing, 0.002)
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
    if failed:
        print(f"growth: {failed} shapes take more than their length says")
        return 1
    print(f"{len(asked)} shapes: ten times as long takes at most {MOST} times "
          f"as long to compile, and a wide one at most {WIDE_BYTES >> 20} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
