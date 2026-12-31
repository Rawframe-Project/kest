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
the pairs that matter is a list with one missing. Beside those, the older thing
is what a call gives back of what it was handed, or what the host kept (`OUT`).

With `--less` it asks the verifier alone about bodies that say less than they
do. A body puts the older thing in, by what a call made, and a block that calls
the body lets the text out. Whatever one thing any of its bodies does not say
of itself (`KEST_LESS`), the program is as wrong as it was, and has to be
refused. And where it is something that the body has to say (`has_to_say`), that
body has to be refused itself, and not the one that calls it alone. One of EVERY
programs is asked, 17 where that is not said.

PROGRAM is `tools/judge.c` in the build that checks itself, which stops where a
program that is taken reads what the block gave back. It judges many programs
in one start, since a start takes ten times as long as a program.
"""

import collections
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
    "given back as handed": (
        "fn mk(p: [Box]) -> [Box] {{\n" + NEW +
        "    push(p, Box({WA}, {WB}))\n    return p\n}}\n", "[Box]",
        "array()", "let y = mk(p)", "y[0].b", "p[0].a", "made_into 0, back"),
    "by itself": ("", "[{A}]", "array()", "let r: [[text]] = array()\n"
                  "let q: [{B}] = array()\npush(p, {WA})\npush(q, {WB})",
                  "q[0]", "p[0]", ""),
}

# And what every body between them has to: it puts what it made and the older
# thing, its second parameter, into its first.
LAY_SAYS = "made_into 0, from 1, into 0"

# The places that are something new around the array.
AROUND = ("a list", "a list of lists", "a list of structs", "a list of enums",
          "a store")

# What stands in a body for the line that puts the older thing in, so that what
# it is put into, or the older thing, comes out of two ways that meet.
PUTS = "push(v, old)"
JOINS = {
    "one of two": "let u = if len(old) > 0 -> v else -> fresh()\npush(u, old)",
    "under a condition": "let u = fresh()\nif len(old) > 0 {\nu = v\n}\n"
                         "push(u, old)",
    "by a match": "let k = if len(old) > 0 -> Kind.rows(v) else -> Kind.bare\n"
                  "let u = match k {\nrows(xs) -> xs\nbare -> fresh()\n}\n"
                  "push(u, old)",
    "from the round before": "let u = fresh()\nfor i in 0..2 {\npush(u, old)\n"
                             "u = v\n}",
    "in a field": "let o = One(fresh())\nif len(old) > 0 {\no.rows = v\n}\n"
                  "push(o.rows, old)",
    "in an element": "let us = [fresh(), fresh()]\nus[len(old) % 2] = v\n"
                     "push(us[1], old)",
    "in a run": "let us: [[[text]]; 2] = [fresh(), v]\npush(us[len(old)], old)",
    "taken out": "let us = [v]\nif let u = pop(us) {\npush(u, old)\n}",
    "older in one of two": "let o = if len(old) > 0 -> old else -> array()\n"
                           "push(v, o)",
    "older from the round before": "let o: [text] = array()\nfor i in 0..2 {\n"
                                   "push(v, o)\no = old\n}",
    "each from another round": "let u = fresh()\nlet o: [text] = array()\n"
                               "for i in 0..3 {\npush(u, o)\nif i == 0 {\n"
                               "u = v\n} else {\no = old\n}\n}",
}

# Bodies that call themselves or one another. `{P}` is what is handed over,
# `{lay}` the lines of the body, and `{older}` those with `o` for the older one.
AGAIN = "    if m > 0 {{\n        %s(p, old, m - 1)\n        return\n    }}\n"
ROUND = "fn %s(p: {P}, old: [text], m: i32) {{\n"
ROUNDS = {
    "calls itself first": ROUND % "lay" + AGAIN % "lay" + "{lay}\n}}\n",
    "calls itself last": ROUND % "lay" + "{lay}\n    if m > 0 {{\n"
                         "        lay(p, old, m - 1)\n    }}\n}}\n",
    "calls another": ROUND % "lay" + AGAIN % "again" + "{lay}\n}}\n\n" +
                     ROUND % "again" + "    lay(p, old, m)\n}}\n",
    "calls another, turned round":
        ROUND % "lay" + "    turned(old, p, m)\n}}\n\n"
        "fn turned(old: [text], p: {P}, m: i32) {{\n" + AGAIN % "lay" +
        "{lay}\n}}\n",
    "has the older one from two":
        ROUND % "lay" + "    let o: [text] = if m > 0 -> back(old, m) "
        "else -> old\n{older}\n}}\n\n"
        "fn back(o: [text], m: i32) -> [text] {{\n"
        "    return if m > 0 -> forth(o, m - 1) else -> o\n}}\n\n"
        "fn forth(o: [text], m: i32) -> [text] {{\n"
        "    return back(o, m)\n}}\n",
}
ROUND_SAYS = {"again": LAY_SAYS, "turned": "made_into 1, from 0, into 1",
              "back": "back", "forth": "back"}

# More parameters than a body has bits to say whose a thing is with: those from
# this one on share it.
MOST_SLOTS = 62
MANY = ", ".join("a%d: [text]" % at for at in range(70))
WIDE = {
    "with many before": ("%s, p: {P}, old: [text]" % MANY,
                         "made_into 62, from 62, into 62"),
    "with many between": ("p: {P}, %s, old: [text]" % MANY,
                          "made_into 0, from 62, into 0"),
}

# And where the older thing is what a body gives back of what it was handed, or
# what the host kept. The functions, where `{{IN}}` stands for the lines that
# name what is in a place `x`, the lines of the block, which end with what the
# block made in what is older, and what the bodies have to say of themselves.
GIVES = "fn {name}(p: {{A}}) -> {{A}} {{{{\n    return {what}\n}}}}\n"
STASH = "fn stash(t: [text]) {{\nlet x = Shelf.held()\n{IN}push(v, t)\n{OUT}}}\n"
MADE = "{IN}push(v, [\"made {{n}}\"])\n{OUT}"
OUT = {
    "handed back": (GIVES.format(name="give", what="p"),
                    "let x = give(p)\n" + MADE, "give back"),
    "handed back by another": (
        GIVES.format(name="deep", what="p") +
        GIVES.format(name="give", what="deep(p)"),
        "let x = give(p)\n" + MADE, "give back, deep back"),
    "handed back by a value": (
        GIVES.format(name="give", what="p") +
        GIVES.format(name="too", what="p"),
        "let f = if n > 90 -> give else -> too\nlet x = f(p)\n" + MADE,
        "give back, too back"),
    "one of two handed back": (
        "fn give(p: {A}, q: {A}, n: i32) -> {A} {{\nif n > 90 {{\nreturn p\n"
        "}}\nreturn q\n}}\n",
        "let x = give({FA}, p, n)\n" + MADE, "give back"),
    # Its caller takes what is new to hold what was handed in, unasked.
    "handed back in a list": (
        "fn give(p: {A}) -> [{A}] {{\nreturn [p]\n}}\n",
        "let all = give(p)\nlet x = all[0]\n" + MADE, ""),
    "handed back out of it": (
        "fn give(x: {A}) -> [[text]] {{\nlet got = fresh()\n{IN}got = v\n{OUT}"
        "return got\n}}\n",
        "let v = give(p)\npush(v, [\"made {{n}}\"])", "give back"),
    "laid into a list": (
        "fn gather(into: [{A}], p: {A}) {{\npush(into, p)\n}}\n",
        "let all: [{A}] = array()\ngather(all, p)\nlet x = all[0]\n" + MADE,
        "gather from {at}, gather into 0"),
    "to the host's": (STASH, 'stash(["made {{n}}"])', "stash kept"),
    "to the host's by another": (
        STASH + "fn over(t: [text]) {{\nstash(t)\n}}\n",
        'over(["made {{n}}"])', "stash kept, over kept"),
    "to the host's by a value": (
        STASH + "fn over(f: fn([text]), t: [text]) {{\nf(t)\n}}\n",
        'over(stash, ["made {{n}}"])', "stash kept, over kept"),
    "to the host's, made there": (
        "fn stash(n: i32) {{\nlet x = Shelf.held()\n" + MADE + "}}\n",
        "stash(n)", "stash kept"),
    "to what the host filled": (
        "fn stash(t: [text]) {{\nlet all: [{A}] = array()\nShelf.fill(all)\n"
        "let x = all[0]\n{IN}push(v, t)\n{OUT}}}\n",
        'stash(["made {{n}}"])', "stash kept"),
    "the host's given back": (
        "fn give() -> {A} {{\nreturn Shelf.held()\n}}\n",
        "let x = give()\n" + MADE, "give back, give kept"),
    "the host's laid into a list": (
        "fn gather(into: [{A}]) {{\npush(into, Shelf.held())\n}}\n",
        "let all: [{A}] = array()\ngather(all)\nlet x = all[0]\n" + MADE,
        "gather into 0, gather kept"),
    "the host's itself": ("", "let x = Shelf.held()\n" + MADE, "step kept"),
}

# And types by other names: a type goes by one of 64 bits, so two of these
# share one.
NAMED = ["with types named %d" % at for at in range(40)]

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


def laying(one, other, way, shape=None):
    """`one` is where a body puts something older, and `other` where the block
    that calls it reads what it writes to."""
    (b, puts_b, gets_b, opens_b) = PLACES[one]
    (a, puts_a, gets_a, opens_a) = PLACES[other]
    functions, handed, first, calls, at_b, at_a, _ = LAYS[way]
    names = {"A": a, "B": b, "WA": puts_a.format(r="r"),
             "WB": puts_b.format(r="r"), "FB": puts_b.format(r="fresh()")}

    def lay(puts):
        return laid_out(calls.format(**names).split("\n") +
                        gets_b.format(v="v", x=at_b).split("\n") +
                        puts.split("\n") + ["}"] * opens_b, 1)

    takes = handed.format(**names)
    body = ("fn lay(p: %s, old: [text]) {\n" % takes +
            lay(JOINS.get(shape, PUTS)) + "\n}\n")
    call = "lay(p, old)"
    if shape in ROUNDS:
        body = ROUNDS[shape].format(P=takes, lay=lay(PUTS),
                                    older=lay("push(v, o)"))
        call = "lay(p, old, 3)"
    elif shape in WIDE:
        params = WIDE[shape][0].format(P=takes)
        given = [name if name in ("p", "old") else "old_too"
                 for name in re.findall(r"(?:^|, )(\w+): ", params)]
        body = "fn lay(%s) {\n%s\n}\n" % (params, lay(PUTS))
        call = 'let old_too = ["x"]\nlay(%s)' % ", ".join(given)
    step = (["let p: %s = %s" % (takes, first)] + call.split("\n") +
            gets_a.format(v="w", x=at_a).split("\n") +
            ["let one = w[0]", 'one[0] = "made {n}"'] + ["}"] * opens_a)
    text = (BEGINS.format(**names) + functions.format(**names) + "\n" + body +
            "\nfn step(old: [text], n: i32) {\n    scratch {\n" +
            laid_out(step, 2) + "\n    }\n}\n" + ENDS)
    if shape in NAMED:
        text = re.sub(r"\b(One|Kind|Box|Lists|Deep)\b",
                      r"\g<1>%d" % NAMED.index(shape), text)
    return text


def letting(one, way):
    """`one` is what the older thing is in."""
    (a, puts, gets, opens) = PLACES[one]
    functions, calls, _ = OUT[way]
    names = {"A": a, "B": a, "FA": puts.format(r="fresh()"),
             "IN": gets.format(v="v", x="x") + "\n", "OUT": "}\n" * opens}

    def lines(text, deep):
        return laid_out([line.strip() for line in
                         text.format(**names).split("\n") if line], deep)

    host = ("extern fn Shelf.held() -> {A}\nextern fn Shelf.fill(all: [{A}])\n"
            if "Shelf" in functions + calls else "")
    return (BEGINS.format(**names) + host.format(**names) + "\n" +
            lines(functions, 0) + "\n\nfn step(p: %s, n: i32) {\n"
            "    scratch {\n" % a + lines(calls, 2) + "\n    }\n}\n"
            "\nfn main() -> i32 {\n    let r = [[\"Ada\"]]\n    let p: %s = %s\n"
            "    for i in 0..4 {\n        step(p, i)\n    }\n"
            "    return len(r[len(r) - 1][0])\n}\n" % (a, puts.format(r="r")))


# What the last program that a thread asked about said, the starts that thread
# asks, and which thing the compiler took away before.
SAID = threading.local()
LESS = re.compile(r"^less: (?:no more|(.+) (\w+) (\d+))$", re.M)


def says_whole(what):
    """`back` and `kept` are said of a body and not of a slot."""
    return what if what in ("back", "kept") else None


def has_to_say(one, other, way, shape):
    """What the bodies of a program have to say of themselves."""
    made = LAYS[way][-1]
    if way == "handed in, laid":
        # What is new around the one that is handed in is made there.
        made += ", made_into 1" * (other in AROUND)
        made += ", made_into 2" * (one in AROUND)
    says = {"mk": made, "lay": LAY_SAYS}
    if shape in ROUNDS:
        says.update((name, said) for name, said in ROUND_SAYS.items()
                    if "fn %s(" % name in ROUNDS[shape])
    elif shape in WIDE:
        says["lay"] = WIDE[shape][1]
    said = set()
    for name, listed in says.items():
        for what in filter(None, listed.split(", ")):
            said.add("%s %s" % (name, what))
            # And of which types what takes it is: one is enough, since what
            # goes into that may go into those inside it.
            if says_whole(what) is None:
                said.add("%s %s" % (name, "made" if what.startswith("made")
                                    else "handed"))
    return said


def harmless(name, says, bit, needs):
    """What kind of thing it is that a body need not say, or nothing."""
    if name not in {one.split(" ")[0] for one in needs}:
        return "of a body that does nothing of the kind"
    if says in ("made", "handed", "back", "kept"):
        return "one of several types" if bit != "64" else \
            "of a kind that the body does not do"
    ours = {int(one.split(" ")[2]) for one in needs if one.count(" ") == 2}
    if bit != "64" and int(bit) > max(ours, default=0):
        return "a slot that it has not got"
    if "%s %s" % (name, says) not in {" ".join(one.split(" ")[:2])
                                      for one in needs}:
        return "of a kind that the body does not do"
    return "of a slot that it does not do it with"


class Judge:
    """A start of PROGRAM, which a thread asks one program after another."""

    every = []

    def __init__(self, command, alone):
        settings = {name: held for name, held in os.environ.items()
                    if name not in ("KEST_NOBLOCKS", "KEST_LESS")}
        if alone:
            settings["KEST_NOBLOCKS"] = "1"
        self.command, self.settings, self.ran = command, settings, None
        # What this start was asked since it began, for `leaker`.
        self.asked = []
        self.every.append(self)

    def ask(self, path, less):
        """What it answers and what it said, of one program: no answer where
        the program stopped the build, whatever was said before that."""
        if self.ran is None:
            self.ran = subprocess.Popen(
                [self.command], stdin=subprocess.PIPE, text=True,
                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                env=self.settings)
            self.asked = []
        self.asked.append((path, less))
        self.ran.stdin.write("%s %s\n" % ("-" if less is None else less, path))
        self.ran.stdin.flush()
        said = []
        for line in self.ran.stderr:
            if line.startswith("judged "):
                return int(line.split()[1]), "".join(said)
            said.append(line)
        # It ended with this program, and the next one gets a new start.
        self.ran.wait()
        self.ran = None
        return None, "".join(said)

    def end(self):
        """What it says as it ends, which is where a leak is found."""
        if self.ran is None:
            return None
        said = self.ran.communicate()[1]
        return said if self.ran.returncode != 0 or said else None

    def leaker(self):
        """The one of what this start was asked that a start ends badly after,
        found by asking new starts one half of them after another."""
        def bad(some):
            for path, less in some:
                self.ask(path, less)
            return self.end() is not None

        some, self.ran = self.asked, None
        if not bad(some):
            return None
        while len(some) > 1:
            self.ran, half = None, some[:len(some) // 2]
            some = half if bad(half) else some[len(half):]
        return some[0][0]


def judged(command, path, alone, less=None):
    """What is wrong with how it was judged, or nothing."""
    judges = SAID.__dict__.setdefault("judges", {})
    if alone not in judges:
        judges[alone] = Judge(command, alone)
    answer, said = judges[alone].ask(path, less)
    if less is not None:
        SAID.output = said
    wants = "K0411" if alone else "K0507"
    if answer == 1 and said.count("error[") >= 1 and all(
            code.startswith(wants) for code in said.split("error[")[1:]):
        return None
    lines = [line for line in said.split("\n")
             if "error" in line or "ERROR" in line]
    return "not refused with %s by %s: %s" % (
        wants, "the verifier alone" if alone else "the compiler",
        "it stopped the build: " + (lines[-1][:160] if lines else said[-160:])
        if answer is None else
        lines[0][:160] if lines else "it runs, and answers %d" % answer)


def all_said(command, path, needs):
    """What is wrong where one thing is not said, for each, and what those are
    that the body which does not say it was not refused for."""
    wrong = []
    kinds = collections.Counter()
    unsaid = set(needs)
    for less in itertools.count():
        what = judged(command, path, True, less)
        gone = LESS.search(SAID.output)
        if gone is None:
            return wrong + ["nothing says what was taken away: " +
                            SAID.output[:160]], less, kinds
        if gone.group(0) == "less: no more":
            return wrong + ["never said: " + one for one in sorted(unsaid)], \
                less, kinds
        name, says, bit = gone.groups()
        short = name.split("#")[0].split(".")[-1]
        itself = "K0411]: `%s`" % name in SAID.output
        asked = "%s %s" % (short, says)
        if says not in ("made", "handed", "back", "kept"):
            asked += " " + bit
        elif bit != "64":
            asked = None
        unsaid.discard(asked)
        if itself:
            kinds["found out"] += 1
        elif asked in needs:
            wrong.append("`%s` is not refused itself without `%s`" %
                         (short, asked))
        else:
            kinds[harmless(short, says, bit, needs)] += 1
        if what is not None:
            wrong.append("without `%s %s %s`: %s" % (short, says, bit, what))


def main():
    command = os.path.abspath(sys.argv[1])
    asked = sys.argv[2:]
    less = asked[:1] == ["--less"]
    pairs = list(itertools.product(PLACES, PLACES, LAYS))
    shapes = [(None, case) for case in pairs]
    # Every pair in every shape is a lot, so each shape has some of them, and
    # each some others.
    for at, shape in enumerate([*JOINS, *ROUNDS, *WIDE, *NAMED]):
        shapes += [(shape, case) for case in
                   pairs[at % 13::101 if shape in NAMED else 13]]
    lays = [("%s and %s, laid %s%s" % (*case, ", " + shape if shape else ""),
             laying(*case, shape), has_to_say(*case, shape))
            for shape, case in shapes]
    # What an enum carries lies after the slot that says which case it is.
    lets = [("%s, %s" % (place, way), letting(place, way),
             set(filter(None, OUT[way][2].format(
                 at=2 if place == "an enum" else 1).split(", "))))
            for place, way in itertools.product(PLACES, OUT)]
    if less:
        every = int(asked[1]) if len(asked) > 1 else 17
        # Of these each way at least once, and each with another place.
        cases = lays[::every] + [
            case for at, case in enumerate(lets)
            if (at // len(OUT) - at % len(OUT)) % min(every, len(PLACES)) == 0]
    else:
        cases = [("%s and %s, %s%s" % (one, other, way,
                                       ", the last named first" if late else ""),
                  program(one, other, way, late))
                 for one, other, way, late in itertools.product(
                     PLACES, PLACES, asked or WAYS, (False, True))]
        if not asked:
            cases += [case[:2] for case in lays + lets] + list(MORE.items())
    wrong = 0
    times = 0
    kinds = collections.Counter()
    with tempfile.TemporaryDirectory() as room:
        def one(at):
            path = os.path.join(room, "twice%d.kest" % at)
            with open(path, "w", encoding="utf-8") as out:
                out.write(cases[at][1])
            if less:
                said, count, of = all_said(command, path, cases[at][2])
            else:
                said = [judged(command, path, alone) for alone in (False, True)]
                count, of = 2, {}
            return cases[at][0], [what for what in said if what], count, of

        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            for name, said, count, of in pool.map(one, range(len(cases))):
                times += count
                kinds.update(of)
                for what in said:
                    wrong += 1
                    if wrong <= 20:
                        print("twice: %s: %s" % (name, what))
        for judge in Judge.every:
            said = judge.end()
            if said is not None:
                wrong += 1
                path = judge.leaker()
                name = "one of many" if path is None else \
                    cases[int(re.search(r"(\d+)\.kest$", path)[1])][0]
                print("twice: %s: the build ended badly after it: %s" %
                      (name, said.strip()[:2000]))
    if less:
        print("%d programs that let out what a block made, asked %d times, "
              "each time with one thing less that a body says: %d times that "
              "body is refused, %d wrong" % (len(cases), times,
                                             kinds.pop("found out", 0), wrong))
        print("The rest a body need not say: " + ", ".join(
            "%d %s" % (count, kind) for kind, count in kinds.most_common()))
    else:
        print("%d programs that let out what a block made, each refused by "
              "the compiler and by the verifier alone, %d wrong" %
              (len(cases), wrong))
    return 1 if wrong or times == 0 else 0


if __name__ == "__main__":
    sys.exit(main())
