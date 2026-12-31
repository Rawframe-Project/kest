#!/usr/bin/env python3
"""Programs that are nearly right, for the build that checks itself.

    python3 tools/nearly.py PROGRAM [COUNT [FIRST]]
    python3 tools/nearly.py --write DIRECTORY FIRST COUNT
    tools/fuzz_target.sh tools/nearly.py PROGRAM -max_total_time=SECONDS

Each is a file of `examples`, `test/regress` or `test/refused` with one to
three things wrong with it: two declarations of one name, a declaration of
another kind or out of another file, a word or a type in another's place, a
piece gone or there twice. Nearly all are refused, and what is held is that
the compiler gets to the end of it: a mistake leaves something behind that the
rest of the build goes on with. What is said of one is not looked at.

PROGRAM is `tools/judge.c` in that build.
"""

import glob
import os
import random
import re
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor

from judge import Judge

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Longer files take longer and hold no more kinds of things.
LONGEST_FILE = 9000
# The seconds one program may take.
LONGEST = 20

PIECE = re.compile(r'"(?:[^"\\\n]|\\.)*"|//[^\n]*|\w+|\s+|[^\w\s]')
BEFORE = r"(?:pub |extern )*"
STARTS = re.compile(BEFORE + r"(?:struct|enum|flags|const|fn|import|module)\b")
NAMED = re.compile(
    r"^(" + BEFORE + r")(struct|enum|flags|const|fn) (\w+)", re.M)
KINDS = "struct enum flags const fn".split()
TYPES = "i8 i16 i32 i64 u8 u16 u32 u64 f32 f64 bool text void".split()
WORDS = KINDS + TYPES + "extern import module own ref scratch match".split()


def files():
    """The text of every file a program is made out of, in one order."""
    texts = []
    for where in ("examples", "test/regress", "test/refused"):
        for path in sorted(glob.glob(os.path.join(ROOT, where, "*.kest"))):
            with open(path, encoding="utf-8", errors="replace") as file:
                text = file.read()
            if len(text) < LONGEST_FILE:
                texts.append(text)
    return texts


def declarations(text):
    parts, part = [], []
    for line in text.splitlines(True):
        if STARTS.match(line) and part and not part[-1].startswith("//"):
            parts.append("".join(part))
            part = []
        part.append(line)
    return parts + ["".join(part)]


def spoiled(some, text, texts):
    """`text` with one thing wrong with it."""
    parts = declarations(text)
    named = [at for at, part in enumerate(parts) if NAMED.search(part)]
    names = [NAMED.search(parts[at])[3] for at in named]
    pieces = PIECE.findall(text)
    words = [at for at, piece in enumerate(pieces)
             if re.match(r"[A-Za-z_]", piece)]
    what = some.randrange(12)
    if what < 5 and named:
        at = some.choice(named)
        before, kind, name = NAMED.search(parts[at]).groups()
        if what == 0:
            kind = some.choice(KINDS)
        elif what == 1:
            name = some.choice(names + TYPES)
        part = NAMED.sub(before + kind + " " + name, parts[at], count=1)
        if what == 2:
            # What it takes, put on or taken off.
            part = re.sub(r"<[^<>\n]{1,20}>", some.choice(
                ("", "<i32>", "<T>", "<T, T>")), part, count=1) \
                if "<" in part and some.random() < 0.7 else \
                part.replace(name, name + some.choice(("<T>", "<T, U>")), 1)
        elif what == 3:
            others = [one for one in declarations(some.choice(texts))
                      if NAMED.search(one)]
            part = some.choice(others) if others else part
        elif what == 4:
            kind = some.choice(KINDS)
            part = NAMED.sub(before + kind + " " + name, part, count=1)
        if what < 3:
            parts[at] = part
        else:
            parts.insert(some.randrange(1, len(parts) + 1), part)
        return "".join(parts)
    if what == 5 and len(parts) > 2:
        del parts[some.randrange(1, len(parts))]
        return "".join(parts)
    if what == 6 and names:
        return re.sub(r"\b%s\b" % some.choice(names),
                      some.choice(names + TYPES), text,
                      count=some.choice((0, 1)))
    if not words:
        return text
    at = some.choice(words)
    if what == 7:
        pieces[at] = some.choice(WORDS + names)
    elif what == 8:
        del pieces[some.randrange(len(pieces))]
    elif what == 9:
        pieces.insert(at, some.choice(pieces))
    else:
        pieces[at] = pieces[some.choice(words)]
    return "".join(pieces)


