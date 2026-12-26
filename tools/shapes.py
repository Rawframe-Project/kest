#!/usr/bin/env python3
"""Programs that are long in one or two ways, and what compiling them takes.

    shapes.py KEST [N M [SHAPE ...]]

Whoever writes a program chooses how many of anything it has: fields, functions
of one name, imports, letters. A stage that goes over all of them has to count
what it goes over, or a ceiling on work holds nothing. These are run by hand
when a walk is added to the compiler, each under the ceiling a game gives a
script it does not trust, and what is printed is the seconds of each and what a
unit of its work took, the dearest first. Lines of ordinary code take 50 to 250
nanoseconds a unit. The worst of them are in `growth.py`, which CI runs.

A shape is written as its program is, with what repeats marked:

    N|text        this line N times; lines so marked that follow each other
                  repeat together
    <<N:text>>    this text N times, and `<<N, :text>>` with commas between
    #  #+1  #+1%  the number of the repeat, the next one, and the next one
                  where the last is followed by the first
    $n  $last     N, and N less one
    $name  $NAME  a name of N letters
    $same         a name of the number's own that falls into one place of the
                  compiler's tables with all the others

`M` is the other length and a number is itself. `N<60` is N but at most 60, and
`N/8` an eighth of it.
"""

import itertools
import json
import os
import re
import subprocess
import sys
import tempfile

try:
    import resource
except ImportError:
    resource = None

WORK = 2000000
SECONDS = 25
BYTES = 3 << 30

BEGINS = "module shapes\n\n"
MAIN = "\nfn main() -> i32 {\n    return 0\n}\n"
# A generic that asks for two more copies of itself in each, to the most there
# may be, so that what stands in it is gone over thousands of times.
COPIED = """fn boom<T>(x: T) -> i32 {
%s    let o: T? = x
    return boom([x]) + boom(o)
}

fn main() -> i32 {
    return boom(1)
}
"""

FIELDS = """struct S {
N|    f#: i32
}

"""
CASES = """enum E {
N|    c#
}

"""
FUNCTIONS = """N|fn g#() {
N|}
"""
STRUCTS = """N|struct S# {
N|    x: i32
N|}
"""
ONE_NAME = """N|struct S# {
N|    x: i32
N|}
N|fn g(a: S#) {
N|}
"""

