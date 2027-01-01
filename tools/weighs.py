#!/usr/bin/env python3
"""One instruction may do a lot of work, and a budget pays for it.

    python3 tools/weighs.py KEST JUDGE

A budget counts jumps back and calls. An instruction that goes over a text, an
array or a store does as much as the program asked for, so it is charged for
that beside its step: a unit for sixty-four bytes or elements. Every
instruction there is stands in one of two lists here. `WEIGHS` has a program
for each that goes over something: the program does it some times over a lot,
and has to be stopped by a budget that is a good deal more than its steps and
less than its work, and to end under a large one. `LIGHT` are those whose work
the program cannot ask for. An instruction in neither is one that nobody has
looked at.

And a heap that is full is walked for every small thing a program makes, which
is charged by what the heap holds. JUDGE is `tools/judge.c` in the build that
checks itself, whose way `small` gives a program 8 MiB and 200,000 steps.
"""

import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

from judge import Judge

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

HEAD = """module weighs

struct Held {
    n: i32
    word: text
}

struct Maybe {
    n: i32
    word: text?
}

struct Wide {
    row: [[i64; 8]; 8]
}

fn wide(n: i64) -> Wide {
    let one: [i64; 8] = [n, n, n, n, n, n, n, n]
    return Wide([one, one, one, one, one, one, one, one])
}

struct Broad {
    n: i32
    row: [[u8; 200]; 80]
}

fn broad(n: i32) -> Broad {
    let line: [u8; 200] = [LINE]
    return Broad(n, [ROWS])
}

struct Fractions {
    row: [f64; 200]
}

fn fractions() -> Fractions {
    return Fractions([FRACTIONS])
}

fn grown(times: i32) -> text {
    let one = "0123456789abcdef"
    for i in 0..times {
        one = "{one}{one}"
    }
    return one
}

fn work() -> i32 {
    let n = 0
    // What it costs to make is not what is asked about.
%s
    for i in 0..ROUNDS {
%s
    }
    return n & 1
}

fn main() -> i32 {
    return work()
}
"""

# By instruction: what is made before, and what is done in every round. A text
# is a megabyte and an array a million, so a round is worth 15,000 units at
# least.
TEXT = "    let t = grown(16)"
BYTES = "    let l: [u8] = array(1000000, u8(7))"
WEIGHS = {
    "concat": (TEXT, '        n += len("{t}{t}")'),
    "concat.i": (TEXT, '        n += len("{t}{i}")'),
    "text.value": (TEXT + "\n    let v = Held(1, t)", '        n += len("{v}")'),
    "text.value, of an optional": (TEXT + "\n    let v = Maybe(1, t)",
                                   '        n += len("{v}")'),
    "text.value, of fractions": ("    let v = fractions()",
                                 '        n += len("{v}")'),
    "text.f": ("    let f: f64 = 1.5e-300",
               '        n += len("%s")' % ("{f}" * 80)),
    "text.f32": ("    let f: f32 = 1.5e-30",
                 '        n += len("%s")' % ("{f}" * 400)),
    "text.from": (BYTES, "        n += len(text(l))"),
    "hash.t": (TEXT, "        n += i32(hash(t) & 1)"),
    "hash.value": (TEXT + "\n    let v = Held(1, t)",
                   "        n += i32(hash(v) & 1)"),
    "text.find": (TEXT, '        if let at = find(t, "z") {\n            n += at\n        }'),
    "text.matches": (TEXT + "\n    let u = grown(16)",
                     "        if matches(t, 0, u) {\n            n += 1\n"
                     "        }"),
    "make.array": ("", "        let l: [i32] = array(1000000, i)\n"
                       "        n += l[7]"),
    "make.array, wide": (
        "    let w = wide(7)",
        "        let l: [Wide] = array(100000, w)\n        n += len(l)"),
    "room": ("", "        let l: [i32] = array()\n"
                 "        room(l, 1000000)\n        n += len(l)"),
    "new.store": ("", "        let s: store<i32> = store(1000000)\n"
                      "        n += len(s)"),
    "push.text": (TEXT, "        let l: [u8] = array()\n        push(l, t)\n"
                        "        n += len(l)"),
    "fit.text": (TEXT + "\n    let l: [u8] = array()\n    room(l, 1100000)",
                 "        clear(l)\n        if fit(l, t) {\n"
                 "            n += 1\n        }"),
    "take": ("    let l: [i32] = array(1000000, 1)", "        n += remove(l, 0)"),
}
# These have to be made with a million steps first, and a round of the walk is
# worth 2,000 units.
ROWS = """    let s: store<i32> = store()
    let first = add(s, 1)
    for i in 0..1000000 {
        add(s, i)
    }"""
