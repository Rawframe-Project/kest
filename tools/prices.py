#!/usr/bin/env python3
"""What a step of a budget buys, in instructions of the processor.

    python3 tools/prices.py KEST

A host gives a program so many steps, and has to know how long that can take.
So a step is worth about as much wherever it is paid: each instruction has a
weight in its row of `src/value.c`, a way through straight code pays for what
stands on it, and what follows a length or a number is charged as it is done
(`tools/weighs.py`). Here is a program for each kind of line that costs more
than it looks, three hundred of it in a loop that never ends. Each runs under a
smaller budget and a larger one, `valgrind` counts both, and the difference is
what the steps between them bought, which may be `MOST` at the most.

And each again in the least room it runs in, as a host gives one to a program
nobody vouches for. There the heap is full, and a walk of it follows a few
things made: it is charged for what it reads, which is what the heap holds and
what stands on the stack.

Every instruction there is has to stand in one of these programs, or in `SAME`
with what it does the same as. So one that is added is looked at: it gets a
line here, and a weight that line holds.
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# What the page for hosts promises, for a build of GCC 14 for x86-64.
MOST = 1300
LINES = 300
BUDGETS = 4000, 12000

HEAD = """module prices

import std.math

flags Bits: u8 {
    one
    two
    three
}

enum Shape {
    Dot
    Box(i32, i32)
}

enum Maybe {
    empty
    pair(i64, i64)
    some([i32])
}

struct Few {
    a: i64
    b: i64
    c: bool
}

struct Pair {
    a: i32
    b: i32
}

struct Held {
    a: text
    b: text
}

struct Grid {
    at: [i32; 4]
}

struct Bytes {
    row: [u8; 63]
}

struct Seven {
    row: [i64; 7]
}

enum Plain {
    one
    two
}

NESTED
struct Wide {
    row: [f64; 64]
}

fn grown(n: i32) -> text {
    let t = "ab"
    for i in 0..n {
        t = "{t}x"
    }
    return t
}

fn same(n: i32) -> i32 {
    return n
}

fn chosen(n: i32) -> i32 {
    if n > 1 {
        return n + 1
    }
    return same(n) + same(n)
}

fn forever(n: i32) -> i32 {
    let x: i64 = 3
    let y: i64 = 7
    let w: u64 = 18000000000000000000
    let far: f64 = 1.7e308
    let near: f64 = 3.1e-308
    let f: f64 = 1.5
    let g: f64 = 361.25
    let e: f32 = 1.5
    let t = grown(60)
    let u = grown(60)
    let few = Few(x, -900000000000000000, true)
    let held = Held(grown(28), grown(30))
    let other = Held(grown(28), grown(30))
    let p = Wide([FRACTIONS])
    let q = p
    let bits = Bits.one | Bits.three
    let l: [i32] = array(8, 0)
    let big: [i64] = array(8, x)
    let pairs: [Pair] = array(8, Pair(1, 2))
    let b: [u8] = array(60, u8(65))
    let s: store<Pair> = store(64)
    let at = add(s, Pair(1, 2))
    let grid = Grid([1, 2, 3, 4])
    let grids: [Grid] = array(4, grid)
    let bytes = Bytes([BYTES])
    let seven = Seven([x, x, x, x, x, x, x])
    let many: [[i32]] = []
    let deep: [DEEP; 60] = [DEEPS]
    let deeper = deep
    let plain: [Plain; 60] = [PLAINS]
    let text63 = grown(61)
    let other63 = grown(61)
    let call = if n > 5 -> chosen else -> same
    let shape = Shape.Box(1, 2)
    while n >= 0 {
%s
        n = n & 1
    }
    return 0
}

