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
                # One of the tree may need a host of its own, and a random one
                # may be refused.
                elif got.ended == 1 and name not in OWN and (
                        "does not end by itself" in got.said or
                        "does not start" in got.said):
                    left.append(name)
                else:
                    wrong.append("%s %s: %s" % (name, key, got.said[:600]))
        wrong += ["%s: %s" % one for one in Judge.ended_badly()]
    for one in wrong:
        print("halted: " + one)
    print("%d programs, each stopped at up to 400 places twice over, of %d "
          "steps together, and %d left out: %d wrong" %
          (len(programs) - len(set(left)), steps, len(set(left)), len(wrong)))
    return 1 if wrong or len(set(left)) > len(programs) // 2 else 0


if __name__ == "__main__":
    sys.exit(main())
