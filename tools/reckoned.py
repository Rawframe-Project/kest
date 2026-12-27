#!/usr/bin/env python3
"""Holds what a program answers to an answer reckoned outside Kest.

    reckoned.py KEST [--programs FIRST COUNT] [--compiled CC]

Holding the machine to the generated C finds where the two differ and not where
both are wrong alike. Here every answer is worked out in Python, in whole
numbers and fractions, and rounded once.

First every operator and conversion of every type over the numbers at its ends,
each worked out as a constant, in a `let` and by the machine from arguments.
What has to stop has to be refused as a constant and stop the machine, which is
asked one way.

Then programs of ten random expressions of every type a value has, which work
each out alone, as an optional, and as an argument, an answer, a field, an
element, what a case of an enum carries and others. An expression that would
stop is not written. FIRST is the first seed and COUNT how many follow, 1 and
300 where nothing is said; a seed is the same program on every machine.

Every program that answers is run with the lowering's fusions and the optimizer
on and off. With `--compiled` all of it is built as C too, which takes minutes
and an installed KEST. Says what is wrong, and exits with 1.
"""

import argparse
import concurrent.futures
import itertools
import math
import os
import random
import struct
import subprocess
import sys
import tempfile
from fractions import Fraction

WHOLE = ["i8", "i16", "i32", "i64", "u8", "u16", "u32", "u64"]
REAL = ["f32", "f64"]
MADE = ["vec2", "vec3", "Pair", "Side", "[f32]", "[i64]", "[u8]", "[u16]"]
TYPES = WHOLE + REAL + ["bool"] + MADE
WAYS = [{}, {"KEST_PLAIN": "1"}, {"KEST_NOOPT": "1"}, {"KEST_WALK_EVERY": "1"}]


class Stops(Exception):
    """The expression would leave its width, or is no number."""


def held(kind, value):
    """A whole number that has to fit its width."""
    bits = int(kind[1:])
    low, high = (-(1 << bits - 1), (1 << bits - 1) - 1) if kind[0] == "i" else (0, (1 << bits) - 1)
    if not low <= value <= high:
        raise Stops
    return value


def cut(kind, value):
    """The low bits of a whole number, as its width reads them."""
    bits = int(kind[1:])
    value &= (1 << bits) - 1
    return value - (1 << bits) if kind[0] == "i" and value >> bits - 1 else value


def nearest(kind, value, sign=1.0):
    """The float nearest to a fraction, and of two the even one."""
    if value == 0:
        return 0.0 if sign > 0 else -0.0
    least, digits, most = (-149, 24, 128) if kind == "f32" else (-1074, 53, 1024)
    size = abs(value)
    power = size.numerator.bit_length() - size.denominator.bit_length()
    if Fraction(2) ** power > size:
        power -= 1
    unit = Fraction(2) ** max(power - digits + 1, least)
    size = round(size / unit) * unit
    if size >= Fraction(2) ** most:
        raise Stops
    size = float(size)
    return -size if value < 0 else size


def negative(value):
    return struct.pack(">d", value)[0] >> 7 == 1


def reckoned(kind, op, left, right):
    if op == "/" and right == 0:
        raise Stops
    a, b = Fraction(left), Fraction(right)
    exact = a + b if op == "+" else a - b if op == "-" else a * b if op == "*" else a / b
    sign = 1.0
    if exact == 0:
        if op in "*/":
            sign = -1.0 if negative(left) != negative(right) else 1.0
        elif negative(left) and negative(right) != (op == "-"):
            sign = -1.0
    return nearest(kind, exact, sign)


def said(kind, value):
    """What the program writes for a value: bits, so that nothing is rounded."""
    if kind == "bool":
        return "true" if value else "false"
    if kind in WHOLE:
        return str(value)
    if kind == "f32":
        return str(struct.unpack(">I", struct.pack(">f", value))[0])
    if kind == "f64":
        return str(struct.unpack(">Q", struct.pack(">d", value))[0])
    if kind in ("vec2", "vec3"):
        return " ".join(said("f32", one) for one in value)
    if kind == "Pair":
        return said("f32", value[0]) + " " + said("u8", value[1])
    if kind == "Side":
        case, inside = value
        return {"Left": "left", "Far": "far ", "Count": "count "}[case] + (
            "" if case == "Left" else said("f32" if case == "Far" else "i64", inside)
        )
    return " ".join([str(len(value))] + [said(kind[1:-1], one) for one in value])