fn main() -> i32 {
    return forever(0)
}
"""

KINDS = {
    "sums": "x = (x * 3 + y) & 65535",
    "sums of i32": "n = (n * 3 + 7) % 1000",
    "a quotient": "x = ((x & 7) * 461168601842738 + 9) / y",
    "a remainder": "x = (x + 461168601842738) % y",
    "unsigned": "w = (w / 3) * 2 + w % 5",
    "bits": "x = ((x << 3) ^ (x >> 1) | 5) & ~y & 4095",
    "comparing": "if x < y {\n            n += 1\n        }",
    "comparing with a number": "if n == 77 {\n            n += 1\n        }",
    "floats": "f = f * 0.5 + g / 3.0 - 1.0",
    "floats, f32": "e = e * 0.5 + e / 3.0 - 1.0",
    "comparing floats": "if f < g {\n            f += 1.0\n        }",
    "orders": ("if x <= y || x > y && x != 9 {\n            n -= 1\n        }\n"
               "        if w > 5 || n <= 3 || n != 2 {\n            n += 1\n"
               "        }"),
    "orders kept": ("let _ = [x <= y, x > y, x != y, w > 5, f <= g, f > g,\n"
                    "            f >= g, n <= 3, t != u, t <= u, t > u, t >= u]"),
    "orders of floats": ("if f <= g || f > g || f >= g {\n            f -= 1.0\n"
                         "        }"),
    "floats in place": ("e += 1.5\n        e -= e * 0.5\n        e += e * e\n"
                        "        f -= f * g\n        e = -e"),
    "a root": "f = math.sqrt(f * f)",
    "a floor": "f = math.floor(f) + 1.5",
    "a sine": "f = math.sin(f + 1.0e3)",
    "a sine from far away": "f = math.sin(f + 1.0e10) + math.cos(far)",
    "a remainder of near floats": "g = 361.5 % 360.0",
    "a remainder of far floats": "g = far % near",
    "a remainder of f32": "e = (e + 1.0e30) % 1.5e-30",
    "conversions": "n = i32(f64(n) * 0.5) + i32(u8(n & 255))",
    "a number as text": 'n += len("{x}")',
    "an unsigned number as text": 'n += len("{w}")',
    "a fraction as text": 'n += len("{near}")',
    "an f32 as text": 'n += len("{e}")',
    "a truth as text": 'n += len("{n == 0}")',
    "flags as text": 'n += len("{bits}")',
    "a struct as text": 'n += len("{few}")',
    "a wide value as text": 'n += len("{p}")',
    "two short texts joined": 'n += len("{t}{n}")',
    "many short texts joined": 'n += len("{t}{u}{t}{u}{t}{u}")',
    "a text from bytes": "n += len(text(b))",
    "a short text asked for": "if t == u {\n            n += 1\n        }",
    "short texts in order": "if t < u {\n            n += 1\n        }",
    "a short find": ('if let found = find(t, "xxxxxxxb") {\n'
                     '            n += found\n        }'),
    "a find that is not there": ('if let found = find(t, "z") {\n'
                                 '            n += found\n        }'),
    "a short match": 'if matches(t, 2, "xxxxxxxx") {\n            n += 1\n        }',
    "a piece of a text": "n += len(slice(t, 1, 9)) + i32(t[3])",
    "the hash of a text": "n += i32(hash(t) & 1)",
    "the hash of a value": "n += i32(hash(held) & 1)",
    "the hash of a wide value": "n += i32(hash(p) & 1)",
    "the hash of a number": "n += i32(hash(x) & 1) + i32(hash(f) & 1)",
    "two values": "if held == other {\n            n += 1\n        }",
    "two wide values": "if p == q {\n            n += 1\n        }",
    "a wide value moved": "q = p\n        p = q",
    "a small array": "n += len(array(15, n))",
    "an array written out": "n += len([n, n, n, n])",
    "an array that grows": ("if n >= 0 {\n            let made: [i32] = []\n"
                            "            push(made, n)\n"
                            "            n += len(made)\n        }"),
    "a push and a pop": ("push(big, x)\n        if let last = pop(big) {\n"
                         "            x += last & 1\n        }"),
    "a push where there is room": ("clear(b)\n        if fit(b, u8(1)) {\n"
                                   "            n += 1\n        }"),
    "one taken out": "push(l, n)\n        n += remove(l, 0)",
    "room": "room(l, 20)\n        n += len(l)",
    "a run of numbers in a value": ("grid.at[n & 3] = grid.at[(n + 1) & 3]\n"
                                    "        n += grid.at[1]"),
    "a run in an element": ("grids[n & 3].at[n & 3] = grids[1].at[2]\n"
                            "        n += grids[2].at[n & 1]"),
    "elements asked": ("if l[n & 7] > 3 || l[n & 3] <= 2 {\n            n += 1\n"
                       "        }\n        if l[n & 1] == 7 || l[n & 1] != 1 {\n"
                       "            n += 1\n        }"),
    "an element taken": "let _ = pairs[n & 7]\n        pairs[n & 7] = pairs[1]",
    "a struct written": "pairs[n & 7] = Pair(n, n + 1)",
    "bytes of a text put in": "clear(b)\n        push(b, t)",
    "bytes of a text fitted": ("clear(b)\n        if fit(b, t) {\n"
                               "            n += 1\n        }"),
    "a walk over a text": "for one in t {\n            n += i32(one) & 1\n        }",
    "a walk of numbers": ("for one in 0..w & 3 {\n            n += 1\n        }"),
    "two values that differ": "if held != other {\n            n += 1\n        }",
    "an element": "l[n & 7] = l[(n + 1) & 7]",
    "an element of a struct": "pairs[n & 7].a += pairs[1].b",
    "a store made": ("if n >= 0 {\n            let made: store<i32> = store(3)\n"
                     "            n += len(made)\n        }"),
    "one added to a store": ("if n >= 0 {\n            let one = add(s, Pair(n, n))\n"
                             "            let _ = remove(s, one)\n        }"),
    "one looked up": "if let one = get(s, at) {\n            n += one.a\n        }",
    "one set": "if set(s, at, Pair(n, 2)) {\n            n += 1\n        }",
    "a walk over one": "for one in s {\n            n += 1\n        }",
    "scratch": "scratch {\n            n += 1\n        }",
    "two values of a type that nests": ("if deep == deeper {\n"
                                        "            n += 1\n        }"),
    "the hash of a type that nests": "n += i32(hash(deep) & 1)",
    "a type that nests as text": 'n += len("{deep}")',
    "plain cases as text": 'n += len("{plain}")',
    "a match of 63 bytes": ("if matches(text63, 0, other63) {\n"
                            "            n += 1\n        }"),
    "an array of many bytes": "n += len(array(1000, bytes))",
    "an array of many single bytes": "n += len(array(1000, u8(1)))",
    "an array of many wide ones": "n += len(array(1000, seven))",
    "a store with room": ("if n >= 0 {\n            let made: store<i32> = store(900)\n"
                          "            n += len(made)\n        }"),
    "a call": "n = chosen(n) & 3",
    "a call through a value": "n = call(n) & 3",
    "a case": ("n += match shape {\n            Dot -> 0\n"
               "            Box(wide, high) -> wide * high\n        }"),
}

# What does the same as one that stands in a program above.
SAME = """
ge.i lt.f field index.ll.t index.lll index.lll.s in.run text.rest load.elem.run index.to
elem.from rotate i2f32 jump.false.ne.i jump.false.le.ll
index.to.ll.w elem.from.ll.w index.to.ll elem.from.ll mod.i.k bits.f32
jump.false.le.e jump.false.gt.e jump.false.eq.e call.host broken stop const.at
add.mul.f.self false neg.i shr.u wrap sub.i.narrow u2f to.f32
neg.f lt.i le.u ge.u eq.f ne.f not jump.false.eq.i jump.false.le.f jump.false.gt.f jump.false.eq.f
jump.false.ne.f jump.false.lt.k jump.false.le.k jump.false.ge.c jump.false.eq.c
jump.false.le.f.k jump.false.gt.f.k jump.false.eq.f.k jump.false.ne.f.k
jump.true.lt.f.k add.f.ll sub.f.ll div.i.k sub.i.narrow.c float.bits
""".split()

# A body without a loop is as long as somebody wrote it, and a call of it is
# one step beside what its way pays.
LONG = "a long body called"
LONG_LINES = 4000
LONG_BODY = """module prices

