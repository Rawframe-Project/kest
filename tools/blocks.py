#!/usr/bin/env python3
"""Random programs of blocks of working memory, held to answering what they
answer without the blocks.

    python3 tools/blocks.py PROGRAM [COUNT] [SEED]
    python3 tools/blocks.py --write DIRECTORY FIRST COUNT
    tools/fuzz_target.sh tools/blocks.py PROGRAM -max_total_time=SECONDS

A block gives back what it made when it ends, and it is a mistake to let any
of it be reached after that. So a program that runs says what the same one
says with each `scratch` taken off its block, or it is refused where it is
compiled with `K0507`, which is right as long as the block may have kept
something. Anything else is a fault: another answer, a stop, a read the
sanitizer refuses, or a refusal with a code that says the compiler is wrong.

One that is refused is compiled again with `KEST_NOBLOCKS=1`, which has the
compiler of the checking build say nothing of blocks. The verifier has to
refuse it by itself then, with `K0411`, or it runs and answers rightly. So each
of the two is held to finding what the other does.

The programs have arrays, arrays in arrays, structs, enums and optionals that
hold them, made in and out of blocks inside one another, and functions that
grow them, fill them, put one into another and hand one back. Each program has
up to four functions of its own beside those, with bodies like that of `main`,
which take several things, of one type or not, and call those before them.
What the things hold
is said after every block, over memory other blocks have used since. Every
fourth one asks the host for two arrays that it kept, itself and through a
function. PROGRAM is `tools/judge.c` in the build that checks itself, which is
that host and judges many programs in one start. It calls those programs again
while they have blocks open: it has a text put into what it kept, and holds an
array that such a call made while all that was in it is put out of there. One
that answers rightly is run once more with a collection at every allocation
(`KEST_WALK_EVERY`).

The third form is for programs of a seed nobody has seen, for as long as it is
told. It takes the arguments of a libFuzzer target, since `fuzz_target.sh` is
what keeps the seed and a program that is wrong out of a public log. Such a
program goes into the directory it is given.
"""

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

