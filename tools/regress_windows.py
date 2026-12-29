"""The regression programs on Windows, where `check-regress.sh` does not run.

Every program of `test/regress` answers 0 and writes the same as the machine
runs it, without the lowering's fusions, without the IR rewrites, and as a
release that the build's own compiler made. Every program of `test/refused` is
refused with the code its first line names, in as many places, and in the same
words without the fusions and without the rewrites.

    python tools/regress_windows.py KEST ARCHIVE COMPILER

KEST is the command line, ARCHIVE the library beside it, and COMPILER the `cl`
or the `clang-cl` that built both.
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
WAYS = {"plain": {"KEST_PLAIN": "1"}, "noopt": {"KEST_NOOPT": "1"}}


def compiler_ready(compiler):
    """The environment `compiler` works in, asked of Visual Studio's own script
    where this process was not started in one."""
    env = dict(os.environ, CC="clang-cl" if "clang" in compiler.name else "cl")
    if "INCLUDE" not in env:
        script = next((p / "Auxiliary/Build/vcvars64.bat"
                       for p in compiler.parents
                       if (p / "Auxiliary/Build/vcvars64.bat").is_file()), None)
        if script is None:
            sys.exit(f"regress: no vcvars64.bat is above {compiler}")
        said = subprocess.run(f'"{script}" >nul && set', shell=True,
                              capture_output=True, text=True, check=True)
        env.update(line.split("=", 1) for line in said.stdout.splitlines()
                   if "=" in line)
    path = next(key for key in env if key.upper() == "PATH")
    env[path] = f"{compiler.parent}{os.pathsep}{env[path]}"
    return env


def run(command, env, where=ROOT):
    done = subprocess.run(command, stdin=subprocess.DEVNULL, cwd=where, env=env,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    return done.returncode, done.stdout


def answers(kest, file, env, scratch):
    """What is wrong with one program that has to run."""
    code, wanted = run([kest, "run", file], env)
    if code != 0:
        return [f"answered {code}: {wanted[:300]!r}"]
    wrong = []
    for way, asked in WAYS.items():
        code, said = run([kest, "run", file], env | asked)
        if code != 0 or said != wanted:
            wrong.append(f"answered {code} run {way}, or wrote something else: "
                         f"{said[:300]!r}")
    room = scratch / file.stem
    room.mkdir()
    code, said = run([kest, "build", "--release", ROOT / file], env, room)
    if code != 0:
        return wrong + [f"would not build as C: {said[:600]!r}"]
    code, said = run([room / f"{file.stem}.exe"], env)
    if code != 0 or said != wanted:
        wrong.append(f"answered {code} compiled to C, or wrote something else: "
                     f"{said[:300]!r}")
    return wrong


def refused(kest, file, env):
    """What is wrong with one program that has to be refused."""
    first = (ROOT / file).read_text(encoding="utf-8").split("\n", 1)[0]
    named = re.match(r"// Refused with (K\d{4})(?: in (\d+) places)?[. ]", first)
    if named is None:
        return ["does not say on its first line which code refuses it"]
    code, wanted = run([kest, "run", file], env)
    said = re.findall(rb"^error\[(K\d{4})\]", wanted, re.M)
    name = named[1].encode()
    if code == 0 or not said or said[0] != name:
        return [f"answered {code} with {said[:3]}, not {named[1]}"]
    if named[2] is not None and said.count(name) != int(named[2]):
        return [f"was refused in {said.count(name)} places, not {named[2]}"]
    return [f"was refused in other words run {way}"
            for way, asked in WAYS.items()
            if run([kest, "run", file], env | asked)[1] != wanted]


def main():
    kest, archive, compiler = (pathlib.Path(one).resolve()
                               for one in sys.argv[1:4])
    env = compiler_ready(compiler)
    runs, stops = (sorted(path.relative_to(ROOT)
                          for path in (ROOT / "test" / kind).glob("*.kest"))
                   for kind in ("regress", "refused"))
    if not runs or not stops:
        sys.exit("regress: found no programs in test/regress or test/refused")
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as made:
        scratch = pathlib.Path(made)
        # As an archive has them: a release finds the header and the library
        # beside the standard library.
        shutil.copytree(ROOT / "lib", scratch / "kest/lib")
        shutil.copytree(ROOT / "include", scratch / "kest/include")
        shutil.copy(archive, scratch / "kest/kest.lib")
        env["KEST_LIB"] = f"{scratch / 'kest/lib'}{os.sep}"
        with ThreadPoolExecutor(os.cpu_count()) as many:
            found = list(many.map(
                lambda file: (answers(kest, file, env, scratch)
                              if file in runs else refused(kest, file, env)),
                runs + stops))
    for file, wrong in zip(runs + stops, found):
        for one in wrong:
            print(f"{file.as_posix()}: {one}")
    if any(found):
        sys.exit(1)
    print(f"regress: {len(runs)} program(s) answer the same four ways, a "
          f"release by {compiler.stem} among them, and {len(stops)} are refused "
          "with their code and in the same words three ways")


if __name__ == "__main__":
    main()