SAYING = {
    "bool": '"{one}"',
    "f32": '"{bits(one)}"',
    "f64": '"{bits(one)}"',
    "vec2": '"{bits(one.x)} {bits(one.y)}"',
    "vec3": '"{bits(one.x)} {bits(one.y)} {bits(one.z)}"',
    "Pair": '"{bits(one.a)} {one.b}"',
    "Side": "sided(one)",
    "[f32]": '"{len(one)} {bits(one[0])} {bits(one[1])}"',
}

HEAD = """module places

import std.io

enum Side {
    Left
    Far(f32)
    Count(i64)
}

struct Pair {
    a: f32
    b: u8
}

fn same<T>(x: T) -> T {
    return x
}

fn sided(side: Side) -> text {
    match side {
        Left {
            return "left"
        }
        Far(at) {
            return "far {bits(at)}"
        }
        Count(many) {
            return "count {many}"
        }
    }
}
"""


class Writing:
    """One program: its random numbers and the values its functions are given."""

    def __init__(self, seed):
        self.random = random.Random(seed)
        self.written = False
        self.given = []
        for kind in TYPES:
            text, value = self.start(kind)
            self.given.append((f"v{len(self.given)}", kind, text, value))

    def literal(self, kind, typed=True):
        pick = self.random
        if kind == "bool":
            value = pick.random() < 0.5
            return ("true" if value else "false"), value
        if kind in REAL:
            text = pick.choice(
                ["0.0", "0.1", "0.5", "1.0", "3.0", "2.5e-3", "1.0000001788139343",
                 "16777217.0", "0.30000000000000004", "7.038531e-26", "1e10"]
            )
            value = nearest(kind, Fraction(text))
        else:
            bits = int(kind[1:])
            most = (1 << bits - (kind[0] == "i")) - 1
            value = pick.choice([0, 1, 2, 5, 7, most, most - 1, most >> 1, pick.randrange(most + 1)])
            text = str(value)
        return (f"{kind}({text})" if typed else text), value

    def start(self, kind):
        """What an argument is called with."""
        pick = self.random
        if kind in WHOLE or kind in REAL:
            text, value = self.literal(kind, False)
            if kind[0] != "u" and pick.random() < 0.4:
                text, value = f"-{text}", -value
            return f"{kind}({text})", value
        if kind == "bool":
            return self.literal(kind)
        return self.made(kind, lambda inside: self.start(inside))

    def made(self, kind, inside):
        """A value of parts, each from `inside`."""
        pick = self.random
        if kind in ("vec2", "vec3"):
            parts = [inside("f32") for _ in range(int(kind[3]))]
            return f"{kind}({', '.join(p[0] for p in parts)})", [p[1] for p in parts]
        if kind == "Pair":
            a, b = inside("f32"), inside("u8")
            return f"Pair({a[0]}, {b[0]})", [a[1], b[1]]
        if kind == "Side":
            case = pick.choice(["Left", "Far", "Count"])
            if case == "Left":
                return "Side.Left", (case, None)
            one = inside("f32" if case == "Far" else "i64")
            return f"Side.{case}({one[0]})", (case, one[1])
        a, b = inside(kind[1:-1]), inside(kind[1:-1])
        if pick.random() < 0.3:
            return f"array(2, {a[0]})", [a[1], a[1]]
        return f"[{a[0]}, {b[0]}]", [a[1], b[1]]

    def leaf(self, kind):
        if kind in MADE:
            if self.random.random() < 0.5:
                return self.made(kind, self.leaf)
        elif self.written or self.random.random() < 0.3:
            return self.literal(kind)
        for name, its, _, value in self.given:
            if its == kind:
                return name, value
        raise AssertionError(kind)

    def expression(self, kind, depth):
        pick = self.random
        if depth == 0 or pick.random() < 0.15:
            return self.leaf(kind)
        deeper = lambda its=kind: self.expression(its, depth - 1)
        shape = pick.randrange(10)
        if shape == 0:
            asked, a, b = deeper("bool"), deeper(), deeper()
            return f"(if {bare(asked[0])} -> {a[0]} else -> {b[0]})", a[1] if asked[1] else b[1]
        if shape == 1 and kind in WHOLE + REAL + ["bool"]:
            one = deeper()
            return f"same({one[0]})", one[1]
        if kind in WHOLE:
            return self.whole(kind, shape, deeper)
        if kind in REAL:
            return self.real(kind, shape, deeper)
        if kind == "bool":
            return self.truth(shape, deeper)
        if kind in ("vec2", "vec3") and shape < 7:
            a = deeper()
            if shape < 4:
                return f"(-{a[0]})", [-one for one in a[1]]
            if shape == 4:
                b = deeper("f32")
                return f"({a[0]} * {b[0]})", [reckoned("f32", "*", one, b[1]) for one in a[1]]
            b, op = deeper(), pick.choice("+-")
            return f"({a[0]} {op} {b[0]})", [
                reckoned("f32", op, one, two) for one, two in zip(a[1], b[1])
            ]
        return self.made(kind, deeper)

    def whole(self, kind, shape, deeper):
        pick = self.random
        a = deeper()
        if shape in (2, 3) and kind[0] == "i":
            return f"(-{a[0]})", held(kind, -a[1])
        if shape in (2, 3, 4):
            return f"(~{a[0]})", cut(kind, ~a[1])
        if shape == 5:
            its = pick.choice(WHOLE + REAL)
            b = deeper(its)
            return f"{kind}({b[0]})", held(kind, int(b[1]))
        if shape == 6:
            by, op = pick.randrange(int(kind[1:])), pick.choice(["<<", ">>"])
            return f"({a[0]} {op} {kind}({by}))", cut(kind, a[1] << by) if op == "<<" else a[1] >> by
        b, op = deeper(), pick.choice(["+", "-", "*", "/", "%", "&", "|", "^"])
        if op in "&|^":
            value = a[1] & b[1] if op == "&" else a[1] | b[1] if op == "|" else a[1] ^ b[1]
        elif op in "/%":
            if b[1] == 0:
                raise Stops
            size = abs(a[1]) // abs(b[1])
            size = held(kind, -size if (a[1] < 0) != (b[1] < 0) else size)
            value = size if op == "/" else a[1] - size * b[1]
        else:
            value = held(kind, a[1] + b[1] if op == "+" else a[1] - b[1] if op == "-" else a[1] * b[1])
        return f"({a[0]} {op} {b[0]})", value

    def real(self, kind, shape, deeper):
        a = deeper()
        if shape in (2, 3, 4):
            return f"(-{a[0]})", -a[1]
        if shape == 5:
            its = self.random.choice(WHOLE + REAL)
            b = deeper(its)
            sign = -1.0 if its in REAL and negative(b[1]) else 1.0
            return f"{kind}({b[0]})", nearest(kind, Fraction(b[1]), sign)
        b, op = deeper(), self.random.choice("+-*/")
        return f"({a[0]} {op} {b[0]})", reckoned(kind, op, a[1], b[1])

    def truth(self, shape, deeper):
        if shape in (2, 3):
            a = deeper()
            return f"(!{a[0]})", not a[1]
        if shape in (4, 5):
            a, b, op = deeper(), deeper(), self.random.choice(["&&", "||"])
            return f"({a[0]} {op} {b[0]})", a[1] and b[1] if op == "&&" else a[1] or b[1]
        its = self.random.choice(WHOLE + REAL)
        a, b, op = deeper(its), deeper(its), self.random.choice(["<", "<=", ">", ">=", "==", "!="])
        return f"({a[0]} {op} {b[0]})", {
            "<": a[1] < b[1], "<=": a[1] <= b[1], ">": a[1] > b[1],
            ">=": a[1] >= b[1], "==": a[1] == b[1], "!=": a[1] != b[1],
        }[op]

    def asked(self, kind):
        """An expression that comes to something, as it is written and what to."""
        while True:
            self.written = self.random.random() < 0.5
            try:
                if kind in ("i32", "f32") and self.random.random() < 0.2:
                    # A number with no type written, which only these two are.
                    text, value = self.literal(kind, False)
                    turn = self.random.randrange(3)
                    if turn == 1:
                        return f"-{text}", -value
                    if turn == 2 and kind == "i32":
                        return f"~{text}", cut(kind, ~value)
                    return text, value
                text, value = self.expression(kind, self.random.randrange(1, 5))
                return (bare(text) if self.random.random() < 0.7 else text), value
            except Stops:
                continue