HEAD = """module blocks

import std.io

struct Listed {
    name: text
    names: [text]
}

// One that holds others like it, which may hold it: a tree with a way up.
struct Node {
    names: [text]
    next: [Node]
}

struct Bag {
    n: i32
    ys: [i32]
}

enum Kept {
    nothing
    counts([i32], i32)
    words(text, [text])
}

// One that carries a text and no array, so that a slot of it is a text in one
// case and a number in another.
enum Said {
    quiet
    line(text)
}

fn saidOf(t: text, n: i32) -> Said {
    return if n % 2 == 0 -> Said.line(t) else -> Said.quiet
}

fn addSaid(all: [Said], one: Said) {
    push(all, one)
}

fn addEither(all: [Said], t: text, n: i32) {
    let one = Said.quiet
    if n % 2 == 0 {
        one = Said.line(t)
    }
    push(all, one)
}

fn addLine(all: [Said], n: i32) {
    let one = if n % 2 == 0 -> Said.line("made {n} and said") else -> Said.quiet
    push(all, one)
}

fn setSaid(all: [Said], one: Said) no.alloc {
    if len(all) > 0 {
        all[0] = one
    }
}

fn lastSaid(all: [Said], or: Said) -> Said no.alloc {
    if len(all) > 0 {
        return all[len(all) - 1]
    }
    return or
}

fn lineOf(one: Said, or: text) -> text no.alloc {
    return match one {
        line(t) -> t
        quiet -> or
    }
}

// What makes something, puts it away and gives it back, so that one thing is
// reached two ways.
fn rowInto(all: [[text]]) -> [text] {
    let row: [text] = array()
    push(all, row)
    return row
}

fn rowsInto(all: [[[text]]]) -> [[text]] {
    let rows: [[text]] = array()
    push(all, rows)
    return rows
}

fn rowDeep(all: [[[text]]]) -> [text] {
    return rowInto(rowsInto(all))
}

fn rowMaybe(all: [[text]], n: i32) -> [text]? {
    return if n % 3 == 0 -> none else -> rowInto(all)
}

fn listedInto(s: store<Listed>) -> Listed {
    let one = Listed("made and kept", array())
    add(s, one)
    return one
}

fn nodeInto(all: [Node]) -> Node {
    let one = nodeOf(array())
    push(all, one)
    return one
}

// And what puts into that what it was handed.
fn fillRow(all: [[text]], t: text) {
    push(rowInto(all), t)
}

fn fillRows(all: [[[text]]], ts: [text]) {
    push(rowsInto(all), ts)
}

fn fillMaybe(all: [[text]], t: text, n: i32) {
    if let row = rowMaybe(all, n) {
        push(row, t)
    }
}

fn countsInto(all: [[i32]]) -> [i32] {
    let row: [i32] = array()
    push(all, row)
    return row
}

fn bagInto(all: [[i32]], bags: [Bag]) -> Bag {
    let bag = Bag(1, countsInto(all))
    push(bags, bag)
    return bag
}

// Through a value, which says nothing of what it does.
fn countsBy(all: [[i32]], make: fn([[i32]]) -> [i32], n: i32) {
    addCounts(make(all), n)
}

fn wordsBy(all: [[text]], make: fn([[text]]) -> [text], t: text) {
    push(make(all), t)
}

fn rowsBy(all: [[[text]]], make: fn([[[text]]]) -> [[text]], ts: [text]) {
    push(make(all), ts)
}

fn listedBy(s: store<Listed>, make: fn(store<Listed>) -> Listed, t: text) {
    push(make(s).names, t)
}

fn bagBy(all: [[i32]], make: fn([[i32]], [Bag]) -> Bag, n: i32) {
    addCounts(make(all, array()).ys, n)
}

// And out of another table, of which only the texts go along.
fn copyRow(all: [[text]], rows: [[text]]) {
    let row = rowInto(all)
    for ts in rows {
        for t in ts {
            push(row, t)
        }
    }
}

// One new thing at two depths of what is given back, and of what is handed in.
struct Two {
    rows: [[text]]
    more: [[[text]]]
}

fn twoOf(n: i32) -> Two {
    let rows: [[text]] = array()
    return if n % 2 == 0 -> Two(rows, [rows]) else -> Two(rows, [rows, rows])
}

fn nodesOf() -> [Node] {
    let row: [Node] = array()
    return [Node(array(), row), Node(array(), [Node(array(), row)])]
}

fn fillNodes(all: [Node]) {
    let row: [Node] = array()
    push(all, Node(array(), row))
    push(all, Node(array(), [Node(array(), row)]))
}

// What puts away something that it made around what it was handed.
fn putWrapped(all: [[text]], t: text) {
    push(all, [t])
}

fn putRow(all: [[[text]]], ts: [text]) {
    push(all, [ts])
}

fn putName(all: [[text]], l: Listed) {
    push(all, [l.name])
}

fn addCounts(ys: [i32], n: i32) {
    for i in 0..n {
        push(ys, i)
    }
}

fn addWords(ts: [text], n: i32) {
    for i in 0..n {
        push(ts, "word {i} of {n}")
    }
}

fn addWord(ts: [text], t: text) {
    push(ts, t)
}

fn setWord(ts: [text], t: text) no.alloc {
    if len(ts) > 0 {
        ts[0] = t
    }
}

fn setFrom(ts: [text], l: Listed, ys: [i32]) no.alloc {
    if len(ts) > 0 && len(ys) > 0 {
        ts[0] = l.name
        ys[0] = len(l.names)
    }
}

fn addRow(all: [[i32]], ys: [i32]) {
    push(all, ys)
}

fn setRow(all: [[i32]], ys: [i32]) no.alloc {
    if len(all) > 0 {
        all[0] = ys
    }
}

fn growRows(all: [[i32]], n: i32) {
    for ys in all {
        addCounts(ys, n)
    }
}

fn wordRows(all: [[text]], n: i32) {
    for ts in all {
        addWords(ts, n)
    }
}

fn setWordRows(all: [[text]], t: text) no.alloc {
    for ts in all {
        setWord(ts, t)
    }
}

fn moveWord(to: [text], from: [text]) no.alloc {
    if len(to) > 0 && len(from) > 0 {
        to[0] = from[0]
    }
}

fn firstOf(all: [[text]], or: [text]) -> [text] no.alloc {
    if len(all) > 0 {
        return all[0]
    }
    return or
}

// Puts one into the first and writes through the second, which may be the
// first or be reached through it.
fn layIn(all: [[text]], other: [[text]], ts: [text], n: i32) {
    if len(all) > 0 {
        all[0] = ts
    }
    if len(other) > 0 && len(other[0]) > 0 {
        other[0][0] = "laid {n} and made"
    }
}

fn layOne(all: [[text]], one: [[text]], ts: [text], t: text) no.alloc {
    if len(all) > 0 {
        all[0] = ts
    }
    for each in one {
        setWord(each, t)
    }
}

fn moveInRows(all: [[text]], from: [text]) no.alloc {
    for ts in all {
        moveWord(ts, from)
    }
}

// Those that call themselves, or one another: what each gives back or puts
// where is what the others do.
fn sameAgain(ts: [text], n: i32) -> [text] no.alloc {
    if n > 0 {
        return sameAgain(ts, n - 1)
    }
    return ts
}

fn fillAgain(ts: [text], n: i32) -> [text] {
    if n > 0 {
        setWord(fillAgain(ts, n - 1), "again {n} times over")
    }
    return ts
}

fn copyAgain(ts: [text], n: i32) -> [text] {
    if n > 0 {
        let all = copyAgain(ts, n - 1)
        push(all, "again {n} times over")
        return all
    }
    return copied(ts)
}

fn swapAgain(a: [text], b: [text], n: i32) no.alloc {
    if n > 0 {
        swapAgain(b, a, n - 1)
        return
    }
    moveWord(a, b)
}

fn thisWay(a: [text], b: [text], n: i32) -> [text] no.alloc {
    if n > 0 {
        return thatWay(b, a, n - 1)
    }
    return a
}

fn thatWay(a: [text], b: [text], n: i32) -> [text] no.alloc {
    return thisWay(b, a, n)
}

fn pingWord(ts: [text], n: i32) {
    if n > 0 {
        setWord(pongWord(ts, n - 1), "ping {n} and pong")
    }
}

fn pongWord(ts: [text], n: i32) -> [text] {
    pingWord(ts, n)
    return ts
}

// Through a function that is a value: a name for one, one that is handed over,
// and one of two, however it was picked.
fn byName(ts: [text], n: i32) {
    let f = addWords
    f(ts, n)
}

fn byValue(f: fn([text], text), ts: [text], t: text) {
    f(ts, t)
}

fn setOrAdd(ts: [text], t: text, n: i32) {
    let f = if n % 2 == 0 -> addWord else -> setWord
    f(ts, t)
}

fn eachWay(ts: [text], t: text, n: i32) {
    let all = [ignoredWord]
    if n % 2 == 0 {
        all[0] = setWord
    }
    push(all, addWord)
    for f in all {
        f(ts, t)
    }
}

fn ignoredWord(ts: [text], t: text) {
    if len(ts) == len(t) {
        return
    }
}

fn pickedBy(ts: [text], n: i32) -> [text] {
    let f = if n % 2 == 0 -> copied else -> sameWords
    return f(ts)
}

fn listedIn(l: Listed) no.alloc {
    setWord(l.names, l.name)
}

fn growKept(k: Kept, n: i32) {
    match k {
        counts(ys, m) {
            addCounts(ys, n + m)
        }
        words(t, ts) {
            addWord(ts, t)
        }
        nothing {
        }
    }
}

fn sameCounts(ys: [i32]) -> [i32] no.alloc {
    return ys
}

fn sameWords(ts: [text]) -> [text] no.alloc {
    return ts
}

fn namesOf(l: Listed) -> [text] no.alloc {
    return l.names
}

fn countsOf(b: Bag) -> [i32] no.alloc {
    return b.ys
}

fn wordOf(ts: [text]) -> text no.alloc {
    if len(ts) > 0 {
        return ts[len(ts) - 1]
    }
    return "none"
}

fn copied(ts: [text]) -> [text] {
    let into: [text] = array()
    for t in ts {
        push(into, t)
    }
    return into
}

fn storeOf(l: Listed) -> store<Listed> {
    let s: store<Listed> = store(1)
    let _ = add(s, l)
    return s
}

fn addListed(s: store<Listed>, l: Listed) {
    for i in 0..3 {
        let _ = add(s, l)
    }
}

fn addMade(s: store<Listed>, n: i32) {
    let _ = add(s, Listed("made {n}", ["in {n}"]))
}

fn setListed(s: store<Listed>, l: Listed) no.alloc {
    for r in s {
        let _ = set(s, r, l)
    }
}

fn wordsIn(s: store<Listed>, or: [text]) -> [text] no.alloc {
    for r in s {
        if let l = get(s, r) {
            return l.names
        }
    }
    return or
}

// New lists of things that were there before, and of one that is newer or not.
fn rowsWith(s: store<Listed>, or: [text]) -> [[text]] {
    let all = [or]
    for r in s {
        if let l = get(s, r) {
            push(all, l.names)
        }
    }
    return all
}

fn rowsOver(s: store<Listed>, or: [text], n: i32) -> [[text]] {
    let all = [or]
    for i in 0..n {
        all = rowsWith(s, all[len(all) - 1])
    }
    return all
}

// And what is two and three in.
fn wordsDeep(all: [[[text]]], or: [text]) -> [text] no.alloc {
    if len(all) > 0 && len(all[0]) > 0 {
        return all[0][0]
    }
    return or
}

fn rowsDeep(all: [[[text]]], or: [text]) -> [[text]] {
    return [wordsDeep(all, or), or]
}

fn wordsOrNew(all: [[[text]]]) -> [text] {
    if len(all) > 0 && len(all[0]) > 0 {
        return all[0][0]
    }
    return array()
}

fn wordsFurther(all: [[[[text]]]]) -> [text] {
    return if len(all) > 0 -> wordsOrNew(all[0]) else -> array()
}

fn layOut(all: [[[text]]], into: [[text]]) {
    push(into, wordsOrNew(all))
}

fn setDeep(all: [[[text]]], ts: [text], t: text) {
    if len(all) > 0 && len(all[0]) > 0 {
        setWord(all[0][0], t)
        all[0][0] = ts
    }
}

// Rings, of as many as they are handed and through what those hold.
fn tie(a: Node, b: Node) {
    push(a.next, b)
    push(b.next, a)
}

fn ring(a: Node, b: Node, c: Node) {
    push(a.next, b)
    push(b.next, c)
    push(c.next, a)
}

fn nodeOf(ts: [text]) -> Node {
    return Node(ts, array())
}

fn nextOf(a: Node, n: i32) -> Node no.alloc {
    let at = a
    for i in 0..n {
        if len(at.next) > 0 {
            at = at.next[len(at.next) - 1]
        }
    }
    return at
}

fn setNext(a: Node, t: text) no.alloc {
    for b in a.next {
        setWord(b.names, t)
    }
}

fn addNext(a: Node, ts: [text]) {
    push(nextOf(a, 2).next, Node(ts, [a]))
}

fn saidNode(a: Node, deep: i32) -> i32 no.alloc {
    let all = saidWords(a.names) + len(a.next)
    if deep > 0 {
        for b in a.next {
            all = (all * 31 + saidNode(b, deep - 1)) % 1000003
        }
    }
    return all
}

fn keptOf(l: Listed, ts: [text], n: i32) -> Kept {
    if n % 2 == 0 {
        return Kept.words(l.name, l.names)
    }
    return Kept.words("kept", ts)
}

fn listedOf(all: [[text]], l: Listed) -> Listed no.alloc {
    if len(all) > 0 {
        return Listed(l.name, all[len(all) - 1])
    }
    return l
}

fn saidCounts(ys: [i32]) -> i32 no.alloc {
    let all = len(ys)
    for y in ys {
        all = (all * 31 + y) % 1000003
    }
    return all
}

fn saidWords(ts: [text]) -> i32 no.alloc {
    let all = len(ts)
    for t in ts {
        for c in t {
            all = (all * 31 + i32(c)) % 1000003
        }
    }
    return all
}

fn saidStore(s: store<Listed>) -> i32 no.alloc {
    let all = len(s)
    for r in s {
        if let l = get(s, r) {
            all = (all * 31 + saidWords(l.names) + len(l.name)) % 1000003
        }
    }
    return all
}

fn saidKept(k: Kept) -> i32 no.alloc {
    return match k {
        counts(ys, m) -> saidCounts(ys) + m
        words(t, ts) -> saidWords(ts) + len(t)
        nothing -> 0
    }
}

fn saidLines(all: [Said]) -> i32 no.alloc {
    let sum = len(all)
    for one in all {
        for c in lineOf(one, "quiet") {
            sum = (sum * 31 + i32(c)) % 1000003
        }
    }
    return sum
}

fn churned(n: i32) -> i32 {
    let all = 0
    for k in 0..4 {
        scratch {
            let words: [text] = array()
            let counts: [i32] = array()
            for i in 0..n {
                push(words, "other {i} {k}")
                push(counts, 777)
            }
            all += len(words) + len(counts)
        }
    }
    return all
}

"""

