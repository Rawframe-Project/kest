#!/usr/bin/env python3
"""One new array that a call puts in two places, for the two judges of blocks.

    python3 tools/twice.py PROGRAM [WAY | --less [EVERY]]

A function makes an array, or is handed a new one, and puts it in two places:
a field and a list, a list and an enum, and so on, for each two of `PLACES`,
in each of the `WAYS` that a call has. A `scratch` block then puts something
older into it by the one, and a text of its own by the other. Every such
program lets out what the block made, so each has to be refused: by the
compiler (`K0507`), and by the verifier where the compiler is told to say
nothing (`K0411`). What is made here is every pair there is, since a list of
the pairs that matter is a list with one missing.

With `--less` it asks the verifier alone about bodies that say less than they
do. A body puts the older thing in, by what a call made, and a block that calls
the body lets the text out. Whatever one thing any of its bodies does not say
of itself (`KEST_LESS`), the program is as wrong as it was, and has to be
refused. And where it is something that the body has to say (`has_to_say`), that
body has to be refused itself, and not the one that calls it alone. One of EVERY
programs is asked, 7 where that is not said.

PROGRAM is the build that checks itself, which stops where a program that is
taken reads what the block gave back.
"""

import itertools
import os
import re
import subprocess
import sys
import tempfile
import threading
from concurrent.futures import ThreadPoolExecutor

ROWS = "[[text]]"

# The type of a place, what puts the array `r` there, the lines that name what
# is there, and how many braces those open.
PLACES = {
    "itself": (ROWS, "{r}", "let {v} = {x}", 0),
    "a list": ("[[[text]]]", "[{r}]", "let {v} = {x}[0]", 0),
    "a list of lists": ("[[[[text]]]]", "[[{r}]]", "let {v} = {x}[0][0]", 0),
    "a struct": ("One", "One({r})", "let {v} = {x}.rows", 0),
    "a list of structs": ("[One]", "[One({r})]", "let {v} = {x}[0].rows", 0),
    "an optional": ("[[text]]?", "{r}", "if let {v} = {x} {{", 1),
    "an enum": ("Kind", "Kind.rows({r})",
                "match {x} {{\nbare {{\n}}\nrows({v}) {{", 2),
    "a list of enums": ("[Kind]", "[Kind.rows({r})]",
                        "match {x}[0] {{\nbare {{\n}}\nrows({v}) {{", 2),
    "a run": ("[[[text]]; 2]", "[{r}, {r}]", "let {v} = {x}[1]", 0),
    "a store": ("store<One>", "stored({r})",
                "for at_{v} in {x} {{\nif let one_{v} = get({x}, at_{v}) {{\n"
                "let {v} = one_{v}.rows", 2),
}

BEGINS = """module twice

struct One {{
    rows: [[text]]
}}

enum Kind {{
    bare
    rows([[text]])
}}

struct Box {{
    a: {A}
    b: {B}
}}

struct Lists {{
    a: [{A}]
    b: [{B}]
}}

struct Deep {{
    one: {B}
    all: [[{A}]]
}}

fn stored(r: [[text]]) -> store<One> {{
    let s: store<One> = store(1)
    add(s, One(r))
    return s
}}

fn fresh() -> [[text]] {{
    return array()
}}

"""

ENDS = """
fn main() -> i32 {
    let old = ["Ada"]
    for i in 0..4 {
        step(old, i)
    }
    return if old[0] == "Ada" -> 0 else -> 1
}
"""

NEW = "    let r: [[text]] = array()\n"
BOTH = "    return Box({WA}, {WB})\n}}\n"
LAID = "    push(p, {WA})\n    push(q, {WB})\n}}\n"
TWO_LISTS = "let p: [{A}] = array()\nlet q: [{B}] = array()\n"