def bare(text):
    """The expression without the brackets round the whole of it."""
    depth = 0
    for at, one in enumerate(text):
        depth += (one == "(") - (one == ")")
        if depth == 0 and at < len(text) - 1 or text[0] != "(":
            return text
    return bare(text[1:-1])


def program(seed):
    """A program, and the lines it has to write."""
    writing = Writing(seed)
    takes = ", ".join(f"{name}: {kind}" for name, kind, _, _ in writing.given)
    names = ", ".join(name for name, _, _, _ in writing.given)
    truth = next(name for name, kind, _, _ in writing.given if kind == "bool")
    parts, calls, right = [HEAD], [], []
    for n in range(10):
        kind = writing.random.choice(TYPES)
        text, value = writing.asked(kind)
        saying = SAYING.get(kind, '"{one}"' if kind in WHOLE else '"{len(one)} {one[0]} {one[1]}"')
        places = [
            ("alone", f"plain{n}({names})"), ("let", "spelled"), ("argument", text),
            ("answer", f"given{n}({names})"), ("if", f"chosen{n}({names})"),
            ("run", "run[0]"), ("element", "grown[1]"), ("element set", "grown[0]"),
            ("field", "inside.at"), ("variable set", "later"), ("array", "list[1]"),
            ("payload", f"carried{n}(Case{n}.Some({text}))"),
            ("plain payload", f"carried{n}(Case{n}.Plain({text}))"),
        ]
        parts.append(f"""
struct Held{n} {{
    near: u8
    at: {kind}?
}}

enum Case{n} {{
    Nothing
    Some({kind}?)
    Plain({kind})
}}

fn said{n}(place: text, from: {kind}?) {{
    if let one = from {{
        let is = {saying}
        io.print("{n} {{place}}: {{is}}")
        return
    }}
    io.print("{n} {{place}}: none")
}}

fn carried{n}(case: Case{n}) -> {kind}? {{
    return match case {{
        Some(one) -> one
        Plain(one) -> one
        Nothing -> none
    }}
}}

fn plain{n}({takes}) -> {kind} {{
    return {text}
}}

fn given{n}({takes}) -> {kind}? {{
    return {text}
}}

fn chosen{n}({takes}) -> {kind}? {{
    return if {truth} -> {text} else -> {text}
}}

fn asked{n}({takes}) {{
    let spelled: {kind}? = {text}
    let run: [{kind}?; 2] = [{text}, none]
    let grown: [{kind}?] = [none, {text}]
    let list: [{kind}] = [{text}, {text}]
    let inside = Held{n}(1, none)
    let later: {kind}? = none
    grown[0] = {text}
    inside.at = {text}
    later = {text}
""")
        for place, what in places:
            parts.append(f'    said{n}("{place}", {what})\n')
            right.append(f"{n} {place}: {said(kind, value)}")
        parts.append("}\n")
        calls.append(f"    asked{n}({', '.join(text for _, _, text, _ in writing.given)})\n")
    parts.append("\nfn main() -> i32 {\n" + "".join(calls) + "    return 0\n}\n")
    return "".join(parts), right


