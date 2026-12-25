"""Random right programs of values inside values: enums, structs, optionals and
runs in one another, taken apart, made again, kept, walked and handed over. Each
says every value it holds, and what it has to say is known from how the value
was made. `tools/passes.py` runs them.

    values.py DIRECTORY FIRST COUNT

writes them instead, their numbers large, for `tools/fuzz-forge.c` to change: a
number read as an address or a length is then read far from anything.
"""
import os
import random
import sys

HEAD = "module passes\n\nimport std.io\n"

# What each value of a wide struct or enum goes through beside being said, one
# of a run in an array that the index itself moves among it.
THROUGH = """fn through{t}(xs: [{t}], x: {t}, i: i32) -> {t} {{
    let ys: [{t}] = array()
    push(ys, x)
    push(ys, xs[i])
    ys[0] = ys[1]
    let run: [{t}; 2] = [x, x]
    run[i] = ys[0]
    let one: {t}? = run[i]
    if let held = one {{
        if i > 5 {{
            return x
        }}
        return held
    }}
    return x
}}

struct Row{t} {{
    run: [{t}; 2]
}}

fn grown{t}(rows: [Row{t}], x: {t}) -> i32 {{
    for i in 0..20 {{
        push(rows, Row{t}([x, x]))
    }}
    return 1
}}

fn moved{t}(x: {t}, y: {t}) -> {t} {{
    let rows: [Row{t}] = [Row{t}([y, x])]
    let one = rows[0].run[grown{t}(rows, y)]
    rows[0].run[grown{t}(rows, y) - 1] = one
    return rows[0].run[0]
}}
"""

SAID = """    let a{n}: {t} = {value}
    let b{n}: {t} = {other}
    io.print(told{t}(a{n}))
    io.print(told{t}(again{t}(a{n}, 2)))
    io.print(told{t}(through{t}([b{n}, a{n}], b{n}, 1)))
    io.print(told{t}(moved{t}(a{n}, b{n})))"""


def held_by(run):
    """What `[T; 3]` or `[T]` is of, and how many, or None for an array."""
    inside = run[1:-1]
    if ";" in inside and inside.rindex(";") > inside.rfind("]"):
        of, count = inside.rsplit("; ", 1)
        return of, int(count)
    return inside, None


