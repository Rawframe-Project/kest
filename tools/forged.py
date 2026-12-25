"""Programs for `tools/fuzz-forge.c` to change one number of.

    forged.py DIRECTORY FIRST COUNT

Each is a few short functions over values whose slots mean one thing or another
by a tag, a length beside its text, or an index: an enum with text in one case
and numbers in the next, a run of either, a value put together in one place and
taken apart in another. Between them stand the lines a number of which, changed,
writes over one of those: nought put away on one way and not on the other, an
element of a run set by an index, a field, a count. The numbers are large, so
that one read as an address or as a length is read far from anything.
"""
import os
import random
import sys

CARRIED = [["text"], ["i32", "i32"], ["i64"], ["[i32]"], ["text", "i32"],
           ["i32", "text"], ["i64", "[i32]"], ["i32", "i32", "i32"], []]


class Forged:
    def __init__(self, seed):
        self.pick = random.Random(seed)
        self.names = 0
        self.enums = {}
        self.lines = ["module forged\n", "import std.io\n",
                      "struct Held {\n    a: i32\n    t: text\n    b: i32\n}\n"]
        for number in range(self.pick.randint(1, 3)):
            self.declares(f"E{number}")
        for name in self.enums:
            self.told(name)
        self.said_as()
        self.functions = [self.function(f"f{n}")
                          for n in range(self.pick.randint(1, 3))]
        self.main()
        self.text = "\n".join(self.lines)

    def declares(self, name):
        cases = self.pick.sample(CARRIED, self.pick.randint(2, 4))
        if self.enums and self.pick.random() < 0.5:
            inner = self.pick.choice(list(self.enums))
            cases[0] = self.pick.choice([[inner], [inner, "i32"],
                                         ["i32", inner], [inner, inner]])
            if self.pick.random() < 0.4:
                # The inner one stands first whichever case it is.
                cases = [[inner], [inner, "i32"]][:self.pick.randint(1, 2)]
        self.pick.shuffle(cases)
        self.enums[name] = cases
        self.lines.append(f"enum {name} {{\n" + "".join(
            f"    c{i}" + (f"({', '.join(of)})" if of else "") + "\n"
            for i, of in enumerate(cases)) + "}\n")

    def name(self, begins):
        self.names += 1
        return f"{begins}{self.names}"

    def number(self):
        return self.pick.randint(100000, 200000)

    def value(self, of):
        if of == "text":
            return f'"w{self.pick.randint(0, 99)}"'
        if of == "[i32]":
            return f"[{self.number()}, {self.number()}]"
        if of in self.enums:
            case = self.pick.randrange(len(self.enums[of]))
            held = ", ".join(self.value(part)
                             for part in self.enums[of][case])
            return f"{of}.c{case}" + (f"({held})" if held else "")
        return str(self.number())

    def reads(self, of, value, pad):
        """Lines that read all of a value."""
        if of in self.enums:
            return f"{pad}said = \"{{said}}{{told{of}({value})}}\"\n"
        if of == "[i32]":
            return f"{pad}said = \"{{said}}{{len({value})}}{{{value}[0]}}\"\n"
        return f"{pad}said = \"{{said}}{{{value}}}\"\n"

    def taken_apart(self, of, value, pad):
        said = f"{pad}match {value} {{\n"
        for case, held in enumerate(self.enums[of]):
            names = [self.name("p") for _ in held]
            said += (f"{pad}    c{case}" +
                     (f"({', '.join(names)})" if names else "") + " {\n")
            for part, name in zip(held, names):
                said += self.reads(part, name, pad + "        ")
            if not held:
                said += f'{pad}        said = "{{said}}-"\n'
            said += f"{pad}    }}\n"
        return said + f"{pad}}}\n"

    def told(self, of):
        self.lines.append(f"fn told{of}(x: {of}) -> text {{\n"
                          '    let said = ""\n' +
                          self.taken_apart(of, "x", "    ") +
                          "    return said\n}\n")

    def function(self, name):
        of = self.pick.choice(list(self.enums))
        runs = self.pick.random() < 0.4
        self.lines.append(
            f"fn {name}(a: {of}, b: {of}, t: text, i: i32, n: i32) -> text "
            "{\n"
            '    let said = ""\n    let z = 1\n    let kept = a\n'
            f"    let row: [i32; 3] = [n, {self.number()}, n]\n"
            '    let words: [text; 3] = ["x", t, "yz"]\n'
            f"    let held = Held(n, t, {self.number()})" +
            (f"\n    let run: [{of}; 3] = [a, b, a]" if runs else ""))
        ways = [
            lambda: f"    if n > {self.number()} {{\n        z = 0\n    }}\n",
            lambda: "    z = 0\n", lambda: "    row[i] = 0\n",
            lambda: "    row[i] = z\n", lambda: "    z = row[i]\n",
            lambda: "    words[i] = t\n", lambda: "    held.t = words[i]\n",
            lambda: "    held.b = z\n", lambda: "    held.a = 0\n",
            lambda: "    held = Held(z, words[i], n)\n",
            lambda: self.put_in_another(of),
            lambda: f"    if n > {self.number()} {{\n        kept = b\n"
                    "    }\n",
            lambda: "    for j in 0..i {\n        z += j\n        kept = b\n"
                    "    }\n",
            lambda: f"    kept = {self.value(of)}\n",
            lambda: self.taken_apart(of, "kept", "    "),
            lambda: self.taken_apart(of, "a", "    "),
            lambda: '    said = "{said}{words[i]}{held.t}{z}"\n',
            lambda: '    said = "{said}{row[i]}{held.a}{held.b}"\n',
        ]
        if runs:
            ways += [lambda: "    run[i] = kept\n",
                     lambda: "    kept = run[i]\n",
                     lambda: self.taken_apart(of, "run[i]", "    "),
                     lambda: f"    for one in run {{\n        kept = one\n"
                             "    }\n"]
        for _ in range(self.pick.randint(4, 9)):
            self.lines.append(self.pick.choice(ways)().rstrip("\n"))
        self.lines.append(self.taken_apart(of, "kept", "    ") +
                          '    return "{said}{held.t}{z}{row[0]}{words[2]}"'
                          "\n}\n")
        return name, of

    def said_as(self):
        """What a value of an enum may be said to be made as in its place: a
        struct as wide, which begins with a small one."""
        self.lines.append("enum Small {\n    c0(i32)\n    c1(i32)\n"
                          "    c2(i32)\n}\n")
        made = []
        for wide in range(3, 9):
            fields = "".join(f"    n{i}: i32\n" for i in range(wide - 2))
            self.lines.append(f"struct S{wide} {{\n    e: Small\n{fields}}}\n")
            made.append(f"    let s{wide} = [S{wide}(Small.c0(n)" +
                        ", n" * (wide - 2) + ")]")
        self.lines.append("fn laid(n: i32) -> i32 {\n" + "\n".join(made) +
                          "\n    return " +
                          " + ".join(f"len(s{wide})" for wide in range(3, 9)) +
                          "\n}\n")

    def put_in_another(self, of):
        """A value whose case a match has told, put in a case of another."""
        others = [(name, case, held) for name, cases in self.enums.items()
                  for case, held in enumerate(cases) if of in held]
        if not others:
            return "    z = 0\n"
        name, case, held = self.pick.choice(others)
        parts = ", ".join("kept" if part == of else self.value(part)
                          for part in held)
        put = self.name("o")
        lines = "    match kept {\n"
        for own, carried in enumerate(self.enums[of]):
            names = ", ".join(self.name("p") for _ in carried)
            lines += (f"        c{own}" + (f"({names})" if names else "") +
                      f" {{\n            let {put} = {name}.c{case}({parts})\n"
                      f'            said = "{{said}}{{told{name}({put})}}"\n'
                      "        }\n")
        return lines + "    }\n"

    def main(self):
        self.lines.append("fn main() -> i32 {\n    io.print(\"{laid(1)}\")\n"
                          "    for i in 0..3 {")
        for name, of in self.functions:
            for case in range(3):
                n = self.pick.choice([5, 150000, 250000])
                self.lines.append(
                    f"        io.print({name}({self.value(of)}, "
                    f"{self.value(of)}, \"v{case}\", i, {n}))")
        self.lines.append("    }\n    return 0\n}\n")


def main():
    directory, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    os.makedirs(directory, exist_ok=True)
    for seed in range(first, first + count):
        with open(os.path.join(directory, f"forged-{seed}.kest"), "w",
                  encoding="utf-8") as out:
            out.write(Forged(seed).text)


if __name__ == "__main__":
    main()
