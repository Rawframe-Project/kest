#!/usr/bin/env python3
"""Holds what a program answers to what it answers outside this language.

    passes.py KEST [--programs FIRST COUNT] [--compiled CC DIRECTORY]
              [--keep DIRECTORY]

A pass that misreads a body is wrong in the machine and in the C alike, since
both are written from what it left, and what is decided before the passes is
wrong without them too. So each program is written twice, in Kest and in Python,
and the machine is held to what Python says: as it is, under `KEST_NOOPT`,
which leaves the passes out, and under `KEST_PLAIN`, which joins no instructions.

What compiling counts is who writes a name, so that is what these programs are
made of: names written from names, over and over, by every way there is to write
one. A parameter, whole or by a field, under a condition and in a loop; the name
a `for` binds, over a constant table and over elements it reads where they lie,
what a `match` and an `if let` take out, a name a block writes where it is
called, an element, one of a run inside an element, what a store holds, and the
fields of a body that waits and goes on. Each says what it holds as it goes.

And most of those names are a constant's of the module too, of one type or
another, and other constants are made of them: the body's name is the one meant
wherever it is in reach, and the constant's in what the module says of itself.
Functions are handed in under names that are taken too: the language's own, a
type's, a module's, one the file has once and one it has twice. A number under
the name of a function stands beside a call of it, and copies of one generic call
the file's own on one type and the language's on another.

Beside each stands one of `values.py`, made of values inside values.

With `--compiled` each is built as C as well, from the body with the passes and
from the one without, by a compiler and the directory `libkest.a` is in.
"""

import argparse
import os
import random
import subprocess
import sys
import tempfile

# Nothing is written beside the tools, which are run from the tree itself.
sys.dont_write_bytecode = True
from values import Values

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TYPES = ["i32", "i32", "i64", "u8", "i16", "f64", "f32"]
WAYS = [("as it is", {}), ("under KEST_NOOPT", {"KEST_NOOPT": "1"}),
        ("under KEST_PLAIN", {"KEST_PLAIN": "1"})]
FUNCTIONS = 5
TAKEN = ["hash", "len", "bits", "float", "push", "pop", "find", "clear", "u32",
         "Task", "TaskAt", "lone", "twin"]


