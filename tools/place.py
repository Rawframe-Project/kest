#!/usr/bin/env python3
"""Whether the machine keeps its place in the code in a register.

    python3 tools/place.py LIBRARY [OBJDUMP]

The instruction loop reads where it is at every instruction and writes it back.
A compiler that has one register too few puts that on the stack, and then every
instruction loads and stores it: nothing answers otherwise and no count of steps
changes, and the machine is some percent slower. What tips it may be a few lines
anywhere in the loop, so this reads the loop that was built. Every handler ends in
a jump through a table, and where the place is on the stack nearly every one
writes the same word of it just before that jump.

Where this fails, look at `THE_PLACE` in `src/vm.c` first, then at what the change
put into the loop: a helper written into it may need the register, and one kept
out of it, or its address not taken, gives it back. Measure the cycles of the
benches before and after, as docs/operations/benchmarks.md says.

It reads a build with the flags of this repository. With others, `-flto` for one,
it may fail on a loop that is right, or find none.
"""

import collections
import re
import shutil
import subprocess
import sys

# How many instructions before its jump a handler is looked at, and the share of
# the handlers that may write one word there.
BEFORE = 10
MOST = 0.25


def main():
    objdump = sys.argv[2] if len(sys.argv) > 2 else "objdump"
    if shutil.which(objdump) is None:
        print("place: objdump is not here, and it reads what was built")
        return 77
    read = subprocess.run([objdump, "-d", "--no-show-raw-insn", sys.argv[1]],
                          capture_output=True, encoding="utf-8",
                          errors="replace", check=False).stdout
    if "x86-64" not in read:
        print("place: this reads the loop of an x86-64 alone")
        return 77
    jumps, words, last, inside = 0, collections.Counter(), [], False
    for line in read.splitlines():
        if line.endswith(">:"):
            inside = line.endswith("<run_body>:")
            last = []
        elif inside and "\t" in line:
            code = line.split("\t", 1)[1]
            last = last[-BEFORE:] + [code]
            if re.match(r"(notrack )?jmpq?\s+\*", code):
                jumps += 1
                words.update({found.group(1) for found in (
                    re.match(r"movq?\s+%r\w+, ?(-?\w*\(%r[sb]p\))$", one)
                    for one in last) if found})
                last = []
    if jumps < 100:
        print("place: %d jumps through a table are in the loop, and there is "
              "one for each of some hundred instructions; it reads a build "
              "with this repository's own flags alone" % jumps)
        return 1
    word, many = (words.most_common(1) or [("no word", 0)])[0]
    print("%d of %d handlers write %s of the stack before they jump, and %d "
          "may" % (many, jumps, word, jumps * MOST))
    if many > jumps * MOST:
        print("place: the loop keeps its place on the stack; `tools/place.py` "
              "says what to do, and that it reads a build with this "
              "repository's own flags alone")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