class Values:
    def __init__(self, seed, least=0):
        self.pick = random.Random(seed)
        self.least = least
        self.types = {}
        self.kest = [HEAD]
        self.named = 0
        for number in range(self.pick.randint(3, 6)):
            self.declares(number)
        for name in self.types:
            self.told(name)
            self.again(name)
            self.kest.append(THROUGH.format(t=name))
        self.same = ""
        self.tables()
        self.kest.append("fn main() -> i32 {")
        for number in range(6):
            name = self.pick.choice(list(self.types))
            value, says = self.value(name)
            other, _ = self.value(name)
            self.kest.append(SAID.format(n=number, t=name, value=value,
                                         other=other))
            self.same += (says + "\n") * 4
        self.kest.append("    for i in 0..3 {")
        for number, (name, said) in enumerate(self.tabled):
            self.kest.append(f"        let here{number}: [{name}; 3] = "
                             f"{self.written[number]}\n"
                             f"        io.print(told{name}(T{number}[i]))\n"
                             f"        io.print(told{name}(here{number}[i]))")
        self.kest.append("    }")
        for at in range(3):
            for _, said in self.tabled:
                self.same += (said[at] + "\n") * 2
        self.kest.append("    return 0\n}\n")
        self.text = "\n".join(self.kest)

    def tables(self):
        """Constants of the module, and the same written where they are read."""
        self.tabled, self.written = [], []
        for name in filter(self.constant, self.types):
            made = [self.value(name) for _ in range(3)]
            values = "[" + ", ".join(value for value, _ in made) + "]"
            self.kest.append(f"const T{len(self.tabled)}: [{name}; 3] = "
                             f"{values}\n")
            self.tabled.append((name, [says for _, says in made]))
            self.written.append(values)

    def constant(self, of):
        """Whether a value of a type may be one: no array is, nor an optional."""
        if of.endswith("?"):
            return False
        if of.startswith("["):
            inside, count = held_by(of)
            return count is not None and self.constant(inside)
        held = self.types.get(of, [])
        parts = held if isinstance(held, list) else sum(held.values(), [])
        return all(self.constant(part) for part in parts)

    def answers(self):
        return self.same

    def width(self, of):
        """At most how many slots a value of a type takes."""
        if of.endswith("?"):
            return self.width(of[:-1]) + 1
        if of.startswith("["):
            inside, count = held_by(of)
            return 1 if count is None else self.width(inside) * count
        held = self.types.get(of, [])
        parts = held if isinstance(held, list) else sum(held.values(), ["i32"])
        return sum(map(self.width, parts)) or 2

    def a_type(self):
        """One declared before, or a plain one, and what may stand around it."""
        of = self.pick.choice(["i32", "text", "i64", "bool", "u8", "f32"])
        if self.types and self.pick.random() < 0.6:
            of = self.pick.choice([name for name in self.types
                                   if self.width(name) < 100] or [of])
        around = self.pick.random()
        if around < 0.12:
            return f"{of}?"
        if around < 0.24:
            return f"[{of}; {self.pick.choice([2, 3, 9])}]"
        return f"[{of}]" if around < 0.32 else of

    def declares(self, number):
        if self.pick.random() < 0.3:
            held = [self.a_type() for _ in range(self.pick.randint(1, 4))]
            self.types[f"S{number}"] = held
            lines = [f"    f{i}: {of}" for i, of in enumerate(held)]
            self.kest.append("\n".join([f"struct S{number} {{"] + lines +
                                       ["}\n"]))
            return
        cases = {f"c{i}": [self.a_type()
                           for _ in range(self.pick.choice([0, 1, 1, 2, 3]))]
                 for i in range(self.pick.randint(2, 4))}
        self.types[f"E{number}"] = cases
        lines = [f"    {name}" + (f"({', '.join(held)})" if held else "")
                 for name, held in cases.items()]
        self.kest.append("\n".join([f"enum E{number} {{"] + lines + ["}\n"]))

    def values(self, types):
        made = [self.value(of) for of in types]
        return (", ".join(value for value, _ in made),
                "".join(says for _, says in made))

    def value(self, of):
        """A value of a type as it is written, and what a program says of it."""
        if of.endswith("?"):
            if self.pick.random() < 0.3:
                return "none", "-"
            value, says = self.value(of[:-1])
            # A number takes the type it is wanted as, but through no optional.
            return (f"{of[:-1]}({value})" if of[:-1] in ("u8", "i64") else
                    value), says
        if of.startswith("["):
            inside, count = held_by(of)
            value, says = self.values(
                [inside] * (count or self.pick.randint(1, 2)))
            return f"[{value}]", f"<{says}>"
        held = self.types.get(of)
        if isinstance(held, list):
            value, says = self.values(held)
            return f"{of}({value})", f"({says})"
        if held is not None:
            case = self.pick.choice(list(held))
            value, says = self.values(held[case])
            return (f"{of}.{case}" + (f"({value})" if value else ""),
                    f"{case}({says})")
        number = self.pick.randint(0, 99)
        if of in ("i32", "i64"):
            number += self.least
        value = {"bool": "true" if number % 2 else "false",
                 "f32": f"{number}.5", "text": f"t{number}"}.get(of,
                                                                 str(number))
        return f'"{value}"' if of == "text" else value, f"{value},"

    def says(self, indent, what):
        self.kest.append("    " * indent + f'said = "{{said}}{what}"')

    def tells(self, of, value, indent):
        """The lines that say what `value` holds."""
        pad = "    " * indent
        self.named += 1
        name = f"v{self.named}"
        if of.endswith("?"):
            self.kest.append(f"{pad}if let {name} = {value} {{")
            self.tells(of[:-1], name, indent + 1)
            self.kest.append(f"{pad}}} else {{")
            self.says(indent + 1, "-")
            self.kest.append(f"{pad}}}")
        elif of.startswith("["):
            self.says(indent, "<")
            self.kest.append(f"{pad}for {name} in {value} {{")
            self.tells(held_by(of)[0], name, indent + 1)
            self.kest.append(f"{pad}}}")
            self.says(indent, ">")
        elif of in self.types:
            self.says(indent, f"{{told{of}({value})}}")
        else:
            self.says(indent, f"{{{value}}},")

    def told(self, name):
        held = self.types[name]
        self.kest.append(f"fn told{name}(x: {name}) -> text {{\n"
                         '    let said = ""')
        if isinstance(held, list):
            self.says(1, "(")
            for i, of in enumerate(held):
                self.tells(of, f"x.f{i}", 1)
            self.says(1, ")")
        else:
            self.kest.append("    match x {")
            for case, carried in held.items():
                self.kest.append(f"        {self.bound(case, carried)} {{")
                self.says(3, f"{case}(")
                for i, of in enumerate(carried):
                    self.tells(of, f"{case}p{i}", 3)
                self.says(3, ")")
                self.kest.append("        }")
            self.kest.append("    }")
        self.kest.append("    return said\n}\n")

    @staticmethod
    def bound(case, carried):
        names = ", ".join(f"{case}p{i}" for i in range(len(carried)))
        return f"{case}({names})" if names else case

    def made_again(self, types, names):
        """What was taken out, some of it made again on the way."""
        return ", ".join(
            f"again{of}({name}, times)"
            if of in self.types and self.pick.random() < 0.5 else name
            for of, name in zip(types, names))

    def again(self, name):
        held = self.types[name]
        self.kest.append(f"fn again{name}(x: {name}, times: i32) -> {name} {{")
        if isinstance(held, list):
            names = [f"x.f{i}" for i in range(len(held))]
            self.kest.append(f"    return {name}"
                             f"({self.made_again(held, names)})\n}}\n")
            return
        self.kest.append("    let kept = x\n    for i in 0..times {\n"
                         "        kept = x\n    }\n    match kept {")
        for case, carried in held.items():
            names = [f"{case}p{i}" for i in range(len(carried))]
            made = self.made_again(carried, names)
            self.kest.append(f"        {self.bound(case, carried)} {{\n"
                             f"            return {name}.{case}" +
                             (f"({made})" if made else "") + "\n        }")
        self.kest.append("    }\n}\n")


def main():
    directory, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    os.makedirs(directory, exist_ok=True)
    for seed in range(first, first + count):
        with open(os.path.join(directory, f"values-{seed}.kest"), "w",
                  encoding="utf-8") as out:
            out.write(Values(seed, 100000).text)


if __name__ == "__main__":
    main()
