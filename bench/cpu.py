"""The processor time one command took, in milliseconds, for a machine with
no `perf` command: a WSL distribution or a container without the tools.

What `bench/compare.sh` and `bench/compile.sh` take from `perf stat` is the
child's task clock and the instructions it retired in user space. This opens
the same counters itself, through `perf_event_open`, on the child and
everything it starts, from the moment it becomes the command until it exits.
A kernel that keeps `perf_event_paranoid` at 2, as WSL's does, lets anybody
count their own children's user space, which is what `instructions:u` is.

Where the kernel will not open a counter, the time is what it accounts to the
child that exited instead, user and system together, read with `wait4` so
that nothing this process does is counted. That is coarse: WSL's kernel
accounts it in ticks, and a run shorter than one read as nothing, which is why
the counter comes first.

    python3 bench/cpu.py [--instructions | --cycles] command [args...]

Prints the milliseconds, and with `--instructions` the instructions after
them, or with `--cycles` the processor's cycles (`-` where there is no counter
for them), or exits 1 with nothing printed when the command did not exit 0.
"""
import ctypes
import os
import platform
import struct
import sys

# `perf_event_open` has no wrapper in libc, so it is called by its number.
SYSCALL = {"x86_64": 298, "aarch64": 241, "arm64": 241}
HARDWARE, SOFTWARE = 0, 1
COUNTS = {"--cycles": 0, "--instructions": 1}
TASK_CLOCK = 1
# Disabled, counting what the child starts, leaving out the kernel and the
# hypervisor, and switched on when the child becomes the command.
FLAGS = (1 << 0) | (1 << 1) | (1 << 5) | (1 << 6) | (1 << 12)


def counter(libc, number, pid, kind, config):
    """A counter of `kind` and `config` on `pid`, or None."""
    attr = bytearray(112)
    struct.pack_into("IIQ", attr, 0, kind, len(attr), config)
    struct.pack_into("Q", attr, 40, FLAGS)
    raw = (ctypes.c_char * len(attr)).from_buffer(attr)
    fd = libc.syscall(number, raw, pid, -1, -1, 0)
    return fd if fd >= 0 else None


def read(fd):
    if fd is None:
        return None
    try:
        return struct.unpack("Q", os.read(fd, 8))[0]
    finally:
        os.close(fd)


def main():
    args = sys.argv[1:]
    counting = COUNTS.get(args[0]) if args else None
    if counting is not None:
        args = args[1:]
    if not args:
        print("usage: cpu.py [--instructions | --cycles] command [args...]",
              file=sys.stderr)
        return 2
    go, told = os.pipe()
    pid = os.fork()
    if pid == 0:
        # The child waits to be told the counters are on it, so they see it
        # become the command and nothing before.
        os.close(told)
        os.read(go, 1)
        os.close(go)
        nothing = os.open(os.devnull, os.O_RDWR)
        for fd in (0, 1, 2):
            os.dup2(nothing, fd)
        try:
            os.execvp(args[0], args)
        finally:
            os._exit(127)
    os.close(go)
    clock = counted = None
    number = SYSCALL.get(platform.machine())
    if number is not None:
        libc = ctypes.CDLL(None, use_errno=True)
        clock = counter(libc, number, pid, SOFTWARE, TASK_CLOCK)
        if counting is not None:
            counted = counter(libc, number, pid, HARDWARE, counting)
    os.write(told, b"x")
    os.close(told)
    _, status, usage = os.wait4(pid, 0)
    nanoseconds = read(clock)
    count = read(counted)
    if os.waitstatus_to_exitcode(status) != 0:
        return 1
    if nanoseconds is not None:
        took = nanoseconds / 1e6
    else:
        took = (usage.ru_utime + usage.ru_stime) * 1000.0
    if counting is not None:
        print("%.3f %s" % (took, count if count is not None else "-"))
    else:
        print("%.3f" % took)
    return 0


if __name__ == "__main__":
    sys.exit(main())
