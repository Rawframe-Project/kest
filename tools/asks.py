#!/usr/bin/env python3
"""Whether what a host asks by name takes as long in a large program.

    python3 tools/asks.py JUDGE

A host lends, and looks a function up, for every call it makes, and no step of a
budget pays for it. How many types and functions there are is the program's to
say, so an answer may not go over them. Here are two programs, one that has next
to nothing and one with thousands of types, functions and cases, and every kind
of name is asked of both (`names` of `tools/judge.c`). In the large one an answer
takes about five times as long at the most in the build that checks itself,
where going over them would take hundreds.
"""

import os
import sys
import tempfile

from judge import Judge

# What a busy computer may add to a few hundred nanoseconds.
TIMES = 12


def program(many, deep):
    """One with `many` types and functions, and an enum `deep` in itself."""
    lines = ["module asks", "", "struct Row {\n    a: i32\n}", "",
             "enum E0 {\n    a(i32)\n    b(i32)\n}", ""]
    for i in range(1, deep):
        lines += ["enum E%d {\n    a(E%d)\n    b(E%d)\n}\n" % (i, i - 1, i - 1)]
    lines += ["struct Cased {\n    a: E%d\n}\n" % (deep - 1)]
    for i in range(many):
        lines += ["struct T%d {\n    a: i32\n}\n" % i,
                  "fn goes%d() -> i32 {\n    let all: [T%d] = []\n"
                  "    return len(all)\n}\n" % (i, i)]
    lines += ["fn kept<T>(all: [T]) -> i32 {\n    return len(all)\n}\n",
              "fn goes() -> i32 {\n    let rows: [Row] = []\n"
              "    let cased: [Cased] = []\n"
              "    return kept(rows) + len(cased)\n}\n",
              "fn main() -> i32 {\n    return goes()\n}"]
    return "\n".join(lines) + "\n"


def main():
    wrong, said = [], []
    with tempfile.TemporaryDirectory() as room:
        judge = Judge(os.path.abspath(sys.argv[1]), room, 120)
        took = []
        for name, text in (("the small one", program(1, 1)),
                           ("the large one", program(3000, 12))):
            got = judge.ask(name, text, "names")
            if got.ended != 0:
                print("asks: %s: %s" % (name, got.said[:600]))
                return 1
            took.append(dict(line.split() for line in got.said.splitlines()
                             if not line.startswith("judged")))
        for name, small in took[0].items():
            few, many = float(small), float(took[1][name])
            said.append("%s %.0f and %.0f" % (name, few, many))
            if many > TIMES * max(few, 100):
                wrong.append("`%s` takes %.0f ns in a small program and %.0f in "
                             "a large one" % (name, few, many))
        wrong += ["%s: %s" % one for one in Judge.ended_badly()]
    for one in wrong:
        print("asks: " + one)
    print("nanoseconds in a small program and in a large one: " +
          ", ".join(said))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