FLOATS = ["0.0", "0.1", "1.0", "3.0", "16777217.0", "9007199254740993.0", "2147483648.0",
          "4294967296.0", "9223372036854775808.0"]
ENDS = {"f32": ["1e-45", "3.4028234e38"], "f64": ["5e-324", "1.7976931348623157e308"]}


def borders(kind):
    """The numbers at the ends of a type, and next to them."""
    if kind == "bool":
        return [False, True]
    if kind in REAL:
        found = [nearest(kind, Fraction(text)) for text in FLOATS + ENDS[kind]]
        return found + [-one for one in found]
    bits = int(kind[1:])
    most = (1 << bits - (kind[0] == "i")) - 1
    found = [0, 1, 2, 7, most, most - 1, most >> 1, (most >> 1) + 1]
    if kind[0] == "i":
        found += [-1, -2, -7, -most, -most - 1]
    if bits == 64:
        # Next to half way between two `f32`, and one more than an `f64` holds.
        found += [(1 << 54) + (1 << 30) + 1, (1 << 53) + 1]
    return sorted(set(found))


def written(kind, value):
    if kind == "bool":
        return "true" if value else "false"
    if kind in REAL:
        return ("-" if negative(value) else "") + repr(abs(value))
    if kind[0] == "i" and value == -(1 << int(kind[1:]) - 1):
        return f"-{-value - 1} - 1"
    return str(value)