# Which types there are, and whether a value of one can be asked for by an
# index or walked.
COUNTS, WORDS, ROWS, WORDROWS = "[i32]", "[text]", "[[i32]]", "[[text]]"
DEEP = "[[[text]]]"
NODES = "[Node]"
SAIDS = "[Said]"
STORE = "store<Listed>"
TYPES = ["text", COUNTS, WORDS, ROWS, WORDROWS, "Listed", "Bag", "Kept",
         STORE, DEEP, "Node", NODES, "Said", SAIDS]
OF = {COUNTS: "i32", WORDS: "text", ROWS: COUNTS, WORDROWS: WORDS,
      DEEP: WORDROWS, NODES: "Node", SAIDS: "Said"}


KEPT = """
extern fn Shelf.keep(ts: [text], all: [[text]])

extern fn Shelf.words() -> [text]

extern fn Shelf.rows() -> [[text]]

extern fn Shelf.note(t: text)

extern fn Shelf.hold(t: text)

// What the host calls while it is called itself.
fn noted(ts: [text], t: text) {
    if len(ts) < 3 {
        push(ts, "noted {t}")
        return
    }
    ts[0] = ts[1]
    ts[1] = ts[2]
    ts[2] = "and {t}"
}

fn peeks(ts: [text]) -> [text] {
    let held: [text] = array()
    for t in ts {
        push(held, t)
    }
    return held
}

fn told(ts: [text]) {
    io.print("held {saidWords(ts)}")
    for t in ts {
        io.print(t)
    }
}

fn shelfWords() -> [text] {
    return Shelf.words()
}

fn shelfFirst(or: [text]) -> [text] {
    for ts in Shelf.rows() {
        return ts
    }
    return or
}

fn shelfFill(n: i32) {
    for ts in Shelf.rows() {
        addWords(ts, n)
    }
}

fn shelfSet(t: text) {
    setWord(Shelf.words(), t)
}

// And through others, which hand it on or make what is put there.
fn shelfThrough(t: text, n: i32) {
    if n > 0 {
        shelfThrough(t, n - 1)
        return
    }
    shelfSet(t)
}

fn shelfMade(n: i32) {
    shelfThrough("made {n} for the shelf", n % 3)
}

fn shelfRow(ts: [text]) {
    let all = Shelf.rows()
    if len(all) > 0 {
        all[0] = ts
    }
}

// Through one of two functions, of which only the other reaches the shelf.
fn shelfNever(t: text) {
    if len(t) == 0 {
        return
    }
}

fn shelfMaybe(t: text, n: i32) {
    let f = if n % 2 == 0 -> shelfNever else -> shelfSet
    f(t)
}

fn shelfListed(t: text, n: i32) {
    let all = [shelfNever, shelfSet]
    all[n % 2](t)
}

"""


# What a case of an enum made at random may carry, how each is said, and one to
# start from.
CARRIED = {"i32": ("%s", "n"), "text": ("len(%s)", '"c{n}"'),
           WORDS: ("saidWords(%s)", '["c{n}"]'),
           "Listed": ("saidWords(%s.names) + len(%s.name)", 'Listed("c", ["c{n}"])'),
           "Said": ("saidLines([%s])", 'Said.line("c{n}")'),
           "Kept": ("saidKept(%s)", "Kept.nothing")}
ANY, ANYS, HOLDS = "Any", "[Any]", "Holds"
OF[ANYS] = ANY


