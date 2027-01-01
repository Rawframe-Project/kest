#!/usr/bin/env python3
"""A program that runs out of steps leaves a machine that is whole.

    python3 tools/halted.py JUDGE [COUNT [FIRST]]

A budget may end a run at a jump back, at a call, in the middle of straight code
or behind an instruction that did a lot. JUDGE is `tools/judge.c` in the build
that checks itself. It runs each program to its end and then again with one
step, with two and so on, up to 400 places over the whole of the run. Each time
the run has to stop, say why, and have printed no more than how the whole
begins. What it made is given back by the next collection, and the same machine
then runs the whole program to the same answer in as many steps as before. And
all of it again with a collection at every allocation, so that what a stopped
run left behind and something still reads is found.

And where a budget ends a run may follow from the program alone. So programs
with heaps of every kind, over ceilings that they live at, are asked for the
places they end at on three heaps: as the system gives it, and with every block
and every other one taken from elsewhere (`KEST_SCATTER`). All have to say the
same.

And what a host reads of a budget after a run is what the run took, however it
ended. So programs that end in every way there is are run with more than enough,
then with exactly as many steps as they say they took, which has to end them the
same way and leave nothing, and then with one less, which has to end them for
their budget.

The programs are those below, where a stop can fall between the parts of a value
that is being made, the first COUNT that `tools/blocks.py` writes from FIRST on,
with their blocks of working memory and without, and those of `test/regress`.
"""

import glob
import os
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

from blocks import Program
from judge import Judge

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

OWN = {
    "straight code that makes things": """module halted

import std.io

struct Held {
    name: text
    parts: [text]
}

fn main() -> i32 {
    let n = 1
    let said = "a"
    let all: [Held] = []
LINES
    io.print("{len(all)} {said}")
    return n - n
}
""".replace("LINES", "\n".join("""    said = "{said}{n}"
    all = [Held("{n} and {n + 1}", ["{n}", said, "{said}{n}"]), Held(said, [])]
    n = (n * 3 + len(all[0].parts)) % 101""" for _ in range(20))),
    "blocks, stores and values made in calls": """module halted

import std.io

struct Node {
    name: text
    at: i32
}

fn named(n: i32) -> Node {
    return Node("node {n}", n)
}

fn joined(a: text, b: [text], c: text) -> text {
    return "{a}{len(b)}{c}"
}

fn main() -> i32 {
    let s: store<Node> = store()
    let said = ""
    let long = 0
    for i in 0..6 {
        let one = add(s, named(i))
        scratch {
            let part = joined("{i}", ["{i}", "{i + 1}"], "{named(i).name}")
            long += len(part)
        }
        if i % 2 == 0 && remove(s, one) {
            said = "{said}."
        }
    }
    let count = 0
    for one in s {
        if let node = get(s, one) {
            count += node.at
        }
    }
    io.print("{said} {count} {long}")
    return 0
}
""",
    "a call through a value inside a call": """module halted

import std.io

fn twice(f: fn(text) -> text, t: text) -> text {
    return f("{f(t)}-")
}

fn longer(t: text) -> text {
    let parts = [t, "{len(t)}", t]
    return "{parts[0]}{parts[1]}"
}

fn deep(n: i32, t: text) -> text {
    if n == 0 {
        return twice(longer, t)
    }
    return "{deep(n - 1, longer(t))}{n}"
}

fn main() -> i32 {
    io.print(deep(5, "x"))
    return 0
}
""",
}

# A body so long that a payment falls at every place a `match` has: the lines
# between two of them grow by one from each to the next.
OWN["a match everywhere"] = """module halted

enum Said {
    number(i32)
    word(text)
    nothing
}

fn main() -> i32 {
    let n = 1
MATCHES
    return if n > 0 -> 0 else -> 1
}
""".replace("MATCHES", "\n".join("""%s
    match %s {
        number(m) {
            n += m
        }
        word(t) {
            n += len(t)
        }
        nothing {
            n += 1
        }
    }""" % ("\n".join(["    n = (n * 3 + 1) % 97"] * (at % 23)),
            ("Said.number(n)", 'Said.word("ab")', "Said.nothing")[at % 3])
    for at in range(160)))