def endless(kind, value):
    """A fraction as its float, and too large a one as the infinity it is."""
    try:
        return nearest(kind, value)
    except Stops:
        return math.inf if value > 0 else -math.inf


ORDER = {
    "<": lambda a, b: a < b, "<=": lambda a, b: a <= b, ">": lambda a, b: a > b,
    ">=": lambda a, b: a >= b, "==": lambda a, b: a == b, "!=": lambda a, b: a != b,
}


def answered(kind, op, a, b):
    """The type and the value of `a op b`, or None for what is no number."""
    if op in ORDER:
        return "bool", ORDER[op](a, b)
    if kind == "bool":
        return kind, (a and b) if op == "&&" else (a or b)
    if kind in REAL:
        if b == 0 and (op == "%" or op == "/" and a == 0):
            return None
        if op == "%":
            return kind, math.fmod(a, b)
        if op == "/" and b == 0:
            return kind, -math.inf if negative(a) != negative(b) else math.inf
        try:
            return kind, reckoned(kind, op, a, b)
        except Stops:
            x, y = Fraction(a), Fraction(b)
            return kind, endless(kind, x + y if op == "+" else x - y if op == "-" else x * y if op == "*" else x / y)
    if op in ("<<", ">>"):
        if not 0 <= b < int(kind[1:]):
            raise Stops
        return kind, cut(kind, a << b) if op == "<<" else a >> b
    if op in "&|^":
        return kind, a & b if op == "&" else a | b if op == "|" else a ^ b
    if op in "/%":
        if b == 0:
            raise Stops
        size = abs(a) // abs(b)
        size = -size if (a < 0) != (b < 0) else size
        return kind, held(kind, size) if op == "/" else a - size * b
    return kind, held(kind, a + b if op == "+" else a - b if op == "-" else a * b)


def converted(to, kind, value):
    if to in REAL:
        if value == 0:
            return -0.0 if kind in REAL and negative(value) else 0.0
        return endless(to, Fraction(value))
    if kind not in REAL:
        return held(to, value)
    bits = int(to[1:])
    low, high = (-(1 << bits - 1), (1 << bits - 1) - 1) if to[0] == "i" else (0, (1 << bits) - 1)
    return min(max(int(value), low), high)


def every_border():
    """Each case as its type, the text of `a op b` over two names, the two, and
    the type and value it comes to; and those that stop, without the value."""
    cases, stops = [], []

    def case(kind, shape, a, b, answer, gives=None):
        try:
            found = answer()
        except Stops:
            stops.append((kind, shape, a, b, gives or kind))
            return
        if found is not None:
            cases.append((kind, shape, a, b, *found))

    for kind in WHOLE + REAL + ["bool"]:
        ops = ["&&", "||", "==", "!="] if kind == "bool" else ["+", "-", "*", "/", "%", *ORDER]
        if kind in WHOLE:
            ops += ["&", "|", "^", "<<", ">>"]
        for op in ops:
            for a, b in itertools.product(borders(kind), repeat=2):
                case(kind, f"{{a}} {op} {{b}}", a, b, lambda: answered(kind, op, a, b))
        for a in borders(kind):
            if kind == "bool":
                case(kind, "!{a}", a, a, lambda: (kind, not a))
                continue
            if kind[0] != "u":
                case(kind, "-{a}", a, a, lambda: (kind, -a if kind in REAL else held(kind, -a)))
            if kind in WHOLE:
                case(kind, "~{a}", a, a, lambda: (kind, cut(kind, ~a)))
            for to in WHOLE + REAL:
                case(kind, f"{to}({{a}})", a, a, lambda: (to, converted(to, kind, a)), to)
    return cases, stops


