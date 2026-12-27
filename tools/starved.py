#!/usr/bin/env python3
"""Programs built under random ceilings on work and on memory, each held to
being refused in words or to coming out whole.

    python3 tools/starved.py STARVED [COUNT] [SEED]
    tools/fuzz_target.sh tools/starved.py STARVED -max_total_time=SECONDS

A ceiling may end a build anywhere, and every walk of the compiler has to end
well from there. A program that builds without one may be refused for the
ceiling alone, and one that does not for its own mistakes and the ceiling.
STARVED is `tools/starved.c`, which builds one program under many ceilings, with
the sanitizers.

The programs are of five sorts, as many of each: every kind of statement as the
only thing in a function that takes nothing, and as the only thing inside every
other; the same where a function is at a limit of the language, as many names,
loops, blocks of working memory or `defer`s as it may have, and one name more;
the shapes of `tools/shapes.py`, short; the random programs of `tools/blocks.py`
and `tools/forged.py`; and the programs of the tree.

The second form is for programs and ceilings of a seed nobody has seen, for as
long as it is told, as `tools/blocks.py` has one. What ends the process goes
into the directory it is given, with the ceiling in its name.
"""

import glob
import itertools
import os
import random
import re
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

import blocks
import forged
import shapes

HEAD = """module kinds

import std.io

struct Body {
    x: i32
    y: i32
    z: i32
}

enum Held {
    some([Body])
    one(i32)
    empty
}

enum Read<T> failure {
    ok got(T)
    shut
}

fn make() -> Held {
    return Held.some([Body(1, 2, 3)])
}

fn read() -> Read<i32> {
    return Read.got(1)
}

fn maybe() -> i32? {
    return 1
}

fn list() -> [Body] {
    return [Body(1, 2, 3)]
}

fn yes() -> bool {
    return true
}

fn twice(body: block(i32)) {
    body(1)
}
"""

TAIL = """
    return Read.got(2)
}

fn main() -> i32 {
    match only() {
        got(x) {
            return x - 1
        }
        else {
            return 1
        }
    }
}
"""

# What a statement stands in, where `@` is.
OUTER = {
    "alone": "@",
    "in a match arm":
        "match make() {\n    some(bodies) {\n        @\n    }\n"
        "    else {\n    }\n}",
    "in an else":
        "match make() {\n    empty {\n    }\n    else {\n        @\n"
        "    }\n}",
    "in an if": "if yes() {\n    @\n}",
    "in an if let": "if let v = maybe() {\n    @\n}",
    "in a while": "while yes() {\n    @\n}",
    "in a walk of a count": "for i in 0..3 {\n    @\n}",
    "in a walk of an array": "for b in list() {\n    @\n}",
    "in a walk of text": "for c in \"ab\" {\n    @\n}",
    "in a scratch": "scratch {\n    @\n}",
    "in a block": "twice(|n| {\n    @\n})",
    "in a scratch in a while":
        "while yes() {\n    scratch {\n        @\n    }\n}",
}

# Every kind of statement, and of expression that is one.
INNER = {
    "nothing": "",
    "let": "let v0 = 1",
    "let of a struct": "let v0 = Body(1, 2, 3)",
    "let of an array": "let v0 = [1, 2, 3]",
    "let of a match":
        "let v0 = match make() {\n    one(x) -> x\n    else -> 2\n}",
    "let of an if": "let v0 = if yes() -> 1 else -> 2",
    "let of a try": "let v0 = try read()",
    "try": "try read()",
    "assign": "list()[0].x = 2",
    "add": "list()[0].x += 2",
    "call": "yes()",
    "print": "io.print(\"{list()[0].x} of {yes()}\")",
    "return": "return Read.got(1)",
    "return of a try": "return Read.shut",
    "break": "break",
    "continue": "continue",
    "while": "while yes() {\n}",
    "for by address": "for c in list() {\n    c.x = 2\n}",
    "for of a count": "for j in 0..3 {\n    list()\n}",
    "match":
        "match make() {\n    some(them) {\n        for d in them {\n"
        "            return Read.got(d.x)\n        }\n    }\n    else {\n"
        "    }\n}",
    "if let": "if let v = maybe() {\n    return Read.got(v)\n}",
    "scratch": "scratch {\n    let v0 = [1]\n}",
    "defer": "defer yes()",
    "block": "twice(|n| {\n    let v0 = n\n})",
    "binary": "let v0 = 1 + list()[0].x * 2",
    "unary": "let v0 = !yes()",
    "text": "let v0 = \"a{1 + 2}b\"",
}