SHAPES = {
    "the last field": FIELDS + """fn f(s: S, x: i32) -> i32 {
M|    x += s.f$last
    return x
}
""",
    "a lost field": FIELDS + """fn f(s: S) {
M|    let v# = s.nope
}
""",
    "structs built": FIELDS + """fn f(x: i32) {
M|    g(S(<<N<60, :1>>))
}
fn g(s: S) {
}
""",
    "structs built short": FIELDS + """fn g(s: S) {
}
fn f() {
M|    g(S(1))
}
""",
    "the last case": CASES + """fn g(e: E) {
}
fn f() {
M|    g(E.c$last)
}
""",
    "a lost case": CASES + """fn g(e: E) {
}
fn f() {
M|    g(E.nope)
}
""",
    "a match of all": CASES + """fn f(e: E, x: i32) {
M|    match e {
M|        c0 {
M|            x += 1
M|        }
M|        else {
M|        }
M|    }
}
""",
    "a match of two": CASES.replace("N|", "N<60|") + """fn f(e: E, x: i32) {
M|    match e, e {
M|        c0, c0 {
M|            x += 1
M|        }
M|        else, else {
M|        }
M|    }
}
""",
    "a match with a hole": CASES + """fn f(e: E, x: i32) {
M|    match e {
M|        c0 {
M|            x += 1
M|        }
M|    }
}
""",
    "arms of a match": CASES.replace("N|", "N<250|") + """fn f(e: E, x: i32) {
M/200|    match e {
M/200|N<250|        c# {
M/200|N<250|            x += 1
M/200|N<250|        }
M/200|    }
}
""",
    "functions of one name": ONE_NAME + """fn f(s: S$last) {
M|    g(s)
}
""",
    "functions of one name, none meant": ONE_NAME + """fn f(s: bool) {
M|    g(s)
}
""",
    "functions of one name as a value": ONE_NAME + """fn h(f: fn(S$last)) {
}
fn f() {
M|    h(g)
}
""",
    "methods of one name": ONE_NAME + """fn f(s: S$last) {
M|    s.g()
}
""",
    "functions of one name that take much": """N/4|struct S# {
N/4|    x: i32
N/4|}
N/4|fn g(<<30, :a#: i32>>, z: S#) {
N/4|}
fn f(s: S0, x: i32) {
M/8|    g(<<30, :x>>, s)
}
""",
    "functions of a builtin's name": """N|fn len(a: S#) -> i32 {
N|    return 1
N|}
N|struct S# {
N|    x: i32
N|}
fn f(xs: [i32], x: i32) {
M|    x += len(xs)
}
""",
    "functions that share a place": """N|fn $same() {
N|}
fn f() {
M|    $same()
}
""",
    "copies that share a place": """N|struct $same {
N|    x: i32
N|}
fn g<T>(x: T) {
}
N|fn f#() {
N|    g($same(1))
N|}
""",
    "one function over and over": """N|fn g(a: i32) {
N|}
""",
    "a method": """N|fn g#(a: i32) {
N|}
struct T {
    x: i32
}
fn go(t: T) {
}
fn f(t: T) {
M|    t.go()
}
""",
    "a lost method": """N|fn g#(a: i32) {
N|}
struct T {
    x: i32
}
fn f(t: T) {
M|    t.nope()
}
""",
    "methods in a row": """struct T {
    x: i32
}
fn go(t: T) -> T {
    return t
}
fn f(t: T) {
M/40|    t<<60:.go()>>
}
""",
    "calls in calls": """fn a(x: i32) -> i32 {
    return x
}
fn a(x: f32) -> f32 {
    return x
}
fn f(x: i32) {
M/40|    x = <<60:a(>>x<<60:)>>
}
""",
    "imports": """N|import std.math

fn f(x: f32) -> f32 {
M|    x = math.abs(x)
    return x
}
""",
    "a lost name behind imports": """N|import std.math
import std.vec

fn f(x: f32) -> f32 {
M|    x = vec.nope(x)
    return x
}
""",
    "a lost name": FUNCTIONS + """fn f() {
M|    let v# = nope
}
""",
    "a lost call": FUNCTIONS + """fn f() {
M|    nope(1)
}
""",
    "a lost type": STRUCTS + """fn f() {
M|    let v#: Nowhere = 1
}
""",
    "a lost name of a module": """import std.math
""" + FUNCTIONS + """fn f() {
M|    let v# = math.nope
}
""",
    "a lost type of a module": """import std.math
""" + STRUCTS + """fn f() {
M|    let v#: math.Nope = 1
}
""",
    "a module as a value": """import std.math
""" + FUNCTIONS + """fn f() {
M|    let v# = math
}
""",
    "a module as a type": """import std.math
""" + STRUCTS + """fn f() {
M|    let v#: math = 1
}
""",
    "a lost name among locals": """fn f(x: i32) {
N|    let v# = x
M|    x = nope
}
""",
    "structs compared": FIELDS + """fn f(a: S, b: S, x: i32) {
M|    if a == b {
M|        x += 1
M|    }
}
""",
    "structs hashed": FIELDS + """fn f(a: S, x: u64) {
M|    x = hash(a)
}
""",
    "structs in a text": FIELDS + """fn g(t: text) {
}
fn f(a: S) {
M|    g("{a}")
}
""",
    "enums in a text": """enum E {
N|    c#(i32)
}

fn g(t: text) {
}
fn f(a: E) {
M|    g("{a}")
}
""",
    "enums compared": """enum E {
N|    c#(i32)
}
fn f(a: E, b: E, x: i32) {
M|    if a == b {
M|        x += 1
M|    }
}
""",
    "enums that carry": """enum E {
N|    c#(i32, text)
}
fn g(e: E) {
}
fn f(e: E) {
M|    g(e)
}
""",
    "structs in structs": """struct S0 {
    x: i32
}
12|struct S#+1 {
12|    a: S#
12|    b: S#
12|}
fn f(a: S12, b: S12, x: i32) {
M|    if a == b {
M|        x += 1
M|    }
}
""",
    "structs that hold the one before": """struct S0 {
    x: i32
}
N|struct S#+1 {
N|    a: [S#]
N|}
fn f(a: S$n) {
M|    let b# = a
}
""",
    "structs that hold the next": """N|struct S# {
N|    a: [S#+1]
N|}
struct S$n {
    x: i32
}
""",
    "function types": """fn g(h: fn(<<N<200, :i32>>)) {
}
fn k(<<N<200, :a#: i32>>) {
}
fn f() {
M|    g(k)
}
""",
    "function types without end": """fn g(h: fn(<<N/4, :i32>>)) {
}
fn k(<<N/4, :a#: i32>>) {
}
fn f() {
M|    g(k)
}
""",
    "a long type in a message": """fn k(<<N<200, :a#: i32>>) {
}
fn f(x: i32) {
M|    x = k
}
""",
    "parameters": """fn g(<<N, :a#: i32>>) {
}
fn f(x: i32) {
3|    g(<<N, :x>>)
}
""",
    "arguments": """fn g(<<N<60, :a#: i32>>) {
}
fn f(x: i32) {
M/10|    g(<<N<60, :x>>)
}
""",
    "a chain of promises": """N|fn g#() no.alloc {
N|    g#+1()
N|}
fn g$n() no.alloc {
}
""",
    "a ring of promises": """N|fn g#() no.alloc {
N|    g#+1%()
N|}
""",
    "a chain of every promise": """N|fn g#() no.alloc no.host deterministic {
N|    g#+1()
N|}
fn g$n() no.alloc no.host deterministic {
}
""",
    "a chain that allocates": """N|fn g#() -> [i32] {
N|    return g#+1()
N|}
fn g$n() -> [i32] {
    return [1]
}
""",
    "a chain that allocates, last first": """fn g0() -> [i32] {
    return [1]
}
N|fn g#+1() -> [i32] {
N|    return g#()
N|}
""",
    "a promise broken far away": """N|fn g#() -> [i32] {
N|    return g#+1()
N|}
fn g$n() -> [i32] {
    return [1]
}
fn f() no.alloc {
    let x = g0()
}
""",
    "a chain of broken promises": """N|fn g#() -> [i32] no.alloc {
N|    return g#+1()
N|}
fn g$n() -> [i32] {
    return [1]
}
""",
    "a promise broken over and over": """fn a() -> [i32] {
    return [1]
}
fn f() no.alloc no.host {
N|    a()
M|    a()
}
""",
    "functions that each require": """N|fn f#(x: i32) -> i32
N|    requires x > 1
N|{
N|    return x
N|}
""",
    "what a function requires": """fn f(x: i32) -> i32
N<100|    requires x > 1
{
    return x
}
fn h(x: i32) {
M|    f(5)
}
""",
    "walks over fields": FIELDS.replace("N|", "N<60|") + """fn f(s: S, x: i32) {
M/20|    for name, value in fields(s) {
M/20|        x += value
M/20|    }
}
""",
    "scopes": """fn f(x: i32) {
N|    let v# = x
M|    if x > 1 {
M|        let y = x
M|        x += y
M|    }
}
""",
    "a local far up": """fn f(a: i32) {
    let x = a
N<20000|    let v# = a
M|    x = x + x
}
""",
    "a long else": """fn f(x: i32) {
    if x == 0 {
        x += 1
    }<<N<200: else if x == # {
        x += 1
    }>>
}
""",
    "copies of a generic": """fn id<T>(x: T) -> T {
    return x
}
""" + STRUCTS + """N|fn f#(s: S#) {
N|    let a = id(s)
N|    let b = id(a)
N|    let c = id(b)
N|    let d = [c]
N|}
""",
    "a generic of many": """fn g<<<N<60, :T#>>>(<<N<60, :a#: T#>>) {
}
fn f(x: i32) {
M|    g(<<N<60, :x>>)
}
""",
    "a generic without end": """fn g<<<N/8, :T#>>>(<<N/8, :a#: T#>>) {
}
fn f(x: i32) {
10|    g(<<N/8, :x>>)
}
""",
    "loops and a division": """fn f(a: i32, b: i32) -> i32 {
    let s = 0
N|    for i in 0..a {
N|        s += i / b
N|    }
    return s
}
""",
    "tries": """enum E<T> failure {
    ok good(T)
N|    c#
}
fn g() -> E<i32> {
    return E.good(1)
}
M/4|fn f#() -> E<i32> {
M/4|    try g()
M/4|    return E.good(1)
M/4|}
""",
    "tries given back as another": """enum E<T> failure {
    ok good(T)
N/2|    c#
}
fn g() -> E<i32> {
    return E.good(1)
}
fn h() -> E<i64> {
10|    try g()
    return E.good(1)
}
""",
    "copies of a wide enum": CASES + """M|fn f#(e: E) -> E {
M|    let y = e
M|    return y
M|}
""",
    "function values of many types": STRUCTS + """N|fn g#(x: S#) {
N|}
N|fn f#() {
N|    let h = g#
N|    h(S#(1))
N|}
""",
    "a generic of many types, called often": """fn g<<<N/8, :T#>>>(<<N/8, :a#: T#>>) {
}
fn f(x: i32) {
M/10|    g(<<N/8, :x>>)
}
""",
    "a generic struct without end": """struct B<<<N/8, :T#>>> {
N/8|    f#: T#
}
fn f(x: B<<<N/8, :i32>>>) {
10|    let y: B<<<N/8, :i32>>> = x
}
""",
    "constants": """N|const C#: i32 = 1
fn f(x: i32) {
M|    x += C$last
}
""",
    "a chain of constants": """const C0: i32 = 1
N<600|const C#+1: i32 = C#
""",
    "a chain of constants, last first": """N<3000|const C#: i32 = C#+1 + 1
const C$n<3000: i32 = 1
""",
    "constants as counts": """const N: i32 = 3
N|fn g#(a: [i32; N]) {
N|}
""",
    "constants with counts": """const A: i32 = 1
N|const C#: [i32; A] = [#]
""",
    "a lost constant": """N|const C#: i32 = 1
fn f() {
M|    let v#: [i32; NOPE] = [1]
}
""",
    "a constant run": """const R: [i32; $n<4000] = [<<N<4000, :1>>]
M|const C#: i32 = R[5]
""",
    "arrays in arrays": """fn f(a: <<N<60:[>>i32<<N<60:]>>) {
M|    let v# = a
}
""",
    "a long array": """fn f(x: i32) {
    let a = [<<N, :x>>]
}
""",
    "a long text": """fn g(t: text) {
}
fn f(x: i32) {
M|    g("<<40:{x}>>")
}
""",
    "flags": """flags F: u32 {
N<32|    c#
}
fn f(a: F) {
M|    a = a | F.c$last<32
}
""",
    "fields of one name": """struct S {
N|    a: i32
}
""",
    "cases of one name": """enum E {
N|    a
}
""",
    "parameters of one name": """fn g(<<N, :a: i32>>) {
}
""",
    "locals of one name": """fn f() {
N|    let a = 1
}
""",
    "what nothing reads": FUNCTIONS + STRUCTS + """fn f() {
M|    let v# = 1
}
""",
    "functions of the host": """N|extern fn Host.g#() -> [i32]
fn f() {
M|    Host.g$last()
}
""",
    "a constant with a long name": """const $NAME: i32 = 3
M/10|fn g#(a: [i32; $NAME]) {
M/10|}
""",
    "a field with a long name": """struct S {
    $name: i32
}
fn f(s: S, x: i32) {
M/10|    x += s.$name
}
""",
    "structs compared in copies": FIELDS.replace("N|", "N<2000|") + """\
fn boom<T>(x: T, a: S, b: S) -> i32 {
8|    if a == b {
8|        return 1
8|    }
    let o: T? = x
    return boom([x], a, b) + boom(o, a, b)
}

fn h(a: S) -> i32 {
    return boom(1, a, a)
}
""",
}

