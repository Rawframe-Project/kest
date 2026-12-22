"""A value that has no type, handed to every builtin and to every form that
makes a type of what it holds, in every shape a value is held in.

What is wrong with such a program is the name that is not there. What is made
of it is checked all the same, and has to end in words: a compiler that ends
without one ends an editor with it. The builtins are the words the checker asks
a call for, read out of `src/check.c`, so one that is added is asked here by
itself, and the list it suggests names from is held to the same words.

    tools/check_untyped.py KEST...
"""
import os
import re
import subprocess
import sys
import tempfile

TOP = """struct Box<T> {
    v: T
}

struct Pair<A, B> {
    a: A
    b: B
}

struct Row {
    s: [nope; 3]
    o: nope?
}

enum Opt<T> {
    Some(T)
    Two(T, T)
    Empty
}

fn maybe<T>(x: T) -> T? {
    return x
}

fn three<T>(x: T) -> [T; 3] {
    return [x, x, x]
}

fn given<T>(x: T, body: block(T) -> T) -> T? {
    return body(x)
}

fn nothing() {
    return
}

"""

VALUES = ["nope", "nope()", "nope.x", '1 + "a"', "Box(nope)", "nothing()",
          "none", "(if nope -> 1 else -> 2)", "Opt.Nope", "Opt"]
HELD = ["%s", "[%s]", "[%s, %s]", "[[%s]]", "[maybe(%s)]", "[Box(%s)]",
        "three(%s)", "Pair(%s, 1)", "Opt.Two(%s, %s)", "[%s, %s, %s]"]
CALLS = ["{0}({1})", "{0}({1}, 1)", "{0}({1}, {2})", "{0}({1}, 1, 1)",
         "({1}).{0}()", "({1}).{0}(0)"]
FORMS = ["let a = %s", "let a: [i32; 3] = %s", "let a: i32? = %s",
         "let a: Box<i32> = %s", "let a = Row(%s, none)",
         "let a = Row([1, 2, 3], %s)", "let a = pop([%s])\nlet b = [a, a]",
         "for one in %s {\nlet b = pop([one])\n}",
         "if let one = %s {\nlet b = Box(one)\n}",
         "let a = %s\nlet b = a[0]\nlet c = a == a\nlet d = \"{a}\"",
         "let a = given(%s, |x| pop([x]))",
         "let a = match %s {\nSome(x) -> x\nelse -> 1\n}"]


def builtins():
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    with open(os.path.join(here, "src", "check.c"), encoding="utf-8") as held:
        text = held.read()
    asked = set(re.findall(r'is_builtin\([^;{]*?"(\w+)"\)', text))
    start = text.index("const BUILTINS[] = {")
    listed = set(re.findall(r'"(\w+)"', text[start:text.index("};", start)]))
    if not asked or asked != listed:
        sys.exit("the checker asks a call for %s, and its list of builtins "
                 "has %s" % (" ".join(sorted(asked - listed)) or "no more",
                             " ".join(sorted(listed - asked)) or "no more"))
    return sorted(asked)


def bodies(name):
    for value in VALUES:
        for shape in HELD:
            held = shape.replace("%s", value)
            if name is None:
                for form in FORMS:
                    # What an `if` or a `match` asks has no brackets round it.
                    if not (held.startswith("(") and
                            re.search("match %s|if let one = %s", form)):
                        yield form.replace("%s", held)
            else:
                for call in CALLS:
                    yield "let a = " + call.format(name, held, value)


def main():
    if len(sys.argv) < 2:
        sys.exit("check_untyped.py is handed the compilers to ask")
    asked = 0
    wrong = []
    names = builtins()
    with tempfile.TemporaryDirectory() as room:
        path = os.path.join(room, "untyped.kest")

        def ends(kest, some):
            with open(path, "w", encoding="utf-8", newline="\n") as out:
                out.write(TOP + "".join("fn f%d() {\n%s\n}\n\n" % one
                                        for one in enumerate(some)))
            ran = subprocess.run([kest, "check", path], capture_output=True,
                                 stdin=subprocess.DEVNULL, timeout=120)
            # What cannot be read is never checked, and would hide the rest.
            unread = re.search(rb"error\[K02.*", ran.stderr)
            if unread is not None:
                sys.exit("check_untyped.py wrote what is not Kest: %s" %
                         unread.group().decode("utf-8", "replace"))
            return ran.returncode != 1 or b"error[" not in ran.stderr or \
                b"fault in the compiler" in ran.stderr

        for kest in sys.argv[1:]:
            for name in [None] + names:
                some = list(bodies(name))
                asked += len(some)
                if not ends(kest, some):
                    continue
                # One of them, found by halves.
                while len(some) > 1:
                    half = some[:len(some) // 2]
                    some = half if ends(kest, half) else some[len(half):]
                wrong.append("%s ends without an answer over: %s" %
                             (os.path.basename(kest), some[0]))
    if wrong:
        print("\n".join(wrong))
        return 1
    print("%d ways to hand on a value with no type, over %d builtins, each "
          "ending in words" % (asked, len(names)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