# How many of each a function may have.
NAMES, LOOPS, REGIONS, DEFERS = 256, 16, 8, 32


def within(line, many):
    """`many` blocks one in another that `line` begins."""
    return "\n".join(["    " * i + line for i in range(many)] +
                     ["    " * many + "@"] +
                     ["    " * i + "}" for i in reversed(range(many))])


def at_limits():
    """What a function at a limit has around a statement, and before itself."""
    for many in (NAMES - 1, NAMES, NAMES + 1):
        names = ", ".join("n%d" % i for i in range(many))
        yield ("match many() {\n    all(%s) {\n        @\n    }\n    else {\n"
               "    }\n}" % names,
               "enum Many {\n    all(%s)\n    other\n}\n\n"
               "fn many() -> Many {\n    return Many.other\n}\n" %
               ", ".join(["i32"] * many))
    for many in (LOOPS - 1, LOOPS):
        yield within("while yes() {", many), ""
    for many in (REGIONS - 1, REGIONS):
        yield within("scratch {", many), ""
    for many in (DEFERS - 1, DEFERS):
        yield "defer yes()\n" * many + "@", ""


def holding(outer, inner, before=""):
    lines = []
    for line in outer.split("\n"):
        if line.strip() == "@":
            under = line[:-1]
            lines += [under + one for one in inner.split("\n") if one]
        else:
            lines.append(line)
    return (HEAD + before + "\nfn only() -> Read<i32> {\n" +
            "\n".join("    " + line for line in lines) + TAIL)


KINDS = list(itertools.product(OUTER.values(), INNER.values()))
LIMITS = list(itertools.product(at_limits(), INNER.values()))
SHAPED = [*shapes.SHAPES, *shapes.IN_COPIES]
TREE = sorted(path for part in ("examples", "test/regress", "test/refused")
              for path in glob.glob(os.path.join(
                  os.path.dirname(os.path.abspath(__file__)), "..", part,
                  "*.kest")))


def drawn(seed):
    """The program of a seed, and under what it is built."""
    draw = random.Random(seed)
    sort = seed % 5
    if sort == 0:
        text = holding(*draw.choice(KINDS))
    elif sort == 1:
        (outer, before), inner = draw.choice(LIMITS)
        text = holding(outer, inner, before)
    elif sort == 2:
        text = shapes.program(draw.choice(SHAPED), draw.randint(1, 12),
                              draw.randint(1, 12))
    elif sort == 3:
        which = draw.randrange(1 << 30)
        text = (blocks.Program(which).text()[0] if draw.random() < 0.5
                else forged.Forged(which).text)
    else:
        with open(draw.choice(TREE), encoding="utf-8") as file:
            text = file.read()
    return text, draw.choice(["work", "room"])


# How many ceilings there are, and the seconds of the processor after which a
# program is under no more of them.
CEILINGS = 40
ENOUGH = 20
# How many a program has to be under in the middle of a run: fewer is a compiler
# that got slow, and a sweep that looks at less. Most programs are built in
# milliseconds, so it stays near 40: it is 39.9 on a runner six times slower than
# a desktop, and 38.7 there with a compiler ten times slower.
LEAST = 39
# The seconds of the processor that one build may take. The longest known takes
# six here and eleven on a slow runner.
SLOW = 60
# And the seconds by the clock after which one does not end. Nearly all of them
# are for the one build that is running then. Work cannot say it: a build that
# has a ceiling on that and does not end is one that does not count it.
LONGEST = 200
LATE = "does not end"


def one(starved, seed, scratch):
    """What is wrong with one program under its ceilings, or nothing, the
    ceiling it was under then, how many it was under, and the seconds its
    longest build took."""
    text, what = drawn(seed)
    path = os.path.join(scratch, "starved%d.kest" % seed)
    with open(path, "w", encoding="utf-8", newline="\n") as file:
        file.write(text)
    try:
        done = subprocess.run(
            [starved, path, what, str(CEILINGS), str(ENOUGH), str(seed)],
            capture_output=True, text=True, errors="replace", timeout=LONGEST,
            check=False)
        said, code = done.stderr, done.returncode
        tried, took = done.stdout.split() if code == 0 else (0, 0)
        tried, took = int(tried), float(took)
    except subprocess.TimeoutExpired as late:
        said, code = (late.stderr or b"").decode(errors="replace"), LATE
        tried, took = 0, 0.0
    finally:
        os.remove(path)
    under = re.findall(r"^(?:work|room) \d+$", said, re.M)
    if code == 0 and len(under) == tried > 0:
        why = "a build takes %.0f seconds" % took if took > SLOW else ""
        return why, under[-1].replace(" ", "-") if why else "", tried, took
    why = LATE if code == LATE else "ends the process"
    for line in said.split("\n"):
        if line.startswith(("refused", "built")):
            why = line
        elif "ERROR: " in line or "runtime error" in line:
            why = line.split("ERROR: ")[-1].split(" on ")[0]
            why = why.split("runtime error: ")[-1]
            break
    return why, under[-1].replace(" ", "-") if under else "none", tried, took