class Program:
    """One module of a few functions, each called with a few arguments, and the
    same in Python."""

    def __init__(self, seed):
        self.pick = random.Random(seed)
        self.type = self.pick.choice(TYPES)
        self.real = self.type.startswith("f")
        self.count = 0
        self.kest = []
        self.python = []
        self.made = 0
        self.walking = False
        self.held = None
        # What may be read and not written: the constants no body has a name
        # for, and the counts in reach.
        self.reads = []
        self.text = ""
        self.same = ""
        self.module()

    def new(self):
        self.count += 1
        return f"n{self.count}"

    def number(self):
        return f"{self.pick.randint(0, 9)}" + (".5" if self.real else "")

    def one_of(self, names):
        return self.pick.choice(names)

    def value(self, names):
        """In both. A name most of the time, which is what a pass looks for."""
        how = self.pick.random()
        if how < 0.6:
            name = self.one_of(names)
            return name, name
        if how < 0.7:
            return self.one_of(self.reads)
        if how < 0.85:
            return (self.number(),) * 2
        one, other = self.one_of(names), self.one_of(names)
        if self.real:
            # A half more, which both widths hold as it is.
            return (f"({one} + 0.5)",) * 2
        return f"({one} / 2 + {other} / 3)", f"({one} // 2 + {other} // 3)"

    def asked(self, names):
        way = self.one_of(["<", ">", "==", "!=", "<="])
        return f"{self.one_of(names)} {way} {self.one_of(names + [self.number()])}"

    def put(self, indent, kest, python=None):
        if kest:
            self.kest.append("    " * indent + kest)
        python = kest if python is None else python
        if python:
            self.python.append("    " * indent + python)

    def opens(self, indent, kest, python):
        """The head of a block, which Python wants something in."""
        self.put(indent, kest, python)
        self.put(indent + 1, "", "pass")

    def closes(self, indent, kest="}"):
        self.kest.append("    " * indent + kest)

    def block(self, names, pairs, depth, indent):
        """A few statements. The names it declares are gone after it."""
        names, pairs = list(names), list(pairs)
        for _ in range(self.pick.randint(1, 4)):
            self.statement(names, pairs, depth, indent)
        # Last a statement that gives nothing, or an `if` is read as a value.
        self.assign(names, pairs, 0, indent)

    def statement(self, names, pairs, depth, indent):
        self.one_of(self.simple if depth == 0 or self.pick.random() < 0.6
                    else self.nested)(self, names, pairs, depth, indent)

    # Without a statement inside.
    def assign(self, names, pairs, depth, indent):
        name = self.one_of(names)
        kest, python = self.value(names)
        self.put(indent, f"{name} = {kest}", f"{name} = {python}")

    def halved(self, names, pairs, depth, indent):
        name, by = self.one_of(names), self.one_of(names)
        self.put(indent, f"{name} = {name} - {name}")
        self.put(indent, *self.one_of([(f"{name} += {by}",) * 2,
                                       (f"{name} = {name} + {by}",) * 2,
                                       (f"{name} = {by} + {name}",) * 2]))

    def swap(self, names, pairs, depth, indent):
        one, other, held = self.one_of(names), self.one_of(names), self.new()
        self.put(indent, f"let {held} = {one}", f"{held} = {one}")
        self.put(indent, f"{one} = {other}")
        self.put(indent, f"{other} = {held}")

    def declare(self, names, pairs, depth, indent):
        name = self.new()
        kest, python = self.value(names)
        if kest[0].isdigit():
            kest = f"{self.type}({kest})"
        self.put(indent, f"let {name} = {kest}", f"{name} = {python}")
        names.append(name)

    def pair(self, names, pairs, depth, indent):
        one, other = self.value(names), self.value(names)
        from_one = self.one_of(pairs)
        made = self.one_of([(from_one, f"{from_one}.copy()"),
                            (f"Pair({one[0]}, {other[0]})",
                             f"Pair({one[1]}, {other[1]})")])
        if self.pick.random() < 0.3:
            name = self.new()
            self.put(indent, f"let {name} = {made[0]}", f"{name} = {made[1]}")
            pairs.append(name)
            names += [f"{name}.x", f"{name}.y"]
        else:
            name = self.one_of(pairs)
            self.put(indent, f"{name} = {made[0]}", f"{name} = {made[1]}")

    def element(self, names, pairs, depth, indent):
        at = self.pick.randint(0, 3)
        where = self.one_of(["xs", "run"])
        if self.pick.random() < 0.5:
            kest, python = self.value(names)
            self.put(indent, f"{where}[{at}] = {kest}",
                     f"{where}[{at}] = {python}")
        else:
            self.put(indent, f"{self.one_of(names)} = {where}[{at}]")

    def found(self, names, pairs, depth, indent):
        """An element where nothing but the machine knows it is."""
        at = self.new()
        where = self.one_of(["xs", "run"])
        name = self.one_of(names)
        self.put(indent, f"let {at} = 0", f"{at} = 0")
        asked = self.asked(names)
        self.put(indent, f"if {asked} {{", f"if {asked}:")
        self.put(indent + 1, f"{at} = {self.pick.randint(1, 3)}")
        self.closes(indent)
        self.put(indent, *self.one_of([
            (f"{where}[{at}] = {name}",) * 2, (f"{name} = {where}[{at}]",) * 2,
            (f"{name} = last(run, {at})", f"{name} = run[{at}]")]))

    def row(self, names, pairs, depth, indent):
        """An element of more than one field, read by one of them."""
        at, held = self.pick.randint(0, 1), self.new()
        self.put(indent, f"let {held} = rows[{at}]",
                 f"{held} = rows[{at}].copy()")
        kest, python = self.value(names)
        self.put(indent, *self.one_of([
            (f"rows[{at}].x = {kest}", f"rows[{at}].x = {python}"),
            (f"rows[{at}] = {pairs[0]}", f"rows[{at}] = {pairs[0]}.copy()"),
            (f"{self.one_of(names)} = {held}.y",) * 2]))
        self.put(indent, f"{self.one_of(names)} = {held}.x")

    def inside(self, names, pairs, depth, indent):
        """One of a run in an element, which is written where it lies."""
        at, one = self.new(), self.new()
        for name, last in ((at, 1), (one, 2)):
            which = self.pick.randint(0, last)
            self.put(indent, f"let {name} = {which}", f"{name} = {which}")
        place = f"grid[{at}].held[{one}]"
        name, by = self.one_of(names), self.one_of(names)
        self.put(indent, f"{name} = {place}")
        if self.pick.random() < 0.5:
            kest, python = self.value(names)
            self.put(indent, f"{place} = {kest}", f"{place} = {python}")
        else:
            # From nought each time, or a loop would add past what a `u8` holds.
            into = self.one_of([place, f"grid[{at}].p.x"])
            self.put(indent, f"{into} = {into} - {into}")
            self.put(indent, f"{into} += {by}")
            self.put(indent, f"grid[{at}].p.y = {into}")
        self.put(indent, f"{self.one_of(names)} = {place}")
        if self.pick.random() < 0.3:
            held = self.new()
            self.put(indent, f"let {held} = grid[{at}]",
                     f"{held} = grid[{at}].copy()")
            self.put(indent, f"{place} = {name}")
            self.put(indent, f"{self.one_of(names)} = {held}.held[{one}]")

    def told(self, names, pairs, depth, indent):
        self.put(indent, f"say({self.one_of(names)})")

    def called(self, names, pairs, depth, indent):
        if self.made == 0:
            self.told(names, pairs, depth, indent)
            return
        on = self.one_of([("true", "True"), ("false", "False")])
        call = "{} = f{}({}, {}, {}, xs, {}, ".format(
            self.one_of(names), self.pick.randrange(self.made),
            self.one_of(names), self.one_of(names), self.one_of(pairs),
            self.handed_in())
        self.put(indent, f"{call}{on[0]})", f"{call}{on[1]})")

    def handed_in(self):
        """Two functions, one of them in a value named as a module is."""
        return "{}, Tools({})".format(self.one_of(["up", "down"]),
                                      self.one_of(["up", "down"]))

    def through(self, names, pairs, depth, indent):
        """What the body holds, called."""
        if self.held is None:
            self.told(names, pairs, depth, indent)
            return
        name, by = self.one_of(names), self.one_of(names)
        self.put(indent, *self.one_of([
            (f"{name} = {self.held}({by})", f"{name} = held({by})"),
            (f"{name} = math.abs({by})",) * 2]))

    def kept(self, names, pairs, depth, indent):
        if self.walking:
            # What a walk makes of what is added in it is the walk's own.
            self.told(names, pairs, depth, indent)
            return
        ref, held, from_one = self.new(), self.new(), self.one_of(pairs)
        self.put(indent, f"let {ref} = add(all, {from_one})",
                 f"{ref} = {from_one}.copy()")
        self.put(indent, "", f"all.append({ref})")
        self.assign(names, pairs, depth, indent)
        self.put(indent, f"if let {held} = get(all, {ref}) {{",
                 f"{held} = {ref}.copy()")
        name, into = self.one_of(names), self.one_of(pairs)
        self.put(indent + 1, f"{name} = {held}.x", "")
        self.put(indent, "", f"{name} = {held}.x")
        self.put(indent + 1, f"{into} = {held}", "")
        self.put(indent, "", f"{into} = {held}.copy()")
        self.closes(indent)

    # And with some.
    def under(self, names, pairs, depth, indent):
        asked = self.asked(names)
        self.opens(indent, f"if {asked} {{", f"if {asked}:")
        self.block(names, pairs, depth - 1, indent + 1)
        if self.pick.random() < 0.4:
            self.opens(indent, "} else {", "else:")
            self.block(names, pairs, depth - 1, indent + 1)
        self.closes(indent)

    def counted(self, names, pairs, depth, indent):
        name, many = self.new(), self.one_of([2, 3, 6])
        self.reads.append((f"{self.type}({name})",
                           f"float({name})" if self.real else name))
        self.opens(indent, f"for {name} in 0..{many} {{",
                   f"for {name} in range({many}):")
        self.block(names, pairs, depth - 1, indent + 1)
        self.reads.pop()
        self.closes(indent)

    def walked(self, names, pairs, depth, indent):
        name = self.new()
        # A run in the frame is walked as it stood when the walk began.
        where = self.one_of(["xs", "held"])
        if where == "held":
            where = self.new()
            self.put(indent, f"let {where} = run", f"{where} = list(run)")
        self.walk(indent, f"for {name} in {where} {{", name, where)
        self.block(names + [name], pairs, depth - 1, indent + 1)
        self.closes(indent)

    def tabled(self, names, pairs, depth, indent):
        """The walk of a constant table, with where it is or without."""
        name, at = self.new(), self.new()
        table = self.one_of(["line1", "line2", "line3"])
        if self.pick.random() < 0.5:
            self.opens(indent, f"for {name} in {table} {{",
                       f"for {name} in {table}:")
        else:
            self.opens(indent, f"for {at}, {name} in {table} {{",
                       f"for {at}, {name} in enumerate({table}):")
            self.put(indent + 1, f"{self.one_of(names)} = xs[{at}]")
        self.block(names + [name], pairs, depth - 1, indent + 1)
        self.closes(indent)

    def rowed(self, names, pairs, depth, indent):
        """The walk of elements of more than one field. Where the body reads
        their fields alone, it is handed where each lies and not a copy."""
        name = self.new()
        self.walk(indent, f"for {name} in rows {{", name, "rows")
        self.put(indent + 1, "", f"{name} = {name}.copy()")
        if self.pick.random() < 0.5:
            for _ in range(self.pick.randint(1, 3)):
                field = self.one_of(["x", "y"])
                self.put(indent + 1, self.one_of([
                    f"say({name}.{field})",
                    f"{self.one_of(names)} = {name}.{field}"]))
        else:
            self.block(names + [f"{name}.x", f"{name}.y"], pairs + [name],
                       depth - 1, indent + 1)
        self.closes(indent)

    def handed(self, names, pairs, depth, indent):
        name = self.new()
        self.walk(indent, f"each(xs, |{name}| {{", name, "xs")
        self.block(names + [name], pairs, 0, indent + 1)
        self.closes(indent, "})")

    def walk(self, indent, kest, name, where):
        self.put(indent, kest, f"for {name}_at in range(len({where})):")
        self.put(indent + 1, "", f"{name} = {where}[{name}_at]")

    def stored(self, names, pairs, depth, indent):
        """The walk of a store, which goes in the order things were added."""
        ref, held = self.new(), self.new()
        self.put(indent, f"for {ref} in all {{", f"for {held} in list(all):")
        self.put(indent + 1, f"if let {held} = get(all, {ref}) {{",
                 f"{held} = {held}.copy()")
        self.walking = True
        kest, self.kest = self.kest, []
        self.block(names + [f"{held}.x", f"{held}.y"], pairs, 0, indent + 1)
        self.kest = kest + ["    " + line for line in self.kest]
        self.walking = False
        self.closes(indent + 1)
        self.closes(indent)

    def turned(self, names, pairs, depth, indent):
        turns = self.new()
        self.put(indent, f"let {turns} = 0", f"{turns} = 0")
        self.put(indent, f"while {turns} < 3 {{", f"while {turns} < 3:")
        self.put(indent + 1, f"{turns} += 1")
        self.block(names, pairs, depth - 1, indent + 1)
        if self.pick.random() < 0.4:
            asked = self.asked(names)
            self.put(indent + 1, f"if {asked} {{", f"if {asked}:")
            self.put(indent + 2, self.one_of(["break", "continue"]))
            self.closes(indent + 1)
        self.closes(indent)

    def matched(self, names, pairs, depth, indent):
        one, two, way = self.new(), self.new(), self.new()
        first, second = self.one_of(names), self.one_of(names)
        made, held = self.one_of([
            ("Way.nothing", "()"), (f"Way.one({first})", f"({first},)"),
            (f"Way.two({first}, {second})", f"({first}, {second})")])
        if self.pick.random() < 0.3:
            # A field with the name a case of its type has.
            made = f"Kept({made}).nothing"
        self.put(indent, f"let {way} = {made}", f"{way} = {held}")
        self.put(indent, f"match {way} {{", "")
        for many, arm in enumerate(["nothing", f"one({one})",
                                    f"two({one}, {two})"]):
            binds = [one, two][:many]
            self.closes(indent + 1, f"{arm} {{")
            self.opens(indent, "", f"if len({way}) == {many}:")
            for at, name in enumerate(binds):
                self.put(indent + 1, "", f"{name} = {way}[{at}]")
            # A level less in Python, which has no arm around it.
            kest, self.kest = self.kest, []
            self.block(names + binds, pairs, depth - 1, indent + 1)
            self.kest = kest + ["    " + line for line in self.kest]
            # Taken once, whatever the arm wrote.
            self.closes(indent + 1)
        self.closes(indent)

    def opened(self, names, pairs, depth, indent):
        name = self.new()
        call = f"may({self.one_of(names)}, {self.one_of(names)})"
        self.put(indent, f"if let {name} = {call} {{", f"{name} = {call}")
        self.opens(indent, "", f"if {name} is not None:")
        self.block(names + [name], pairs, depth - 1, indent + 1)
        self.closes(indent)

    simple = [assign, assign, assign, halved, swap, declare, declare, pair, pair,
              element, found, row, inside, told, called, through, kept]
    nested = [under, under, under, counted, walked, stored, turned, matched,
              opened, handed, tabled, rowed]

    def constants(self):
        """The names the bodies use, as constants, and some made of them."""
        plain = ["a", "b", "c", "by"]
        paired = ["p", "q"]
        runs = ["xs", "run"]
        for at in range(1, 30):
            self.one_of([plain, plain, plain, paired, runs]).append(f"n{at}")
        for name in plain:
            self.constant(name, "@", self.number())
        for name in paired:
            self.constant(name, "Pair",
                          f"Pair({self.number()}, {self.number()})")
        for name in runs:
            self.constant(name, "[@; 4]", "[{}, {}, {}, {}]".format(
                *(self.number() for _ in range(4))))
        for at in range(1, 4):
            one, pair, run = (self.one_of(names) for names in
                              (plain, paired, runs))
            self.constant(f"made{at}", "@", f"{one} + {self.one_of(plain)}")
            self.constant(f"pair{at}", "Pair", pair)
            self.constant(f"line{at}", "[@; 4]", run)
            self.reads += [(name, name) for name in (
                f"made{at}", f"pair{at}.x", f"line{at}[{at}]")]
        self.kest.append("")

    def constant(self, name, of, value):
        self.put(0, f"const {name}: {of} = {value}", f"{name} = {value}")

    def function(self, which):
        self.made = which
        self.count = 0
        self.held = self.one_of(TAKEN)
        # A promise is held to what is handed in and not to what has its name.
        self.put(0, f"fn g{which}({self.held}: fn(@) -> @ no.alloc no.host, "
                    "n: @) -> @ no.alloc no.host {", f"def g{which}(held, n):")
        self.put(1, f"return {self.held}(n)", "return held(n)")
        self.closes(0)
        self.put(0, f"fn beside{which}(n: @) -> @ {{", f"def beside{which}(n):")
        self.put(1, f"let twin = {self.pick.randint(0, 40)}", "")
        self.put(1, "return twin(n)", "return n - n")
        self.closes(0)
        self.put(0, f"fn f{which}(a: @, b: @, p: Pair, xs: [@], {self.held}: "
                    "fn(@) -> @, math: Tools, on: bool) -> @ {",
                 f"def f{which}(a, b, p, xs, held, math, on):")
        self.put(1, "", "p = p.copy()")
        names = ["a", "b", "p.x", "p.y"]
        pairs = ["p"]
        self.put(1, "let q = p", "q = p.copy()")
        self.put(1, "let run: [@; 4] = [a, b, a, b]", "run = [a, b, a, b]")
        self.put(1, "let all: store<Pair> = store(4)", "all = []")
        self.put(1, "let rows = [p, Pair(b, a)]",
                 "rows = [p.copy(), Pair(b, a)]")
        self.put(1, "let grid = [Cell([a, b, a], p), Cell([b, b, a], q)]",
                 "grid = [Cell([a, b, a], p.copy()), Cell([b, b, a], q.copy())]")
        self.opens(1, "if on {", "if on:")
        self.block(names, pairs, 1, 2)
        self.closes(1)
        pairs.append("q")
        names += ["q.x", "q.y"]
        self.put(1, "let c = b", "c = b")
        names.append("c")
        for _ in range(self.pick.randint(3, 7)):
            self.statement(names, pairs, 2, 1)
        for name in ["a", "b", "c", "p.x", "p.y", "q.x", "q.y", "run[0]",
                     "xs[1]", "rows[0].x", "grid[0].held[1]", "grid[1].p.y"]:
            self.put(1, f"say({name})")
        self.put(1, f"return {self.one_of(names)}")
        self.closes(0)

    def waiting(self):
        """A body that goes on where it left off. In Python a generator, which
        is handed what a call hands the body each time it goes on."""
        names = ["s.x", "s.y", "s.p.x", "s.p.y", "by"]
        self.made = 0
        self.count = 0
        self.held = None
        self.put(0, "fn step(s: Task, by: @, xs: [@]) -> Task resumes s.at {",
                 "def steps(s, by):")
        for where in ("First", "Second", "Third"):
            for _ in range(self.pick.randint(1, 3)):
                self.one_of([Program.assign, Program.assign, Program.wait_pair,
                             Program.told, Program.wait_under])(
                                 self, names, ["s.p"], 1, 1)
            if self.pick.random() < 0.4:
                self.put(1, "s.turns = 0")
                self.put(1, "while s.turns < 2 {", "while s.turns < 2:")
                self.put(2, "s.turns += 1")
                self.assign(names, [], 0, 2)
                self.put(2, f"wait {where}", "by = yield")
                self.assign(names, [], 0, 2)
                self.closes(1)
            else:
                self.put(1, f"wait {where}", "by = yield")
        self.assign(names, [], 0, 1)
        self.put(1, "s.at = TaskAt.Done", "s.done = True")
        self.put(1, "return s", "yield")
        self.closes(0)

    def wait_pair(self, names, pairs, depth, indent):
        one, other = self.value(names), self.value(names)
        self.put(indent, f"s.p = Pair({one[0]}, {other[0]})",
                 f"s.p = Pair({one[1]}, {other[1]})")

    def wait_under(self, names, pairs, depth, indent):
        asked = self.asked(names)
        self.put(indent, f"if {asked} {{", f"if {asked}:")
        self.assign(names, pairs, 0, indent + 1)
        self.closes(indent)

    def module(self):
        self.constants()
        for which in range(FUNCTIONS):
            self.function(which)
        self.waiting()
        one, two = self.number(), self.number()
        self.put(0, "fn main() -> i32 {", "def main():")
        self.put(1, f"let xs: [@] = [{one}, {two}, {one}, {two}]",
                 f"xs = [{one}, {two}, {one}, {two}]")
        for which in range(FUNCTIONS):
            for on in ("true", "false"):
                call = "say(f{}({}, {}, Pair({}, {}), xs, {}, ".format(
                    which, self.number(), self.number(), self.number(),
                    self.number(), self.handed_in())
                self.put(1, f"{call}{on}))", f"{call}{on.capitalize()}))")
            self.put(1, f"say(g{which}(up, {self.number()}))")
            self.put(1, f"say(beside{which}({self.number()}))")
        copies = [("many(xs)", "44"), ("many([true, false])", "2"),
                  ("many([Pair(xs[0], xs[1])])", "1"), ('many(["a", "b"])', "2")]
        self.pick.shuffle(copies)
        for kest, python in copies:
            self.put(1, f"say(@({kest}))",
                     f"say({'float' if self.real else 'int'}({python}))")
        self.put(1, f"let task = Task({one}, {two}, Pair({two}, {one}), 0, "
                    "TaskAt.Start)",
                 f"task = Task({one}, {two}, Pair({two}, {one}))")
        self.put(1, "", "goes = steps(task, xs[0])")
        self.put(1, "", "next(goes)")
        self.put(1, "while task.at != TaskAt.Done {", "while True:")
        self.put(2, "task = step(task, xs[0], xs)", "")
        for name in ("task.x", "task.y", "task.p.x", "task.p.y"):
            self.put(2, f"say({name})")
        self.closes(1)
        self.put(2, "", "if task.done:")
        self.put(3, "", "break")
        self.put(2, "", "goes.send(xs[0])")
        self.put(1, "return 0")
        self.closes(0)
        self.text = HEAD.replace("@", self.type).replace(
            "#", ".0" if self.real else "") + "\n".join(
            self.kest).replace("@", self.type) + "\n"
        self.same = "\n".join(self.python) + "\n"

    def answers(self):
        """What Python says it says."""
        said = []
        names = {"say": lambda one: said.append(f"{one} \n"), "Pair": Pair,
                 "Task": Task, "Tools": Tools, "Cell": Cell,
                 "up": lambda n: n + 1 if n < 9 else n - n,
                 "down": lambda n: n - 1 if n > 3 else n + 2,
                 "may": lambda one, other: one if one < other else None}
        exec(compile(self.same, "passes", "exec"), names)
        names["main"]()
        return "".join(said)


