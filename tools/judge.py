"""The other end of `tools/judge.c`: starts of the checking build, each asked
one program after another, since a start takes as long as several programs.

A start is asked `MOST` programs and then ended, which is when it looks for what
none of them gave back. Where it finds something, new starts are asked half of
those programs again and again until one is left, and that is named.
"""

import collections
import os
import subprocess
import tempfile
import threading

# How many programs one start is asked.
MOST = 512

# What came of one program: what `kest run` would end with, or nothing where the
# program stopped the build, and what it printed and what was said of it.
Answer = collections.namedtuple("Answer", "ended printed said")


class Judge:
    """The starts that one thread asks, with some switches set."""

    every = []

    def __init__(self, command, room, longest=None, **switches):
        self.command, self.longest = command, longest
        self.settings = {name: held for name, held in os.environ.items()
                         if name not in ("KEST_NOBLOCKS", "KEST_LESS")}
        self.settings.update(switches)
        self.ran = None
        # What the start that goes on was asked, and what ended badly.
        self.asked = []
        self.bad = []
        self.every.append(self)
        # A file no other judge has, though two threads make theirs at once.
        held, self.path = tempfile.mkstemp(".kest", "judged", room)
        os.close(held)

    def ask(self, name, text, way="-"):
        """What comes of the program `text`, asked for in `way`."""
        if len(self.asked) >= MOST:
            self.end()
        self.asked.append((name, text, way))
        return self._answer(text, way)

    def end(self):
        """Ends the start that goes on, and names the program after which that
        ends badly, if one does."""
        asked, self.asked = self.asked, []
        said = self._ended()
        if said is None:
            return

        def badly(some):
            for _, text, way in some:
                self._answer(text, way)
            return self._ended() is not None

        name = "%s, or one of %d after it" % (asked[0][0], len(asked) - 1)
        if badly(asked):
            while len(asked) > 1:
                half = asked[:len(asked) // 2]
                asked = half if badly(half) else asked[len(half):]
            name = asked[0][0]
        self.bad.append((name, said))

    @classmethod
    def ended_badly(cls):
        """Ends every start, and gives each name with what was said there."""
        for judge in cls.every:
            judge.end()
        return [one for judge in cls.every for one in judge.bad]

    def _answer(self, text, way):
        with open(self.path, "w", encoding="utf-8", newline="\n") as out:
            out.write(text)
        if self.ran is None:
            self.ran = subprocess.Popen(
                [self.command], stdin=subprocess.PIPE, text=True,
                encoding="utf-8", errors="replace",
                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
                env=self.settings)
        ran, late = self.ran, []
        if self.longest is not None:
            timer = threading.Timer(self.longest,
                                    lambda: (late.append(1), ran.kill()))
            timer.start()
        try:
            ran.stdin.write("%s %s\n" % (way, self.path))
            ran.stdin.flush()
            said, printed, length = [], [], None
            for line in ran.stderr:
                if line.startswith("judged "):
                    return Answer(int(line.split()[1]),
                                  (length, "".join(printed)), "".join(said))
                if line.startswith("printed "):
                    length = int(line.split()[1])
                elif line.startswith("|"):
                    printed.append(line[1:])
                else:
                    said.append(line)
        finally:
            if self.longest is not None:
                timer.cancel()
        # It ended with this program, and the next one gets a new start.
        ran.wait()
        self.ran = None
        if late:
            raise subprocess.TimeoutExpired(self.command, self.longest)
        return Answer(None, None, "".join(said))

    def _ended(self):
        """What a start says as it ends, or nothing where it ends well."""
        ran, self.ran = self.ran, None
        if ran is None:
            return None
        said = ran.communicate()[1]
        return said if ran.returncode != 0 or said else None