def border_program(cases):
    """Many cases in one program, and the lines it has to write."""
    parts, prints, right = ["module places\n\nimport std.io\n"], [], []
    for n, (kind, shape, a, b, gives, value) in enumerate(cases):
        first, second = written(kind, a), written(kind, b)
        parts.append(f"""
const A{n}: {kind} = {first}
const B{n}: {kind} = {second}
const C{n}: {gives} = {shape.format(a=f"A{n}", b=f"B{n}")}

fn ran{n}(a: {kind}, b: {kind}) -> {gives} {{
    return {shape.format(a="a", b="b")}
}}

fn here{n}() -> {gives} {{
    let a: {kind} = {first}
    let b: {kind} = {second}
    return {shape.format(a="a", b="b")}
}}
""")
        saying = "{{bits({})}}" if gives in REAL else "{{{}}}"
        text = f"{kind}: {shape.format(a=first, b=second)}"
        for name, what in (("constant", f"C{n}"), ("let", f"here{n}()"), ("machine", f"ran{n}(A{n}, B{n})")):
            prints.append(f'    io.print("{text}, {name}: {saying.format(what)}")\n')
            right.append(f"{text}, {name}: {said(gives, value)}")
    return "".join(parts) + "\nfn main() -> i32 {\n" + "".join(prints) + "    return 0\n}\n", right


def refused_program(cases):
    """Constants that all have to be refused, and the line of each."""
    lines, wanted = ["module places", ""], []
    for n, (kind, shape, a, b, gives) in enumerate(cases):
        lines += [f"const A{n}: {kind} = {written(kind, a)}", f"const B{n}: {kind} = {written(kind, b)}",
                  f'const C{n}: {gives} = {shape.format(a=f"A{n}", b=f"B{n}")}', ""]
        wanted.append(len(lines) - 1)
    lines += ["fn main() -> i32 {"]
    lines += [f"    if C{n} != C{n} {{\n        return 1\n    }}" for n in range(len(cases))]
    return "\n".join(lines + ["    return 0", "}", ""]), wanted


def stopping_program(cases):
    """The same cases from arguments, one of them a run: the one it is told."""
    parts = ["module places\n\nimport std.os\nimport std.text\n"]
    asked = []
    for n, (kind, shape, a, b, _) in enumerate(cases):
        parts.append(f"""
fn ran{n}(a: {kind}, b: {kind}) -> bool {{
    let c = {shape.format(a="a", b="b")}
    return c == c
}}
""")
        asked.append(f"    if which == {n} && ran{n}({written(kind, a)}, {written(kind, b)}) {{\n        return 0\n    }}\n")
    return "".join(parts) + f"""
fn main() -> i32 {{
    let which = -1
    if let said = os.arg(0) {{
        if let number = text.number(said) {{
            which = number
        }}
    }}
{"".join(asked)}    return 0
}}
"""


def run(command, **more):
    """What a command says when it fails, or nothing, and the lines it wrote."""
    try:
        ran = subprocess.run(command, capture_output=True, text=True, timeout=120,
                             stdin=subprocess.DEVNULL, **more)
    except subprocess.TimeoutExpired:
        return "did not come back", []
    # From the first error on, since a warning before it would push it out.
    told = ran.stderr[max(ran.stderr.find("error["), 0):]
    why = " ".join(line for line in told.splitlines() if line.strip())
    return (f"exit {ran.returncode}: {why[:300]}" if ran.returncode else ""), ran.stdout.splitlines()


def told(case):
    kind, shape, a, b, _ = case
    return f"{kind}: {shape.format(a=written(kind, a), b=written(kind, b))}"