class Pair:
    def __init__(self, x, y):
        self.x, self.y = x, y

    def copy(self):
        return Pair(self.x, self.y)


class Cell:
    def __init__(self, held, p):
        self.held, self.p = held, p

    def copy(self):
        return Cell(list(self.held), self.p.copy())


class Tools:
    def __init__(self, called):
        self.abs = called


class Task:
    def __init__(self, x, y, p):
        self.x, self.y, self.p = x, y, p
        self.turns, self.done = 0, False


HEAD = """module passes

import std.io
import std.math

struct Pair {
    x: @
    y: @
}

struct Cell {
    held: [@; 3]
    p: Pair
}

enum Way {
    nothing
    one(@)
    two(@, @)
}

struct Tools {
    abs: fn(@) -> @
}

struct Kept {
    nothing: Way
}

enum TaskAt {
    Start
    First
    Second
    Third
    Done
}

struct Task {
    x: @
    y: @
    p: Pair
    turns: i32
    at: TaskAt
}

fn say(one: @) {
    io.print("{one} ")
}

fn may(one: @, other: @) -> @? {
    if one < other {
        return one
    }
    return none
}

fn up(n: @) -> @ no.alloc no.host {
    if n < 9# {
        return n + 1#
    }
    return n - n
}

fn down(n: @) -> @ {
    if n > 3# {
        return n - 1#
    }
    return n + 2#
}

fn lone(n: @) -> @ {
    return n - n
}

fn twin(n: @) -> @ {
    return n - n
}

fn twin(n: @, m: @) -> @ {
    return n - m
}

fn len(xs: [@]) -> i32 {
    return 44
}

fn many<T>(xs: [T]) -> i32 {
    return xs.len()
}

fn last(run: [@; 4], at: i32) -> @ {
    return run[at]
}

fn each(xs: [@], body: block(@)) {
    for x in xs {
        body(x)
    }
}

"""