# What stands before the generic, and what stands in it.
IN_COPIES = {
    "calls in copies": ("""fn g(x: i32) {
}
""", """M/400|    g(1)
M/400|    g(2)
M/400|    g(3)
"""),
    "a lost name in copies": (FUNCTIONS, """    let v = nowhere
"""),
    "a lost type beside copies": ("""fn f() {
M|    let v: Nowhere = 1
}
""", ""),
    "a constant with a long name in copies": ("""const $NAME: i32 = 3
fn g(x: [i32; 3]) {
}
""", """8|    let c: [i32; $NAME] = [1, 2, 3]
8|    g(c)
"""),
    "a field with a long name in copies": ("""struct S {
    $name: i32
}
fn g(x: i32) {
}
""", """    let s = S(1)
8|    g(s.$name)
"""),
    "a case with a long name in copies": ("""enum E {
    $name
    b
}
fn g(e: E) {
}
""", """8|    g(E.$name)
"""),
    "a type with a long name in copies": ("""struct A$name {
    x: i32
}
fn g(x: A$name) {
}
""", """8|    g(A$name(1))
"""),
    "a function with a long name in copies": ("""fn $name(x: i32) {
}
""", """8|    $name(1)
"""),
    "a local with a long name in copies": ("""fn g(x: i32) {
}
""", """    let $name = 1
8|    g($name)
"""),
    "a long text in copies": ("""fn g(x: text) {
}
""", """8|    g("$name")
"""),
    "fields in copies": (FIELDS.replace("N|", "N<60|") + """fn g(x: i32) {
}
""", """    let s = S(<<N<60, :1>>)
    for name, value in fields(s) {
        g(value)
    }
"""),
}