class Program:
    def __init__(self, seed):
        self.pick = random.Random(seed)
        # An enum of its own: what each of its cases carries.
        self.cases = [[self.pick.choice(list(CARRIED))
                       for _ in range(self.pick.choice([0, 1, 1, 2]))]
                      for _ in range(self.pick.randint(2, 4))]
        self.types = TYPES + [ANY, ANYS, HOLDS]
        self.hosted = seed % 4 == 0
        # Whether the host has been handed what it gives back.
        self.shelved = False
        self.named = 0
        self.lines = []
        # What the two that put one of two into an array take beside it.
        self.either = []
        # Its own functions: a name, what it takes and what it gives back.
        self.own = []

    def any(self, names, deep):
        """A value of its own enum, in one of its cases."""
        which = self.pick.randrange(len(self.cases))
        carries = self.cases[which]
        if not carries:
            return "Any.c%d" % which
        return "Any.c%d(%s)" % (which, ", ".join(
            CARRIED[kind][1] if deep >= 3 or kind == "i32"
            else self.value(names, kind, deep + 1) for kind in carries))

    def enum(self):
        """Its own enum, what puts one into an array from everywhere that one
        may be, and what says all that it holds."""
        lines = ["enum Any {"]
        for at, carries in enumerate(self.cases):
            lines.append("    c%d%s" % (at, "(%s)" % ", ".join(carries)
                                        if carries else ""))
        lines += ["}", "", "struct Holds {", "    name: text", "    one: Any",
                  "}", "", "fn putAny(all: [Any], one: Any) {",
                  "    push(all, one)", "}", "",
                  "fn putHeld(all: [Any], from: Holds) {",
                  "    push(all, from.one)", "}", "",
                  "fn putLast(all: [Any], from: [Any]) {",
                  "    if len(from) > 0 {",
                  "        push(all, from[len(from) - 1])", "    }", "}", "",
                  "fn setAny(all: [Any], one: Any) no.alloc {",
                  "    if len(all) > 0 {", "        all[0] = one", "    }",
                  "}", "",
                  "fn anyOf(all: [Any], or: Any) -> Any no.alloc {",
                  "    return if len(all) > 0 -> all[0] else -> or", "}", ""]
        # One of two of its cases, made there or of what it is handed.
        for way in range(2):
            two = [self.pick.randrange(len(self.cases)) for _ in range(2)]
            takes, made = [], []
            for which in two:
                gives = []
                for kind in self.cases[which]:
                    if way == 0 or kind == "i32":
                        gives.append(CARRIED[kind][1])
                    else:
                        gives.append("a%d" % len(takes))
                        takes.append(kind)
                made.append("Any.c%d%s" % (which, "(%s)" % ", ".join(gives)
                                           if gives else ""))
            self.either.append(takes)
            lines += ["fn putEither%d(all: [Any], n: i32%s) {" %
                      (way, "".join(", a%d: %s" % it
                                    for it in enumerate(takes))),
                      "    let one = if n %% 2 == 0 -> %s else -> %s" %
                      tuple(made), "    push(all, one)", "}", ""]
        lines += ["fn saidAny(one: Any) -> i32 {", "    let n = 1",
                  "    let sum = 0", "    match one {"]
        for at, carries in enumerate(self.cases):
            names = ["a%d" % k for k in range(len(carries))]
            lines.append("        c%d%s {" % (at, "(%s)" % ", ".join(names)
                                              if names else ""))
            for name, kind in zip(names, carries):
                said = CARRIED[kind][0]
                lines.append("            sum += " +
                             said % ((name,) * said.count("%s")))
            lines += ["            sum += %d" % at, "        }"]
        lines += ["    }", "    return sum + n", "}", "",
                  "fn saidAnys(all: [Any]) -> i32 {", "    let sum = len(all)",
                  "    for one in all {",
                  "        sum = (sum * 31 + saidAny(one)) % 1000003", "    }",
                  "    return sum", "}", ""]
        return "\n".join(lines) + "\n"

    def name(self, what):
        self.named += 1
        return "%s%d" % (what, self.named)

    def of(self, names, kind):
        return [name for name, its in names if its == kind]

    def value(self, names, kind, deep=0):
        """An expression of a type, most often one that is there already."""
        pick = self.pick
        here = self.of(names, kind)
        if here and pick.random() < (0.55 if deep == 0 else 0.75):
            return pick.choice(here)
        ways = []
        if deep < 2:
            for name, its in names:
                if its == "Listed" and kind in (WORDS, "text"):
                    ways.append(name + (".names" if kind == WORDS else ".name"))
                if its == "Node" and kind in (WORDS, NODES):
                    ways.append(name + (".names" if kind == WORDS else ".next"))
                if its == "Bag" and kind == COUNTS:
                    ways.append(name + ".ys")
            if kind == COUNTS:
                ways.append("sameCounts(%s)" % self.value(names, COUNTS, deep + 1))
                ways.append("countsOf(%s)" % self.value(names, "Bag", deep + 1))
            if kind == WORDS:
                ways.append("sameWords(%s)" % self.value(names, WORDS, deep + 1))
                ways.append("namesOf(%s)" % self.value(names, "Listed", deep + 1))
                ways.append("copied(%s)" % self.value(names, WORDS, deep + 1))
                ways.append("firstOf(%s, %s)" %
                            (self.value(names, WORDROWS, deep + 1),
                             self.value(names, WORDS, deep + 1)))
                ways.append("wordsIn(%s, %s)" %
                            (self.value(names, STORE, deep + 1),
                             self.value(names, WORDS, deep + 1)))
            if kind == WORDS:
                ways.append("%s(%s, %d)" %
                            (pick.choice(["sameAgain", "copyAgain", "fillAgain"]),
                             self.value(names, WORDS, deep + 1), pick.randint(0, 2)))
                ways.append("pickedBy(%s, %d)" %
                            (self.value(names, WORDS, deep + 1), pick.randint(0, 1)))
                ways.append("thisWay(%s, %s, %d)" %
                            (self.value(names, WORDS, deep + 1),
                             self.value(names, WORDS, deep + 1), pick.randint(0, 2)))
            if kind == WORDS:
                ways.append("rowInto(%s)" % self.value(names, WORDROWS, deep + 1))
                ways.append("rowDeep(%s)" % self.value(names, DEEP, deep + 1))
            if kind == WORDROWS:
                ways.append("rowsInto(%s)" % self.value(names, DEEP, deep + 1))
            if kind in (WORDS, WORDROWS):
                ways.append("%s(%s, %s)" %
                            ("wordsDeep" if kind == WORDS else "rowsDeep",
                             self.value(names, DEEP, deep + 1),
                             self.value(names, WORDS, deep + 1)))
            if kind == WORDROWS:
                ways.append("rowsWith(%s, %s)" %
                            (self.value(names, STORE, deep + 1),
                             self.value(names, WORDS, deep + 1)))
                ways.append("rowsOver(%s, %s, %d)" %
                            (self.value(names, STORE, deep + 1),
                             self.value(names, WORDS, deep + 1), pick.randint(0, 2)))
            if kind == "Node":
                ways.append("nodeInto(%s)" % self.value(names, NODES, deep + 1))
                ways.append("nextOf(%s, %d)" %
                            (self.value(names, "Node", deep + 1), pick.randint(1, 3)))
            if kind == "Kept":
                ways.append("keptOf(%s, %s, %d)" %
                            (self.value(names, "Listed", deep + 1),
                             self.value(names, WORDS, deep + 1), pick.randint(1, 2)))
            if kind == "Listed":
                ways.append("listedInto(%s)" % self.value(names, STORE, deep + 1))
                ways.append("listedOf(%s, %s)" %
                            (self.value(names, WORDROWS, deep + 1),
                             self.value(names, "Listed", deep + 1)))
            if self.shelved and kind == WORDS:
                ways.append("Shelf.words()")
                ways.append("shelfWords()")
                ways.append("shelfFirst(%s)" % self.value(names, WORDS, deep + 1))
            if self.shelved and kind == WORDROWS:
                ways.append("Shelf.rows()")
            if kind == "text":
                ways.append("wordOf(%s)" % self.value(names, WORDS, deep + 1))
                ways.append("lineOf(%s, %s)" %
                            (self.value(names, "Said", deep + 1),
                             self.value(names, "text", deep + 1)))
            if kind == ANY:
                ways += [name + ".one" for name, its in names if its == HOLDS]
                ways.append("anyOf(%s, %s)" % (self.value(names, ANYS, deep + 1),
                                               self.value(names, ANY, deep + 1)))
            if kind == "Said":
                ways.append("saidOf(%s, %d)" %
                            (self.value(names, "text", deep + 1), pick.randint(1, 2)))
                ways.append("lastSaid(%s, %s)" %
                            (self.value(names, SAIDS, deep + 1),
                             self.value(names, "Said", deep + 1)))
            ways += [self.called(names, own, deep + 1) for own in self.own
                     if own[2] == kind]
        if ways and pick.random() < 0.6:
            return pick.choice(ways)
        n = pick.randint(1, 9)
        if kind == "text":
            return pick.choice(['"kept"', '"made {n + %d} here"' % n,
                                '"a longer one, made {n * %d} here"' % n])
        if kind == COUNTS:
            return "[%d, %d]" % (n, n + 1)
        if kind == ANY:
            return self.any(names, deep)
        if kind == ANYS:
            return "[%s]" % self.any(names, deep + 1)
        if kind == HOLDS:
            return "Holds(%s, %s)" % ('"h{n}"' if deep >= 3 else
                                      self.value(names, "text", deep + 1),
                                      self.any(names, deep + 1))
        if deep >= 3:
            # Something of each without another level of it.
            return {WORDS: '["w{n}"]', ROWS: "[[n, 1]]",
                    WORDROWS: '[["w{n}"]]', DEEP: '[[["w{n}"]]]', "Listed": 'Listed("l", ["w{n}"])',
                    "Node": 'nodeOf(["w{n}"])', NODES: '[nodeOf(["w{n}"])]',
                    "Bag": "Bag(n, [n])", "Kept": "Kept.nothing",
                    "Said": 'Said.line("w{n}")', SAIDS: '[Said.line("w{n}")]',
                    STORE: 'storeOf(Listed("s", ["w{n}"]))'}[kind]
        if kind == WORDS:
            return "[%s, %s]" % (self.value(names, "text", deep + 1),
                                 self.value(names, "text", deep + 1))
        if kind == "Node":
            return "nodeOf(%s)" % self.value(names, WORDS, deep + 1)
        if kind == "Said":
            return "Said.line(%s)" % self.value(names, "text", deep + 1)
        if kind in (ROWS, WORDROWS, DEEP, NODES, SAIDS):
            return "[%s]" % self.value(names, OF[kind], deep + 1)
        if kind == "Listed":
            return "Listed(%s, %s)" % (self.value(names, "text", deep + 1),
                                       self.value(names, WORDS, deep + 1))
        if kind == STORE:
            return "storeOf(%s)" % self.value(names, "Listed", deep + 1)
        if kind == "Bag":
            return "Bag(%d, %s)" % (n, self.value(names, COUNTS, deep + 1))
        if pick.random() < 0.5:
            return "Kept.counts(%s, %d)" % (self.value(names, COUNTS, deep + 1), n)
        return "Kept.words(%s, %s)" % (self.value(names, "text", deep + 1),
                                       self.value(names, WORDS, deep + 1))

    def say(self, indent, line):
        self.lines.append("    " * indent + line)

    def made(self, indent, names, kind):
        name = self.name("v")
        what = self.value(names, kind)
        if self.pick.random() < 0.2:
            # One of two, which may be the host's and the program's.
            what = "if n %% 2 == 0 -> %s else -> %s" % (
                what, self.value(names, kind))
        self.say(indent, "let %s: %s = %s" % (name, kind, what))
        names.append((name, kind))

    def handed(self, names, kinds, deep=0):
        """What a call is handed, now and then one thing for two parameters."""
        given = {}
        said = []
        for kind in kinds:
            if kind not in given or self.pick.random() < 0.6:
                given[kind] = self.value(names, kind, deep)
            said.append(given[kind])
        return ", ".join(said)

    def called(self, names, own, deep=0):
        return "%s(%s)" % (own[0], self.handed(names, own[1], deep))

    def function(self):
        """One that takes several things and does to them what `main` does."""
        pick = self.pick
        kinds = [pick.choice([WORDS, WORDS, COUNTS, WORDROWS, "Listed", "Kept",
                              STORE, "text", DEEP, "Node", "Said",
                              SAIDS, ANY, ANYS, HOLDS]) for _ in range(pick.randint(2, 4))]
        names = [(self.name("p"), kind) for kind in kinds]
        gives = pick.choice([None, None, WORDS, WORDROWS, "Listed", "text"])
        name = self.name("own")
        above, self.lines = self.lines, []
        self.say(0, "fn %s(%s)%s {" %
                 (name, ", ".join("%s: %s" % it for it in names),
                  " -> " + gives if gives else ""))
        self.say(1, "let n = %d" % pick.randint(1, 5))
        self.body(1, names, 1, 1, 3)
        if gives:
            self.say(1, "return " + self.value(names, gives))
        self.say(0, "}")
        self.say(0, "")
        self.lines = above + self.lines
        self.own.append((name, kinds, gives))

    def call(self, names):
        v = lambda kind: self.value(names, kind)
        plain = [own for own in self.own if own[2] is None]
        if plain and self.pick.random() < 0.5:
            return self.called(names, self.pick.choice(plain))
        many = self.pick.choice([1, 3, 40, 200])
        hosted = [
            lambda: "shelfFill(%d)" % many,
            lambda: "shelfSet(%s)" % v("text"),
            lambda: "shelfThrough(%s, %d)" % (v("text"), many % 3),
            lambda: "shelfMade(%d)" % many,
            lambda: "shelfRow(%s)" % v(WORDS),
            lambda: "shelfMaybe(%s, %d)" % (v("text"), many % 4),
            lambda: "shelfListed(%s, %d)" % (v("text"), many % 4),
        ] + [lambda: "Shelf.note(%s)" % v("text")] * 2 + [
            lambda: "Shelf.hold(%s)" % v("text")] * 4 if self.shelved else []
        return self.pick.choice(hosted + [
            lambda: "setFrom(%s, %s, %s)" % (v(WORDS), v("Listed"), v(COUNTS)),
            lambda: "layIn(%s, %d)" %
            (self.handed(names, [WORDROWS, WORDROWS, WORDS]), many),
            lambda: "layOne(%s)" %
            self.handed(names, [WORDROWS, WORDROWS, WORDS, "text"]),
            lambda: "moveWord(%s, %s)" % (v(WORDS), v(WORDS)),
            lambda: "moveInRows(%s, %s)" % (v(WORDROWS), v(WORDS)),
            lambda: "swapAgain(%s, %s, %d)" % (v(WORDS), v(WORDS), len(names) % 3),
            lambda: "pingWord(%s, %d)" % (v(WORDS), many % 5),
            lambda: "addCounts(%s, %d)" % (v(COUNTS), many),
            lambda: "addWords(%s, %d)" % (v(WORDS), many),
            lambda: "addWord(%s, %s)" % (v(WORDS), v("text")),
            lambda: "setWord(%s, %s)" % (v(WORDS), v("text")),
            lambda: "addRow(%s, %s)" % (v(ROWS), v(COUNTS)),
            lambda: "setRow(%s, %s)" % (v(ROWS), v(COUNTS)),
            lambda: "growRows(%s, %d)" % (v(ROWS), many),
            lambda: "wordRows(%s, %d)" % (v(WORDROWS), many),
            lambda: "setWordRows(%s, %s)" % (v(WORDROWS), v("text")),
            lambda: "setDeep(%s, %s, %s)" % (v(DEEP), v(WORDS), v("text")),
            lambda: "byName(%s, %d)" % (v(WORDS), many),
            lambda: "byValue(%s, %s, %s)" %
            (self.pick.choice(["addWord", "setWord"]), v(WORDS), v("text")),
            lambda: "setOrAdd(%s, %s, %d)" % (v(WORDS), v("text"), many % 4),
            lambda: "eachWay(%s, %s, %d)" % (v(WORDS), v("text"), many % 4),
            lambda: "tie(%s, %s)" % (v("Node"), v("Node")),
            lambda: "ring(%s)" % self.handed(names, ["Node"] * 3),
            lambda: "setNext(%s, %s)" % (v("Node"), v("text")),
            lambda: "addNext(%s, %s)" % (v("Node"), v(WORDS)),
            lambda: "listedIn(%s)" % v("Listed"),
            lambda: "growKept(%s, %d)" % (v("Kept"), many),
            lambda: "putAny(%s, %s)" % (v(ANYS), v(ANY)),
            lambda: "putHeld(%s, %s)" % (v(ANYS), v(HOLDS)),
            lambda: "putLast(%s, %s)" % (v(ANYS), v(ANYS)),
            lambda: "setAny(%s, %s)" % (v(ANYS), v(ANY)),
            lambda: "putEither0(%s, %d)" % (v(ANYS), many % 4),
            lambda: "putEither1(%s, %d%s)" %
            (v(ANYS), many % 4, "".join(", " + v(kind)
                                        for kind in self.either[1])),
            lambda: "copyRow(%s, %s)" % (v(WORDROWS), v(WORDROWS)),
            lambda: "countsBy(%s, countsInto, %d)" % (v(ROWS), many),
            lambda: "bagBy(%s, bagInto, %d)" % (v(ROWS), many),
            lambda: "wordsBy(%s, rowInto, %s)" % (v(WORDROWS), v("text")),
            lambda: "rowsBy(%s, rowsInto, %s)" % (v(DEEP), v(WORDS)),
            lambda: "listedBy(%s, listedInto, %s)" % (v(STORE), v("text")),
            lambda: "fillRow(%s, %s)" % (v(WORDROWS), v("text")),
            lambda: "fillRows(%s, %s)" % (v(DEEP), v(WORDS)),
            lambda: "fillMaybe(%s, %s, %d)" % (v(WORDROWS), v("text"), many % 4),
            lambda: "putWrapped(%s, %s)" % (v(WORDROWS), v("text")),
            lambda: "putRow(%s, %s)" % (v(DEEP), v(WORDS)),
            lambda: "putName(%s, %s)" % (v(WORDROWS), v("Listed")),
            lambda: "addSaid(%s, %s)" % (v(SAIDS), v("Said")),
            lambda: "addEither(%s, %s, %d)" % (v(SAIDS), v("text"), many % 4),
            lambda: "addLine(%s, %d)" % (v(SAIDS), many),
            lambda: "setSaid(%s, %s)" % (v(SAIDS), v("Said")),
            lambda: "addListed(%s, %s)" % (v(STORE), v("Listed")),
            lambda: "addMade(%s, %d)" % (v(STORE), many),
            lambda: "setListed(%s, %s)" % (v(STORE), v("Listed")),
        ])()

    def two_ways(self, indent, names):
        """What a call made and put away, filled by what it gave back and read
        from where it was put."""
        pick = self.pick
        v = lambda kind: self.value(names, kind)
        all, one = self.name("all"), self.name("one")
        made = '"made {n + %d} here"' % pick.randint(1, 9)
        if pick.random() < 0.3:
            self.say(indent, "let %s: [Node] = %s" %
                     (all, pick.choice(["array()", v(NODES)])))
            self.say(indent, "let %s = nodeInto(%s)" % (one, all))
            self.say(indent, "push(%s.next, %s)" % (one, v("Node")))
            self.say(indent, "push(%s[len(%s) - 1].next[0].names, %s)" %
                     (all, all, made))
            return
        self.say(indent, "let %s: [[[text]]] = %s" %
                 (all, pick.choice(["array()", v(DEEP)])))
        words = v(WORDS)
        way = pick.randrange(3)
        if way == 0:
            self.say(indent, "fillRows(%s, %s)" % (all, words))
        else:
            make = "rowsInto"
            if way == 2:
                make = self.name("f")
                self.say(indent, "let %s = rowsInto" % make)
            self.say(indent, "let %s = %s(%s)" % (one, make, all))
            self.say(indent, "push(%s, %s)" % (one, words))
        self.say(indent, "push(%s[len(%s) - 1][0], %s)" % (all, all, made))

    def two_depths(self, indent, names):
        """One thing that a call made, at two depths of what it gives back or
        fills: something goes in by the one and is written to by the other."""
        pick = self.pick
        one = self.name("one")
        made = '"made {n + %d} here"' % pick.randint(1, 9)
        if pick.random() < 0.4:
            before = self.of(names, WORDS)
            words = before[0] if before else self.value(names, WORDS)
            self.say(indent, "let %s = twoOf(n)" % one)
            ways = ["%s.rows" % one, "%s.more[0]" % one]
            pick.shuffle(ways)
            self.say(indent, "push(%s, %s)" % (ways[0], words))
            self.say(indent, "push(%s[0], %s)" % (ways[1], made))
            return
        if pick.random() < 0.5:
            self.say(indent, "let %s = nodesOf()" % one)
        else:
            self.say(indent, "let %s: [Node] = array()" % one)
            self.say(indent, "fillNodes(%s)" % one)
        before = self.of(names, "Node")
        node = before[0] if before else self.value(names, "Node")
        ways = ["%s[0].next" % one, "%s[1].next[0].next" % one]
        pick.shuffle(ways)
        self.say(indent, "push(%s, %s)" % (ways[0], node))
        self.say(indent, "push(%s[0].names, %s)" % (ways[1], made))
    def from_within(self, indent, names):
        """What was there before, deep in something new that a call is handed,
        and filled where the call brings it out."""
        pick = self.pick
        before = self.of(names, WORDROWS)
        rows = before[0] if before else self.value(names, WORDROWS)
        one = self.name("one")
        made = '"made {n + %d} here"' % pick.randint(1, 9)
        way = pick.randrange(4)
        if way == 0:
            self.say(indent, "let %s = wordsOrNew([%s])" % (one, rows))
        elif way == 1:
            self.say(indent, "let %s = wordsFurther([[%s]])" % (one, rows))
        elif way == 2:
            self.say(indent, "let %s = rowsDeep([%s], [%s])[0]" %
                     (one, rows, self.value(names, "text")))
        else:
            into = self.name("into")
            self.say(indent, "let %s: [[text]] = array()" % into)
            self.say(indent, "layOut([%s], %s)" % (rows, into))
            self.say(indent, "let %s = %s[0]" % (one, into))
        self.say(indent, "push(%s, %s)" % (one, made))

    def statement(self, indent, names, blocks, deep):
        pick = self.pick
        if pick.random() < 0.03:
            self.two_ways(indent, names)
            return
        if pick.random() < 0.02:
            self.two_depths(indent, names)
            return
        if pick.random() < 0.02:
            self.from_within(indent, names)
            return
        way = pick.random()
        if way < 0.22:
            self.made(indent, names, pick.choice(self.types))
        elif way < 0.44:
            self.say(indent, self.call(names))
        elif way < 0.54:
            kind = pick.choice([COUNTS, WORDS, ROWS, WORDROWS, DEEP, NODES,
                                SAIDS, ANYS])
            into = self.value(names, kind)
            what = "n" if kind == COUNTS else self.value(names, OF[kind])
            if pick.random() < 0.5:
                self.say(indent, "push(%s, %s)" % (into, what))
            elif self.of(names, kind):
                into = pick.choice(self.of(names, kind))
                self.say(indent, "if len(%s) > 0 {" % into)
                self.say(indent + 1, "%s[0] = %s" % (into, what))
                self.say(indent, "}")
        elif way < 0.64:
            # A name set again, to something as old as it or not.
            if names:
                name, kind = pick.choice(names)
                self.say(indent, "%s = %s" % (name, self.value(names, kind)))
        elif deep >= 3:
            self.say(indent, "n += 1")
        elif way < 0.74 and blocks < 3:
            self.say(indent, "scratch {")
            self.body(indent + 1, list(names), blocks + 1, deep + 1)
            self.say(indent, "}")
            self.say(indent, "n += churned(%d)" % pick.choice([3, 30]))
        elif way < 0.82:
            kind = pick.choice([ROWS, WORDROWS, DEEP])
            one = self.name("one")
            self.say(indent, "for %s in %s {" % (one, self.value(names, kind)))
            self.body(indent + 1, names + [(one, OF[kind])], blocks, deep + 1, 2)
            self.say(indent, "}")
        elif way < 0.88:
            kind = pick.choice([ROWS, WORDROWS, WORDS, DEEP, NODES])
            one = self.name("last")
            self.say(indent, "if let %s = pop(%s) {" % (one,
                                                        self.value(names, kind)))
            self.body(indent + 1, names + [(one, OF[kind])], blocks, deep + 1, 2)
            self.say(indent, "}")
        elif way < 0.93:
            ys, ts, t, m = (self.name(what)
                            for what in ("ys", "ts", "t", "m"))
            self.say(indent, "match %s {" % self.value(names, "Kept"))
            self.say(indent + 1, "counts(%s, %s) {" % (ys, m))
            self.body(indent + 2, names + [(ys, COUNTS)], blocks, deep + 1, 1)
            self.say(indent + 2, "n += %s" % m)
            self.say(indent + 1, "}")
            self.say(indent + 1, "words(%s, %s) {" % (t, ts))
            self.body(indent + 2, names + [(t, "text"), (ts, WORDS)], blocks,
                      deep + 1, 1)
            self.say(indent + 1, "}")
            self.say(indent + 1, "nothing {")
            self.say(indent + 1, "}")
            self.say(indent, "}")
        elif way < 0.97:
            turn = self.name("i")
            self.say(indent, "for %s in 0..2 {" % turn)
            self.body(indent + 1, list(names), blocks, deep + 1, 3)
            self.say(indent + 1, "n += %s" % turn)
            self.say(indent, "}")
        else:
            self.say(indent, "if n %% %d == 0 {" % pick.randint(1, 3))
            self.body(indent + 1, list(names), blocks, deep + 1, 2)
            self.say(indent, "}")

    def body(self, indent, names, blocks, deep, most=4):
        for _ in range(self.pick.randint(1, most)):
            self.statement(indent, names, blocks, deep)

    def text(self):
        """The program, with its blocks and with each made a plain one."""
        own = self.enum()
        for _ in range(self.pick.randint(0, 4)):
            self.function()
        functions, self.lines = "\n".join(self.lines), []
        names = []
        for kind in (COUNTS, WORDS):
            self.made(1, names, kind)
        for _ in range(self.pick.randint(1, 3)):
            self.made(1, names, self.pick.choice(self.types))
        kept = list(names)
        if self.hosted:
            words = self.of(names, WORDS)[0]
            self.say(1, "Shelf.keep(%s, [copied(%s)])" % (words, words))
            self.shelved = True
            kept += [("Shelf.words()", WORDS), ("Shelf.rows()", WORDROWS)]
        for _ in range(self.pick.randint(1, 3)):
            self.say(1, "scratch {")
            self.body(2, list(names), 1, 1)
            self.say(1, "}")
            self.say(1, "n += churned(30)")
            said = [{"text": "{%s}", COUNTS: "{saidCounts(%s)}",
                     WORDS: "{saidWords(%s)}", "Listed": "{saidWords(%s.names)}",
                     "Bag": "{saidCounts(%s.ys)}", "Kept": "{saidKept(%s)}",
                     STORE: "{saidStore(%s)}",
                     DEEP: "{len(%s)}", "Node": "{saidNode(%s, 3)}",
                     NODES: "{len(%s)}", SAIDS: "{saidLines(%s)}",
                     "Said": '{saidLines([%s])}', ANY: "{saidAny(%s)}",
                     ANYS: "{saidAnys(%s)}", HOLDS: "{saidAny(%s.one)}",
                     ROWS: "{len(%s)}", WORDROWS: "{len(%s)}"}[kind] % name
                    for name, kind in kept]
            self.say(1, 'io.print("%s {n}")' % " ".join(said))
            for name, kind in kept:
                if kind in (ROWS, WORDROWS):
                    self.say(1, "for one in %s {" % name)
                    self.say(2, 'io.print("{%s(one)}")' %
                             ("saidCounts" if kind == ROWS else "saidWords"))
                    self.say(1, "}")
                if kind == DEEP:
                    self.say(1, "for all in %s {" % name)
                    self.say(2, "for one in all {")
                    self.say(3, 'io.print("{saidWords(one)}")')
                    self.say(2, "}")
                    self.say(1, "}")
        body = "%s\nfn main() -> i32 {\n    let n = 1\n%s\n    return 0\n}\n" % (
            functions, "\n".join(self.lines))
        plain = []
        for line in body.split("\n"):
            # A plain block, which gives nothing back.
            plain.append(line.replace("scratch {", "if n > 0 - 1 {"))
        head = HEAD + own + (KEPT if self.hosted else "")
        return head + body, head + "\n".join(plain)