def ran(command, how, where):
    environment = {k: v for k, v in os.environ.items() if k not in
                   ("KEST_NOOPT", "KEST_PLAIN")}
    # A program built as C reads its library when it runs, wherever it was built.
    environment.setdefault("KEST_LIB", os.path.join(ROOT, "lib"))
    environment.update(how)
    done = subprocess.run(command, capture_output=True, text=True, cwd=where,
                          env=environment, timeout=300, check=False)
    said = done.stderr
    at = said.find("error[")
    return done.returncode, done.stdout, said[at:at + 300] if at >= 0 else ""


def as_c(kest, asked, how, where):
    """What the program built as C answers, or why it was not built."""
    cc, library = asked.compiled
    written = ran([kest, "emit", "--c", "passes.kest"], how, where)
    if written[0] != 0:
        return written
    with open(os.path.join(where, "passes.c"), "w", encoding="utf-8") as out:
        out.write(written[1])
    built = ran([cc, "-O1", "-I", os.path.join(ROOT, "include"),
                 "passes.c", "-o", "passes",
                 os.path.join(os.path.abspath(library), "libkest.a"), "-lm"],
                {}, where)
    if built[0] != 0:
        return built[0], "", "is not built"
    # The program holds its C to the body it was written from.
    return ran([os.path.join(where, "passes")], how, where)