def program(seed, texts):
    some = random.Random(seed)
    text = some.choice(texts)
    for _ in range(some.choice((1, 1, 2, 3))):
        text = spoiled(some, text, texts)
    return text


# The start that a thread asks.
MINE = threading.local()


def fault(judged, scratch, seed, texts):
    """What the build stopped at, in a few words, or nothing."""
    if not hasattr(MINE, "judge"):
        MINE.judge = Judge(judged, scratch, LONGEST)
    try:
        done = MINE.judge.ask("program %d" % seed, program(seed, texts),
                              "small")
    except subprocess.TimeoutExpired:
        return "does not end"
    if done.ended is not None:
        return None
    for line in done.said.split("\n"):
        if "ERROR: " in line or "runtime error" in line or \
                "Assertion" in line:
            return line.split("ERROR: ")[-1].split(" on address")[0]
    return "stopped the build"


def fuzzed(asked_for, given):
    """Tries programs from `-seed` on until `-max_total_time` is over, or
    until enough of them are wrong."""
    seed = int(asked_for["-seed"])
    until = time.monotonic() + int(asked_for["-max_total_time"])
    jobs = int(os.environ.get("JOBS", "4"))
    judged, texts = os.path.abspath(given[0]), files()
    ran, wrong = 0, set()

    def wrote_down(which, said):
        # On one line, which begins with this word: see `tools/blocks.py`.
        print("program %d: %s" % (which, " ".join(said.split())))
        wrong.add(which)
        path = "%swrong-%d.kest" % (asked_for["-artifact_prefix"], which)
        with open(path, "w", encoding="utf-8", newline="\n") as file:
            file.write(program(which, texts))

    with tempfile.TemporaryDirectory() as scratch:
        with ThreadPoolExecutor(jobs) as pool:
            while time.monotonic() < until and len(wrong) < 10:
                some = range(seed + ran, seed + ran + jobs * 32)
                for which, said in zip(some, pool.map(
                        lambda s: fault(judged, scratch, s, texts), some)):
                    ran += 1
                    if said is not None:
                        wrote_down(which, said)
        for name, said in Judge.ended_badly():
            wrote_down(int(re.search(r"\d+", name)[0]), said)
    print("%d programs, %d are wrong" % (ran, len(wrong)))
    return 1 if wrong else 0


def main():
    if sys.argv[1].startswith("-seed="):
        flags = [arg for arg in sys.argv[1:] if arg.startswith("-")]
        return fuzzed(dict(flag.split("=", 1) for flag in flags),
                      [arg for arg in sys.argv[1:] if arg not in flags])
    texts = files()
    if sys.argv[1] == "--write":
        os.makedirs(sys.argv[2], exist_ok=True)
        first = int(sys.argv[3])
        for seed in range(first, first + int(sys.argv[4])):
            path = os.path.join(sys.argv[2], "nearly-%d.kest" % seed)
            with open(path, "w", encoding="utf-8", newline="\n") as file:
                file.write(program(seed, texts))
        return 0
    judged = os.path.abspath(sys.argv[1])
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 3000
    first = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    wrong = 0
    with tempfile.TemporaryDirectory() as scratch:
        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            seeds = range(first, first + count)
            for seed, said in zip(seeds, pool.map(
                    lambda s: fault(judged, scratch, s, texts), seeds)):
                if said is not None:
                    wrong += 1
                    print("nearly: program %d: %s" % (seed, said))
        for name, said in Judge.ended_badly():
            wrong += 1
            print("nearly: %s: the build ended badly after it: %s" %
                  (name, said.strip()[:2000]))
    print("%d programs from %d, nearly right: the compiler got to the end of "
          "%d, %d are wrong" % (count, first, count - wrong, wrong))
    return 1 if wrong or not count else 0


if __name__ == "__main__":
    sys.exit(main())