# Lines that nothing reaches, and a loop with calls that weighs a lot after them.
OWN["lines after a return"] = """module halted

import std.io

fn heavy(n: i32) -> i32 {
LINES
    return n % 1000
}

fn work(n: i32) -> i32 {
    if n > 50 {
        return n
DEAD
    }
    let sum = 0
    for i in 0..4 {
LINES
        sum += heavy(n) + i
LINES
        sum += heavy(sum)
    }
    return sum
}

fn main() -> i32 {
    io.print("{work(7)} {work(60)}")
    return 0
}
""".replace("DEAD", "\n".join(["        n = (n * 3 + 1) % 97"] * 300)).replace(
    "LINES", "\n".join(["    n = (n * 3 + 1) % 97"] * 30))

# Heaps that hold what a walk reads and that only the place of the heap can tell
# from what is in it: texts of the source, arrays with nothing in them, numbers
# as big as an address, and handles, over an array and on the stack.
HEAP = """module halted

enum Maybe {
    empty
    pair(i64, i64)
    some([i32])
}

fn down(n: i32, held: [i32], big: i64) -> i32 {
    let a = held
    let b = big
    let c = held
    if n > 0 {
        return down(n - 1, held, big + 4096) + len(a) + len(c) + i32(b % 2)
    }
    let sum = 0
    for i in 0..12000 {
        sum += len(array(1 + i % 15, i))
    }
    return sum
}

fn main() -> i32 {
    let one = [1]
    let bare: [i32] = []
    let big: i64 = BIG
    let crowd: [WHAT
    return down(40, one, big) * 0 + len(crowd) * 0
}
"""
HEAPS = {
    "a heap of " + name: HEAP.replace("WHAT", what).replace("BIG", big)
    for name, what, big in (
        ("texts", 'text] = array(20000, "a")', "7"),
        ("empty arrays", "[i32]] = array(20000, bare)", "7"),
        ("handles", "[i32]] = array(20000, one)", "7"),
        ("numbers", "Maybe] = array(10000, Maybe.pair(big, big + 99999))",
         "139637976727552"),
        ("lower numbers", "Maybe] = array(10000, Maybe.pair(big, big + 99999))",
         "106652627894272"),
        ("little", "i32] = array(10, 1)", "106652627894272"))}


# Every way for a run to end: the code it ends with, and the lines that do it.
ENDS = {
    "with its answer": ("", ""),
    "a number divided by nought": ("K0601", "    n = 7 / (n - n)"),
    "an index outside an array": ("K0604", "    n = [1, 2][n + 200]"),
    "a contract": ("K0670", "    n = small(n + 200)"),
    "calls too deep": ("K0602", "    n = deep(n)"),
    "a full heap": ("K0617", """    let all: [[i32]] = []
    while n >= 0 {
        push(all, array(500, 1))
    }"""),
    "a door that fails": ("K0662", "    Ends.fails()"),
    "a host that cancels": ("K0660", "    Ends.stops()\n    n = work(50)"),
    "a door that calls back in": ("", "    Ends.calls(40)\n    n = work(50)"),
    "a door whose call ends badly": ("K0662", "    Ends.calls(-1)"),
    "a compiled body that calls back in": ("", """    n = through(50, array(4000, 1))
    n = work(50)"""),
    "a compiled body whose call ends badly": ("K0670", "    n = through(200, [1])"),
}
END = """// CODE
module halted

extern fn Ends.fails()

extern fn Ends.stops()

extern fn Ends.calls(n: i32)

fn work(many: i32) -> i32 {
    let sum = 0
    for i in 0..many {
        sum = (sum * 3 + i) % 101
    }
    return sum
}

fn small(n: i32) -> i32
    requires n < 100 {
    return n
}

fn deep(n: i32) -> i32 {
    return deep(n + 1) + 1
}

fn first(all: [i32]) -> i32 {
    return remove(all, 0)
}

fn through(n: i32, all: [i32]) -> i32 {
    return small(work(n)) + first(all)
}

fn inner(n: i32) {
    let all = [work(50), 2]
    all[n % 2] = work(n)
}

fn main() -> i32 {
    let n = work(MANY)
LINES
    return n - n
}
"""