WEIGHS["add"] = ("    let w = wide(7)", """        let s: store<Wide> = store()
        for k in 0..5000 {
            add(s, w)
        }
        n += len(s)""")
WEIGHS["seek.from"] = (ROWS + """
    let last = add(s, 1)
    for r in s {
        if r != last && remove(s, r) {
            n += 1
        }
    }""", """        for r in s {
            n += 1
        }""")
WEIGHS["seek.next"] = (ROWS + """
    for r in s {
        if r != first && remove(s, r) {
            n += 1
        }
    }""", """        for r in s {
            n += 1
        }""")
# A value of 16,000 slots, moved in one of every way there is. The verifier
# asks a `weigh` in front of whatever moves more than 64 (`moves_unpaid`), so
# what is asked here is that a budget hears of it.
BROAD = """    let a = broad(1)
    let b = broad(2)
    let l: [Broad] = array(2, a)
    let s: store<Broad> = store()
    let r = add(s, a)"""
for name, body in {
        "weigh": "b = a\n        b.n = i\n        n += b.n & 1",
        "load.n": "b = a\n        n += b.n & 1",
        "index": "b = l[i % 2]\n        n += b.n & 1",
        "store.elem": "l[i % 2] = b\n        n += 1",
        "get": "if let c = get(s, r) {\n            b = c\n        }\n"
               "        n += b.n & 1",
        "set": "if set(s, r, b) {\n            n += 1\n        }",
        "push": "push(l, b)\n        clear(l)\n        n += 1",
        "return": "b = broad(i)\n        n += b.n & 1"}.items():
    WEIGHS[name + (", broad" if name != "weigh" else "")] = (
        BROAD, "        " + body)
for name, sign in (("eq", "=="), ("ne", "!="), ("lt", "<"), ("le", "<="),
                   ("gt", ">"), ("ge", ">=")):
    WEIGHS[name + ".t"] = (
        TEXT + "\n    let u = grown(16)",
        "        if t %s u {\n            n += 1\n        }" % sign)
    if sign in ("==", "!="):
        WEIGHS[name + ".value"] = (
            TEXT + "\n    let v = Held(1, t)\n    let w = Held(1, grown(16))",
            "        if v %s w {\n            n += 1\n        }" % sign)

# What costs nothing beside its step, though another number there does: nought
# is written without working out a digit.
FREE = ("    let f: f64 = 0.0", '        n += len("%s")' % ("{f}" * 80))

# Whose work does not follow what the program holds: a value of at most 64 slots
# moved, or of more with a `weigh` in front of it, which the verifier asks of
# every body before it runs; a number worked out, a jump, a call.
# `push`, `fit` and `pop.last` move one element, and what a growth copies was
# paid for as it was put in. `unscratch` gives back what a step each made.
# What a host does in `call.host` it charges for itself (`kest_fuel_spend`).
LIGHT = """
const const.run const.at load store load.n store.n load2 load.k field array
push fit index index.ll index.ll.w index.ll.t index.l index.lll index.lll.s
pop.last clear elem.addr elem.at load.slots store.slots in.run offset.addr
load.at len text.len text.at text.in text.slice text.rest text.i text.u text.b
text.flags hash.i hash.f load.elem store.elem store.elem.ll
load.elem.run store.elem.run index.to elem.from add.i.narrow.to
sub.i.narrow.to add.f.to sub.f.to add.f.self sub.f.self add.mul.f.self
sub.mul.f.self add.f32.self sub.f32.self add.mul.f32.self sub.mul.f32.self get
set remove count store.ref true false pop pop.n rotate add.i sub.i mul.i div.i
mod.i div.u mod.u neg.i and.i or.i xor.i not.i shl shr.i shr.u narrow wrap
add.i.narrow sub.i.narrow mul.i.narrow neg.i.narrow i2f u2f f2i to.f32 i2f32
add.f sub.f mul.f div.f mod.f neg.f add.f32 sub.f32 mul.f32 div.f32 mod.f32
neg.f32 sin.f cos.f exact.f lt.i le.i gt.i ge.i lt.u le.u gt.u ge.u lt.f le.f
gt.f ge.f eq.i ne.i eq.f ne.f not jump jump.false jump.true jump.false.lt.i
jump.false.le.i jump.false.gt.i jump.false.ge.i jump.false.eq.i
jump.false.ne.i jump.false.lt.f jump.false.le.f jump.false.gt.f
jump.false.ge.f jump.false.eq.f jump.false.ne.f jump.true.gt.f store.k
add.k.self sub.k.self jump.false.lt.k jump.false.le.k jump.false.gt.k
jump.false.ge.k jump.false.eq.k jump.false.ne.k jump.false.lt.ll
jump.false.le.ll jump.false.lt.c jump.false.le.c jump.false.gt.c
jump.false.ge.c jump.false.eq.c jump.false.ne.c jump.false.lt.f.k
jump.false.le.f.k jump.false.gt.f.k jump.false.ge.f.k jump.false.eq.f.k
jump.false.ne.f.k jump.true.lt.f.k add.f.ll sub.f.ll mul.f.ll move
index.to.ll.w elem.from.ll.w store.elem.ll.w index.to.ll elem.from.ll mod.i.c
mod.i.k div.i.c div.i.k add.i.narrow.c add.i.narrow.k sub.i.narrow.c
sub.i.narrow.k mul.i.narrow.c mul.i.narrow.k float.bits bits.f32
jump.false.le.e jump.false.gt.e jump.false.eq.e jump.false.ne.e loop
next.less.i next.less.u scratch unscratch call call.value call.host return
broken stop
""".split()

