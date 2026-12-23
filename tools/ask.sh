#!/bin/sh
# Runs one check the way the gate reads every check, for ctest: a check that
# passes says what it did as its last line, and a line that begins with a space
# is a detail rather than that sentence; a check that refuses says why. A
# check that passes and says nothing, or says more after what it did, or
# refuses with nothing to say, fails here.
#
# Descriptor 3 is this one's own output, past what is held here: what a check
# writes to it is there to read when the check is stopped before its end.
#
#   tools/ask.sh NAME COMMAND [ARGUMENT...]
set -u
exec 3>&1

what=${1:?say which check this is}
shift
out=$("$@" 2>&1)
code=$?
if [ "$code" -eq 0 ]; then
    last=$(printf '%s' "$out" | tail -1)
    case "$last" in
    "")
        echo "$what: passed and said nothing about what it did"
        exit 1
        ;;
    " "*)
        echo "$what: said what it did and then said more"
        printf '%s\n' "$out" | tail -3 | sed 's/^/    /'
        exit 1
        ;;
    esac
    printf '%-14s %s\n' "$what" "$last"
    exit 0
fi
# Skipped, which a check says with 77 where what it needs is not on this
# machine, and says why; a test that takes 77 as skipped reads it as that.
if [ "$code" -eq 77 ] && [ -n "$out" ]; then
    echo "$what: skipped"
    printf '%s\n' "$out" | sed 's/^/    /'
    exit 77
fi
if [ -z "$out" ]; then
    echo "$what: refused and said nothing about why"
else
    echo "$what: refused"
    printf '%s\n' "$out" | sed 's/^/    /'
fi
exit 1