fn long(n: i32) -> i32 {
%s
    return n
}

fn main() -> i32 {
    let n = 1
    while n > 0 {
        n = long(n) & 1 | 1
    }
    return 0
}
"""

# Frames that wait for each other, seen on the way down alone: a run that is
# ended there never comes to pay what one puts off.
DOWN = "calls one inside another, on the way down"
DOWN_BODY = """module prices

fn forever(n: i32) -> i32 {
%s
    if n > 0 {
        return forever(n - 1) + 1
    }
    return 0
}

fn main() -> i32 {
    return forever(190) & 0
}
"""
# And what is made while many handles are alive, which the collector follows
# each time as many bytes were made as are held.
HELD = {"small arrays beside many handles": "n += len(array(15, n))",
        "texts beside many handles": 'n += len("{t}{n}")',
        "wide elements beside many handles": "n += len(array(1000, seven))",
        "small arrays beside one of many handles": "n += len(array(15, n))",
        "small arrays beside one of many numbers": "n += len(array(15, n))",
        "pushes beside one of many handles": "push(wides, p)\n"
        "        if len(wides) > 1000 {\n            wides = []\n        }",
        "small arrays over a deep stack": "n += len(array(15, n))",
        "pushes of texts beside one of many handles": "push(piled, long)\n"
        "        if len(piled) > 100000 {\n            piled = []\n        }"}
# A walk of the heap costs the most for its bytes where they are all handles,
# and next to that where they are all numbers that could be some.
DENSE = """    let single = [1]
    let crowd: [[i32]] = array(400000, single)
    let wides: [Wide] = []
    let piled: [u8] = []
    let long = grown(900)