HEAD = HEAD.replace("LINE", ", ".join(["1"] * 200)).replace(
    "ROWS", ", ".join(["line"] * 80)).replace(
    "FRACTIONS", ", ".join(["1.5e-300"] * 200))

ROUNDS = 100

# Holds all but a few hundred kilobytes of its heap and goes on making small
# arrays, in fewer steps than it is given.
FULL = """module full

fn main() -> i32 {
    let held: [u8] = array(8000000, u8(1))
    let n = 0
    for i in 0..50000 {
        let made: [i32] = array(16, i)
        n += len(made) & 1
    }
    return n + i32(held[7]) - 1
}
"""


def asked(kest, room, name):
    """What is wrong with how an instruction is charged for, or nothing."""
    before, body = WEIGHS.get(name, FREE)
    path = os.path.join(room, re.sub(r"\W+", "-", name) + ".kest")
    rows = "1000000" in before and "add(" in before
    rounds = 2000 if rows else ROUNDS
    # What is made first, a jump back and a few more steps a round.
    little = (3000000 if rows else 200000) + rounds * 100

    def ended(rounds, fuel):
        with open(path, "w", encoding="utf-8", newline="\n") as file:
            file.write((HEAD % (before, body)).replace("ROUNDS", str(rounds)))
        done = subprocess.run([kest, "run", "--fuel", str(fuel), path],
                              capture_output=True, text=True, cwd=ROOT,
                              env=dict(os.environ, KEST_LIB="lib/"))
        return done.returncode, done.stderr

    said = ended(0, little)
    if "error[" in said[1]:
        return "what it is asked about cannot be made: " + \
            said[1][said[1].index("error["):][:200]
    listed = subprocess.run([kest, "emit", path], capture_output=True,
                            text=True, cwd=ROOT,
                            env=dict(os.environ, KEST_LIB="lib/")).stdout
    if not re.search(r"\s%s(\s|$)" % re.escape(name.split(",")[0]), listed):
        return "no program here runs it"
    if name not in WEIGHS:
        return "nought is charged for" \
            if "K0659" in ended(rounds, little)[1] else None
    if "K0659" not in ended(rounds, little)[1]:
        return "%d rounds of it are not stopped by %d steps" % (rounds, little)
    if "error[" in ended(3, 1000000000)[1]:
        return "three rounds of it do not end"
    return None


def main():
    kest = os.path.abspath(sys.argv[1])
    with open(os.path.join(ROOT, "src", "value.c"), encoding="utf-8") as file:
        table = file.read().split("INSTRUCTIONS[]", 1)[1]
    names = re.findall(r'^\s+\{"([a-z0-9._]+)",', table, re.M)
    known = {name.split(",")[0] for name in WEIGHS}
    wrong = ["`%s` is in neither list" % name for name in names
             if name not in known and name not in LIGHT]
    wrong += ["`%s` is in both lists" % name for name in WEIGHS
              if name in LIGHT]
    wrong += ["`%s` is no instruction" % name for name in [*known, *LIGHT]
              if name not in names]
    with tempfile.TemporaryDirectory() as room:
        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            names_asked = [*WEIGHS, "text.f, of nought"]
            for name, said in zip(names_asked, pool.map(
                    lambda name: asked(kest, room, name), names_asked)):
                if said is not None:
                    wrong.append("`%s`: %s" % (name, said))
        judge = Judge(os.path.abspath(sys.argv[2]), room)
        if "K0659" not in judge.ask("full", FULL, "small").said:
            wrong.append("a full heap is walked for nothing")
        judge.end()
    for one in wrong:
        print("weighs: " + one)
    print("%d instructions, %d that go over what a program holds, each asked "
          "to be charged for it, and a full heap: %d wrong" %
          (len(names), len(known), len(wrong)))
    return 1 if wrong or not names else 0


if __name__ == "__main__":
    sys.exit(main())