# The seconds one run of a program may take.
LONGEST = 120


# The starts that a thread asks, by the switch they have.
MINE = threading.local()


def asked(program, text, scratch, name, way, **switch):
    judges = MINE.__dict__.setdefault("judges", {})
    key = "".join(switch)
    if key not in judges:
        judges[key] = Judge(program, scratch, LONGEST, **switch)
    return judges[key].ask(name, text, way)


def codes(done):
    return sorted({line.split("[")[1].split("]")[0]
                   for line in done.said.split("\n")
                   if line.startswith("error[")})


def one(program, seed, scratch):
    """What came of one program: right, refused, or a fault."""
    try:
        return held(program, seed, scratch)
    except subprocess.TimeoutExpired:
        return seed, "fault", "does not end"


def held(program, seed, scratch):
    made = Program(seed)
    with_blocks, without = made.text()
    name, way = "program %d" % seed, "kept" if made.hosted else "-"
    want = asked(program, without, scratch, name + " without its blocks",
                 "plain" if made.hosted else "-")
    # One that takes away from what it walks over stops there, and has to stop
    # there with its blocks too.
    if want.ended is None or want.ended != 0 and codes(want) != ["K0604"]:
        return seed, "fault", "without its blocks: " + ended_by(want)

    def right(done):
        return done.ended is not None and (
            done.ended, codes(done), done.printed) == (
            want.ended, codes(want), want.printed)

    kept = ""
    got = asked(program, with_blocks, scratch, name, way)
    if right(got):
        # And with everything given back at once that nothing can reach.
        kept = "with a collection at every allocation: "
        got = asked(program, with_blocks, scratch, name, way,
                    KEST_WALK_EVERY="1")
        if right(got):
            return seed, "right", ""
    elif got.ended is not None and codes(got) == ["K0507"]:
        alone = asked(program, with_blocks, scratch, name, way,
                      KEST_NOBLOCKS="1")
        if right(alone) or alone.ended is not None and \
                codes(alone) == ["K0411"]:
            return seed, "refused", ""
        got = alone
        kept = "with the verifier alone: "
    return seed, "fault", kept + ended_by(got)