# The functions of a way, the lines that call one, and where the two places are
# after that.
WAYS = {
    "given back": ("fn mk() -> Box {{\n" + NEW + BOTH,
                   "let x = mk()", "x.a", "x.b"),
    "by a value": ("fn mk() -> Box {{\n" + NEW + BOTH +
                   "\nfn mkToo() -> Box {{\n" + NEW + BOTH,
                   "let make = if n > 90 -> mk else -> mkToo\nlet x = make()",
                   "x.a", "x.b"),
    "by another": ("fn inner() -> Box {{\n" + NEW + BOTH +
                   "\nfn mk() -> [Box] {{\n    return [inner()]\n}}\n",
                   "let x = mk()", "x[0].a", "x[0].b"),
    "in two boxes": ("fn mk() -> [Box] {{\n" + NEW +
                     "    return [Box({WA}, {FB}), Box({FA}, {WB})]\n}}\n",
                     "let x = mk()", "x[0].a", "x[1].b"),
    "in two arguments": ("fn mk(p: [{A}], q: [{B}]) {{\n" + NEW + LAID,
                         TWO_LISTS + "mk(p, q)", "p[0]", "q[0]"),
    "in one argument": ("fn mk(l: Lists) {{\n" + NEW +
                        "    push(l.a, {WA})\n    push(l.b, {WB})\n}}\n",
                        "let l = Lists(array(), array())\nmk(l)",
                        "l.a[0]", "l.b[0]"),
    "in a list of boxes": ("fn mk(p: [Box]) {{\n" + NEW +
                           "    push(p, Box({WA}, {WB}))\n}}\n",
                           "let p: [Box] = array()\nmk(p)", "p[0].a", "p[0].b"),
    "laid and given back": ("fn mk(p: [{A}]) -> {B} {{\n" + NEW +
                            "    push(p, {WA})\n    return {WB}\n}}\n",
                            "let p: [{A}] = array()\nlet y = mk(p)",
                            "p[0]", "y"),
    "handed in, given back": ("fn mk(r: [[text]]) -> Box {{\n" + BOTH,
                              "let x = mk(fresh())", "x.a", "x.b"),
    "handed in, laid": ("fn mk(r: [[text]], p: [{A}], q: [{B}]) {{\n" + LAID,
                        TWO_LISTS + "mk(fresh(), p, q)", "p[0]", "q[0]"),
}

# And where a body puts the older thing in: what it is handed, that at first, the
# lines that make the two places, and where they are, the one that the body
# writes into and the one that its caller reads. Then what the function that
# makes them has to say of itself, by the slots of what it is handed: what it
# puts there of its own (`made_into`), and out of which (`from`) into which
# (`into`) it puts what it was handed.
LAYS = {
    "in two arguments": (WAYS["in two arguments"][0], "[{A}]", "array()",
                         "let q: [{B}] = array()\nmk(p, q)", "q[0]", "p[0]",
                         "made_into 0, made_into 1"),
    "in one argument": (WAYS["in one argument"][0], "[{A}]", "array()",
                        "let l = Lists(p, array())\nmk(l)", "l.b[0]", "p[0]",
                        "made_into 0, made_into 1"),
    "further in": (WAYS["in two arguments"][0], "[[{A}]]", "[array()]",
                   "let q: [{B}] = array()\nmk(p[0], q)", "q[0]", "p[0][0]",
                   "made_into 0, made_into 1"),
    "at two depths of one": (
        "fn mk(p: [Deep]) {{\n" + NEW + "    push(p[0].all[0], {WA})\n"
        "    push(p, Deep({WB}, array()))\n}}\n", "[{A}]", "array()",
        "let q: [Deep] = [Deep({FB}, [p])]\nmk(q)", "q[1].one", "p[0]",
        "made_into 0"),
    "at one depth of one": (
        "fn mk(p: [Lists]) {{\n" + NEW + "    push(p[0].a, {WA})\n"
        "    push(p[0].b, {WB})\n}}\n", "[{A}]", "array()",
        "let q: [Lists] = [Lists(p, array())]\nmk(q)", "q[0].b[0]", "p[0]",
        "made_into 0"),
    "laid and given back": (WAYS["laid and given back"][0], "[{A}]",
                            "array()", "let y = mk(p)", "y", "p[0]",
                            "made_into 0"),
    "given back and put": (WAYS["given back"][0], "[{A}]", "array()",
                           "let x = mk()\npush(p, x.a)", "x.b", "p[0]", ""),
    "in a list of boxes": (WAYS["in a list of boxes"][0], "[{A}]", "array()",
                           "let q: [Box] = array()\nmk(q)\npush(p, q[0].a)",
                           "q[0].b", "p[0]", "made_into 0"),
    "handed in, laid": (WAYS["handed in, laid"][0], "[{A}]", "array()",
                        "let q: [{B}] = array()\nmk(fresh(), p, q)",
                        "q[0]", "p[0]", "from 0, into 1, into 2"),
    "by itself": ("", "[{A}]", "array()", "let r: [[text]] = array()\n"
                  "let q: [{B}] = array()\npush(p, {WA})\npush(q, {WB})",
                  "q[0]", "p[0]", ""),
}

