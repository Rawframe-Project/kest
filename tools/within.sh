#!/bin/sh
# Runs a command for at most so many seconds. Its answer is the command's own,
# or 124 where the time ran out, which is what `timeout` answers: Linux has
# that one and macOS does not.
#
#   tools/within.sh SECONDS COMMAND [ARGUMENT...]
set -u
if command -v timeout >/dev/null 2>&1; then
    exec timeout "$@"
fi
exec python3 -c '
import subprocess, sys

try:
    code = subprocess.run(sys.argv[2:], timeout=float(sys.argv[1])).returncode
except subprocess.TimeoutExpired:
    code = 124
sys.exit(code if code >= 0 else 128 - code)
' "$@"