def ended_by(done):
    """What a program that is wrong ended by, in a few words."""
    for line in done.said.split("\n"):
        if "ERROR: " in line or "runtime error" in line:
            return line.split("ERROR: ")[-1].split(" on address")[0]
    return " ".join(codes(done)) or done.said[-300:] or "answers otherwise"


def fuzzed(asked_for, given):
    """Runs programs from `-seed` on until `-max_total_time` is over. What is
    running then has four runs at most to end, and enough wrong ones end it at
    once, so that the job has time left to seal them."""
    global LONGEST
    LONGEST = 20
    program = os.path.abspath(given[0])
    seed = int(asked_for["-seed"])
    until = time.monotonic() + int(asked_for["-max_total_time"])
    jobs = int(os.environ.get("JOBS", "4"))
    ran = wrong = 0

    def tried(which):
        if time.monotonic() >= until:
            return which, "left out", ""
        return one(program, which, scratch)

    def wrote_down(which, said):
        # On one line, which begins with this word: the script reads a
        # sanitizer's report from the line it begins on, and that may have no
        # end where a program broke off in it.
        print("program %d: %s" % (which, " ".join(said.split())))
        path = "%swrong-%d.kest" % (asked_for["-artifact_prefix"], which)
        with open(path, "w", encoding="utf-8", newline="\n") as file:
            file.write(Program(which).text()[0])

    with tempfile.TemporaryDirectory() as scratch:
        with ThreadPoolExecutor(jobs) as pool:
            while time.monotonic() < until and wrong < 10:
                first = seed + ran
                for which, what, said in pool.map(
                        tried, range(first, first + jobs * 8)):
                    ran += what != "left out"
                    if what == "fault":
                        wrong += 1
                        wrote_down(which, said)
        for name, said in Judge.ended_badly():
            wrong += 1
            wrote_down(int(re.search(r"\d+", name)[0]), said)
    print("%d programs, %d are wrong" % (ran, wrong))
    return 1 if wrong else 0