def too_few(ran, tried):
    """Whether the programs of a run were under too few ceilings, said. Asked
    only where none is wrong: one that ends the process is under few ceilings
    for that, and this line beside it would deny it. The line has the form that
    `tools/fuzz_target.sh` shows in public, since it tells of no program and no
    seed."""
    if ran == 0 or tried >= ran * LEAST:
        return False
    print("tools/starved.py:%d: expectation failed: %.1f ceilings a program, "
          "and %d are the least; no program is wrong, and a build that got slow "
          "is what takes them" %
          (sys._getframe().f_lineno, tried / ran, LEAST))
    return True


def fuzzed(asked_for, given):
    """Runs programs from `-seed` on until `-max_total_time` is over, and ends
    at once where enough are wrong, so that the job has time to seal them."""
    starved = os.path.abspath(given[0])
    seed = int(asked_for["-seed"])
    until = time.monotonic() + int(asked_for["-max_total_time"])
    jobs = int(os.environ.get("JOBS", "4"))
    ran = wrong = slow = ceilings = 0
    longest = 0.0

    def tried(which):
        if time.monotonic() >= until:
            return which, None
        return which, one(starved, which, scratch)

    with tempfile.TemporaryDirectory() as scratch:
        with ThreadPoolExecutor(jobs) as pool:
            while time.monotonic() < until and wrong < 10:
                first = seed + ran
                for which, came in list(pool.map(
                        tried, range(first, first + jobs * 8))):
                    if came is None:
                        continue
                    ran += 1
                    # One that was late, once more with nothing beside it: a
                    # busy machine is not the compiler's. Not where the run is
                    # over, which has to leave the job time to seal.
                    if (came[0] == LATE and wrong < 10 and
                            time.monotonic() < until):
                        came = one(starved, which, scratch)
                        slow += not came[0]
                    why, under, tried_under, took = came
                    ceilings += tried_under
                    longest = max(longest, took)
                    if not why:
                        continue
                    wrong += 1
                    # Without the ceiling, which says where to look.
                    print("program %d: %s" % (which, why))
                    path = "%swrong-%d-%s.kest" % (
                        asked_for["-artifact_prefix"], which, under)
                    with open(path, "w", encoding="utf-8",
                              newline="\n") as file:
                        file.write(drawn(which)[0])
    print("%d programs under %d ceilings, %d are wrong, %d were late and then "
          "in time by themselves; the longest build took %.1f seconds" %
          (ran, ceilings, wrong, slow, longest))
    return 1 if wrong or too_few(ran, ceilings) else 0


def main():
    if sys.argv[1].startswith("-seed="):
        flags = [arg for arg in sys.argv[1:] if arg.startswith("-")]
        return fuzzed(dict(flag.split("=", 1) for flag in flags),
                      [arg for arg in sys.argv[1:] if arg not in flags])
    starved = os.path.abspath(sys.argv[1])
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 100
    first = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    wrong = ceilings = 0
    longest = 0.0
    with tempfile.TemporaryDirectory() as scratch:
        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            seeds = range(first, first + count)
            for seed, came in zip(seeds, list(pool.map(
                    lambda which: one(starved, which, scratch), seeds))):
                if came[0] == LATE and wrong < 10:
                    came = one(starved, seed, scratch)
                    print("starved: program %d was late, and is built again" %
                          seed)
                why, under, tried, took = came
                ceilings += tried
                longest = max(longest, took)
                if why:
                    wrong += 1
                    print("starved: program %d: %s, under %s" %
                          (seed, why, under))
    print("%d programs from %d, built under %d ceilings: %d are wrong; the "
          "longest build took %.1f seconds" %
          (count, first, ceilings, wrong, longest))
    return 1 if wrong or count < 1 or too_few(count, ceilings) else 0


if __name__ == "__main__":
    sys.exit(main())