def length(written, n, m):
    """What `N`, `M/8`, `N<60` or `12` comes to."""
    kind, by, bound = re.fullmatch(r"([NM]|\d+)(?:([</])(\d+))?",
                                   written).groups()
    count = {"N": n, "M": m}.get(kind)
    if count is None:
        return int(kind)
    if by == "<":
        return min(count, int(bound))
    return count // int(bound) if by == "/" else count


# The names of this module's functions are hashed with its own before them, and
# what is held in common is the last of these bits.
PLACE = (1 << 17) - 1
PAIRS = []


def hashed(state, text):
    for letter in text.encode():
        state = (state ^ letter) * 16777619 & PLACE
    return state


def alike(at):
    """The name of number `at`: one of two pieces for each of its bits, and the
    two take the hash to the same place."""
    if not PAIRS:
        state = hashed(2166136261, BEGINS.split()[1] + ".")
        letters = "abcdefghijklmnopqrstuvwxyz"
        for _ in range(16):
            met = {}
            for piece in ("".join(three) for three in
                          itertools.product(letters, repeat=3)):
                after = hashed(state, piece)
                if after in met:
                    PAIRS.append((met[after], piece))
                    state = after
                    break
                met[after] = piece
    return "".join(pair[at >> bit & 1] for bit, pair in enumerate(PAIRS))