# And what every body between them has to: it puts what it made and the older
# thing, its second parameter, into its first.
LAY_SAYS = "made_into 0, from 1, into 0"

# What the pairs above do not make: a type that holds itself, and what a call
# takes from three in.
MORE = {
    "a tree": """module twice

struct Node {
    name: text
    kids: [Node]
}

fn twice() -> [Node] {
    let row: [Node] = array()
    return [Node("a", row), Node("b", [Node("c", row)])]
}

fn step(old: [Node], n: i32) {
    scratch {
        let all = twice()
        push(all[1].kids[0].kids, Node("old", old))
        push(all[0].kids[0].kids, Node("made {n} here", array()))
    }
}

fn main() -> i32 {
    let old: [Node] = array()
    step(old, 1)
    step(old, 2)
    return len(old[0].name) - 11
}
""",
    "from three in": """module twice

struct One {
    row: [text]
}

fn lay(deep: [[[[text]]]], into: [One]) {
    push(into, One(deep[0][0][0]))
}

fn putIn(into: [One], olds: [[[text]]]) {
    push(olds[0], into[0].row)
}

fn step(old: [[text]], n: i32) {
    scratch {
        let into: [One] = array()
        lay([[[["made {n} here"]]]], into)
        putIn(into, [old])
    }
}

fn main() -> i32 {
    let old: [[text]] = array()
    step(old, 1)
    step(old, 2)
    return len(old[0][0]) - 11
}
""",
}


def laid_out(lines, deep):
    out = []
    for line in lines:
        deep -= line.startswith("}")
        out.append("    " * deep + line)
        deep += line.endswith("{")
    return "\n".join(out)


def program(one, other, way, last_first):
    """`one` is where something older goes in, and `other` where it is written
    to, which is named before that where `last_first`."""
    (a, puts_a, gets_a, opens_a) = PLACES[one]
    (b, puts_b, gets_b, opens_b) = PLACES[other]
    functions, calls, at_a, at_b = WAYS[way]
    names = {"A": a, "B": b, "WA": puts_a.format(r="r"),
             "WB": puts_b.format(r="r"), "FA": puts_a.format(r="fresh()"),
             "FB": puts_b.format(r="fresh()")}
    into = gets_a.format(v="v", x=at_a).split("\n")
    out = gets_b.format(v="w", x=at_b).split("\n")
    older, made = ["push(v, old)"], ["let one = w[0]", 'one[0] = "made {n}"']
    if last_first:
        lines = out + into + older + ["}"] * opens_a + made + ["}"] * opens_b
    else:
        lines = into + older + ["}"] * opens_a + out + made + ["}"] * opens_b
    return (BEGINS.format(**names) + functions.format(**names) +
            "\nfn step(old: [text], n: i32) {\n    scratch {\n" +
            laid_out(calls.format(**names).split("\n") + lines, 2) +
            "\n    }\n}\n" + ENDS)


def laying(one, other, way):
    """`one` is where a body puts something older, and `other` where the block
    that calls it reads what it writes to."""
    (b, puts_b, gets_b, opens_b) = PLACES[one]
    (a, puts_a, gets_a, opens_a) = PLACES[other]
    functions, handed, first, calls, at_b, at_a, _ = LAYS[way]
    names = {"A": a, "B": b, "WA": puts_a.format(r="r"),
             "WB": puts_b.format(r="r"), "FB": puts_b.format(r="fresh()")}
    lay = (calls.format(**names).split("\n") +
           gets_b.format(v="v", x=at_b).split("\n") +
           ["push(v, old)"] + ["}"] * opens_b)
    step = (["let p: %s = %s" % (handed.format(**names), first),
             "lay(p, old)"] + gets_a.format(v="w", x=at_a).split("\n") +
            ["let one = w[0]", 'one[0] = "made {n}"'] + ["}"] * opens_a)
    return (BEGINS.format(**names) + functions.format(**names) +
            "\nfn lay(p: %s, old: [text]) {\n" % handed.format(**names) +
            laid_out(lay, 1) +
            "\n}\n\nfn step(old: [text], n: i32) {\n    scratch {\n" +
            laid_out(step, 2) + "\n    }\n}\n" + ENDS)


# What the last program that ran in a thread said, and which thing the compiler
# took away before.
SAID = threading.local()
LESS = re.compile(r"^less: (?:no more|(.+) (\w+) (\d+))$", re.M)