class Trying:
    """Runs programs, each in a directory of its own."""

    def __init__(self, kest, compiler, where):
        self.kest, self.compiler, self.where = os.path.abspath(kest), compiler, where
        self.library = os.path.abspath("lib") + "/"

    def put(self, name, text):
        path = os.path.join(self.where, name, "places.kest")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as file:
            file.write(text)
        return path

    def built(self, path):
        """What building a program as C said when it failed, and its binary."""
        beside = os.path.dirname(path)
        env = dict(os.environ, CC=self.compiler)
        env.pop("KEST_LIB", None)
        failed, _ = run([self.kest, "build", "--release", path], cwd=beside, env=env)
        return failed, os.path.join(beside, "places")

    def refused(self, name, cases):
        """That each case is refused as a constant, where it is written."""
        text, wanted = refused_program(cases)
        path = self.put(name, text)
        ran = subprocess.run([self.kest, "emit", path], capture_output=True, text=True,
                             stdin=subprocess.DEVNULL, env=dict(os.environ, KEST_LIB=self.library))
        lines = ran.stderr.splitlines()
        refused = {int(after.rsplit(":", 2)[1]) for line, after in zip(lines, lines[1:])
                   if line.startswith("error[K0504]")}
        return [f"{told(case)} as a constant has to be refused"
                for case, line in zip(cases, wanted) if line not in refused]

    def stops(self, name, cases):
        """That each case stops the machine, and the compiled program."""
        path = self.put(name, stopping_program(cases))
        ways = [("the machine", [self.kest, "run", path, "--"])]
        if self.compiler:
            failed, binary = self.built(path)
            if failed:
                return [f"{name}, compiled: {failed}"]
            ways.append(("compiled C", [binary]))
        found = []
        for way, command in ways:
            for n, case in enumerate(cases):
                failed, _ = run(command + [str(n)], env=dict(os.environ, KEST_LIB=self.library))
                if "error[K06" not in failed:
                    found.append(f"{told(case)} has to stop {way}: {failed or 'it did not'}")
        return found

    def answers(self, name, text, right):
        """Every way of running one program, and the lines that are wrong."""
        path = self.put(name, text)
        found = []
        for way in WAYS + ([None] if self.compiler else []):
            if way is None:
                said_way = "compiled"
                failed, binary = self.built(path)
                failed, lines = (failed, []) if failed else run([binary])
            else:
                said_way = " ".join(way) or "as it is"
                failed, lines = run([self.kest, "run", path],
                                    env=dict(os.environ, KEST_LIB=self.library, **way))
            if failed:
                found.append(f"{name}, {said_way}: {failed}")
                continue
            lines += ["nothing"] * (len(right) - len(lines))
            found += [f"{name}, {said_way}: `{got}`, and `{wanted}` is right"
                      for got, wanted in zip(lines, right) if got != wanted]
        return found


def main():
    reading = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    reading.add_argument("kest")
    reading.add_argument("--programs", type=int, nargs=2, metavar=("FIRST", "COUNT"),
                         default=(1, 300))
    reading.add_argument("--compiled", metavar="CC")
    asked = reading.parse_args()
    first, count = asked.programs
    with tempfile.TemporaryDirectory() as where, concurrent.futures.ThreadPoolExecutor(3) as threads:
        trying = Trying(asked.kest, asked.compiled, where)
        cases, stops = every_border()
        going = [threads.submit(trying.answers, f"borders{at}", *border_program(cases[at:at + 150]))
                 for at in range(0, len(cases), 150)]
        for at in range(0, len(stops), 150):
            going.append(threads.submit(trying.refused, f"refused{at}", stops[at:at + 150]))
            going.append(threads.submit(trying.stops, f"stops{at}", stops[at:at + 150]))
        going += [threads.submit(trying.answers, f"seed{seed}", *program(seed))
                  for seed in range(first, first + count)]
        wrong = [line for one in going for line in one.result()]
    for line in wrong[:20]:
        print(line)
    if wrong:
        print(f"{len(wrong)} answers are not what was reckoned outside this language")
        return 1
    compiled = " and as compiled C" if asked.compiled else ""
    print(f"{len(cases)} answers at the ends of every type as a constant, in a `let` and in the "
          f"machine, and {count} random programs of ten expressions in thirteen places from seed "
          f"{first}, are what was reckoned outside this language, the same {len(WAYS)} ways{compiled}; "
          f"and {len(stops)} that have to stop are refused as a constant and stop the machine"
          + (" and the compiled program" if asked.compiled else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