"""
# The locals of a hundred calls on the stack, many of them handles.
DEEP = """    if n < 100 {
        return forever(n + 1) + 1
    }
"""
MANY = """    for i in 0..60000 {
        push(many, [i])
    }
"""
BUDGET_OF = {DOWN: (10, 130),
             **{name: (400000, 900000) for name in HELD}}


def source(name):
    """The program for a kind of line."""
    if name == DOWN:
        return DOWN_BODY % "\n".join(
            "    let a%d = n * 3 + 7" % at for at in range(200))
    if name == LONG:
        return LONG_BODY % "\n".join(
            ["    n = (n * 3 + 7) % 1000"] * LONG_LINES)
    line = KINDS.get(name) or HELD[name]
    body = "\n".join("        " + line for _ in range(LINES))
    nested = "struct In0 {\n    a: i64\n}\n" + "".join(
        "\nstruct In%d {\n    a: In%d\n}\n" % (at, at - 1) for at in range(1, 90))
    value = "x"
    for at in range(90):
        value = "In%d(%s)" % (at, value)
    head = HEAD
    for word, what in (("FRACTIONS", ", ".join(["1.5"] * 64)),
                       ("BYTES", ", ".join(["1"] * 63)),
                       ("PLAINS", ", ".join(["Plain.two"] * 60)),
                       ("DEEPS", ", ".join(["nested"] * 60)),
                       ("    let deep:", "    let nested = " + value +
                        "\n    let deep:"),
                       ("[DEEP;", "[In89;"), ("NESTED\n", nested + "\n")):
        head = head.replace(word, what)
    if name in HELD:
        made = (DEEP if "stack" in name
                else DENSE if "beside one of" in name else MANY)
        if "numbers" in name:
            made = made.replace("[[i32]] = array(400000, single)",
                                "[Maybe] = array(200000, Maybe.pair(3, 7))")
        head = head.replace("    while n >= 0 {", made + "    while n >= 0 {")
    return head % body


def run(kest, path, fuel, room, *before):
    """A run with so many steps, and in so much room where it is not None."""
    return subprocess.run(
        [*before, kest, "run", "--fuel", str(fuel),
         *([] if room is None else ["--room", str(room)]), path],
        capture_output=True, text=True, cwd=ROOT, timeout=300,
        env=dict(os.environ, KEST_LIB="lib/"))


def least_room(kest, path, fuel):
    """The least room in which a run comes to the end of its budget."""
    low, high = 1 << 10, 64 << 20
    while high - low > 64:
        middle = (low + high) // 2
        if "K0659" in run(kest, path, fuel, middle).stderr:
            high = middle
        else:
            low = middle
    return high


def counted(kest, path, fuel, room=None):
    """The instructions of a run that ends at a budget, or what was wrong."""
    done = run(kest, path, fuel, room, "valgrind", "--tool=cachegrind",
               "--cache-sim=no", "--cachegrind-out-file=/dev/null")
    if "K0659" not in done.stderr:
        return (re.findall(r"error.*", done.stderr) or [done.stderr])[0][:200]
    return int(re.search(r"I\s+refs:\s+([\d,]+)", done.stderr)[1]
               .replace(",", ""))


def asked(kest, room, name):
    """What a step buys in one program, and the instructions it is made of."""
    path = os.path.join(room, re.sub(r"\W+", "-", name) + ".kest")
    with open(path, "w", encoding="utf-8", newline="\n") as file:
        file.write(source(name))
    budgets = BUDGET_OF.get(name, BUDGETS)
    prices = []
    for tight in (False, True):
        room_for_it = least_room(kest, path, budgets[1]) if tight else None
        took = [counted(kest, path, fuel, room_for_it) for fuel in budgets]
        wrong = [one for one in took if isinstance(one, str)]
        if wrong:
            return wrong[0], 0, set()
        prices.append((took[1] - took[0]) // (budgets[1] - budgets[0]))
    listed = subprocess.run([kest, "emit", path], capture_output=True,
                            text=True, cwd=ROOT,
                            env=dict(os.environ, KEST_LIB="lib/")).stdout
    # Of the body that goes round, and not of the library beside it.
    body = re.search(r"^fn prices\.(?:forever|long)#.*?(?=^fn |\Z)", listed,
                     re.M | re.S)[0]
    return (*prices, set(re.findall(r"^\s+\d+\s+([a-z0-9.]+)", body, re.M)))


def main():
    kest = os.path.abspath(sys.argv[1])
    if shutil.which("valgrind") is None:
        print("prices: valgrind is not here, and it counts the instructions")
        return 1 if os.environ.get("CI") else 77
    with open(os.path.join(ROOT, "src", "value.c"), encoding="utf-8") as file:
        table = file.read().split("INSTRUCTIONS[]", 1)[1]
    names = re.findall(r'^\s+\{"([a-z0-9.]+)",', table, re.M)
    wrong = []
    seen = set()
    dearest = 0, ""
    with tempfile.TemporaryDirectory() as room:
        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            kinds = [*KINDS, *HELD, LONG, DOWN]
            for name, (price, tight, runs) in zip(kinds, pool.map(
                    lambda name: asked(kest, room, name), kinds)):
                # What fills the heap first runs once, and has no price here.
                seen |= set() if name in HELD else runs
                if isinstance(price, str):
                    wrong.append("`%s`: %s" % (name, price))
                    continue
                if "-v" in sys.argv:
                    print("%6d %6d  %s" % (price, tight, name))
                for one, where in ((price, name), (tight, name + ", in the "
                                                   "least room")):
                    dearest = max(dearest, (one, where))
                    if one > MOST:
                        wrong.append("%s: a step buys %d instructions, of %d" %
                                     (where, one, MOST))
    unseen = [name for name in names if name not in seen and name not in SAME]
    if unseen:
        wrong.append("in no program here: " + " ".join(unseen))
    wrong += ["`%s` is in a program here and said to be the same as one" % name
              for name in SAME if name in seen]
    wrong += ["`%s` is no instruction" % name for name in SAME
              if name not in names]
    for one in wrong:
        print("prices: " + one)
    print("%d kinds of line, %d instructions: a step buys at most %d, for %s; "
          "%d wrong" % (len(kinds), len(names), *dearest, len(wrong)))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