def has_to_say(way):
    """What the bodies of a way have to say of themselves."""
    said = set()
    for name, says in (("mk", LAYS[way][-1]), ("lay", LAY_SAYS)):
        for one in filter(None, says.split(", ")):
            said.add("%s %s" % (name, one))
            # And of which types what takes it is: one is enough, since what
            # goes into that may go into those inside it.
            said.add("%s %s" % (name, "made" if one.startswith("made") else
                                "handed"))
    return said


def judged(command, path, alone, less=None):
    """What is wrong with how it was judged, or nothing."""
    settings = {name: held for name, held in os.environ.items()
                if name not in ("KEST_NOBLOCKS", "KEST_LESS")}
    if alone:
        settings["KEST_NOBLOCKS"] = "1"
    if less is not None:
        settings["KEST_LESS"] = str(less)
    ran = subprocess.run([command, "run", path], capture_output=True,
                         text=True, env=settings, check=False)
    if less is not None:
        SAID.output = ran.stderr
    wants = "K0411" if alone else "K0507"
    if ran.returncode == 1 and ran.stderr.count("error[") >= 1 and all(
            code.startswith(wants) for code in ran.stderr.split("error[")[1:]):
        return None
    lines = [line for line in ran.stderr.split("\n")
             if "error" in line or "ERROR" in line]
    return "not refused with %s by %s: %s" % (
        wants, "the verifier alone" if alone else "the compiler",
        lines[0][:160] if lines else "it runs, and answers %d" %
        ran.returncode)


def all_said(command, path, way):
    """What is wrong where one thing is not said, for each, how many there are,
    and how many of them the body that does not say it was refused for."""
    wrong = []
    found = 0
    needs = has_to_say(way)
    for less in itertools.count():
        what = judged(command, path, True, less)
        gone = LESS.search(SAID.output)
        if gone is None:
            return wrong + ["nothing says what was taken away: " +
                            SAID.output[:160]], less, found
        if gone.group(0) == "less: no more":
            return wrong + ["never said: " + one for one in sorted(needs)], \
                less, found
        name, says, bit = gone.groups()
        short = name.split("#")[0].split(".")[-1]
        itself = "K0411]: `%s`" % name in SAID.output
        found += itself
        asked = "%s %s" % (short, says)
        if says not in ("made", "handed"):
            asked += " " + bit
        elif bit != "64":
            asked = None
        if asked in needs:
            needs.discard(asked)
            if not itself:
                wrong.append("`%s` is not refused itself without `%s`" %
                             (short, asked))
        if what is not None:
            wrong.append("without `%s %s %s`: %s" % (short, says, bit, what))


def main():
    command = os.path.abspath(sys.argv[1])
    asked = sys.argv[2:]
    less = asked[:1] == ["--less"]
    lays = [("%s and %s, laid %s" % (one, other, way),
             laying(one, other, way), way)
            for one, other, way in itertools.product(PLACES, PLACES, LAYS)]
    if less:
        cases = lays[::int(asked[1]) if len(asked) > 1 else 7]
    else:
        cases = [("%s and %s, %s%s" % (one, other, way,
                                       ", the last named first" if late else ""),
                  program(one, other, way, late))
                 for one, other, way, late in itertools.product(
                     PLACES, PLACES, asked or WAYS, (False, True))]
        if not asked:
            cases += [case[:2] for case in lays] + list(MORE.items())
    wrong = 0
    times = found = 0
    with tempfile.TemporaryDirectory() as room:
        def one(at):
            path = os.path.join(room, "twice%d.kest" % at)
            with open(path, "w", encoding="utf-8") as out:
                out.write(cases[at][1])
            if less:
                said, count, itself = all_said(command, path, cases[at][2])
            else:
                said = [judged(command, path, alone) for alone in (False, True)]
                count, itself = 2, 0
            os.remove(path)
            return (cases[at][0], [what for what in said if what], count,
                    itself)

        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            for name, said, count, itself in pool.map(one, range(len(cases))):
                times += count
                found += itself
                for what in said:
                    wrong += 1
                    if wrong <= 20:
                        print("twice: %s: %s" % (name, what))
    if less:
        print("%d programs that put one array in two places, asked %d times, "
              "each time with one thing less that a body says: %d times that "
              "body is refused, %d times it is one that it need not say, "
              "%d wrong" % (len(cases), times, found, times - found, wrong))
    else:
        print("%d programs that put one array in two places, each refused by "
              "the compiler and by the verifier alone, %d wrong" %
              (len(cases), wrong))
    return 1 if wrong or times == 0 else 0


if __name__ == "__main__":
    sys.exit(main())