def main():
    if sys.argv[1].startswith("-seed="):
        flags = [arg for arg in sys.argv[1:] if arg.startswith("-")]
        return fuzzed(dict(flag.split("=", 1) for flag in flags),
                      [arg for arg in sys.argv[1:] if arg not in flags])
    if sys.argv[1] == "--write":
        os.makedirs(sys.argv[2], exist_ok=True)
        for seed in range(int(sys.argv[3]), int(sys.argv[3]) + int(sys.argv[4])):
            path = os.path.join(sys.argv[2], "blocks-%d.kest" % seed)
            with open(path, "w", encoding="utf-8", newline="\n") as file:
                file.write(Program(seed).text()[0])
        return 0
    program = os.path.abspath(sys.argv[1])
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 600
    first = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    came = {"right": 0, "refused": 0, "fault": 0}
    with tempfile.TemporaryDirectory() as scratch:
        with ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            for seed, what, said in pool.map(
                    lambda s: one(program, s, scratch),
                    range(first, first + count)):
                came[what] += 1
                if what == "fault":
                    print("blocks: program %d: %s" % (seed, said))
        for name, said in Judge.ended_badly():
            came["fault"] += 1
            print("blocks: %s: the build ended badly after it: %s" %
                  (name, said.strip()[:2000]))
    print("%d programs from %d: %d answer what they do without their blocks, "
          "%d are refused with K0507, %d are wrong" %
          (count, first, came["right"], came["refused"], came["fault"]))
    return 1 if came["fault"] or came["right"] == 0 else 0


if __name__ == "__main__":
    sys.exit(main())