def main():
    reading = argparse.ArgumentParser()
    reading.add_argument("kest")
    reading.add_argument("--programs", nargs=2, type=int, default=[1, 150])
    reading.add_argument("--compiled", nargs=2, metavar=("CC", "DIRECTORY"))
    reading.add_argument("--keep", metavar="DIRECTORY")
    asked = reading.parse_args()
    kest = os.path.abspath(asked.kest)
    first, count = asked.programs
    wrong = 0
    with tempfile.TemporaryDirectory() as where:
        for seed, of in ((seed, of) for seed in range(first, first + count)
                         for of in (Program, Values)):
            program = of(seed)
            with open(os.path.join(where, "passes.kest"), "w",
                      encoding="utf-8") as out:
                out.write(program.text)
            right = program.answers()
            ways = [(name, ran([kest, "run", "passes.kest"], how, where))
                    for name, how in WAYS]
            if asked.compiled:
                ways += [("as C", as_c(kest, asked, {}, where)),
                         ("as C from a body no pass went over",
                          as_c(kest, asked, WAYS[1][1], where))]
            differ = [way for way in ways if way[1][:2] != (0, right)]
            if differ:
                wrong += 1
                print(f"    {of.__name__} {seed} answers wrongly "
                      f"{', '.join(name for name, _ in differ)} "
                      f"{differ[0][1][2]}")
                if asked.keep:
                    for ends, text in (("kest", program.text),
                                       ("py", program.same)):
                        with open(os.path.join(asked.keep,
                                               f"{of.__name__}-{seed}.{ends}"),
                                  "w", encoding="utf-8") as out:
                            out.write(text)
    if wrong:
        print(f"passes: {wrong} of {count * 2} programs from {first} answer "
              "another way than Python does")
        return 1
    print(f"{count * 2} programs from seed {first} answer what the same in Python "
          "does, with the passes and without")
    return 0


if __name__ == "__main__":
    sys.exit(main())