def tells(judge, room, name):
    """What is wrong with the steps that runs which end like that are said to
    have taken: a few, as many as the loop takes at a time and more."""
    code, lines = ENDS[name]
    asked = Judge(judge, room, 120)
    for many in (9, 1000, 5000):
        got = asked.ask(name, END.replace("CODE", code).replace(
            "MANY", str(many)).replace("LINES", lines), "tells")
        if got.ended != 0:
            return ["%s after %d turns: %s" % (name, many, got.said[:600])]
    return []


def places(judge, room, name):
    """What is wrong where a run ends at another place on another heap."""
    said = []
    for switches in ({}, {"KEST_SCATTER": "1"}, {"KEST_SCATTER": "2"}):
        asked = Judge(judge, room, 120, **switches)
        got = asked.ask(name, HEAPS[name], "places")
        if got.ended != 0:
            return ["%s: %s" % (name, got.said[:600])]
        # Each judge has a file of its own.
        said.append(got.said.replace(asked.path, "it").splitlines())
    for lines in said[1:]:
        for was, now in zip(said[0], lines):
            if was != now:
                return ["%s: `%s`, and on another heap `%s`" %
                        (name, was, now)]
    return []


def main():
    judge, count = os.path.abspath(sys.argv[1]), 60
    first = 1
    if len(sys.argv) > 2:
        count = int(sys.argv[2])
    if len(sys.argv) > 3:
        first = int(sys.argv[3])
    programs = dict(OWN)
    seed = first
    while len(programs) < len(OWN) + count:
        # Not those whose host keeps what they hand it from one run to the next.
        made = Program(seed)
        # Most with blocks are refused, so each is asked without them as well.
        if not made.hosted:
            with_blocks, without = made.text()
            programs["program %d" % seed] = with_blocks
            programs["program %d without blocks" % seed] = without
        seed += 1
    for path in sorted(glob.glob(os.path.join(ROOT, "test", "regress",
                                              "*.kest"))):
        with open(path, encoding="utf-8") as file:
            programs[os.path.basename(path)] = file.read()
    asked = [(name, text, switches) for switches in ({}, {"KEST_WALK_EVERY": "1"})
             for name, text in programs.items()]
    # And as it is written without an instruction made of two.
    asked += [(name, text, {"KEST_PLAIN": "1"}) for name, text in OWN.items()]
    wrong, left, steps = [], [], 0
    jobs = int(os.environ.get("JOBS", "4"))
    with tempfile.TemporaryDirectory() as room:
        def some(which):
            # One start for each way of collecting: the switch is read once.
            judges = {}
            said = []
            for name, text, switches in asked[which::jobs]:
                key = "".join(switches)
                if key not in judges:
                    judges[key] = Judge(judge, room, 120, **switches)
                said.append((name, key, judges[key].ask(name, text, "halted")))
            return said

        with ThreadPoolExecutor(jobs) as pool:
            for name, key, got in [one for some_of in pool.map(
                    some, range(jobs)) for one in some_of]:
                if got.ended == 0:
                    steps += int(got.said.split("steps ")[1])
                # One of the tree may need a host of its own or take half a
                # million steps, and a random one may be refused.
                elif got.ended == 1 and name not in OWN and (
                        "does not end by itself" in got.said or
                        "too long to be stopped" in got.said or
                        "does not start" in got.said):
                    left.append(name)
                else:
                    wrong.append("%s %s: %s" % (name, key, got.said[:600]))
            for some_of in pool.map(lambda name: places(judge, room, name),
                                    HEAPS):
                wrong += some_of
            for some_of in pool.map(lambda name: tells(judge, room, name),
                                    ENDS):
                wrong += some_of
        wrong += ["%s: %s" % one for one in Judge.ended_badly()]
    for one in wrong:
        print("halted: " + one)
    print("%d programs, each stopped at up to 400 places twice over, of %d "
          "steps together, and %d left out: %d wrong" %
          (len(programs) - len(set(left)), steps, len(set(left)), len(wrong)))
    return 1 if wrong or len(set(left)) > len(programs) // 2 else 0


if __name__ == "__main__":
    sys.exit(main())
