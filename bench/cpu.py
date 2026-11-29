"""The processor time one command took, in milliseconds, for a machine with
no `perf`: a WSL distribution or a container that is not allowed counters.

What `bench/compare.sh` and `bench/compile.sh` take from `perf stat` is the
child's task clock; this is the same thing as the kernel accounts it to the
child that exited, user and system time together, read with `wait4` so that
nothing this process does is counted. It counts no instructions, so a row
taken this way says `-` for them, as a machine without the counter does.

    python3 bench/cpu.py command [args...]

Prints the milliseconds, or exits 1 with nothing printed when the command did
not exit 0.
"""
import os
import subprocess
import sys


def main():
    if len(sys.argv) < 2:
        print("usage: cpu.py command [args...]", file=sys.stderr)
        return 2
    child = subprocess.Popen(sys.argv[1:], stdin=subprocess.DEVNULL,
                             stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL)
    _, status, usage = os.wait4(child.pid, 0)
    # Told the child is gone, so it does not wait for it again on the way out.
    child.returncode = os.waitstatus_to_exitcode(status)
    if child.returncode != 0:
        return 1
    print("%.3f" % ((usage.ru_utime + usage.ru_stime) * 1000.0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