def numbered(text, at, count):
    if "$same" in text:
        text = text.replace("$same", alike(at))
    return (text.replace("#+1%", str((at + 1) % count))
            .replace("#+1", str(at + 1)).replace("#", str(at)))


def repeated(lines, n, m):
    out = []
    at = 0
    while at < len(lines):
        marked = re.match(r"((?:[NM]|\d+)(?:[</]\d+)?)\|", lines[at])
        if marked is None:
            out.append(lines[at])
            at += 1
            continue
        mark = marked.group(0)
        group = []
        while at < len(lines) and lines[at].startswith(mark):
            group.append(lines[at][len(mark):])
            at += 1
        text = repeated(group, n, m)
        count = length(marked.group(1), n, m)
        out.append("".join(numbered(text, i, count) for i in range(count)))
    return "".join(out)


def written(shape, n, m):
    """The text of a shape, so long in its two ways."""
    def run(found):
        count = length(found.group(1), n, m)
        return (", " if found.group(2) else "").join(
            numbered(found.group(3), i, count) for i in range(count))

    text = re.sub(r"<<((?:[NM]|\d+)(?:[</]\d+)?)(, )?:(.*?)>>", run, shape,
                  flags=re.DOTALL)
    text = repeated(text.splitlines(keepends=True), n, m)
    text = re.sub(r"\$last(<\d+)?", lambda found: str(
        length("N" + (found.group(1) or ""), n, m) - 1), text)
    text = text.replace("$name", "a" * n).replace("$NAME", "A" * n)
    return re.sub(r"\$n(<\d+)?", lambda found: str(
        length("N" + (found.group(1) or ""), n, m)), text)


def program(name, n, m):
    if name in SHAPES:
        return BEGINS + written(SHAPES[name], n, m) + MAIN
    before, within = IN_COPIES[name]
    return (BEGINS + written(before, n, m) + "\n" +
            COPIED % written(within, n, m))


def limits():
    resource.setrlimit(resource.RLIMIT_CPU, (SECONDS, SECONDS))
    try:
        resource.setrlimit(resource.RLIMIT_AS, (BYTES, BYTES))
    except (ValueError, OSError):
        # A system that bounds no address space, which macOS is.
        pass


def main():
    if resource is None or len(sys.argv) == 3:
        print("shapes.py KEST [N M [SHAPE ...]], where a program can be timed")
        return 2
    kest = os.path.abspath(sys.argv[1])
    n, m = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (
        8000, 4000)
    took = []
    with tempfile.TemporaryDirectory() as room:
        path = os.path.join(room, "shape.kest")
        for name in sys.argv[4:] or [*SHAPES, *IN_COPIES]:
            with open(path, "w", encoding="utf-8") as out:
                out.write(program(name, n, m))
            before = resource.getrusage(resource.RUSAGE_CHILDREN)
            ran = subprocess.run(
                [kest, "emit", "--json", "--work", str(WORK), path],
                capture_output=True, text=True, preexec_fn=limits, check=False)
            after = resource.getrusage(resource.RUSAGE_CHILDREN)
            seconds = (after.ru_utime + after.ru_stime - before.ru_utime -
                       before.ru_stime)
            try:
                work = json.loads(ran.stdout)["work"]
            except (ValueError, KeyError):
                work = 0
            took.append((seconds, work, name))
    print(f"{n} and {m} long, under {WORK} units:")
    for seconds, work, name in sorted(took, reverse=True):
        unit = f"{seconds * 1e9 / work:6.0f} ns" if work else "no answer"
        print(f"  {seconds:7.3f} s  {work:9} units  {unit:>9} a unit  {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
