#!/bin/sh
# What every command has to be true of: it produces something of the right
# shape, it says why when it does not, and what it says as JSON is JSON.
#
# The examples check their own answers by returning a number, so `run` exiting
# zero is the answer being right. What this adds is that a command which
# prints nothing no longer looks the same as one that works.
set -u

# What the build made: the preset's build directory, out/dev unless
# KEST_BUILD names another.
build_dir=${KEST_BUILD:-out/dev}
case $build_dir in /*) ;; *) build_dir=$(pwd)/$build_dir ;; esac

# A scratch of this run's own. Two of these run at once when the backstops put
# one out of order while another is being asked, and fixed names in `/tmp` are
# two runs writing to one file.
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
kest=$build_dir/kest
failed=0

# What this was given. A check that reads the files it is handed passes when it
# is handed none: every loop runs no times and the count at the end is nought,
# which reads like a success.
if [ "$#" -eq 0 ]; then
    echo "commands: nothing was given to run anything on"
    exit 1
fi

# macOS opens no path past 1,024 bytes, so what kest makes of one has nothing to
# ask there, and the last line says so.
no_deep=
if [ "$(uname -s)" = Darwin ]; then
    no_deep=", but nothing under a path past 1,024 bytes, which macOS opens none of"
fi

complain() {
    echo "$1"
    failed=1
}

# Output of the right kind, or a reported reason and a non-zero exit.
expect() {
    file=$1
    command=$2
    pattern=$3
    # A name of this call's own where there is one. The sweep runs eight of
    # these at once and `mine` is what each of them was given; two runs writing
    # to one file is the thing that made a check fail one time in six for no
    # reason anybody could see. A call outside the sweep has no `mine` and is
    # the only one running, so it may share.
    # Beside the sweep's room rather than in it: what is in that directory is
    # counted and read back, so a file of this call's own left there is a file
    # the count does not expect.
    said_in=$scratch/cmd${mine:+-${mine##*/}}

    out=$("$kest" "$command" "$file" 2>"$said_in".err)
    status=$?
    if [ $status -ne 0 ]; then
        if [ ! -s "$said_in".err ]; then
            complain "$command $file: failed and said nothing"
        fi
        return
    fi
    if [ -z "$out" ]; then
        complain "$command $file: succeeded and printed nothing"
        return
    fi
    # And nothing on the other stream, which is the half that was written down
    # here and not held: what a command says there is what is wrong, so a
    # command that worked says nothing there. A reader who has to tell the
    # answer from the complaints by reading them is a reader a pipe cannot
    # be.
    if [ -s "$said_in".err ]; then
        said_anyway=$(head -1 "$said_in".err)
        complain "$command $file: worked and said $said_anyway"
        return
    fi
    # Through a file rather than a pipe: `grep -q` stops at the first match
    # and closes what is feeding it, and a `printf` still holding bytes for a
    # pipe nobody is reading fails -- which is a check refusing for a reason
    # that has nothing to do with what it checks. It is a race, so it showed on
    # another machine and not on this one.
    printf '%s' "$out" > "$said_in".out
    if ! grep -qE "$pattern" "$said_in".out; then
        complain "$command $file: printed nothing matching /$pattern/"
    fi
}

# A file that holds nothing is the one a command is likeliest to answer with
# silence, and no file in this tree is one. `fmt` is left out on purpose: what
# it writes is the file, and the file is empty, so `kest fmt` over a file that
# holds nothing has to hold nothing after it.
mkdir "$scratch"/holding-nothing
nothing="$scratch"/holding-nothing/nothing.kest
: > "$nothing"
expect "$nothing" lex 'end of file'
expect "$nothing" parse 'declares nothing'
expect "$nothing" check 'declares nothing'
expect "$nothing" emit '^nothing to run'
if [ -n "$($kest fmt "$nothing" 2>&1)" ]; then
    complain "fmt $nothing: a file that holds nothing formatted to something"
fi
# And a file that holds one comment and nothing else, which is a file that says
# something and declares nothing -- a shape every command has its own sentence
# for, and none of them had ever been asked to say it. What is held is that all
# of them answer and that each says the thing it is for: `fmt` keeps what was
# written, and the rest say there is nothing to do with it.
mkdir "$scratch"/saying
saying="$scratch"/saying/saying.kest
printf '// what this file is for\n' > "$saying"
expect "$saying" lex 'end of file'
expect "$saying" parse 'declares nothing'
expect "$saying" check 'declares nothing'
expect "$saying" emit '^nothing to run'
expect "$saying" fmt 'what this file is for'
for one in "run:K0603" "tick:K0621"; do
    if answered=$("$kest" "${one%%:*}" "$saying" 2>&1 </dev/null); then
        complain "${one%%:*} $saying: a file with nothing to run ran"
        printf '%s\n' "$answered" | sed 's/^/    /' | head -2
    else
        case "$answered" in
        *"${one#*:}"*) ;;
        *)
            complain "${one%%:*} $saying: not the refusal a file with nothing to run gets"
            printf '%s\n' "$answered" | sed 's/^/    /' | head -2
            ;;
        esac
    fi
done
rm -rf "$(dirname "$saying")"

# A program that asks the host for something this host does not have. No file
# in the tree is one -- every extern here is a name the command line binds --
# and what it stands for is any refusal that happens between compiling and
# running, which is where a message has no machine to be read from.
mkdir "$scratch"/asking
asking="$scratch"/asking/asking.kest
cat > "$asking" <<'ASKING'
module asking

extern fn Nobody.here() -> i32

fn onEvent(event: i32) -> i32 {
    return event + Nobody.here()
}

fn main() -> i32 {
    return Nobody.here()
}
ASKING
for command in run tick call; do
    if [ "$command" = call ]; then
        $kest call "$asking" main >/dev/null 2>"$scratch"/cmd-err </dev/null
    else
        $kest "$command" "$asking" >/dev/null 2>"$scratch"/cmd-err </dev/null
    fi
    if [ $? -eq 0 ]; then
        complain "$command $asking: a program the host cannot run ran"
    elif ! grep -q "does not provide" "$scratch"/cmd-err; then
        complain "$command $asking: refused without naming what it wanted"
    fi
done
rm -rf "$(dirname "$asking")"

# A program handed over as a stream rather than a file: a shell writes
# `kest check <(...)` and what arrives cannot be measured, only read to the
# end. Every file in this tree is a file, so nothing else asks this.
mkdir "$scratch"/piped
piped="$scratch"/piped/piped.kest
cat > "$piped" <<'PIPED'
module piped

fn main() -> i32 {
    return 0
}
PIPED
# Through a pipe rather than a redirect: a file redirected in can still be
# measured, and what this is about is the stream that cannot be.
out=$(cat "$piped" | $kest check /dev/stdin 2>&1)
if [ $? -ne 0 ] || [ -z "$out" ]; then
    complain "check /dev/stdin: a program read from a stream said nothing"
fi
rm -rf "$(dirname "$piped")"

# A path that is not a file at all. It opens, it measures nought, and it
# refuses to be read, which is how a directory used to be a file with nothing
# in it: `kest check` said it declared nothing.
where="$scratch"/where
mkdir "$where"
for command in check run fmt lex parse emit; do
    if $kest "$command" "$where" >/dev/null 2>"$scratch"/cmd-err </dev/null; then
        complain "$command $where: read a directory as a file"
    elif ! grep -q "cannot read" "$scratch"/cmd-err; then
        complain "$command $where: refused without saying it could not read it"
    fi
done
rmdir "$where"

# And running it is a refusal that says which of the two reasons it is.
if $kest run "$nothing" >/dev/null 2>"$scratch"/cmd-err </dev/null; then
    complain "run $nothing: a file that holds nothing ran"
elif ! grep -q "declares nothing" "$scratch"/cmd-err; then
    complain "run $nothing: refused without saying the file holds nothing"
fi
rm -rf "$(dirname "$nothing")"

# What `doc` says a comment is about. One on a line of its own above a
# declaration is about it; a blank line between them says it is not, and one
# at the end of a line is about that line; what comes before the first
# declaration and is about none of them is what the file says about itself.
mkdir -p "$scratch"/doc
cat >"$scratch"/doc/shelf.kest <<'EOF_DOC'
// A shop's shelves.
//
// Everything here is a value.

// And a second paragraph.

// What a shelf holds.
struct Shelf {
    count: i32 // how many
}

// Loose words, about nothing below them.

fn fill(s: Shelf) -> Shelf { // never said
    return Shelf(s.count + 1)
}

// Whether there is nothing on it.
// Two lines of it.
fn empty(s: Shelf) -> bool {
    return s.count == 0
}

const LIMIT: i32 = 9 // how many fit
fn full(s: Shelf) -> bool {
    return s.count >= LIMIT
}
EOF_DOC
if ! $kest doc --json "$scratch"/doc/shelf.kest >"$scratch"/doc/said \
        2>&1 </dev/null; then
    complain "doc: a file that checks was refused: $(head -1 "$scratch"/doc/said)"
else
    wrongly=$(python3 -c '
import json
import sys

held = json.load(open(sys.argv[1]))
wanted = {
    "": "A shop\u0027s shelves.\n\nEverything here is a value.\n\n"
        "And a second paragraph.",
    "Shelf": "What a shelf holds.",
    "fill": "",
    "empty": "Whether there is nothing on it.\nTwo lines of it.",
    "LIMIT": "",
    "full": "",
}
said = {"": held["about"]}
for one in held["declarations"]:
    said[one["name"]] = one["about"]
wrong = [repr(said.get(name)) + " is what " + (name or "the file") + " says"
         for name in wanted if said.get(name) != wanted[name]]
written = [one["written"] for one in held["declarations"]]
if written[1:3] != ["fn fill(s: Shelf) -> Shelf",
                    "fn empty(s: Shelf) -> bool"]:
    wrong.append("the functions are written " + repr(written[1:3]))
if held.get("schema") != 4 or held.get("errors") != 0:
    wrong.append("its object does not start with `schema` and `errors`")
print("; ".join(wrong))
' "$scratch"/doc/said)
    if [ -n "$wrongly" ]; then
        complain "doc: reads what a comment is about wrongly: $wrongly"
    fi
fi
rm -rf "$scratch"/doc

# A brace inside a comment, string literal or byte literal before a function's
# body must not cut the signature `doc` prints short.
mkdir -p "$scratch"/doc-brace
cat >"$scratch"/doc-brace/braces.kest <<'EOF_DOC_BRACE'
module braces

// Adds two ints.
fn add_two(
    a: i32, // {first}
    b: i32
) -> i32 {
    return a + b
}

// Single line.
fn one(x: i32) -> i32 {
    return x
}

// Plain multi-line.
fn plain_ml(
    x: i32,
    y: i32
) -> i32 {
    return x + y
}

// Comment brace before a promise.
fn promised(
    a: i32 // {arg}
) -> i32 no.alloc {
    return a
}

// Comment brace before a contract.
fn comment_before_req(
    a: i32, // {first}
    b: i32
) -> i32 // {ret}
    requires a >= 0 {
    return a + b
}

// Escaped brace string and comment brace in contracts.
fn has_brace(s: text) -> bool
    requires s != "\{" // {after}
    requires s != "\"\{" {
    return true
}

// Byte literal brace in a contract.
fn byte_brace(c: u8) -> bool
    requires c != '{' {
    return true
}
EOF_DOC_BRACE
if ! $kest doc --json "$scratch"/doc-brace/braces.kest \
        >"$scratch"/doc-brace/said 2>&1 </dev/null; then
    complain "doc: a file with braces in signature comments was refused: \
$(head -1 "$scratch"/doc-brace/said)"
else
    wrongly=$(python3 -c '
import json
import sys

held = json.load(open(sys.argv[1]))
wanted = {
    "add_two": "fn add_two(\n    a: i32, // {first}\n    b: i32\n) -> i32",
    "one": "fn one(x: i32) -> i32",
    "plain_ml": "fn plain_ml(\n    x: i32,\n    y: i32\n) -> i32",
    "promised": "fn promised(\n    a: i32 // {arg}\n) -> i32 no.alloc",
    "comment_before_req": "fn comment_before_req(\n    a: i32, // {first}\n"
                          "    b: i32\n) -> i32 // {ret}\n    requires a >= 0",
    "has_brace": "fn has_brace(s: text) -> bool\n"
                 "    requires s != \"\\{\" // {after}\n"
                 "    requires s != \"\\\"\\{\"",
    "byte_brace": "fn byte_brace(c: u8) -> bool\n    requires c != \x27{\x27",
}
got = {one["name"]: one["written"] for one in held["declarations"]}
wrong = [name + ": " + repr(got.get(name))
         for name in wanted if got.get(name) != wanted[name]]
print("; ".join(wrong))
' "$scratch"/doc-brace/said)
    if [ -n "$wrongly" ]; then
        complain "doc: cut a signature short at a non-body brace: $wrongly"
    fi
fi
rm -rf "$scratch"/doc-brace

# `hostile --json` is one object like every command's, holding as `text` the
# file the words form writes and as `calls` the count it says beside it; and
# `debug`, a conversation, refuses `--json` in JSON rather than mixing the two.
mkdir -p "$scratch"/hostile
if ! $kest hostile examples/embed.kest 3 >"$scratch"/hostile/words \
        2>"$scratch"/hostile/count </dev/null ||
   ! $kest hostile --json examples/embed.kest 3 >"$scratch"/hostile/said \
        2>&1 </dev/null; then
    complain "hostile: a file with doors was refused: \
$(head -1 "$scratch"/hostile/said)"
else
    wrongly=$(python3 -c '
import json
import re
import sys

held = json.load(open(sys.argv[1]))
words = open(sys.argv[2]).read()
count = re.match(r"hostile: ([0-9]+) call", open(sys.argv[3]).read())
wrong = []
if held.get("schema") != 4 or held.get("errors") != 0:
    wrong.append("its object does not start with `schema` and `errors`")
if held.get("text") != words:
    wrong.append("its `text` is not the file the words form writes")
if count is None or held.get("calls") != int(count.group(1)):
    wrong.append("its `calls` is not the count the words form says")
if held.get("seed") != 3:
    wrong.append("its `seed` is not the one asked for")
print("; ".join(wrong))
' "$scratch"/hostile/said "$scratch"/hostile/words "$scratch"/hostile/count)
    if [ -n "$wrongly" ]; then
        complain "hostile: --json says something else: $wrongly"
    fi
fi
# And from a directory with no library in it, where `check` finds the library
# beside the command line: `hostile` handed its build no library, and the
# build looked for one from where it was run, so a `std` import that `check`
# read was refused.
printf 'module doors\n\nimport std.io\n\nextern fn told(n: i32) -> i32\n\nfn main() -> i32 {\n    io.print("x")\n    return 0\n}\n' \
    >"$scratch"/hostile/doors.kest
if ! (cd "$scratch"/hostile && KEST_LIB= "$kest" check doors.kest \
          >/dev/null 2>&1 </dev/null); then
    complain "hostile: \`check\` refused the file \`hostile\` is asked about"
elif ! (cd "$scratch"/hostile && KEST_LIB= "$kest" hostile doors.kest 3 \
            >/dev/null 2>"$scratch"/hostile/elsewhere </dev/null); then
    complain "hostile: a file \`check\` reads was refused from another \
directory: $(head -1 "$scratch"/hostile/elsewhere)"
fi
# And a door that takes a set of flags, which `hostile` handed the empty set
# and nothing else: a door was never handed a bit. Over eight seeds it is
# handed the empty set, one flag, and every flag the set names, and every file
# it writes checks with nothing to say.
printf 'module sets\n\nflags Mood: u8 {\n    Hungry\n    Tired\n}\n\nextern fn Engine.felt(m: Mood) -> i32\n\nfn main() -> i32 {\n    return Engine.felt(Mood())\n}\n' \
    >"$scratch"/hostile/sets.kest
: >"$scratch"/hostile/sets-handed
for seed in 1 2 3 4 5 6 7 8; do
    if ! $kest hostile "$scratch"/hostile/sets.kest "$seed" \
            >"$scratch"/hostile/sets-$seed.kest 2>/dev/null </dev/null ||
       ! $kest check "$scratch"/hostile/sets-$seed.kest \
            >/dev/null 2>&1 </dev/null; then
        complain "hostile: seed $seed wrote a file with a set that does not check"
    fi
    sed -n '/^fn hostile/,$p' "$scratch"/hostile/sets-$seed.kest |
        grep -o 'Engine\.felt([^)]*)' >>"$scratch"/hostile/sets-handed
done
if ! grep -qF 'Engine.felt(Mood()' "$scratch"/hostile/sets-handed; then
    complain "hostile: no door was handed the empty set"
fi
if ! grep -qF 'Engine.felt(Mood.Hungry | Mood.Tired)' \
        "$scratch"/hostile/sets-handed; then
    complain "hostile: no door was handed every flag of a set"
fi
if ! grep -qE 'Engine\.felt\(Mood\.(Hungry|Tired)\)' \
        "$scratch"/hostile/sets-handed; then
    complain "hostile: no door was handed one flag of a set"
fi
# And a door of every kind a program can hand something: whole numbers at
# every width, floats, a truth, optionals, arrays, a fixed array, a struct, an
# enum with cases that carry something, and a store, which a program cannot
# make out of nothing. Over eight seeds every file it writes checks with
# nothing to say, the ends of the widest and the narrowest numbers and every
# kind of value are handed over, and the door taking a store is said about
# rather than called. The narrow ends are matched where they stand in
# `Engine.wide`, because `255` alone is part of plenty of wider numbers.
cat >"$scratch"/hostile/kinds.kest <<'KEST'
module kinds

struct Spot {
    x: f32
    y: f64
}

enum Thing {
    Nothing
    Some(i64, bool)
    Named(text)
}

extern fn Engine.wide(a: i64, b: u64, c: i8, d: u8) -> i32
extern fn Engine.real(a: f32, b: f64) -> i32
extern fn Engine.truth(a: bool) -> i32
extern fn Engine.maybe(a: i32?, b: text?) -> i32
extern fn Engine.many(a: [i32], b: [text]) -> i32
extern fn Engine.fixed(a: [u16; 3]) -> i32
extern fn Engine.shaped(a: Spot, b: Thing) -> i32
extern fn Engine.kept(a: store<Spot>) -> i32

fn main() -> i32 {
    return 0
}
KEST
: >"$scratch"/hostile/kinds-handed
for seed in 1 2 3 4 5 6 7 8; do
    if ! $kest hostile "$scratch"/hostile/kinds.kest "$seed" \
            >"$scratch"/hostile/kinds-$seed.kest 2>/dev/null </dev/null ||
       ! $kest check "$scratch"/hostile/kinds-$seed.kest \
            >/dev/null 2>&1 </dev/null; then
        complain "hostile: seed $seed wrote a file with a door of some kind \
that does not check"
    fi
    cat "$scratch"/hostile/kinds-$seed.kest >>"$scratch"/hostile/kinds-handed
done
for handed in -9223372036854775808 18446744073709551615 ', -128, ' ', 255)' \
    none true \
    false '(0.0 / 0.0)' 5.0e-324 1.0e-45 'Engine.many([' 'Engine.fixed([' \
    'Spot(' Thing.Nothing Thing.Some Thing.Named '\u{0}' \
    '`Engine.kept` takes what a program cannot make'; do
    if ! grep -qF -e "$handed" "$scratch"/hostile/kinds-handed; then
        complain "hostile: no door was handed \`$handed\`"
    fi
done
if grep -qE '^ +Engine[.]kept[(]' "$scratch"/hostile/kinds-handed; then
    complain "hostile: a door taking a store was called with one made of \
nothing"
fi
if $kest debug --json examples/embed.kest >"$scratch"/hostile/debug \
        2>&1 </dev/null ||
   ! python3 -c '
import json
import sys

held = json.load(open(sys.argv[1]))
sys.exit(0 if held["schema"] == 4 and
         held["diagnostics"][0]["code"] == "K0649" else 1)
' "$scratch"/hostile/debug 2>/dev/null; then
    complain "debug: --json was not refused as one object"
    sed 's/^/    /' "$scratch"/hostile/debug | head -3
fi
rm -rf "$scratch"/hostile

# What `doc` writes for a file it had too little room for is nothing, so the one
# object on the standard output is the refusal: never half a page with the
# refusal after it. Asked at every ceiling from one byte up to the one where it
# fits, over a file with methods and one without.
mkdir -p "$scratch"/whole
cat > "$scratch"/whole/whole.c <<'EOF'
#include <stdbool.h>
#include <stdio.h>

#include "doc.h"
#include "mem.h"

int main(int argc, char **argv) {
    KestArena *reading = kest_arena_new();
    KestDiags diags;
    KestUnits units = {0};
    if (argc < 2 || reading == NULL) {
        return 2;
    }
    kest_diags_init(&diags, reading);
    if (!kest_read_unit(reading, &diags, argv[1], &units) ||
        units.count == 0) {
        return 2;
    }
    for (size_t room = 1;; room += 16) {
        KestArena *arena = kest_arena_new();
        FILE *out = tmpfile();
        if (arena == NULL || out == NULL) {
            return 2;
        }
        kest_arena_cap(arena, room);
        bool made = kest_doc(&units.items[0], arena, &diags, true, out);
        long wrote = ftell(out);
        fclose(out);
        kest_arena_free(arena);
        if (!made && wrote != 0) {
            printf("%ld bytes written at %zu bytes of room, and then "
                   "refused\n", wrote, room);
            return 1;
        }
        if (made) {
            return 0;
        }
    }
}
EOF
if ! ${CC:-cc} -std=c11 -Wall -Wextra -Werror -Iinclude -Isrc \
        -o "$scratch"/whole/whole "$scratch"/whole/whole.c \
        $build_dir/libkest.a -lm 2>"$scratch"/whole/said; then
    complain "doc: the check of what a refusal leaves did not build"
    sed 's/^/    /' "$scratch"/whole/said | head -4
else
    for file in examples/host.kest examples/inventory.kest; do
        if ! "$scratch"/whole/whole "$file" >"$scratch"/whole/said 2>&1; then
            complain "doc: $file was refused with part of it already \
written: $(head -1 "$scratch"/whole/said)"
        fi
    done
fi
rm -rf "$scratch"/whole

# One file, asked everything. What it says is what is wrong with it, so a
# file that is right says nothing at all -- which is what lets these run at
# once and be read in order afterwards.
sweep_one() {
    file=$1
    mine=$2
        expect "$file" lex 'end of file'
        expect "$file" parse '^\(|^// '
        expect "$file" fmt '.'
        expect "$file" check '^(fn|struct|const|import) '
        # A file of nothing but generic functions has no bodies until a call
        # asks for one, and it says so rather than printing nothing.
        expect "$file" emit '^fn |^nothing to run'
        # And what it offers a caller, said the same both ways: a heading for
        # every declaration the JSON names, in the same order, with the same
        # words under it.
        expect "$file" doc '^# `'
        if "$kest" doc "$file" >"$scratch"/doc${mine:+-${mine##*/}}.md \
                2>/dev/null </dev/null &&
            "$kest" doc --json "$file" \
                >"$scratch"/doc${mine:+-${mine##*/}}.json 2>/dev/null \
                </dev/null; then
            differs=$(python3 -c '
import json
import sys

page = open(sys.argv[1]).read()
held = json.load(open(sys.argv[2]))
headings = [line[4:-1] for line in page.split("\n")
            if line.startswith("## `") and line.endswith("`")]
apart = []
if headings != [one["name"] for one in held["declarations"]]:
    apart.append("which declarations there are")
for one in held["declarations"]:
    if "```kest\n" + one["written"] + "\n```" not in page or \
            one["about"] not in page:
        apart.append("`%s`" % one["name"])
if held["about"] not in page:
    apart.append("the file")
print(", ".join(apart))
' "$scratch"/doc${mine:+-${mine##*/}}.md \
                "$scratch"/doc${mine:+-${mine##*/}}.json)
            if [ -n "$differs" ]; then
                complain "doc $file: says one thing in words and another as \
JSON about $differs"
            fi
        fi
        rm -f "$scratch"/doc${mine:+-${mine##*/}}.md \
            "$scratch"/doc${mine:+-${mine##*/}}.json

        # `call` needs the name of a function, and a list of them here would go
        # stale, so the file is asked: the first one it declares that takes
        # nothing but numbers, text or a bool. Nought for a number and a letter
        # for text, which is enough for a call to happen.
        chosen=$("$kest" check "$file" --json 2>/dev/null </dev/null |
                 python3 -c '
import json
import sys

TYPED = {"i8": "0", "i16": "0", "i32": "0", "i64": "0", "u8": "0", "u16": "0",
         "u32": "0", "u64": "0", "f32": "0", "f64": "0", "bool": "false",
         "text": "x"}

held = json.load(sys.stdin)
for one in held.get("functions", []):
    if one.get("foreign") or one.get("file") != sys.argv[1]:
        continue
    takes = one.get("parameters") or []
    if any(what not in TYPED for what in takes):
        continue
    print(" ".join([one["name"]] + [TYPED[what] for what in takes]))
    break
    ' "$file")
        if [ -n "$chosen" ]; then
            # shellcheck disable=SC2086
            out=$("$kest" call "$file" $chosen 2>"$mine.err" </dev/null)
            status=$?
            if [ $status -ne 0 ]; then
                if [ ! -s "$mine.err" ]; then
                    complain "call $file $chosen: failed and said nothing"
                fi
            elif [ -z "$out" ]; then
                complain "call $file $chosen: succeeded and printed nothing"
            fi
        fi

        # Running is the answer being right, because an example that disagrees
        # with itself returns which check it failed.
        "$kest" run "$file" >/dev/null 2>"$mine.err" </dev/null
        status=$?
        if [ $status -ne 0 ] && [ ! -s "$mine.err" ]; then
            complain "run $file: exit $status and said nothing"
        fi
        # And a run that worked, which says nothing: what the program writes
        # goes where a reader looks for an answer and what the run has to say
        # about itself goes where the complaints are, so a run with nothing
        # wrong leaves that stream empty.
        if [ $status -eq 0 ] && [ -s "$mine.err" ]; then
            said_anyway=$(head -1 "$mine.err")
            complain "run $file: worked and said $said_anyway"
        fi

        # The two forms of `check` say the same file's declarations.        # The two forms of `check` say the same file's declarations. One is read
        # by a person and the other by a tool, and they are two readings of one
        # answer: a kind of shape added to one and not the other is a type the
        # printed form describes and nothing machine-readable can see, which is
        # exactly what happened to `flags`.
        said=$( { "$kest" check "$file" 2>/dev/null </dev/null;
                  echo "----";
                  "$kest" check "$file" --json 2>/dev/null </dev/null; } |
                python3 -c '
import json
import re
import sys

text, _, written = sys.stdin.read().partition("\n----\n")
printed = set()
shapes = {}
laid = {}
laid_out = None
summarised = {}
for line in text.splitlines():
    # To the two spaces the layout begins after, rather than to the
    # first space in it: a copy of a shape over two types is called
    # `Pair<i32, text>`, and a name read to the first space is half of
    # one. No file in this tree had a copy over two types until one was
    # written, which is why a reading that could not spell one held.
    what = re.match(r"(struct|enum|flags) (.+?)( failure)?  (.*)$", line)
    if what:
        printed.add(what.group(2))
        # And what it is laid out as, which is the rest of that line, with
        # the lines under it kept in order beneath it: a field is a slot
        # and a byte and a name and a type, and a case is a tag and a name
        # and what it carries.
        # An enum marked `failure` says so after its name, and is held to
        # the field the object says it in with the rest of its layout.
        laid_out = what.group(2)
        laid.setdefault(laid_out, []).append(
            ("failure, " if what.group(3) else "") + what.group(4).rstrip())
    under = re.match(r"  (slot |bit |\d+ )(.*)$", line)
    if under and laid_out is not None:
        laid[laid_out].append(re.sub(r"\s+", " ",
                                     (under.group(1) +
                                      under.group(2)).rstrip()))
    called = re.match(r"(?:extern )?fn ([^(]+)\((.*)$", line)
    if called:
        # The names a generic takes are part of the signature and are not part
        # of the name: `set<K: compares, V>` is `set`, and the JSON says what
        # it takes under `typeParameters` rather than inside the name. A tool
        # looking a name up has to find it.
        printed.add(re.sub(r"<.*>$", "", called.group(1)))
        # And what it takes and gives back, kept whole rather than split
        # on the commas: a copy of a shape over two types is written
        # `Pair<i32, text>`, and a list read by splitting is one that
        # comes apart on the first of those. A list per name, because a
        # module written in two widths declares one name twice and a
        # reading that keeps the last of them reads half a module.
        shapes.setdefault(called.group(1), []).append(called.group(2))
    held = re.match(r"const (\S+):", line)
    if held:
        printed.add(held.group(1))
    # And the line a module gets when a file imported it, which is a count
    # of what the object writes out one at a time. It is the third thing
    # this command prints and the only one that is a summary: what a
    # reader is shown instead of two hundred lines of a library they did
    # not write.
    counted = re.match(r"([^ ]+)  (\d.*)$", line)
    if counted and not line.startswith(("struct ", "enum ", "flags ",
                                        "fn ", "extern fn ", "const ")):
        summarised[counted.group(1)] = counted.group(2).rstrip()

everything = json.loads(written or "{}")
named = set()
for one in json.loads(written or "{}").get("types", []):
    if one.get("file") == sys.argv[1]:
        named.add(one["name"])
for what in ("functions", "constants"):
    for one in json.loads(written or "{}").get(what, []):
        if one.get("file") == sys.argv[1]:
            named.add(one["name"])

for name in sorted(printed - named):
    print("printed and not in the JSON: %s" % name)
for name in sorted(named - printed):
    print("in the JSON and not printed: %s" % name)

# And what each of them takes and gives back, which the two forms said in
# two shapes and nothing read together: the words put it after an arrow
# and leave the arrow off a function that gives nothing, and the object
# says `nothing` under `gives`. The promise is a word after the type in
# one and a field in the other. One fact, two spellings, and the object is
# the one a tool reads.
of_the_same_name = {}
for one in json.loads(written or "{}").get("functions", []):
    if one.get("file") != sys.argv[1] or one["name"] not in shapes:
        continue
    gives = one["gives"]
    of_the_same_name.setdefault(one["name"], []).append(
        "%s)%s%s%s%s%s" % (", ".join(one["parameters"]),
                           "" if gives == "nothing" else " -> " + gives,
                           " fails" if one["fails"] else "",
                           " no.alloc" if one["noAlloc"] else "",
                           " no.host" if one["noHost"] else "",
                           " deterministic" if one["deterministic"] else ""))
# And the same for a shape: what it is laid out as, and what is under it.
# The words say it in a line and a run of lines beneath, and the object
# says it in numbers and a list; a reader of one has never been held to
# what the other says, and a layout is the half of a program a host is
# written against.
def how_it_lies(one):
    many = "" if one["bytes"] == 1 else "s"
    if one["kind"] == "flags":
        said = ["1 slot, %d byte%s over %s" % (one["bytes"], many,
                                               one["over"])]
        for bit in one["bits"]:
            said.append("bit %d %s" % (bit["bit"], bit["name"]))
        return said
    said = ["%s%d slot%s, %d byte%s aligned %d"
            % ("failure, " if one.get("failure") else "",
               one["slots"], "" if one["slots"] == 1 else "s",
               one["bytes"], many, one["align"])]
    if one["kind"] == "struct":
        for field in one["fields"]:
            said.append("slot +%d byte +%d %s: %s"
                        % (field["slot"], field["byte"], field["name"],
                           field["type"]))
        return said
    for case in one["cases"]:
        carries = "".join(" slot +%d byte +%d %s"
                          % (what["slot"], what["byte"], what["type"])
                          for what in case["carries"])
        said.append("%d %s%s%s" % (case["tag"], "ok " if case["ok"] else "",
                                   case["name"], carries))
    return said

for one in json.loads(written or "{}").get("types", []):
    if one.get("file") != sys.argv[1] or one["name"] not in laid:
        continue
    if laid[one["name"]] != how_it_lies(one):
        print("%s: printed %s and the JSON says %s"
              % (one["name"], laid[one["name"]], how_it_lies(one)))

# And the name this file puts its own declarations under, which is the one
# thing a reader of the object needs to go from a name in the file to a
# name in here: `factorial` in a file that says `module examples.math` is
# `math.factorial`, and neither the line the file wrote nor the path it is
# at says that. Held against the names themselves.
own = set()
for what in ("types", "functions", "constants"):
    for one in everything.get(what, []):
        if one.get("file") == sys.argv[1]:
            own.add(one.get("module"))
if own and own != {everything.get("module")}:
    print("module: says %r and what it declares is under %s"
          % (everything.get("module"), sorted(str(one) for one in own)))

# And the counts in those lines, worked out from the list the object
# writes: the words say a module holds so many types and so many functions
# and how many of those a host provides, and the object says every one of
# them under its own name. Two readings of one import, and the summary is
# the one nothing could check.
# Which module each is in is written beside it, because a name lives under the
# whole of its module and what comes after may hold dots of its own: splitting
# at a dot would invent `std.io.Io`.
root = everything.get("module") or ""
holds = {}
for what in ("types", "functions", "constants"):
    for one in everything.get(what, []):
        module = one.get("module") or ""
        if module in ("", root):
            continue
        has = holds.setdefault(module, {"types": 0, "functions": 0,
                                        "foreign": 0})
        if what == "functions":
            has["functions"] += 1
            has["foreign"] += 1 if one["foreign"] else 0
        else:
            has["types"] += 1
for module in sorted(set(holds) | set(summarised)):
    has = holds.get(module, {"types": 0, "functions": 0, "foreign": 0})
    pieces = []
    if has["types"]:
        pieces.append("%d type%s" % (has["types"],
                                     "" if has["types"] == 1 else "s"))
    if has["functions"]:
        pieces.append("%d function%s"
                      % (has["functions"],
                         "" if has["functions"] == 1 else "s"))
    if has["foreign"]:
        pieces.append("%d the host provides" % has["foreign"])
    if summarised.get(module) != ", ".join(pieces):
        print("%s: printed `%s` and the JSON counts `%s`"
              % (module, summarised.get(module), ", ".join(pieces)))

for name in sorted(of_the_same_name):
    if sorted(of_the_same_name[name]) != sorted(shapes[name]):
        print("%s: printed %s and the JSON says %s"
              % (name, sorted(shapes[name]),
                 sorted(of_the_same_name[name])))
    ' "$file")
        if [ -n "$said" ]; then
            complain "check $file: the two forms disagree"
            printf '%s\n' "$said" | sed 's/^/    /' | head -4
        fi

        # The two forms of `lex`, which is the smallest of these and the one whose        # The two forms of `lex`, which is the smallest of these and the one whose
        # whole answer is a list: every token by what it is, where it is, and what
        # it says.
        read_twice=$( { "$kest" lex "$file" 2>/dev/null </dev/null;
                        echo "----";
                        "$kest" lex "$file" --json 2>/dev/null </dev/null; } |
                      python3 -c '
import json
import re
import sys

text, _, written = sys.stdin.read().partition("\n----\n")
printed = []
remarks = []
for line in text.splitlines():
    step = re.match(r"\s*(\d+):(\d+)\s+(\S+(?: \S+)*?)\s\s+(.*)$", line)
    if step:
        where = (int(step.group(1)), int(step.group(2)), step.group(4))
        # A comment is not a token, and the two forms say the same list of
        # them: it is printed where it was written and the object writes
        # them out on their own.
        if step.group(3) == "comment":
            remarks.append(where)
        else:
            printed.append((int(step.group(1)), int(step.group(2)),
                            step.group(3), step.group(4)))

said = json.loads(written or "{}")
machine = [(one["line"], one["column"], one["kind"], one["text"])
           for one in said.get("tokens", [])]
aside = [(one["line"], one["column"], one["text"])
         for one in said.get("comments", [])]
if remarks != aside:
    print("comments: %s printed, %s in the JSON"
          % (remarks[:2], aside[:2]))

# What a token says is compared where the printed form shows it whole. A
# token that is a line break prints as one -- the reader sees the line end --
# and the JSON writes the two characters that stand for it, which is the same
# byte said two ways rather than two answers.
if len(printed) != len(machine):
    print("%u tokens printed, %u in the JSON" % (len(printed), len(machine)))
else:
    for at, (one, two) in enumerate(zip(printed, machine)):
        if one[:3] != two[:3] or (one[3] and one[3] != two[3]):
            print("token %u: %s printed, %s in the JSON" % (at, one, two))
            break
    ')
        if [ -n "$read_twice" ]; then
            complain "lex $file: the two forms disagree"
            printf '%s\n' "$read_twice" | sed 's/^/    /' | head -3
        fi

        # And the two forms of `emit`, which is where a wrong answer is hardest to
        # see: a walk over the code printed for a person and the same walk written
        # for a tool. What is compared is what both say -- the functions, how
        # wide and how deep each is, and every instruction in it by where it
        # sits and what it is called.
        walked=$( { "$kest" emit "$file" 2>/dev/null </dev/null;
                    echo "----";
                    "$kest" emit "$file" --json 2>/dev/null </dev/null; } |
                  python3 -c '
import json
import re
import sys

text, _, written = sys.stdin.read().partition("\n----\n")

printed = {}
name = None
layouts = []
on_its_own = {}
called = {}
hosts = []
needs = None
for line in text.splitlines():
    lays = re.match(r"layout \d+  (.*)$", line)
    if lays:
        # The whole of the line rather than the count of them: a layout is
        # what a host lays memory out against, and counting them holds
        # that there are as many as there are. What each one is was in
        # both forms and read in neither.
        layouts.append(lays.group(1).rstrip())
        continue
    if line.startswith("host "):
        hosts.append(line[len("host "):].strip())
        continue
    asked = re.match(r"needs (\d+) slots and (\d+) frames", line)
    if asked:
        needs = (int(asked.group(1)), int(asked.group(2)))
        continue
    # And what one entry wants on its own, which is printed only where it
    # is less than the whole: a host that calls one function is not made to
    # pay for the deepest of the ones it never will, and this is the line
    # that says so. The object lists every one of them either way.
    alone = re.match(r"\s+(\d+) and (\d+) for `(.+)` on its own$", line)
    if alone:
        on_its_own[alone.group(3)] = (int(alone.group(1)),
                                      int(alone.group(2)))
        continue
    # A name may have spaces in it -- a copy of a generic is named for the
    # types it was given, and one of those is a function type -- so what ends
    # the name is the two spaces before what it is wide, not the first space.
    written_fn = re.match(r"fn (.+?)  (\d+) parameter slots?, (\d+) slots?, "
                          r"(\d+) deep(, promises `no.alloc`)?"
                          r"(?:, promises `no.host`)?"
                          r"(?:, promises `deterministic`)?"
                          r"(?:, (reaches itself|calls through a value))?$",
                          line)
    if written_fn:
        name = written_fn.group(1)
        printed[name] = {"wide": tuple(int(written_fn.group(i))
                                       for i in (2, 3, 4)),
                         "promises": written_fn.group(5) is not None,
                         # Which function the walk for what a program needs
                         # stopped at, said beside that function in both
                         # forms.
                         "why": written_fn.group(6),
                         # And where that came from, on the line under it
                         # when it is somebody else.
                         "where": None,
                         "least": None,
                         "code": []}
        continue
    came_from = re.match(r"\s+in (\S.*)$", line)
    if came_from and name is not None:
        printed[name]["where"] = came_from.group(1)
        continue
    # And what a machine to call this one takes, which is not the numbers
    # on the line above it: those are the frame this function has of its
    # own.
    to_call_it = re.match(r"\s+(\d+) slots? and (\d+) frames? to call it$",
                          line)
    if to_call_it and name is not None:
        printed[name]["least"] = (int(to_call_it.group(1)),
                                  int(to_call_it.group(2)))
        continue
    step = re.match(r"\s+(\d+)\s+(\S+)\s*(.*)$", line)
    if step and name is not None:
        # And what the instruction carries. A number a jump is written
        # with is shown twice -- the step it takes and the place that
        # reaches -- so what is read here is what stands before the arrow,
        # and the numbers a slot or a count is written with carry a `+`
        # or sit beside a `<` or an `of`.
        # And what a call says it reaches, which is the name after the
        # semicolon: the number is an index into a list a reader would
        # otherwise count, and the object says the same list.
        # Everything after the semicolon, because a copy of a generic is
        # named for the types it was given and one of those can be a
        # function type with spaces in it.
        # At the first semicolon rather than the last: a copy of a
        # generic over a fixed array is named `middleOf#[T; 3]$i32`, and
        # the one that ends the operands is the one before all of that.
        reaches = re.match(r"[^;]*;\s(.*)$", step.group(3))
        if step.group(2) == "call" and reaches:
            called.setdefault(name, []).append(reaches.group(1))
        carries = []
        for word in re.split(r"\s*(?:;|->)", step.group(3))[0].split():
            word = word.lstrip("+")
            if word.isdigit():
                carries.append(int(word))
        printed[name]["code"].append((int(step.group(1)), step.group(2),
                                      carries))

said = json.loads(written or "{}")
machine = {}
for one in said.get("functions", []):
    machine[one["name"]] = {
        "wide": (one["parameterSlots"], one["slots"], one["deep"]),
        "promises": one["noAlloc"],
        "why": one["why"],
        # The words leave it off where it is the function itself, because
        # a function that is the reason says so by being it.
        "where": None if one["where"] == one["name"] else one["where"],
        "least": None if one["least"] is None else (one["least"]["slots"],
                                                    one["least"]["frames"]),
        "code": [(step["at"], step["op"], step["operands"])
                 for step in said and one["code"]],
    }

written_out = []
for one in said.get("layouts", []):
    written_out.append(
        "%d byte%s aligned %d%s: %s"
        % (one["bytes"], "" if one["bytes"] == 1 else "s", one["align"],
           ", tagged" if one["tagged"] else "",
           " ".join("+%d %s%s" % (piece["byte"], piece["is"],
                                  "" if piece["name"] is None
                                  else " " + piece["name"])
                    for piece in one["pieces"])))
if layouts != written_out:
    print("layouts: %s printed, %s in the JSON" % (layouts, written_out))
if hosts != said.get("hosts", []):
    print("hosts: %s printed, %s in the JSON" % (hosts, said.get("hosts")))
# Every name a call says it reaches is the function the object has at the
# index that call carries: two readings of what calls what, which is the
# one thing the emitted code knows about every use of a function.
every = [one["name"] for one in said.get("functions", [])]
for one in said.get("functions", []):
    reached = [every[step["operands"][0]]
               for step in one["code"]
               if step["op"] == "call"
               and step["operands"][0] < len(every)]
    if called.get(one["name"], []) != reached:
        print("%s: calls %s printed and %s in the JSON"
              % (one["name"], called.get(one["name"], []), reached))

asked = said.get("needs")
if needs is not None and asked is not None and \
        needs != (asked["slots"], asked["frames"]):
    print("needs: %s printed, %s in the JSON" % (needs, asked))
# And what a walk about one function says against what the walk over all of
# them wrote down for it. `needs.entries` is one walk an entry, and the
# `why` beside each function is one walk over everything: a function with
# no answer has none whichever way it was asked, and a caller of one has
# none either.
for one in (asked or {}).get("entries", []):
    for said_one in said.get("functions", []):
        plain = said_one["name"].split("#")[0].split(".")[-1]
        if plain != one["name"]:
            continue
        asked_alone = (None if one.get("slots") is None
                       else (one["slots"], one["frames"]))
        beside = (None if said_one["least"] is None
                  else (said_one["least"]["slots"],
                        said_one["least"]["frames"]))
        if ((one.get("slots") is None) != (said_one["why"] is not None)
                or one.get("where") != said_one["where"]
                or asked_alone != beside):
            print("%s: asked on its own it says %r in %r wanting %r and "
                  "beside it %r in %r wanting %r"
                  % (said_one["name"], one.get("why"), one.get("where"),
                     asked_alone, said_one["why"], said_one["where"],
                     beside))

# Every entry printed is one the object has with the same two numbers, and
# every entry the object has that wants less than the whole is printed:
# the words leave out the ones that want exactly what everything wants,
# because a line that says the same number twice is a line to read twice.
if asked is not None:
    listed = dict((one["name"], (one["slots"], one["frames"]))
                  for one in asked.get("entries", []))
    smaller = dict((name_of, numbers) for name_of, numbers in listed.items()
                   if numbers != (asked["slots"], asked["frames"]))
    if on_its_own != smaller:
        print("needs: printed %s on their own, and the JSON has %s"
              % (sorted(on_its_own.items()), sorted(smaller.items())))
for missing in sorted(set(printed) - set(machine)):
    print("printed and not in the JSON: %s" % missing)
for missing in sorted(set(machine) - set(printed)):
    print("in the JSON and not printed: %s" % missing)
for name in sorted(set(printed) & set(machine)):
    if printed[name]["wide"] != machine[name]["wide"]:
        print("%s: %s printed, %s in the JSON"
              % (name, printed[name]["wide"], machine[name]["wide"]))
    if printed[name]["promises"] != machine[name]["promises"]:
        print("%s: promises %s printed, %s in the JSON"
              % (name, printed[name]["promises"], machine[name]["promises"]))
    if printed[name]["least"] != machine[name]["least"]:
        print("%s: %r to call it printed and %r in the JSON"
              % (name, printed[name]["least"], machine[name]["least"]))
    if (printed[name]["why"] != machine[name]["why"]
            or printed[name]["where"] != machine[name]["where"]):
        print("%s: the walk stopped here saying %r in %r printed and %r "
              "in %r in the JSON"
              % (name, printed[name]["why"], printed[name]["where"],
                 machine[name]["why"], machine[name]["where"]))
    if len(printed[name]["code"]) != len(machine[name]["code"]):
        print("%s: %u instructions printed, %u in the JSON"
              % (name, len(printed[name]["code"]), len(machine[name]["code"])))
        continue
    for was, now in zip(printed[name]["code"], machine[name]["code"]):
        # Every number the printed form writes plainly is the number the
        # JSON writes in that place. What a jump steps by is the one thing
        # the printed form shows only as where it lands, so the JSON may
        # carry one more than is read here and no fewer.
        if (was[:2] != now[:2] or len(now[2]) < len(was[2])
                or now[2][:len(was[2])] != was[2]):
            print("%s: %s printed, %s in the JSON" % (name, was, now))
            break
    ')
        if [ -n "$walked" ]; then
            complain "emit $file: the two forms disagree"
            printf '%s\n' "$walked" | sed 's/^/    /' | head -4
        fi

        # What a chunk carries against what the declaration promised. These are
        # two commands rather than two forms of one, and the machine reads the
        # chunk: at the one call the second proof cannot see through, what says
        # a promise was kept is the flag a chunk was compiled with and not the
        # declaration anybody wrote. A copy of a generic is a chunk of its own,
        # made by substituting into a type, which is where the two could come
        # apart without a program noticing.
        carried=$( { "$kest" check "$file" --json 2>/dev/null </dev/null;
                     echo;
                     echo "----";
                     "$kest" emit "$file" --json 2>/dev/null </dev/null; } |
                   python3 -c '
import json
import sys

declared, _, emitted = sys.stdin.read().partition("\n----\n")

# A host provides a foreign function, so there is no chunk for one. What a
# host promises is checked where it is called and said as K0631.
promised = {}
for one in json.loads(declared.strip() or "{}").get("functions", []):
    if one.get("foreign"):
        continue
    promised.setdefault(one["name"], set()).add(
        (one["noAlloc"], one["noHost"], one["deterministic"]))

# And where each chunk was declared, which is a place `check` lists a
# declaration at: a chunk is compiled from one of them, so a place that is
# none of them is a listing nobody can join to the program it is of. Two
# chunks written the same and declared in one place are one generic
# compiled twice; in two places they are two functions of a name, and that
# is the only thing that tells them apart.
where = set()
for one in json.loads(declared.strip() or "{}").get("functions", []):
    where.add((one.get("file"), one.get("line"), one.get("column")))

for one in json.loads(emitted.strip() or "{}").get("functions", []):
    place = (one.get("file"), one.get("line"), one.get("column"))
    if place not in where:
        print("%s is declared at %s, which declares nothing"
              % (one["name"], place))
        continue
    # A chunk is named for the types it was made with, and a declaration is
    # not. What it was written as is what a chunk carries, so the two are
    # joined on that rather than on this reader cutting the name at the
    # `#` -- which would be one rule of this compiler kept in a second
    # place, true until one of the two changed.
    if one["wrote"] != one["name"].split("#")[0]:
        print("%s is written %s" % (one["name"], one["wrote"]))
        continue
    # Two declarations under one name that disagree about the promise
    # cannot be told apart this way, and are left to the checker.
    says = promised.get(one["wrote"])
    if says is None or len(says) != 1:
        continue
    said = next(iter(says))
    carries = (one["noAlloc"], one["noHost"], one["deterministic"])
    if carries != said:
        print("%s: the declaration promises %s and the chunk carries %s"
              % (one["name"], said, carries))
    ')
        if [ -n "$carried" ]; then
            complain "emit $file: a chunk carries what its declaration does not"
            printf %s\n "$carried" | sed "s/^/    /" | head -4
        fi

        # Not "starts with a brace": an object that goes wrong in the middle
        # starts with one too, which is how a command spent a while writing plain
        # words inside a JSON array without anything noticing.
        for command in lex parse check emit run fmt tick; do
            if ! "$kest" "$command" "$file" --json 2>/dev/null </dev/null | python3 -c '
import json
import re
import sys

# And what shape it is in, which is the one field a tool reads before it
# knows what the others mean. Every object a command writes carries it, and
# the number is the header'"'"'s rather than one written here: two places
# saying which shape this is is one of them wrong the day it changes.
schema = int(re.search(r"#define KEST_JSON_SCHEMA (\d+)",
                       open("include/kest.h").read()).group(1))
lines = [line for line in sys.stdin.read().splitlines() if line.strip()]
if not lines:
    raise SystemExit(1)
for line in lines:
    said = json.loads(line)
    if not isinstance(said, dict) or said.get("schema") != schema:
        raise SystemExit(1)
    ' 2>/dev/null; then
                complain "$command $file --json: not one object a line saying \
which shape it is in"
            fi
        done
}

# Nothing here reads what another writes and each has a scratch of its own,
# so they are asked at once, eight at a time. What they say is kept and read
# back in the order they were given, because a sweep that reports itself in
# whatever order finished first is one nobody can read twice.
# Its own name, because a name that stands for a place and for what a command
# answered is a name that reads right in both loops and holds one of them.
sweeps="$scratch"/sweeps
mkdir "$sweeps"
at=0
for file in "$@"; do
    at=$((at + 1))
    sweep_one "$file" "$sweeps/$(printf %04d $at)" \
        > "$sweeps/$(printf %04d $at)" 2>&1 &
    if [ $((at % 8)) -eq 0 ]; then
        # `jobs` says nothing in a script -- job control is off -- so what
        # holds the number down is counting them: eight are started and
        # waited for, and then eight more.
        wait
    fi
done
wait

at=0
# A number written the shortest way that reads back as the same number, which
# is a promise about what a reader does with it and not about how it looks. The
# digits are in an example and nothing had ever read one back: this writes the
# number down through the machine's own writer and hands it to the machine's
# own reader, and the program says whether what came back is what it had.
back="$scratch"/check-back.kest
cat > "$back" <<'KEST'
module back

fn wide(i: i32) -> f64 {
    if i == 0 { return 1.0 / 3.0 }
    if i == 1 { return 0.1 }
    if i == 2 { return -1234567.891 }
    if i == 3 { return 0.0000001 }
    if i == 4 { return 123456789012345.6 }
    return 0.0
}

fn narrow(i: i32) -> f32 {
    if i == 0 { return f32(1.0 / 3.0) }
    if i == 1 { return 0.1 }
    if i == 2 { return -1234567.891 }
    if i == 3 { return 0.0000001 }
    if i == 4 { return 123456789012345.6 }
    return 0.0
}

fn sameWide(i: i32, x: f64) -> i32 {
    if x == wide(i) {
        return 0
    }
    return 1
}

fn sameNarrow(i: i32, x: f32) -> i32 {
    if x == narrow(i) {
        return 0
    }
    return 1
}

// The two a comparison cannot answer for. What is held about them is what they
// are rather than what they equal: nothing equals a number that is not one.
fn tooBig() -> f64 {
    return 1.0 / 0.0
}

fn notANumber() -> f64 {
    return 1.0 / 0.0 - 1.0 / 0.0
}

fn isTooBig(x: f64) -> i32 {
    if x > 0.0 && x + 1.0 == x {
        return 0
    }
    return 1
}

fn isNotANumber(x: f64) -> i32 {
    if x != x {
        return 0
    }
    return 1
}

fn main() -> i32 {
    return 0
}
KEST

which=0
while [ "$which" -lt 5 ]; do
    for pair in "wide:sameWide" "narrow:sameNarrow"; do
        digits=$("$kest" call "$back" "${pair%%:*}" "$which" 2>&1 </dev/null |
                 head -1)
        again=$("$kest" call "$back" "${pair#*:}" "$which" "$digits" 2>&1 \
                </dev/null | head -1)
        if [ "$again" != "0" ]; then
            complain "call: a number written down did not read back as itself"
            printf '    %s %s was written %s and read back %s\n' \
                   "${pair%%:*}" "$which" "$digits" "$again"
        fi
    done
    which=$((which + 1))
done

for pair in "tooBig:isTooBig" "notANumber:isNotANumber"; do
    digits=$("$kest" call "$back" "${pair%%:*}" 2>&1 </dev/null | head -1)
    again=$("$kest" call "$back" "${pair#*:}" "$digits" 2>&1 </dev/null | head -1)
    if [ "$again" != "0" ]; then
        complain "call: ${pair%%:*} did not read back as what it is"
        printf '    it was written %s and read back %s\n' "$digits" "$again"
    fi
done

# And a name several functions share, called at the wider one. The machine is
# sized for what is called, and sized from the name typed it was sized for the
# first function of that name, which takes nothing.
cat > "$scratch"/wider.kest <<'KEST'
module wider

fn count() -> i32 {
    return 0
}

fn count(a0: i32, a1: i32, a2: i32) -> i32 {
    return 3
}
KEST
wider=$("$kest" call "$scratch"/wider.kest count 1 2 3 2>&1 </dev/null)
if [ "$wider" != "3" ]; then
    complain "call: the wider of two functions of one name had no room to run"
    printf '%s\n' "$wider" | sed 's/^/    /' | head -4
fi

# And a name more functions share than a call used to look at. The one that
# takes nothing is declared last, eighteenth, and the first sixteen were all
# `kest call` tried.
cat > "$scratch"/many.kest <<'KEST'
module many

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32, a11: i32, a12: i32, a13: i32, a14: i32, a15: i32, a16: i32) -> i32 {
    return 17
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32, a11: i32, a12: i32, a13: i32, a14: i32, a15: i32) -> i32 {
    return 16
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32, a11: i32, a12: i32, a13: i32, a14: i32) -> i32 {
    return 15
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32, a11: i32, a12: i32, a13: i32) -> i32 {
    return 14
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32, a11: i32, a12: i32) -> i32 {
    return 13
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32, a11: i32) -> i32 {
    return 12
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32, a10: i32) -> i32 {
    return 11
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32, a9: i32) -> i32 {
    return 10
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32, a8: i32) -> i32 {
    return 9
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32, a7: i32) -> i32 {
    return 8
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32, a6: i32) -> i32 {
    return 7
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32, a5: i32) -> i32 {
    return 6
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32, a4: i32) -> i32 {
    return 5
}

fn count(a0: i32, a1: i32, a2: i32, a3: i32) -> i32 {
    return 4
}

fn count(a0: i32, a1: i32, a2: i32) -> i32 {
    return 3
}

fn count(a0: i32, a1: i32) -> i32 {
    return 2
}

fn count(a0: i32) -> i32 {
    return 1
}

fn count() -> i32 {
    return 0
}
KEST
many=$("$kest" call "$scratch"/many.kest count 2>&1 </dev/null)
if [ "$many" != "0" ]; then
    complain "call: the eighteenth function of a name was never tried"
    printf '%s\n' "$many" | sed 's/^/    /' | head -4
fi

# And the two refusals that hold that rule for a program rather than for this
# tree, neither of which anything here had ever run: a file that calls itself
# something else, and an import of a file that is not there. Every file in this
# tree is where it says it is, so both are written on the spot.
crossing="$scratch"/check-crossing
mkdir -p "$crossing/parts"
cat > "$crossing/wrong.kest" <<'EOF'
module wrong

import parts.one

fn main() -> i32 {
    return one.n()
}
EOF
cat > "$crossing/parts/one.kest" <<'EOF'
module parts.two

fn n() -> i32 {
    return 0
}
EOF
crossed=$("$kest" check "$crossing/wrong.kest" 2>&1 </dev/null)
case "$crossed" in
*K0703*"calls itself"*) ;;
*)
    complain "a file that calls itself something else was read as it"
    printf '%s\n' "$crossed" | sed 's/^/    /' | head -3
    ;;
esac

cat > "$crossing/missing.kest" <<'EOF'
module missing

import parts.nothing

fn main() -> i32 {
    return 0
}
EOF
crossed=$("$kest" check "$crossing/missing.kest" 2>&1 </dev/null)
case "$crossed" in
*K0701*"cannot read"*) ;;
*)
    complain "an import of a file that is not there said nothing"
    printf '%s\n' "$crossed" | sed 's/^/    /' | head -3
    ;;
esac

# A name and a type this program has, under a module the file writing them has
# not imported. Neither is a spelling to guess at: they are what the reader has
# already written, in the file beside this one, and what says so is the import
# that is missing rather than the nearest word. Two files, because one file
# cannot reach a module it has not asked for.
mkdir -p "$crossing/away"
cat > "$crossing/away/near.kest" <<'EOF'
module away.near

struct Held {
    n: i32
}

fn held() -> i32 {
    return 1
}
EOF
cat > "$crossing/away/far.kest" <<'EOF'
module away.far

fn reach(h: Held) -> i32 {
    return h.n + held()
}
EOF
cat > "$crossing/away.kest" <<'EOF'
module away

import away.near
import away.far

fn main() -> i32 {
    return far.reach(near.Held(1))
}
EOF
crossed=$("$kest" check "$crossing/away.kest" 2>&1 </dev/null)
case "$crossed" in
*K0301*"\`away.near.Held\` is in this program"*"does not import"*) ;;
*)
    complain "a type one import away was not named"
    printf '%s\n' "$crossed" | sed 's/^/    /' | head -4
    ;;
esac
case "$crossed" in
*K0306*"\`away.near.held\` is in this program"*"does not import"*) ;;
*)
    complain "a name one import away was not named"
    printf '%s\n' "$crossed" | sed 's/^/    /' | head -4
    ;;
esac

# A file whose one use of an import is the name it got wrong. What was said
# before was both that the module has nothing called that and that nothing in
# this file writes the module -- take the import out, which would make the
# mistake worse. Two shapes, because a name and a type are two walks.
cat > "$crossing/misspelt.kest" <<'EOF'
module misspelt

import std.io
import std.vec

fn area(v: vec.Vec9) -> f32 {
    return v.x
}

fn main() -> i32 {
    io.pr1nt("hi")
    return 0
}
EOF
# A value whose type came from a module this file did not ask for, calling a
# function of that module as `x.f()`: the module is reached, and reaching one
# is importing it.
mkdir -p "$crossing/shop"
printf 'module shop.stock\n\nstruct Crate {\n    count: i32\n}\n\nfn more(c: Crate, by: i32) -> Crate {\n    return Crate(c.count + by)\n}\n' \
    > "$crossing/shop/stock.kest"
printf 'module shop.till\n\nimport shop.stock\n\nfn opening() -> stock.Crate {\n    return stock.Crate(3)\n}\n' \
    > "$crossing/shop/till.kest"
printf 'import shop.till\n\nfn main() -> i32 {\n    return till.opening().more(2).count - 5\n}\n' \
    > "$crossing/selling.kest"
case "$("$kest" check "$crossing/selling.kest" 2>&1 </dev/null)" in
*"K0325"*"this file does not import \`shop.stock\`"*) ;;
*) complain "a function reached through a value's type from a module this \
file did not import was called anyway" ;;
esac
# A type written under the whole of a module with a dot in its name, where a
# file writes the last part as it does for a value. Not imported, the file was
# told to import `shop`, which is nobody's module; imported, it compiled and was
# told to take the import out.
printf 'import shop.till\n\nfn count(c: shop.stock.Crate) -> i32 {\n    return c.count\n}\n\nfn main() -> i32 {\n    return count(till.opening()) - 3\n}\n' \
    > "$crossing/counting.kest"
counting=$("$kest" check "$crossing/counting.kest" 2>&1 </dev/null)
case "$counting" in
*"K0325"* | *"import \`shop\`"*)
    complain "a type written under the whole of its module named a module \
nobody has"
    printf '%s\n' "$counting" | sed 's/^/    /' | head -4
    ;;
*"K0301"*"unknown type \`shop.stock.Crate\`"*"the last part of a module's \
name: \`stock.Crate\`, with \`import shop.stock\`"*) ;;
*)
    complain "a type written under the whole of a module this file did not \
import was not refused with the last part and the import to write"
    printf '%s\n' "$counting" | sed 's/^/    /' | head -4
    ;;
esac
printf 'import shop.stock\nimport shop.till\n\nfn count(c: shop.stock.Crate) -> i32 {\n    return c.count\n}\n\nfn main() -> i32 {\n    return count(till.opening()) - 3\n}\n' \
    > "$crossing/counted.kest"
counted=$("$kest" check "$crossing/counted.kest" 2>&1 </dev/null)
case "$counted" in
*K0511*)
    complain "a file that wrote a type under its whole module was told to \
take out the import it came through"
    printf '%s\n' "$counted" | sed 's/^/    /' | head -4
    ;;
*"K0301"*"unknown type \`shop.stock.Crate\`"*"the last part of a module's \
name: \`stock.Crate\`"*) ;;
*)
    complain "a type written under the whole of a module this file imported \
was not refused with the last part to write"
    printf '%s\n' "$counted" | sed 's/^/    /' | head -4
    ;;
esac
misspelt=$("$kest" check "$crossing/misspelt.kest" 2>&1 </dev/null)
case "$misspelt" in
*K0511*)
    complain "a file was told to take out the import it wrote to"
    printf '%s\n' "$misspelt" | sed 's/^/    /' | head -4
    ;;
esac

# A file that is itself the module it writes in front of a name, named like one
# the library has. Its own alias is a name it may write, so what is unknown is
# the name under it: not the import, which it would be told to write against
# itself, and not the module, which is refused for what it is.
cat > "$crossing/own.kest" <<'EOF'
module vec

struct Vec2 {
    x: f32
}

fn area(v: vec.Vec9) -> f32 {
    return v.x
}

fn main() -> i32 {
    return vec
}
EOF
own=$("$kest" check "$crossing/own.kest" 2>&1 </dev/null)
case "$own" in
*"is in the library"*)
    complain "a file was told to import the module it is"
    printf '%s\n' "$own" | sed 's/^/    /' | head -4
    ;;
esac
case "$own" in
*K0358*"is a module, and this wants a value"*) ;;
*)
    complain "a module named where a value goes was called an unknown name"
    printf '%s\n' "$own" | sed 's/^/    /' | head -4
    ;;
esac

# A name the spelling machine can reach at no distance from what was written.
# A builtin is a name a file may write and is not a value, so naming one where
# a value goes is unknown -- and `did you mean `len`?` is a sentence arguing
# with itself.
cat > "$crossing/itself.kest" <<'EOF'
module itself

fn main() -> i32 {
    return len
}
EOF
# And a file whose one use of an import is the module name on its own, written
# where a type goes. Nothing under it was reached, so nothing had marked the
# import, and the file was told to take out the line it wrote.
cat > "$crossing/bare.kest" <<'EOF'
module bare

import std.io

fn main() -> i32 {
    let x: io = 0
    return 0
}
EOF
bare=$("$kest" check "$crossing/bare.kest" 2>&1 </dev/null)
case "$bare" in
*K0511*)
    complain "a file was told to take out the import it wrote to"
    printf '%s\n' "$bare" | sed 's/^/    /' | head -4
    ;;
esac

# A constant written where a type goes. Writing it down is naming it, whatever
# it was named for, so the file is not also told to take out the line it has
# just written -- which would leave the mistake with nothing to point at.
cat > "$crossing/counted.kest" <<'EOF'
module counted

const SIZE: i32 = 4

fn g(v: SIZE) -> i32 {
    return 0
}

fn main() -> i32 {
    return 0
}
EOF
counted=$("$kest" check "$crossing/counted.kest" 2>&1 </dev/null)
case "$counted" in
*K0508*)
    complain "a file was told to take out the constant it named"
    printf '%s\n' "$counted" | sed 's/^/    /' | head -4
    ;;
esac

itself=$("$kest" check "$crossing/itself.kest" 2>&1 </dev/null)
case "$itself" in
*"did you mean \`len\`?"*)
    complain "a name was offered back as itself"
    printf '%s\n' "$itself" | sed 's/^/    /' | head -4
    ;;
esac

# More than one takes what was passed, and the places shown are the ones that
# do. Seven widths of whole number take `1` and a `text` and a `bool` do not,
# and a list holding those two is a list answering a different sentence.
cat > "$crossing/several.kest" <<'EOF'
module several

fn pick(n: u8) -> i32 {
    return 0
}

fn pick(n: u16) -> i32 {
    return 1
}

fn pick(n: u32) -> i32 {
    return 2
}

fn pick(n: u64) -> i32 {
    return 3
}

fn pick(n: i8) -> i32 {
    return 4
}

fn pick(n: i16) -> i32 {
    return 5
}

fn pick(n: i64) -> i32 {
    return 6
}

fn pick(n: text) -> i32 {
    return 98
}

fn pick(n: bool) -> i32 {
    return 97
}

fn main() -> i32 {
    return pick(1)
}
EOF
several=$("$kest" check "$crossing/several.kest" 2>&1 </dev/null)
case "$several" in
*"this one takes (text)"*|*"this one takes (bool)"*)
    complain "a refusal said what does not take it beside what does"
    printf '%s\n' "$several" | sed 's/^/    /' | head -4
    ;;
esac
case "$several" in
*"more than one \`pick\` takes these"*"this one takes (u8)"*) ;;
*)
    complain "the ones that take it were not the ones shown"
    printf '%s\n' "$several" | sed 's/^/    /' | head -4
    ;;
esac

# And a tie the exact types settle. Two `pick`s taking `u8` and `i32`, called
# with `1`: both take a whole number and one of them is what a whole number is,
# which is the whole of what the second pass is for.
cat > "$crossing/tie.kest" <<'EOF'
module tie

fn pick(n: u8) -> i32 {
    return 1
}

fn pick(n: i32) -> i32 {
    return 2
}

fn main() -> i32 {
    return pick(1)
}
EOF
tie=$("$kest" check "$crossing/tie.kest" 2>&1 </dev/null)
case "$tie" in
*"error["*)
    complain "a call the exact types settle was left unsettled"
    printf '%s\n' "$tie" | sed 's/^/    /' | head -4
    ;;
esac

# What a literal is when nothing says otherwise, asked two ways: the walk that
# gives a bare one its type, and the pass that settles a call between widths.
# One rule, so the two answers are the same answer -- and both are read off
# runs rather than written here, because a number written here is a third
# answer.
widths="i8 i16 i32 i64 u8 u16 u32 u64"
fractions="f32 f64"
for kind in whole fraction; do
    if [ "$kind" = whole ]; then
        offer="$widths"
        cat > "$crossing/alone.kest" <<'EOF'
module alone

fn pick(n: i8) -> i32 {
    return 1
}

fn pick(n: i16) -> i32 {
    return 2
}

fn pick(n: i32) -> i32 {
    return 3
}

fn pick(n: i64) -> i32 {
    return 4
}

fn pick(n: u8) -> i32 {
    return 5
}

fn pick(n: u16) -> i32 {
    return 6
}

fn pick(n: u32) -> i32 {
    return 7
}

fn pick(n: u64) -> i32 {
    return 8
}

fn main() -> i32 {
    return pick(1)
}
EOF
        cat > "$crossing/told.kest" <<'EOF'
module alone

fn want(t: text) -> i32 {
    return 0
}

fn main() -> i32 {
    let x = 1
    return want(x)
}
EOF
    else
        offer="$fractions"
        cat > "$crossing/alone.kest" <<'EOF'
module alone

fn pick(n: f32) -> i32 {
    return 1
}

fn pick(n: f64) -> i32 {
    return 2
}

fn main() -> i32 {
    return pick(1.5)
}
EOF
        cat > "$crossing/told.kest" <<'EOF'
module alone

fn want(t: text) -> i32 {
    return 0
}

fn main() -> i32 {
    let x = 1.5
    return want(x)
}
EOF
    fi
    "$kest" run "$crossing/alone.kest" >/dev/null 2>&1
    settled=$?
    chose=$(printf '%s' "$offer" | cut -d' ' -f"$settled" 2>/dev/null)
    told=$("$kest" check "$crossing/told.kest" 2>&1 </dev/null |
           sed -n 's/.*found `\([a-z0-9]*\)`.*/\1/p' | head -1)
    if [ -z "$chose" ] || [ -z "$told" ] || [ "$chose" != "$told" ]; then
        complain "a $kind on its own is \`$told\` and a call between widths\
 settled on \`$chose\`"
    fi
done

# A constant worked out where it is written and a value compiled where it
# stands round the same way, because rounding to the narrower float is part of
# what `f32` means and both of them ask one question about it.
cat > "$crossing/rounds.kest" <<'EOF'
module rounds

const X: f32 = 0.1

// Through a call, because a name nothing writes holding something
// the compiler can work out is worked out where it stands -- and then both
// halves of this are the folder, which is one question asked twice.
fn given(x: f32) -> f32 {
    return x
}

fn main() -> i32 {
    let y: f32 = given(0.1)
    if X == y {
        return 0
    }
    return 1
}
EOF
"$kest" run "$crossing/rounds.kest" >/dev/null 2>&1
rounded=$?
if [ "$rounded" != 0 ]; then
    complain "a constant and a value of one literal rounded two ways"
fi
rm -rf "$crossing"

# Where the package directories start, which is what the file a command names
# says about itself: `module a.b.c` at `x/y/a/b/c.kest` means the root is
# `x/y`, so `import a.b.d` is `x/y/a/b/d.kest` and not something under the
# directory the file happens to be in. Every program in this tree is named from
# beside its own package, so nothing here has ever asked; this asks it from
# four directories down.
deep="$scratch"/check-deep/x/y/a/b
mkdir -p "$deep"
cat > "$deep/c.kest" <<'KEST'
module a.b.c

import a.b.d

fn main() -> i32 {
    return d.n()
}
KEST
cat > "$deep/d.kest" <<'KEST'
module a.b.d

fn n() -> i32 {
    return 0
}
KEST
if ! rooted=$("$kest" run "$deep/c.kest" 2>&1 </dev/null); then
    complain "run: a package rooted where its file says it is did not run"
    printf '%s\n' "$rooted" | sed 's/^/    /' | head -4
fi

# And a module whose name is 256 bytes or more. The checker joined it to a
# function's name in 256 bytes and, where the two did not fit, did not look
# at all: a method in the file was refused as not being there, and a local
# that hid one of its functions was not told how to write the function.
long_module=$(printf 'abcd.%.0s' $(seq 51))z
printf 'module %s\n\nstruct P {\n    x: i32\n}\n\nfn two() -> i32 {\n    return 2\n}\n\nfn get(p: P) -> i32 {\n    return p.x\n}\n\nfn main() -> i32 {\n    let p = P(5)\n    return two() + p.get()\n}\n' \
    "$long_module" >"$scratch"/long-module.kest
"$kest" run "$scratch"/long-module.kest >/dev/null 2>"$scratch"/long-module.said \
    </dev/null
if [ $? -ne 7 ]; then
    complain "run: a method in a module named in 256 bytes was not found: \
$(head -1 "$scratch"/long-module.said | cut -c1-80)"
fi
printf 'module %s\n\nfn two() -> i32 {\n    return 2\n}\n\nfn main() -> i32 {\n    let two = 3\n    return two()\n}\n' \
    "$long_module" >"$scratch"/long-module.kest
case "$("$kest" check "$scratch"/long-module.kest 2>&1 </dev/null)" in
*"write \`$long_module.two\` for that one"*) ;;
*) complain "check: a local hiding a function in a module named in 256 bytes \
was not told how to write the function" ;;
esac
rm -f "$scratch"/long-module.kest "$scratch"/long-module.said

# Where the library is, which is not where the program is. `std` resolves from
# a path built out of the name the command line was run under -- beside the
# binary in a tree, beside its directory once installed -- and every check here
# runs the build's `kest` from the root of the tree, where the `lib` beside the
# binary and the one in the working directory are the same thing. This runs it from somewhere else by its whole
# name, which is how anybody who has installed it runs it.
here=$(pwd)
elsewhere="$scratch"/check-elsewhere
mkdir -p "$elsewhere"
cat > "$elsewhere/asking.kest" <<'KEST'
module asking

import std.io

fn main() -> i32 {
    io.print("the library was found")
    return 0
}
KEST
if ! found=$(cd "$elsewhere" && "$kest" run asking.kest 2>&1 </dev/null)
then
    complain "run: the library is not where a program run from elsewhere looks"
    printf '%s\n' "$found" | sed 's/^/    /' | head -4
fi

# And where a host says it is instead, which is the one thing that overrides
# the rest: a library named and not there is a message about the library rather
# than about the program that imported from it.
if told=$(cd "$elsewhere" && KEST_LIB="$elsewhere/none" \
          "$kest" run asking.kest 2>&1 </dev/null); then
    complain "run: a library that is not where it was said to be was read"
    printf '%s\n' "$told" | sed 's/^/    /' | head -3
else
    case "$told" in
    *K0701*"none/std/io.kest"*) ;;
    *)
        complain "run: a library that is not there did not say where it looked"
        printf '%s\n' "$told" | sed 's/^/    /' | head -3
        ;;
    esac
fi

# And the third place a library can be, which is where it was put when this was
# installed: `../lib/kest/` beside the binary's own directory. This installs
# the build somewhere of its own, runs what it put there, and takes away
# everything the install says it put.
put="$scratch"/check-put
if ! made=$(cmake --install $build_dir --prefix "$put/usr/local" 2>&1); then
    complain "install: this does not install"
    printf '%s\n' "$made" | sed 's/^/    /' | head -3
elif ! ran=$(cd "$elsewhere" &&
             "$put/usr/local/bin/kest" run asking.kest 2>&1 </dev/null); then
    complain "install: what was installed cannot find the library it was installed with"
    printf '%s\n' "$ran" | sed 's/^/    /' | head -4
else
    # The licences go with it: a game that ships this passes them on.
    for text in LICENSE MIT-musl.txt SunPro-fdlibm.txt; do
        if [ ! -s "$put/usr/local/share/licenses/kest/$text" ]; then
            complain "install: \`$text\` is not in \`share/licenses/kest\`"
        fi
    done
    # And a release made by what was installed, which is a binary carrying
    # its program: moved to a room with nothing else in it and run there, it
    # answers what the program answers read from its file.
    release_room="$scratch"/check-release
    mkdir -p "$release_room"
    release_wanted=$(cd "$elsewhere" &&
                     "$put/usr/local/bin/kest" run asking.kest >/dev/null \
                         2>&1 </dev/null
                     echo $?)
    release_said=$(cd "$elsewhere" &&
                   "$put/usr/local/bin/kest" build --release asking.kest \
                       2>&1 </dev/null)
    release_answered=none
    if [ -x "$elsewhere/asking" ] &&
       mv "$elsewhere/asking" "$release_room/asking"; then
        release_answered=$(cd "$release_room" &&
                           ./asking >/dev/null 2>&1 </dev/null
                           echo $?)
    fi
    if [ "$release_answered" != "$release_wanted" ]; then
        complain "release: a binary with no source beside it did not answer \
what its program answers"
        printf '%s\n' "$release_said" | sed 's/^/    /' | head -4
    fi
    # And the three ways one cannot be made, each said in the words a release
    # says: a compiler that refuses, a compiler that is not there, and a
    # command line with its library beside it and nothing to make a binary
    # with.
    release_bare="$scratch"/check-release-bare
    mkdir -p "$release_bare/lib"
    cp "$put/usr/local/bin/kest" "$release_bare/kest"
    cp -r "$here/lib/std" "$release_bare/lib/std"
    release_refused=$(cd "$elsewhere" &&
                      CC=false \
                          "$put/usr/local/bin/kest" build --release \
                          asking.kest 2>&1 </dev/null
                      CC=no-compiler-here \
                          "$put/usr/local/bin/kest" build --release \
                          asking.kest 2>&1 </dev/null
                      "$release_bare/kest" build --release asking.kest 2>&1 \
                          </dev/null)
    case "$release_refused" in
    *K0663*"could not make a release"*K0663*"no-compiler-here"*"could not make a release"*K0663*"needs \`kest.h\`"*) ;;
    *)
        complain "release: a release that could not be made did not say why"
        printf '%s\n' "$release_refused" | sed 's/^/    /' | head -4
        ;;
    esac
    # A compiler named `cl` or `clang-cl` is MSVC's, or reads its flags, and
    # is handed those rather than `cc`'s: a Windows release was handed `-o`
    # and `-lm`, which `cl` does not take. One that writes down what it was
    # handed, and leaves the object `cl` leaves, which the release takes away.
    mkdir -p "$scratch"/check-release-msvc
    cat >"$scratch"/check-release-msvc/cl <<'SH'
#!/bin/sh
printf '%s\n' "$@" >"$CL_HANDED"
: >asking.release.obj
exit 1
SH
    chmod +x "$scratch"/check-release-msvc/cl
    cp "$scratch"/check-release-msvc/cl "$scratch"/check-release-msvc/clang-cl.EXE
    # The third by its whole path, with a space in it, as `cl` has on Windows.
    mkdir -p "$scratch/check-release-msvc/two words"
    cp "$scratch"/check-release-msvc/cl "$scratch/check-release-msvc/two words/cl"
    for msvc in cl clang-cl.EXE "$scratch/check-release-msvc/two words/cl"; do
        CL_HANDED="$scratch"/check-release-msvc/handed
        export CL_HANDED
        : >"$CL_HANDED"
        (cd "$elsewhere" &&
         PATH="$scratch/check-release-msvc:$PATH" CC="$msvc" \
             "$put/usr/local/bin/kest" build --release asking.kest \
             >/dev/null 2>&1 </dev/null)
        handed=$(tr '\n' ' ' <"$CL_HANDED")
        case "$handed" in
        "/nologo /std:c11 /O2 /D_CRT_SECURE_NO_WARNINGS /I"*" /Feasking asking.release.c "*) ;;
        *)
            complain "release: \`$msvc\` was handed $handed"
            ;;
        esac
        if [ -e "$elsewhere/asking.release.obj" ] ||
           [ -e "$elsewhere/asking.release.c" ]; then
            complain "release: \`$msvc\` left its object or its C behind"
        fi
    done
    # A release is named after its program, and only in the characters every
    # shell, `cmd.exe` and file system read the same; a name with a space in
    # it is refused by name, and nothing is left behind.
    cp "$elsewhere/asking.kest" "$elsewhere/two words.kest"
    release_named=$(cd "$elsewhere" &&
                    "$put/usr/local/bin/kest" build --release "two words.kest" \
                        2>&1 </dev/null)
    case "$release_named" in
    *K0663*"\`two words\` cannot name a release"*) ;;
    *)
        complain "release: a name with a space in it was not refused by name"
        printf '%s\n' "$release_named" | sed 's/^/    /' | head -4
        ;;
    esac
    if [ -e "$elsewhere/two words" ] ||
       [ -e "$elsewhere/two words.release.c" ]; then
        complain "release: a name that was refused left a file behind"
    fi
    rm -f "$elsewhere/two words.kest" "$elsewhere/two words" \
          "$elsewhere/two words.release.c"
    # And a command line installed under a path with a space and a quote in
    # it, which is a path like any other: the header and the library are
    # found and used. `CC` with a flag after the compiler is a compiler and a
    # flag, and both reach it.
    quoted_put="$scratch/check put's"
    rm -rf "$quoted_put"
    cp -r "$put/usr/local" "$quoted_put"
    if ! release_quoted=$(cd "$elsewhere" &&
                          CC="${CC:-cc} -O1" \
                              "$quoted_put/bin/kest" build --release \
                              asking.kest 2>&1 </dev/null) ||
       [ ! -x "$elsewhere/asking" ]; then
        complain "release: a command line installed under a path with a space \
and a quote in it, or a \`CC\` with a flag, did not make a release"
        printf '%s\n' "$release_quoted" | sed 's/^/    /' | head -4
    fi
    rm -rf "$quoted_put"
    rm -rf "$release_room" "$release_bare" "$elsewhere/asking"
    # The manifest ends its last line without a newline, so a `read` that
    # stopped at the end of the file would leave that file behind.
    gone=$(while IFS= read -r one || [ -n "$one" ]; do
               rm -f "$one" || echo "$one stayed"
           done <$build_dir/install_manifest.txt
           find "$put" -depth -type d -empty -delete 2>&1)
    left=$(find "$put" -type f 2>/dev/null | wc -l)
    if [ "$left" -ne 0 ]; then
        complain "install: what was installed is still there after removing it"
        find "$put" -type f 2>/dev/null | sed 's/^/    /' | head -4
        printf '%s\n' "$gone" | sed 's/^/    /' | head -2
    fi
fi
rm -rf "$put"

# And which library a program gets when there is more than one. A tree being
# installed has both -- the one beside the binary and the one under the prefix
# -- and what a program reads is whichever the search reaches first. The order
# is the whole of the answer, so it is run: three libraries that differ by one
# function, and the one that answers says which was read.
places="$scratch"/check-places
mkdir -p "$places/bin" "$places/lib/kest" "$places/other"
cp "$kest" "$places/bin/kest"
cp -r "$here"/lib "$places/bin/lib"
cp -r "$here"/lib/std "$places/lib/kest/std"
cp -r "$here"/lib/std "$places/other/std"
for copy in "beside:$places/bin/lib/std/io.kest" \
            "installed:$places/lib/kest/std/io.kest" \
            "told:$places/other/std/io.kest"; do
    printf '\nfn which() -> text {\n    return "%s"\n}\n' "${copy%%:*}" \
        >> "${copy#*:}"
done
cat > "$places/asking.kest" <<'KEST'
module asking

import std.io

fn main() -> i32 {
    io.print(io.which())
    return 0
}
KEST
read_from=$(cd "$places" && ./bin/kest run asking.kest 2>&1 </dev/null)
if [ "$read_from" != "beside" ]; then
    complain "run: a program with two libraries read the wrong one"
    printf '    it read `%s` where the one beside the command is `beside`\n' \
           "$read_from"
fi
read_from=$(cd "$places" && KEST_LIB="$places/other" ./bin/kest run \
            asking.kest 2>&1 </dev/null)
if [ "$read_from" != "told" ]; then
    complain "run: a library named by a host did not win"
    printf '    it read `%s` where the one it was told is `told`\n' "$read_from"
fi
rm -rf "$places"

# A program read with a library that is not the one it was written against.
# There is no version on a library here and there is nothing to mismatch: the
# library is source, compiled with the program every time, so what a program
# gets is a name that is not there rather than a call into something else. What
# it needs beside that is which library it looked in.
against="$scratch"/check-against
mkdir -p "$against/std"
cp "$here"/lib/std/*.kest "$against/std/"
sed -i.was 's/^fn print(/fn say(/' "$against/std/io.kest"
rm -f "$against/std/io.kest.was"
cat > "$against/using.kest" <<'KEST'
module using

import std.io

fn main() -> i32 {
    io.print("hello")
    return 0
}
KEST
if elsewise=$(KEST_LIB="$against" "$kest" check "$against/using.kest" 2>&1 \
              </dev/null); then
    complain "check: a name a library does not have was read as one it has"
    printf '%s\n' "$elsewise" | sed 's/^/    /' | head -3
else
    case "$elsewise" in
    *"has nothing called"*"$against/std/io.kest"*"that was read"*) ;;
    *)
        complain "check: a name a library does not have did not say which library"
        printf '%s\n' "$elsewise" | sed 's/^/    /' | head -6
        ;;
    esac
fi

# A module written nearly right. What a file writes as often as anything else
# is the name in front of the dot, and a name nothing declares -- a module is a
# file, not a declaration -- was the one kind of name nothing was ever suggested
# for.
spelt="$scratch"/check-spelt.kest
cat > "$spelt" <<'KEST'
module spelt

import std.io

fn main() -> i32 {
    ioo.print("hello")
    return 0
}
KEST
meant=$("$kest" check "$spelt" 2>&1 </dev/null)
case "$meant" in
*"unknown name \`ioo\`"*"did you mean \`io\`?"*) ;;
*)
    complain "check: a module written nearly right was not named back"
    printf '%s\n' "$meant" | sed 's/^/    /' | head -5
    ;;
esac

# Two names equally near the one that was written. What a suggestion says is
# what this knows, and knowing two and saying one is choosing for a reader --
# so it says both, and says nothing at all when more than two are level,
# because a list of names is not a suggestion.
level="$scratch"/check-level.kest
cat > "$level" <<'KEST'
module level

fn health() -> i32 {
    return 1
}

fn wealth() -> i32 {
    return 2
}

fn main() -> i32 {
    return xealth()
}
KEST
both=$("$kest" check "$level" 2>&1 </dev/null)
case "$both" in
*"did you mean \`health\` or \`wealth\`?"*) ;;
*)
    complain "check: two names equally near were said as one"
    printf '%s\n' "$both" | sed 's/^/    /' | head -5
    ;;
esac

# A short name written wrong. Nothing under three letters was ever answered for
# -- every short name is one edit from every other -- and what made that rule
# necessary is gone: two names equally near are both said and three are said as
# nothing. A module named `io` is two letters and a file writes it everywhere.
short="$scratch"/check-short.kest
cat > "$short" <<'KEST'
module short

import std.io

fn main() -> i32 {
    ip.print("hello")
    return 0
}
KEST
answered=$("$kest" check "$short" 2>&1 </dev/null)
case "$answered" in
*"unknown name \`ip\`"*"did you mean \`io\`?"*) ;;
*)
    complain "check: a name of two letters was not answered for"
    printf '%s\n' "$answered" | sed 's/^/    /' | head -5
    ;;
esac

# Two letters the other way round, which is the commonest way to write a name
# wrong and the one an edit count gets wrong: `pirnt` is two edits from `print`
# by counting insertions and removals and one by any reader's reckoning. The
# machine counts it as one and nothing had ever asked it to.
swapped="$scratch"/check-swapped.kest
cat > "$swapped" <<'KEST'
module swapped

import std.io

fn main() -> i32 {
    io.pirnt("hello")
    return 0
}
KEST
turned=$("$kest" check "$swapped" 2>&1 </dev/null)
case "$turned" in
*"did you mean \`io.print\`?"*) ;;
*)
    complain "check: two letters the other way round were not one mistake"
    printf '%s\n' "$turned" | sed 's/^/    /' | head -5
    ;;
esac

# A name longer than the table the distance is measured in. Names are compared
# qualified, so a real one can be longer than anybody expects, and a name past
# the ceiling was near nothing without a word about why. What is held is that a
# name of seventy letters is answered for; past two hundred and fifty-six it is
# not, which is a length nobody writes twice.
lengthy="$scratch"/check-lengthy.kest
long_name=$(printf 'a%.0s' $(seq 70))
{
    printf 'module lengthy\n\n'
    printf 'fn %s() -> i32 {\n    return 1\n}\n\n' "$long_name"
    printf 'fn main() -> i32 {\n    return %sb()\n}\n' \
           "$(printf '%s' "$long_name" | cut -c1-69)"
} > "$lengthy"
lengthily=$("$kest" check "$lengthy" 2>&1 </dev/null)
case "$lengthily" in
*"did you mean \`$long_name\`?"*) ;;
*)
    complain "check: a name of seventy letters was near nothing"
    printf '%s\n' "$lengthily" | sed 's/^/    /' | head -4
    ;;
esac

# Two files read as one program, and which of them is written out. What `check`
# says in full is what the first file named declares; every other module is a
# line saying how much it holds. Naming the same two files the other way round
# is a different question and gets a different answer, and nothing had ever
# asked either.
both_at="$scratch"/check-both
mkdir -p "$both_at"
cat > "$both_at/first.kest" <<'KEST'
module first

fn one() -> i32 {
    return 1
}
KEST
cat > "$both_at/second.kest" <<'KEST'
module second

import first

fn two() -> i32 {
    return first.one() + 1
}
KEST
led=$("$kest" check "$both_at/second.kest" "$both_at/first.kest" 2>&1 </dev/null)
case "$led" in
*"fn second.two() -> i32"*"first  1 function"*) ;;
*)
    complain "check: the first file named was not the one written out"
    printf '%s\n' "$led" | sed 's/^/    /' | head -4
    ;;
esac
led=$("$kest" check "$both_at/first.kest" "$both_at/second.kest" 2>&1 </dev/null)
case "$led" in
*"fn first.one() -> i32"*"second  1 function"*) ;;
*)
    complain "check: the other file named first was not the one written out"
    printf '%s\n' "$led" | sed 's/^/    /' | head -4
    ;;
esac
# And the two forms of that answer. The words write out one module and count
# the rest; the JSON writes every function there is, because a tool wants all
# of them and a reader wants the one they asked about. What holds them together
# is that the count in the words is how many the JSON has under that name, and
# that what was written out in full is what the JSON has under the first
# file's.
sides=$( { "$kest" check "$both_at/second.kest" "$both_at/first.kest" 2>&1 \
           </dev/null;
           echo "----";
           "$kest" check "$both_at/second.kest" "$both_at/first.kest" --json \
           2>&1 </dev/null; } |
         python3 -c '
import json
import re
import sys

words, _, machine = sys.stdin.read().partition("\n----\n")

written = []
counted = {}
for line in words.splitlines():
    one = re.match(r"(?:extern )?fn ([A-Za-z0-9_.]+)\(", line)
    if one:
        written.append(one.group(1))
        continue
    many = re.match(r"([a-z][A-Za-z0-9_.]*)\s+(?:\d+ types?, )?"
                    r"(\d+) functions?", line)
    if many:
        counted[many.group(1)] = int(many.group(2))

try:
    told = json.loads(machine or "{}").get("functions", [])
except ValueError:
    print("what was said as JSON is not JSON")
    raise SystemExit(0)
under = {}
for one in told:
    module = one["name"].rsplit(".", 1)[0]
    under.setdefault(module, []).append(one["name"])

if not written or not counted:
    print("the words wrote out %u and counted %u modules"
          % (len(written), len(counted)))
    raise SystemExit(0)

first = written[0].rsplit(".", 1)[0]
if sorted(written) != sorted(under.get(first, [])):
    print("%s: %s written out and %s in the JSON"
          % (first, sorted(written), sorted(under.get(first, []))))
for module, how_many in sorted(counted.items()):
    if len(under.get(module, [])) != how_many:
        print("%s: %u counted and %u in the JSON"
              % (module, how_many, len(under.get(module, []))))
    ')
if [ -n "$sides" ]; then
    complain "check: a program of two files says one thing in words and another in JSON"
    printf '%s\n' "$sides" | sed 's/^/    /' | head -4
fi

rm -rf "$both_at"

# A program that prints and then goes wrong. The two streams are kept apart, so
# a shell that puts both in one pipe is where their order shows: what a program
# printed is buffered until the run ends and what went wrong is not, so the
# failure would arrive before the lines that led to it -- a lie about the order
# things happened in, told by the machine that watched them happen.
saidfirst="$scratch"/check-saidfirst.kest
cat > "$saidfirst" <<'KEST'
module saidfirst

import std.io

fn main() -> i32 {
    io.print("before")
    let xs = [1]
    return xs[3]
}
KEST
ordered=$("$kest" run "$saidfirst" 2>&1 </dev/null | head -2)
case "$ordered" in
"before"*) ;;
*)
    complain "run: what a program printed came after what went wrong"
    printf '%s\n' "$ordered" | sed 's/^/    /' | head -3
    ;;
esac
# And apart, which is where each half belongs.
printed=$("$kest" run "$saidfirst" 2>/dev/null </dev/null)
if [ "$printed" != "before" ]; then
    complain "run: what a program printed is not what its answer stream held"
    printf '    it held `%s`\n' "$printed"
fi

# And a run that ends well, which is where nothing is written on purpose: what
# a program printed is all that comes out, and the whole of it. Ten thousand
# lines is more than a stream holds at once, so what this asks is whether the
# last of them arrives -- a command line that ends without emptying what it
# holds loses whatever was still in hand, and a program that printed a
# thousand lines and answered nought looks like one that printed nine hundred.
plenty="$scratch"/check-plenty.kest
cat > "$plenty" <<'KEST'
module plenty

import std.io

fn main() -> i32 {
    for i in 0..10000 {
        io.print("line {i}")
    }
    return 7
}
KEST
"$kest" run "$plenty" </dev/null 2>/dev/null > "$scratch"/check-plenty-out
plenty_gave=$?
plenty_lines=$(wc -l < "$scratch"/check-plenty-out)
if [ "$plenty_lines" -ne 10000 ] ||
   [ "$(tail -1 "$scratch"/check-plenty-out)" != "line 9999" ]; then
    complain "run: a program that printed ten thousand lines lost some of them"
    printf '    %s lines, ending `%s`\n' "$plenty_lines" \
           "$(tail -1 "$scratch"/check-plenty-out)"
fi
if [ "$plenty_gave" -ne 7 ]; then
    complain "run: a program that printed and then answered did not answer"
    printf '    it answered %s\n' "$plenty_gave"
fi
rm -f "$scratch"/check-plenty-out

# A reference from one store handed to another. A reference is a number -- a
# place and the stamp that place was handed out with -- and a stamp comes from
# the machine rather than from the store, so no two places anywhere carry the
# same one. Before that, a reference into a store of the same shape named
# whoever was standing in that place: somebody else's value, given back with
# nothing wrong said about it.
elsewhere_ref="$scratch"/check-elsewhere-ref.kest
cat > "$elsewhere_ref" <<'KEST'
module elsewhereRef

struct Thing {
    n: i32
}

fn main() -> i32 {
    let a: store<Thing> = store()
    let b: store<Thing> = store()
    let one = add(a, Thing(7))
    add(b, Thing(9))
    if let wrong = get(b, one) {
        return wrong.n
    }
    return 0
}
KEST
"$kest" run "$elsewhere_ref" >/dev/null 2>&1 </dev/null
status=$?
if [ "$status" -ne 0 ]; then
    complain "run: a reference used with another store named somebody else"
    printf '    it answered %s, which is what that store holds\n' "$status"
fi

# A value written the way the language writes one, which is the same writer
# wherever it is asked from: a hole in a piece of text, `call` saying what came
# back, and `call --json` saying it to a tool. What a program prints and what a
# command line prints for the same value are the same words or one of them is
# lying about what the program holds.
values="$scratch"/check-values.kest
cat > "$values" <<'KEST'
module values

import std.io

enum Door {
    Shut
    Open(i32)
}

flags State: u8 {
    Moving
    Armed
}

fn whole() -> i32 { return -12 }
fn wide() -> i64 { return 9000000000 }
fn small() -> u8 { return 200 }
fn near() -> f32 { return 1.0 / 3.0 }
fn far() -> f64 { return 1.0 / 3.0 }
fn truth() -> bool { return true }
fn words() -> text { return "a line" }
fn shut() -> Door { return Door.Shut }
fn open() -> Door { return Door.Open(4) }
fn state() -> State { return State.Moving | State.Armed }
fn maybe() -> i32? { return 7 }
fn never() -> i32? { return none }

fn main() -> i32 {
    io.print("{whole()}")
    io.print("{wide()}")
    io.print("{small()}")
    io.print("{near()}")
    io.print("{far()}")
    io.print("{truth()}")
    io.print("{words()}")
    io.print("{shut()}")
    io.print("{open()}")
    io.print("{state()}")
    io.print("{maybe()}")
    io.print("{never()}")
    return 0
}
KEST

printed=$("$kest" run "$values" 2>&1 </dev/null)
nth=0
for one in whole wide small near far truth words shut open state maybe never; do
    nth=$((nth + 1))
    printed_line=$(printf '%s\n' "$printed" | sed -n "${nth}p")
    answered=$("$kest" call "$values" "$one" 2>&1 </dev/null | head -1)
    machine=$("$kest" call "$values" "$one" --json 2>&1 </dev/null | tail -1 |
           python3 -c 'import json, sys; print(json.load(sys.stdin)["result"])')
    if [ "$printed_line" != "$answered" ] || [ "$printed_line" != "$machine" ]; then
        complain "call: \`$one\` is not written the way the program writes it"
        printf '    printed %s, said %s, told %s\n' "$printed_line" \
               "$answered" "$machine"
    fi
done

# What `run` says when it works, which is nothing: the status is the answer.
# That is the whole of the promise and nothing had ever held it -- every example
# answers nought, so a command line that always exited nought would have passed
# every check here. A program that answers seven has to make a run answer
# seven, in both forms, because a status is not a thing a form changes.
answers="$scratch"/check-answers.kest
cat > "$answers" <<'KEST'
module answers

fn main() -> i32 {
    return 7
}
KEST

"$kest" run "$answers" >/dev/null 2>&1 </dev/null
gave=$?
"$kest" run "$answers" --json >/dev/null 2>&1 </dev/null
written=$?
if [ "$gave" -ne 7 ] || [ "$written" -ne 7 ]; then
    complain "run: what a program answered is not what the run answered"
    printf '    words %s, json %s, and the program answered 7\n' \
           "$gave" "$written"
fi

# The four places these two warnings are quiet, which is the whole of what makes
# them worth having: a warning that goes off where nothing is wrong is one a
# reader learns to read past. Counting with a constant is reading it; a shape
# whose field is one of its own is named by that; a file with no `main` is a
# library and not a program; and what a program imported is named by whoever
# imported it. Each is written down in `Diagnostics` and none was held.
mkdir "$scratch"/quiet
cat > "$scratch"/quiet/counted.kest <<'KEST'
const CELLS: i32 = 4

fn main() -> i32 {
    let grid: [i32; CELLS] = [0, 0, 0, 0]
    let room = array(CELLS, 0)
    return len(grid) + len(room) - 8
}
KEST
cat > "$scratch"/quiet/itself.kest <<'KEST'
struct Node {
    n: i32
    next: ref<Node>?
}

fn main() -> i32 {
    return 0
}
KEST
cat > "$scratch"/quiet/library.kest <<'KEST'
const SPARE: i32 = 1

struct Spare {
    x: i32
}
KEST
mkdir "$scratch"/quiet/held
cat > "$scratch"/quiet/held/side.kest <<'KEST'
module held.side

const SPARE: i32 = 1

struct Spare {
    x: i32
}

fn used() -> i32 {
    return 2
}
KEST
cat > "$scratch"/quiet/held/top.kest <<'KEST'
module top

import held.side

fn main() -> i32 {
    return side.used() - 2
}
KEST
for quietly in "a constant counted with:$scratch/quiet/counted.kest" \
               "a constant asked for:$scratch/quiet/asked.kest" \
               "a shape that names itself:$scratch/quiet/itself.kest" \
               "a file with no \`main\`:$scratch/quiet/library.kest" \
               "a file that was imported:$scratch/quiet/held/top.kest"; do
    what_it_is=${quietly%%:*}
    said_about=$("$kest" check "${quietly#*:}" 2>&1 </dev/null |
                 grep '^warning' | head -1)
    if [ -n "$said_about" ]; then
        complain "check: $what_it_is was warned about: \`$said_about\`"
    fi
done

# And where a dropped answer is quiet: one dropped with `let _`, twice in one
# scope, a `bool` that answers a question, and an enum not marked `failure`.
# Most of what a call gives back is worth ignoring, so only the three shapes
# that say whether it worked are held to being looked at.
cat > "$scratch"/quiet/dropped.kest <<'KEST'
enum Side {
    Left
    Right
}

fn found(n: i32) -> i32? {
    if n > 0 {
        return n
    }
    return none
}

fn even(n: i32) -> bool {
    return n % 2 == 0
}

fn side(n: i32) -> Side {
    if even(n) {
        return Side.Left
    }
    return Side.Right
}

fn main() -> i32 {
    let _ = found(1)
    let _ = found(2)
    even(3)
    side(4)
    return 0
}
KEST
said_about=$("$kest" check "$scratch"/quiet/dropped.kest 2>&1 </dev/null |
             grep -E '^(warning|error)' | head -1)
if [ -n "$said_about" ]; then
    complain "check: an answer dropped on purpose or worth ignoring was \
said about: \`$said_about\`"
fi

# How a failure while running says it got there. A note per call under the one
# that failed, outermost first, so the notes read as the way in rather than as
# the way back out -- and a run deeper than a diagnostic holds says how many
# were left out, because a number is what a reader of a deep one wants. Both
# are written down in `Running` and neither was held by anything. The number
# comes out of the header rather than out of this line.
most_notes=$(sed -n 's/^#define KEST_MOST_PLACES \([0-9][0-9]*\)$/\1/p' \
             include/kest.h)
if [ -z "$most_notes" ]; then
    complain "check: \`KEST_MOST_PLACES\` is not a number in include/kest.h, \
so how many calls a message shows is held to nothing"
fi
mkdir "$scratch"/deep
cat > "$scratch"/deep/three.kest <<'KEST'
fn inner(n: i32) -> i32 {
    return 10 / n
}

fn middle(n: i32) -> i32 {
    return inner(n)
}

fn outer(n: i32) -> i32 {
    return middle(n)
}

fn main() -> i32 {
    return outer(0)
}
KEST
the_way_in=$("$kest" run "$scratch"/deep/three.kest 2>&1 </dev/null |
             sed -n 's/.*`\([a-z]*\)` was called here.*/\1/p' | tr '\n' ' ')
if [ "$the_way_in" != "outer middle inner " ]; then
    complain "run: a failure three calls deep read as \`$the_way_in\` rather \
than as the way in"
fi

# And one deeper than a message holds, which says how many are under the last
# it shows.
{
    printf 'fn f0(n: i32) -> i32 {\n    return 10 / n\n}\n'
    step=1
    while [ $step -le 12 ]; do
        printf '\nfn f%d(n: i32) -> i32 {\n    return f%d(n)\n}\n' \
               "$step" "$((step - 1))"
        step=$((step + 1))
    done
    printf '\nfn main() -> i32 {\n    return f12(0)\n}\n'
} > "$scratch"/deep/twelve.kest
deeply=$("$kest" run "$scratch"/deep/twelve.kest 2>&1 </dev/null)
shown=$(printf '%s\n' "$deeply" | grep -c "was called here")
if [ "$shown" -ne "$most_notes" ]; then
    complain "run: a message holds $most_notes calls and this one showed $shown"
fi
case "$deeply" in
*"was called here, and 5 more under it"*) ;;
*)
    complain "run: a run deeper than a message holds did not say how many were \
left out"
    printf '%s\n' "$deeply" | sed 's/^/    /' | tail -3
    ;;
esac

# Which of two files is the one whose `main` runs. `help` says the first named
# settles where imports resolve from and is the one `run` and `tick` call, and
# what held that was the half about `check` writing the first file out in full.
# Two files with a `main` each, named both ways round: the answer says which
# one ran.
whose="$scratch"/check-whose
mkdir -p "$whose"
cat > "$whose/eleven.kest" <<'KEST'
module eleven

fn main() -> i32 {
    return 11
}
KEST
cat > "$whose/twentytwo.kest" <<'KEST'
module twentytwo

fn main() -> i32 {
    return 22
}
KEST
"$kest" run "$whose/eleven.kest" "$whose/twentytwo.kest" >/dev/null 2>&1 </dev/null
first_ran=$?
"$kest" run "$whose/twentytwo.kest" "$whose/eleven.kest" >/dev/null 2>&1 </dev/null
other_ran=$?
if [ "$first_ran" -ne 11 ] || [ "$other_ran" -ne 22 ]; then
    complain "run: the first file named is the one whose \`main\` runs, and \
these answered $first_ran and $other_ran"
fi

# And the three that read each file on its own. `help` says they follow no
# imports, so a file naming a module nothing can read is a file they are still
# able to answer about -- and nothing had ever handed them one.
on_its_own_at="$scratch"/check-alone.kest
cat > "$on_its_own_at" <<'KEST'
import no.such.thing

fn main() -> i32 {
    return 0
}
KEST
for on_its_own in fmt parse lex; do
    said_alone=$("$kest" "$on_its_own" "$on_its_own_at" 2>&1 </dev/null)
    answered=$?
    case "$answered$said_alone" in
    0*"no"*) ;;
    *)
        complain "$on_its_own: a file that imports what cannot be read is one \
this reads on its own, and it answered $answered"
        printf '%s\n' "$said_alone" | sed 's/^/    /' | head -3
        ;;
    esac
done

# And a program with something to warn about, which is a thing said and a run
# that goes on. A warning is not a refusal: what the run answers is what the
# program answered, and the help says so. Three at once, because a program with
# one of each is what says they do not stand in each other's way.
warned="$scratch"/check-warned.kest
cat > "$warned" <<'KEST'
module warned

extern fn Host.now() -> i32 no.alloc

const N: i32 = 1

struct P {
    x: i32
}

fn main() -> i32 {
    return 7
}
KEST

warned_said=$("$kest" run "$warned" 2>&1 </dev/null)
gave=$?
for code in K0506 K0508 K0509; do
    case "$warned_said" in
    *"$code"*) ;;
    *)
        complain "run: a program with one of each warning did not say $code"
        printf '%s
' "$warned_said" | sed 's/^/    /' | head -4
        ;;
    esac
done
if [ "$gave" -ne 7 ]; then
    complain "run: a warning made the run answer $gave rather than the 7 the \
program did"
fi

# And an answer a status cannot carry, which is a message rather than a number
# cut down to what fits: 300 as an exit status is 44, and 44 is a lie about
# what the program said.
too_much="$scratch"/check-too-much.kest
cat > "$too_much" <<'KEST'
module tooMuch

fn main() -> i32 {
    return 300
}
KEST

out=$("$kest" run "$too_much" 2>&1 </dev/null)
gave=$?
case "$out" in
*K0618*) ;;
*)
    complain "run: an answer a status cannot carry was not a message"
    printf '%s\n' "$out" | sed 's/^/    /' | head -3
    ;;
esac
if [ "$gave" -eq 44 ] || [ "$gave" -eq 0 ]; then
    complain "run: an answer a status cannot carry was cut down to fit"
    printf '    the run answered %s\n' "$gave"
fi

# A diagnostic said two ways. One is read by a person and the other by a tool,
# and what is in one and not the other is a thing only half of them can see: a
# fix shown in the words and left out of the JSON is a fix nothing
# machine-readable knows about, and a place named in the JSON and not in the
# words is a line nobody is shown.
#
# Every command that says one is asked, because a diagnostic is the same thing
# whichever command it came out of and the two forms are written by different
# hands at different times.
two_ways() {
    what=$1
    shift
    both=$( { "$kest" "$@" 2>&1 </dev/null;
              echo "----";
              "$kest" "$@" --json 2>&1 </dev/null; } |
            python3 -c '
import json
import re
import sys

words, _, machine = sys.stdin.read().partition("\n----\n")

# What the words say: a diagnostic begins at a line with a code in it, and
# everything under it belongs to it until the next one. A place is a line
# with an arrow, and what is said about a place is what follows the carets
# under it. A diagnostic with nowhere to point says its fix on a line of
# its own, indented and under nothing.
said = []
for line in words.splitlines():
    head = re.match(r"error\[(K\d{4})\]: (.*)", line)
    if head:
        said.append({"code": head.group(1), "message": head.group(2),
                     "places": [], "labels": []})
        continue
    if not said:
        continue
    where = re.match(r"\s*--> (.*):(\d+):(\d+)$", line)
    if where:
        said[-1]["places"].append((where.group(1), int(where.group(2)),
                                   int(where.group(3))))
        continue
    under = re.match(r"\s*\|\s*\^+ (.*)$", line)
    if under:
        said[-1]["labels"].append(under.group(1))
        continue
    alone = re.match(r"\s+(\S.*)$", line)
    if alone and not said[-1]["places"] and not said[-1]["labels"]:
        said[-1]["labels"].append(alone.group(1))

try:
    written = json.loads(machine or "{}").get("diagnostics", [])
except ValueError:
    # A form that is not JSON is a thing the check below says plainly; what
    # this would say is a stack trace, which says it in a language nobody
    # reading this speaks.
    print("what was said as JSON is not JSON")
    raise SystemExit(0)
if len(said) != len(written):
    print("%u in the words and %u in the JSON" % (len(said), len(written)))
    raise SystemExit(0)

for one, two in zip(said, written):
    if one["code"] != two.get("code"):
        print("%s in the words and %s in the JSON"
              % (one["code"], two.get("code")))
        continue
    if one["message"] != two.get("message"):
        print("%s: %r in the words and %r in the JSON"
              % (one["code"], one["message"], two.get("message")))
    first = one["places"][0] if one["places"] else None
    told = (two.get("file"), two.get("line"), two.get("column"))
    if first != (None if told == (None, None, None) else told):
        print("%s: %s in the words and %s in the JSON"
              % (one["code"], first, told))
    # What is under the first caret is the fix and what is under the rest
    # is a note apiece, so the labels are the fix and the notes in order.
    notes = [note.get("message") for note in two.get("notes", [])]
    wanted = list(notes)
    if two.get("suggestion") is not None:
        wanted = [two["suggestion"]] + wanted
    if one["labels"] != wanted:
        print("%s: %s under the carets and %s in the JSON"
              % (one["code"], one["labels"], wanted))
    places = one["places"][1:]
    pointed = [(note.get("file"), note.get("line"), note.get("column"))
               for note in two.get("notes", [])]
    if places != pointed:
        print("%s: %s said after the first and %s in the JSON"
              % (one["code"], places, pointed))
    ')
    if [ -n "$both" ]; then
        complain "$what: a diagnostic says one thing in words and another in JSON"
        printf '%s\n' "$both" | sed 's/^/    /' | head -4
    fi
}

# The file it happens on is written here, because no file in the tree is wrong
# and this needs one that is wrong in every way at once: a name that is nearly
# another, a function declared twice, and a body that says nothing about it.
telling="$scratch"/check-told.kest
cat > "$telling" <<'KEST'
module told

fn counted(a: i32) -> i32 {
    return a
}

fn counted(a: i32) -> i32 {
    return a + 1
}

fn main() -> i32 {
    return countd(1)
}
KEST

# And one that compiles and then goes wrong, which is where the other three
# commands say anything at all: what a program did while running is said the
# same two ways as what it was refused for before it ran.
broke="$scratch"/check-broke.kest
cat > "$broke" <<'KEST'
module broke

fn onEvent(n: i32) -> i32 {
    let xs = [1]
    return xs[n]
}

fn main() -> i32 {
    let xs = [1, 2, 3]
    return xs[5]
}
KEST

# And what `tick` says beside the diagnostics, which is what a frame costs: how
# many times the boundary was crossed, what came back, and what the heap did.
# `check` and `emit` are held to saying the same in both forms and this was
# not, so a number a tool reads could have been a different number from the one
# a reader is shown.
ticking="$scratch"/check-crossed.kest
cat > "$ticking" <<'KEST'
module crossed

fn onEvents(events: [i32]) -> i32 {
    let total = 0
    for e in events {
        total += e
    }
    return total
}

fn onEvent(n: i32) -> i32 {
    let said: [i32] = array()
    push(said, n)
    return len(said)
}

fn main() -> i32 {
    return 0
}
KEST

ticked=$( { "$kest" tick "$ticking" 3 2>&1 </dev/null;
            echo "----";
            "$kest" tick "$ticking" 3 --json 2>&1 </dev/null; } |
          python3 -c '
import json
import re
import sys

words, _, machine = sys.stdin.read().partition("\n----\n")

said = {}
for line in words.splitlines():
    many = re.match(r"onEvents\s+(\d+) crossings?"
                    r"(?:\s+returned (-?\d+))?$", line)
    if many:
        said["onEvents"] = {"crossings": int(many.group(1)),
                            "gave": None if many.group(2) is None
                                    else int(many.group(2))}
        continue
    one = re.match(r"onEvent\s+(\d+) crossings?"
                   r"(?:\s+returned (-?\d+))?, peak (\d+) bytes$", line)
    if one:
        said["onEvent"] = {"crossings": int(one.group(1)),
                           "gave": None if one.group(2) is None
                                   else int(one.group(2)),
                           "peak": int(one.group(3))}
        continue
    over = re.match(r"events\s+(\d+) lent:\s*(.*)$", line)
    if over:
        said["events"] = {"count": int(over.group(1)),
                          "lent": [int(one) for one
                                   in over.group(2).split(",")]}
        continue
    counted = re.match(r"events\s+(\d+), counted up from nought$", line)
    if counted:
        said["events"] = {"count": int(counted.group(1)), "lent": None}
        continue
    heap = re.match(r"heap\s+(\d+) bytes, (.*)$", line)
    if heap:
        said["heap"] = int(heap.group(1))
        thrown = re.match(r"thrown away (\d+) times?$", heap.group(2))
        said["thrown"] = 0 if thrown is None else int(thrown.group(1))
        continue
    made = re.match(r"machine\s+(\d+) bytes, (\d+) slots and "
                    r"(\d+) frames?$", line)
    if made:
        said["machine"] = {"bytes": int(made.group(1)),
                           "slots": int(made.group(2)),
                           "frames": int(made.group(3))}
        continue
    spent = re.match(r"cost\s+(\d+) bytes to compile$", line)
    if spent:
        said["cost"] = int(spent.group(1))

try:
    written = json.loads(machine.splitlines()[-1] if machine.strip()
                         else "{}")
except ValueError:
    print("what was said as JSON is not JSON")
    raise SystemExit(0)
for what in ("onEvents", "onEvent", "events", "cost", "machine", "heap",
             "thrown"):
    if (what in said) != (what in written):
        print("%s: %s in the words and %s in the JSON"
              % (what, what in said, what in written))
        continue
    if what in said and said[what] != written[what]:
        print("%s: %s in the words and %s in the JSON"
              % (what, said[what], written[what]))
if not said:
    print("a tick said nothing about what it cost")
    raise SystemExit(0)

# And what the numbers mean, which is the half no comparison of two forms
# can see: both of them saying the same wrong thing agree.
if said["onEvent"]["crossings"] != int(sys.argv[1]):
    print("a tick of %s events crossed %d times"
          % (sys.argv[1], said["onEvent"]["crossings"]))
if said["onEvents"]["crossings"] != 1:
    print("a batch of events crossed %d times"
          % said["onEvents"]["crossings"])
# The most it held is at least what it was holding at the end, whether the
# heap was thrown away between events or never at all.
if said["onEvent"]["peak"] < said["heap"]:
    print("the most the heap held was %d and it ended holding %d"
          % (said["onEvent"]["peak"], said["heap"]))
# And what it ran over is as many as it crossed, whichever way they came.
if said["events"]["count"] != said["onEvent"]["crossings"]:
    print("it ran over %d events and crossed %d times"
          % (said["events"]["count"], said["onEvent"]["crossings"]))
# And what the machine cost, which is a number a host pays once against a
# number it pays every frame. The command line asks the program what it
# needs and hands that over, so a machine here is smaller than one nobody
# asked about.
if said["machine"]["slots"] >= 65536 or said["machine"]["frames"] >= 1024:
    print("a machine the program was asked about took %d slots and %d "
          "frames" % (said["machine"]["slots"], said["machine"]["frames"]))
    ' 3)
if [ -n "$ticked" ]; then
    complain "tick: what a frame cost is one thing in words and another in JSON"
    printf '%s\n' "$ticked" | sed 's/^/    /' | head -4
fi

# And the two numbers apart from each other. What a machine is made of is paid
# once and does not move with the work; what the frames were handed is paid by
# the frames and moves with every one of them. A run of three events and a run
# of nine say so together: the same machine, more taken. A machine that answers
# with the program's heap says the first number twice and neither of them is
# what a host would put in its budget.
#
# Read as what was taken rather than as what is held: what is held settles,
# because a program that makes a name a frame and lets it go holds what the
# world holds however many frames it is driven. That is what makes the held
# number the wrong one to ask this question with.
of_three=$("$kest" tick "$ticking" 3 --json 2>&1 </dev/null |
           sed -n 's/.*"machine":{"bytes":\([0-9]*\).*"taken":\([0-9]*\).*/\1 \2/p')
of_nine=$("$kest" tick "$ticking" 9 --json 2>&1 </dev/null |
          sed -n 's/.*"machine":{"bytes":\([0-9]*\).*"taken":\([0-9]*\).*/\1 \2/p')
if [ -z "$of_three" ] || [ -z "$of_nine" ] ||
   [ "${of_three%% *}" != "${of_nine%% *}" ] ||
   [ "${of_three##* }" = "${of_nine##* }" ]; then
    complain "tick: machine and heap are $of_three over three events and $of_nine over nine"
fi

# The two streams under `--json`, which is the form that tells them apart. The
# object is the answer and what the program wrote is beside it: a tool reads
# one and a person reads the other, and a refusal goes in the object rather
# than into the middle of what the program was saying. In words they are one
# stream on purpose -- there the measurement is the answer, and what a program
# prints goes where it cannot be mistaken for a number.
cat > "$scratch"/talking.kest <<'KEST'
module talking

import std.io

fn onEvent(n: i32) -> i32 {
    io.print("event")
    return n
}

fn main() -> i32 {
    return 0
}
KEST
sed 's|    return n|    let some: [i32; 2] = [1, 2]\
    return some[n + 5]|' "$scratch"/talking.kest |
    sed 's|^module talking$|module falling|' > "$scratch"/falling.kest
apart=$( { "$kest" tick --json "$scratch"/talking.kest 2 2>"$scratch"/talking.err
           echo "----"
           cat "$scratch"/talking.err
           echo "----"
           "$kest" tick --json "$scratch"/falling.kest 2 2>"$scratch"/falling.err
           echo "----"
           cat "$scratch"/falling.err; } | python3 -c '
import json
import sys

# Padded rather than unpacked, because a stream holding what another one
# is for is exactly what this is looking for and a run of the wrong shape
# is that: read as four, whatever came.
parts = [part.strip() for part in sys.stdin.read().split("\n----\n")]
worked, quiet, fell, said = (parts + ["", "", "", ""])[:4]


def object_of(text):
    try:
        return json.loads(text)
    except ValueError:
        return None


# One sentence for all of it, because every way this can be wrong is the
# same way: something is in the stream the other one is for.
ran = object_of(worked)
stopped = object_of(fell)
if (ran is None or stopped is None or ran["diagnostics"]
        or not stopped["diagnostics"] or quiet != "event\nevent"
        or said != "event"):
    print("tick: a tick answered %r and %r, and the program wrote %r "
          "and %r" % (worked[:40], fell[:40], quiet, said))
    ')
if [ -n "$apart" ]; then
    complain "$apart"
fi

# And the same two streams under `call`, where the answer is a value rather than
# a measurement -- so the value goes where a shell reads it in both forms, and
# everything else goes beside it. A function that prints while it works out what
# to answer is the one that says both, and this tree had none: what a shell
# reading `kest call` gets has to be the value and nothing else, in words as
# well as in an object.
cat > "$scratch"/answering.kest <<'KEST'
module answering

import std.io

fn twice(n: i32) -> i32 {
    io.print("working it out")
    return n * 2
}

fn main() -> i32 {
    return twice(1)
}
KEST
beside=$( { "$kest" call "$scratch"/answering.kest twice 21 \
                2>"$scratch"/answering.err
            echo "----"
            cat "$scratch"/answering.err
            echo "----"
            "$kest" call --json "$scratch"/answering.kest twice 21 \
                2>"$scratch"/answering-json.err
            echo "----"
            cat "$scratch"/answering-json.err; } | python3 -c '
import json
import sys

parts = [part.strip() for part in sys.stdin.read().split("\n----\n")]
plainly, wrote, asked, wrote_again = (parts + ["", "", "", ""])[:4]
try:
    object_said = json.loads(asked)
except ValueError:
    object_said = None
# One sentence again: every way this is wrong is one stream holding what
# the other one is for.
if (plainly != "42" or object_said is None
        or object_said.get("result") != "42"
        or wrote != "working it out" or wrote_again != "working it out"):
    print("call: a call answered %r and %r, and the program wrote %r and %r"
          % (plainly[:40], asked[:40], wrote, wrote_again))
    ')
if [ -n "$beside" ]; then
    complain "$beside"
fi

# And what a run answered, which is the one thing a `run` says that a tool could
# not read: the words are what the program wrote and the answer is the exit
# status, which is eight bits and is the same nought for a program that answered
# nought and one that answers nothing at all. The object says which. Held
# against the status, because two readings of one answer are what keeps either
# of them honest.
cat > "$scratch"/answering-run.kest <<'KEST'
module answers

import std.io

fn main() -> i32 {
    io.print("and wrote as well")
    return 7
}
KEST
sed 's|^fn main() -> i32 {|fn main() {|; s|^    return 7||' "$scratch"/answering-run.kest |
    sed 's|^module answers$|module quietly|' > "$scratch"/quiet-run.kest
replied=$( { "$kest" run --json "$scratch"/answering-run.kest 2>/dev/null
             echo "$?"
             echo "----"
             "$kest" run --json "$scratch"/quiet-run.kest 2>/dev/null
             echo "$?"
             echo "----"
             "$kest" check --json "$scratch"/answering-run.kest 2>/dev/null
             echo "----"
             "$kest" check --json "$scratch"/quiet-run.kest 2>/dev/null; } |
           python3 -c '
import json
import sys

parts = [part.strip() for part in sys.stdin.read().split("\n----\n")]
answering, quiet, declared, declared_quiet = (parts + [""] * 4)[:4]


def object_and_status(said):
    lines = said.splitlines()
    try:
        return json.loads("\n".join(lines[:-1])), lines[-1]
    except (ValueError, IndexError):
        return None, None


def gives_back(said):
    try:
        functions = json.loads(said)["functions"]
    except (ValueError, KeyError):
        return None
    for one in functions:
        if one["name"].split(".")[-1] == "main":
            return one["gives"] != "nothing"
    return None


# Three readings of one fact and one sentence about all of them: what the
# checker says `main` gives back, what a run answered, and what it exited
# with. The checker knew before there was a machine, the run found out
# after the call, and a status says the same nought for a program that
# answered nought and one that answers nothing at all.
gave, status = object_and_status(answering)
nothing, quiet_status = object_and_status(quiet)
if (gave is None or nothing is None or gave.get("answered") != 7
        or status != "7" or "answered" not in nothing
        or nothing["answered"] is not None or quiet_status != "0"
        or gives_back(declared) is not True
        or gives_back(declared_quiet) is not False):
    print("run: a run answered %r and exited %r where the checker said "
          "%r, and one that gives nothing answered %r and exited %r "
          "where the checker said %r"
          % (None if gave is None else gave.get("answered"), status,
             gives_back(declared),
             None if nothing is None else nothing.get("answered"),
             quiet_status, gives_back(declared_quiet)))
    ')
if [ -n "$replied" ]; then
    complain "$replied"
fi

# And the same for a file that is not in the one form yet, which is the half no
# file in this tree can show: every one of them is already formatted, so the
# text an object carries and the file it was made from are the same bytes and
# a formatter that answered with what it was given would look right. Written
# badly on purpose here, the way `check-fmt.sh` writes one.
cat > "$scratch"/untidy.kest <<'KEST'
module untidy



fn   twice( n:i32 )->i32{
        return n*2
}
KEST
"$kest" fmt "$scratch"/untidy.kest > "$scratch"/tidy.kest 2>/dev/null \
    </dev/null
made=$( { "$kest" fmt "$scratch"/untidy.kest 2>/dev/null </dev/null
          echo "----"
          "$kest" fmt --json "$scratch"/untidy.kest 2>/dev/null </dev/null
          echo "----"
          "$kest" fmt --json "$scratch"/tidy.kest 2>/dev/null </dev/null; } |
        python3 -c '
import json
import sys

parts = sys.stdin.read().split("\n----\n")
printed, written, already = (parts + ["", "", ""])[:3]
printed = printed + "\n"


def object_of(text):
    try:
        return json.loads(text)
    except ValueError:
        return None


said = object_of(written)
formed = object_of(already)
was = open(sys.argv[1]).read()
# And the edit put back where it was taken from: what the object says to
# replace, replaced in the file it was read from, is the file the object
# carries. A tool that formats on save applies that and nothing else, so
# the two have to be one answer at two grains. A file already in the one
# form has no edit at all.
edit = None if said is None else said.get("edit")
rebuilt = was if edit is None else (was[:edit["offset"]] + edit["text"]
                                    + was[edit["offset"] + edit["length"]:])
if (said is None or formed is None or said.get("text") != printed
        or printed == was or said.get("formed") or rebuilt != printed
        or formed.get("edit") is not None or not formed.get("formed")):
    print("fmt: a file written badly printed %d bytes, the object carries "
          "%s, its edit puts back %d, and a formed one says %r and %r"
          % (len(printed),
             "nothing" if said is None or said.get("text") is None else
             str(len(said["text"])) + " bytes", len(rebuilt),
             None if formed is None else formed.get("formed"),
             None if formed is None else formed.get("edit")))
    ' "$scratch"/untidy.kest)
if [ -n "$made" ]; then
    complain "$made"
fi

# And the same over a tick that was told which events to run, because what was
# lent is the half a counted run never says.
lent=$("$kest" tick "$ticking" 4,5,6 2>&1 </dev/null | sed -n 's/^events *//p')
lent_json=$("$kest" tick "$ticking" 4,5,6 --json 2>&1 </dev/null |
            tail -1 |
            python3 -c 'import json, sys; print(json.load(sys.stdin)["events"])')
case "$lent:$lent_json" in
"3 lent: 4, 5, 6:{'count': 3, 'lent': [4, 5, 6]}") ;;
*)
    complain "tick: what it was lent is one thing in words and another in JSON"
    printf '    words %s\n    json  %s\n' "$lent" "$lent_json"
    ;;
esac

two_ways "check" check "$telling"

# Which of the two streams each half goes to. What is wrong with a program goes
# where a shell keeps errors and what a program holds goes where a shell keeps
# answers, so `kest check x.kest > held` writes the answer and shows the errors
# -- and in JSON everything is on one stream, because a tool reads one thing and
# an object split over two is neither.
alone=$("$kest" check "$telling" 2>/dev/null </dev/null)
if [ -n "$alone" ]; then
    complain "check: what is wrong with a program was written where its answer goes"
    printf '%s\n' "$alone" | sed 's/^/    /' | head -3
fi
aside=$("$kest" check "$telling" 2>&1 >/dev/null </dev/null)
case "$aside" in
*K0304*) ;;
*)
    complain "check: what is wrong with a program was not written where errors go"
    printf '%s\n' "$aside" | sed 's/^/    /' | head -3
    ;;
esac
aside=$("$kest" check "$telling" --json 2>&1 >/dev/null </dev/null)
if [ -n "$aside" ]; then
    complain "check: a tool was given something on the stream it does not read"
    printf '%s\n' "$aside" | sed 's/^/    /' | head -3
fi
streams="$scratch"/check-streams.kest
cat > "$streams" <<'KEST'
module streams

fn one() -> i32 {
    return 1
}
KEST
alone=$("$kest" check "$streams" 2>/dev/null </dev/null)
case "$alone" in
*"fn streams.one() -> i32"*) ;;
*)
    complain "check: what a program holds was not written where an answer goes"
    printf '%s\n' "$alone" | sed 's/^/    /' | head -3
    ;;
esac


# What each form says about a program that did not check. The words say what is
# wrong and nothing else: a listing of what a half-worked-out program holds is
# a reader being shown a program that does not exist. The JSON says both,
# because a tool reading a file somebody is still writing wants what has been
# worked out so far -- an editor greys out what it cannot see yet rather than
# forgetting it.
unfinished=$("$kest" check "$telling" 2>&1 </dev/null)
case "$unfinished" in
*"fn told."*)
    complain "check: a program that did not check was written out anyway"
    printf '%s\n' "$unfinished" | sed 's/^/    /' | head -3
    ;;
esac
held_anyway=$("$kest" check "$telling" --json 2>&1 </dev/null | python3 -c '
import json
import sys

said = json.load(sys.stdin)
if said.get("errors", 0) < 1:
    print("a program that did not check said nothing was wrong")
if not said.get("functions"):
    print("a program that did not check said it holds nothing")
    ')
if [ -n "$held_anyway" ]; then
    complain "check: what a tool is given about a program that did not check"
    printf '%s\n' "$held_anyway" | sed 's/^/    /' | head -3
fi

two_ways "run" run "$broke"
two_ways "tick" tick "$broke" 3
two_ways "call" call "$broke" nope

# What a diagnostic carries, asked of one that carries all of it. The two forms
# are held to each other elsewhere in this file, and two forms that agree are
# two forms that lost the same thing: a suggestion that stopped being printed
# and stopped being written is the same diagnostic in both. So this asks for
# the four the reference says there are -- the code, the place, the fix, and the
# notes around it, each with a place of its own -- of a program written to have
# every one of them.
mkdir "$scratch"/carried
cat > "$scratch"/carried/carried.kest <<'KEST'
fn second(n: i32) -> i32 {
    let trail = [n, n, n]
    return len(trail) + n
}

fn stepFrame(n: i32) -> i32 no.alloc {
    return second(n)
}

fn main() -> i32 {
    return stepFrame(1)
}
KEST
carrying="$scratch"/carried/carried.kest
carried_said=$("$kest" check "$carrying" 2>&1 </dev/null)
for want in "error[K0401]" "carried.kest:2:17" \
            "a run that can grow is one on the heap" \
            "\`stepFrame\` promises it here" "which calls \`second\`"; do
    case "$carried_said" in
    *"$want"*) ;;
    *)
        complain "check: a diagnostic with everything in it did not say \
\`$want\`"
        printf '%s\n' "$carried_said" | sed 's/^/    /' | head -8
        ;;
    esac
done
# The two shapes of a crossing, over the same events. The batch is the default
# because one crossing per event is the widest figure in an event workload, and
# what makes it a default rather than a second
# feature is that it answers what one at a time answers. `kest tick` drives both
# and prints what each gave; nothing compared them.
both_ways=$("$kest" tick examples/events.kest 7 --json 2>/dev/null </dev/null)
in_one=$(printf '%s' "$both_ways" |
         sed -n 's/.*"onEvents":{"crossings":\([0-9]*\),"gave":\([0-9]*\)}.*/\1 \2/p')
one_at_a_time=$(printf '%s' "$both_ways" |
                sed -n 's/.*"onEvent":{"crossings":\([0-9]*\),"gave":\([0-9]*\).*/\1 \2/p')
if [ -z "$in_one" ] || [ -z "$one_at_a_time" ]; then
    complain "tick: what the two shapes gave is not a number either of them \
wrote"
    printf '%s\n' "$both_ways" | sed 's/^/    /' | head -2
elif [ "${in_one#* }" != "${one_at_a_time#* }" ]; then
    complain "tick: a batch gave ${in_one#* } and one at a time gave \
${one_at_a_time#* } for the same events"
elif [ "${in_one%% *}" -ne 1 ] || [ "${one_at_a_time%% *}" -ne 7 ]; then
    complain "tick: seven events crossed ${in_one%% *} time(s) in one batch \
and ${one_at_a_time%% *} one at a time"
fi

# A slot holds one value, which is the rule this holds. The type says a `Vec3`
# is three slots; the compiler lays a parameter out with `type_slots`, which is
# a different reader of the same thing, and a function taking a `Vec3` and an
# `f32` takes one more than the
# `Vec3` does. Packed -- a slot holding whatever fitted -- it would take one
# fewer, and the answers would be wrong rather than the count being small.
mkdir "$scratch"/oneslot
cat > "$scratch"/oneslot/vec.kest <<'KEST'
struct Vec3 {
    x: f32
    y: f32
    z: f32
}

fn scaled(v: Vec3, by: f32) -> Vec3 no.alloc {
    return Vec3(v.x * by, v.y * by, v.z * by)
}

fn main() -> i32 {
    let v = Vec3(1.0, 2.0, 3.0)
    let s = scaled(v, 2.0)
    return i32(s.x) - 2
}
KEST
of_a_vec=$("$kest" check "$scratch"/oneslot/vec.kest --json 2>/dev/null </dev/null |
           sed -n 's/.*"name":"Vec3".*"kind":"struct","slots":\([0-9]*\).*/\1/p')
laid_out=$("$kest" emit "$scratch"/oneslot/vec.kest 2>/dev/null </dev/null |
           sed -n 's/^fn scaled#Vec3,f32  \([0-9]*\) parameter slots.*/\1/p')
if [ -z "$of_a_vec" ] || [ -z "$laid_out" ]; then
    complain "emit: what a \`Vec3\` takes is not a number either the types or \
the compiler said"
elif [ "$laid_out" -ne "$((of_a_vec + 1))" ]; then
    complain "emit: a \`Vec3\` is $of_a_vec slots and a function taking one \
and an \`f32\` lays out $laid_out"
fi

# A type name inside a run of a written length, which is the one shape that
# carries one and was not walked: `[T; 3]` says what `T` is as plainly as `[T]`
# does, and a generic over one used to be a function nothing could call. Asked
# for here as well as in `examples/boxes.kest`, because what it answered before
# was a refusal rather than a wrong answer, and a refusal is a thing to ask
# about by name.
mkdir "$scratch"/written
cat > "$scratch"/written/run.kest <<'KEST'
struct Box<T> {
    it: T
}

fn middleOf<T>(run: [T; 3]) -> T no.alloc {
    return run[1]
}

fn countIn<T>(s: store<T>) -> i32 no.alloc {
    return len(s)
}

fn stillThere<T>(s: store<T>, r: ref<T>) -> bool no.alloc {
    if let one = get(s, r) {
        return true
    }
    return false
}

fn isThere<T>(o: T?) -> bool no.alloc {
    if let one = o {
        return true
    }
    return false
}

fn howManyBoxes<T>(boxed: [Box<T>]) -> i32 no.alloc {
    return len(boxed)
}

fn main() -> i32 {
    let numbers: [i32; 3] = [4, 5, 6]
    let words: [text; 3] = ["a", "bb", "ccc"]
    if middleOf(numbers) != 5 {
        return 1
    }
    if middleOf(words) != "bb" {
        return 2
    }
    let held: store<Box<i32>> = store()
    let at = add(held, Box(1))
    if countIn(held) != 1 {
        return 3
    }
    if !stillThere(held, at) {
        return 4
    }
    let maybe: text? = "here"
    if !isThere(maybe) {
        return 5
    }
    if howManyBoxes([Box(1), Box(2)]) != 2 {
        return 6
    }
    return 0
}
KEST
"$kest" run "$scratch"/written/run.kest >/dev/null 2>"$scratch"/written/why </dev/null
ran_written=$?
if [ "$ran_written" -ne 0 ]; then
    complain "run: a name written in one shape and nowhere else is one a call \
cannot work out, and the run answered $ran_written"
    sed 's/^/    /' "$scratch"/written/why | head -4
fi

# What a hole holds and what it does not. Seven kinds write themselves and six
# do not, and which is which was in `kest_type_has_text` and in no document
# until now: a reader met the rule one refusal at a time. Both halves are asked
# for here, because a kind that quietly gained text would be as wrong as one
# that lost it.
mkdir "$scratch"/holes
cat > "$scratch"/holes/writes.kest <<'KEST'
flags S: u8 {
    A
}

enum E {
    One(i32)
}

struct P {
    x: i32
}

fn main() -> i32 {
    let n: i32 = 1
    let f: f32 = 1.0
    let b: bool = true
    let t: text = "a"
    let s = S.A
    let e = E.One(1)
    let o: i32? = 1
    let p = P(1)
    let r: [i32; 2] = [1, 2]
    return len("{n} {f} {b} {t} {s} {e} {o} {p} {r}")
}
KEST
if ! "$kest" check "$scratch"/holes/writes.kest >/dev/null 2>&1 </dev/null; then
    complain "check: the nine kinds that write themselves did not all fit in \
a hole"
    "$kest" check "$scratch"/holes/writes.kest 2>&1 </dev/null |
        sed 's/^/    /' | head -4
fi
for without in "P:struct P {\n    xs: [i32]\n}\n\nfn main() -> i32 {\n    let it = P(array())\n    return len(\"{it}\")\n}" \
               "[i32]:fn main() -> i32 {\n    let it = [1]\n    return len(\"{it}\")\n}" \
               "[P; 1]:struct P {\n    xs: [i32]\n}\n\nfn main() -> i32 {\n    let it: [P; 1] = [P(array())]\n    return len(\"{it}\")\n}" \
               "store<P>:struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let it: store<P> = store()\n    return len(\"{it}\")\n}" \
               "ref<P>:struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let st: store<P> = store()\n    let it = add(st, P(1))\n    return len(\"{it}\")\n}" \
               "fn(i32) -> i32:fn twice(n: i32) -> i32 {\n    return n + n\n}\n\nfn main() -> i32 {\n    let it: fn(i32) -> i32 = twice\n    return len(\"{it}\")\n}"; do
    named=${without%%:*}
    printf '%b\n' "${without#*:}" > "$scratch"/holes/one.kest
    said_none=$("$kest" check "$scratch"/holes/one.kest 2>&1 </dev/null)
    case "$said_none" in
    *"K0324"*"there is no text for \`$named\`"*) ;;
    *)
        complain "check: a hole holding a \`$named\` said \
\`$(printf '%s' "$said_none" | head -1)\`"
        ;;
    esac
done

# A caret under a span that runs onto the next line. It used to be drawn to
# where the span ended, which is forty characters of `^` under a line fourteen
# long: what is on the next line is on the next line, and a caret there points
# at nothing.
mkdir "$scratch"/wide
cat > "$scratch"/wide/wide.kest <<'KEST'
fn main() -> i32 {
    return [1,
            2,
            3]
}
KEST
drawn=$("$kest" check "$scratch"/wide/wide.kest 2>&1 </dev/null)
under=$(printf '%s\n' "$drawn" | sed -n 's/^ *| *\(\^\^*\)$/\1/p' | head -1)
if [ "${#under}" -ne 3 ]; then
    complain "check: a span over more than one line drew ${#under} caret(s) \
under a line with three characters left on it"
    printf '%s\n' "$drawn" | sed 's/^/    /' | head -5
fi

# Three places rather than one: what it is about, and the two notes. A note
# without a place of its own is prose about a line nobody can find.
pointed_at=$(printf '%s\n' "$carried_said" | grep -c -- '-->')
if [ "$pointed_at" -ne 3 ]; then
    complain "check: a diagnostic about three places pointed at $pointed_at"
    printf '%s\n' "$carried_said" | sed 's/^/    /' | head -8
fi

# And the same four in the other form, where they are named rather than laid
# out: a tool reads these by name and a name that is not written is a field a
# reader of the JSON has to guess at.
wrote=$("$kest" check --json "$carrying" 2>&1 </dev/null)
for want in '"code":"K0401"' '"line":2' '"column":17' '"offset":' '"length":9' \
            '"suggestion":' '"notes":' '"message":'; do
    case "$wrote" in
    *"$want"*) ;;
    *)
        complain "check --json: a diagnostic with everything in it wrote no \
$want"
        printf '%s\n' "$wrote" | sed 's/^/    /' | head -4
        ;;
    esac
done

# Where a message points in a body that has a comparison a jump reads. The
# compiler writes the comparison, sees the jump after it and takes the
# comparison back, and has to take back the origin written beside it with the
# byte: otherwise every instruction after a fused jump carries the origin of
# the one after it, and a failure while running points at the next line. Every
# fused pair is tried, because there is one of these for each comparison and
# they are taken back by the same two rounds.
mkdir "$scratch"/fused
for fusing in "==|5" "!=|10" "<|1" "<=|1" ">|10" ">=|10"; do
    comparison=${fusing%|*}
    given=${fusing#*|}
    cat > "$scratch"/fused/jump.kest <<KEST
module jump

fn run(a: i32, b: i32) -> i32 {
    if a $comparison 5 {
        let c = a + 1
        let d = c + 1
        return d / b
    }
    return 0
}

fn main() -> i32 {
    return run($given, 0)
}
KEST
    dividing=$(grep -n "return d / b" "$scratch"/fused/jump.kest | cut -d: -f1)
    said=$("$kest" run "$scratch"/fused/jump.kest 2>&1 </dev/null)
    pointed=$(printf '%s\n' "$said" | sed -n 's|.*--> .*/jump.kest:\([0-9][0-9]*\):.*|\1|p' | head -1)
    if [ "$pointed" != "$dividing" ]; then
        complain "check: a divide on line $dividing after \`a $comparison 5\` \
is reported on line ${pointed:-nowhere}"
        printf '%s\n' "$said" | sed 's/^/    /' | head -5
    fi
done

# And what those notes point at. A note that names something is a note about
# where that something is: `\`stepFrame\` promises it here` under a line that is
# not the declaration is worse than no note, and reads exactly like a right
# one. What each note says it is about is in the message, in backticks, and
# where it says it is is a line of a file this check wrote -- so the two are put
# together and the file is read.
# And which of them a program may promise `no.alloc` for. That is not a fact
# about the names: it is what crossing back costs, so the ones that hand over
# text or an array make it on the machine's heap and the ones that answer a
# number do not. A program says `no.alloc` on an `extern` and the machine holds
# the host to it -- this host included, which is the one place where what
# somebody typed at a shell is checked against what the compiler's own C does.
mkdir "$scratch"/promises
# What each of them is called with is the call and nothing else. It used to be
# `let n = Engine.decide(1)`, which is a local nothing reads -- the thing K0512
# says something about -- so a check about promises was writing a program with a
# second thing wrong with it.
for promising in "Io.read() -> text|Io.read()|takes" \
                 "Engine.name() -> text|Engine.name()|takes" \
                 "Host.samples() -> [f32]|Host.samples()|takes" \
                 "Io.write(value: text)|Io.write(\"\")|keeps" \
                 "Engine.decide(h: i32) -> i32|Engine.decide(1)|keeps" \
                 "Host.sqrt(v: f64) -> f64|Host.sqrt(4.0)|keeps" \
                 "Host.write(value: text)|Host.write(\"\")|keeps" \
                 "Host.clock() -> i64|Host.clock()|keeps" \
                 "Host.sample(i: i32) -> f32|Host.sample(0)|keeps"; do
    declares=${promising%%|*}
    rest=${promising#*|}
    calls=${rest%|*}
    expected=${rest##*|}
    cat > "$scratch"/promises/promised.kest <<KEST
module promised

extern fn $declares no.alloc

fn main() -> i32 {
    $calls
    return 0
}
KEST
    kept=$("$kest" run "$scratch"/promises/promised.kest 2>&1 </dev/null)
    case "$expected:$kept" in
    takes:*K0631*"promises \`no.alloc\` and this host took"*) ;;
    keeps:"") ;;
    takes:*)
        complain "run: \`$declares\` reaches the heap and was let promise \
\`no.alloc\`"
        printf '%s\n' "$kept" | sed 's/^/    /' | head -3
        ;;
    keeps:*)
        complain "run: \`$declares\` keeps \`no.alloc\` and was refused"
        printf '%s\n' "$kept" | sed 's/^/    /' | head -3
        ;;
    esac
done

# What a cut costs, which is nothing when it ends where the text already ends.
# The nought after such a piece is the one that was already there, so there is
# nothing to copy -- the same thing `rest` is, asked with a length. A cut that
# stops sooner needs a nought of its own and pays for the piece.
mkdir "$scratch"/cutting
cat > "$scratch"/cutting/cutting.kest <<'KEST'
fn measured(t: text) -> i32 {
    return len(t)
}

fn whole(t: text) -> i32 {
    return len(slice(t, 0, len(t)))
}

fn tail(t: text) -> i32 {
    return len(slice(t, 2, len(t) - 2))
}

fn middle(t: text) -> i32 {
    return len(slice(t, 1, len(t) - 2))
}

fn past(t: text) -> i32 {
    return len(slice(t, 8, 9))
}

fn back(t: text, from: i32) -> i32 {
    return len(slice(t, from, 2))
}

fn at(t: text, index: i32) -> i32 {
    return i32(t[index])
}

fn stepped(t: text) -> i32 {
    return len(rest(t, 2))
}

fn walked(t: text) -> i32 {
    let seen = 0
    let left = t
    while left != "" {
        seen += 1
        left = rest(left, 1)
    }
    return seen
}

fn looked(t: text) -> i32 {
    if let found = find(t, "j") {
        return found
    }
    return -1
}
KEST
cutting="$scratch"/cutting/cutting.kest
# And what a cut, or a read, says when it is asked for what is not there. The
# length is in the message, which is the one thing either of them measures the
# whole of the text for -- so it is measured there and nowhere else: what
# reaching a place costs is the part walked to it, and a run that is stopping
# can pay for the rest.
for asking in "past abcdefghij|9 bytes from 8 is outside text of 10 bytes" \
              "back abcdefghij -1|2 bytes from -1 is outside text of 10 bytes" \
              "at abcdefghij 10|index 10 is outside text of 10 bytes" \
              "at abcdefghij -1|index -1 is outside text of 10 bytes"; do
    calling=${asking%%|*}
    wanted=${asking#*|}
    # shellcheck disable=SC2086
    refused_cut=$("$kest" call "$cutting" $calling 2>&1 </dev/null)
    case "$refused_cut" in
    *"$wanted"*) ;;
    *)
        complain "call $calling: reaching outside the text said \`$refused_cut\`"
        ;;
    esac
done
cut_heap() {
    "$kest" call --json "$cutting" "$1" abcdefghij 2>/dev/null </dev/null |
        sed -n 's/.*"taken":\([0-9][0-9]*\).*/\1/p'
}
just_measured=$(cut_heap measured)
whole_cut=$(cut_heap whole)
tail_cut=$(cut_heap tail)
middle_cut=$(cut_heap middle)
# And what a cut is, which is the length that was asked for. A piece of text is
# a place and how many bytes of it, so a cut that kept the length it was cut
# from would be a piece of text reading past where it stops and nothing costing
# anything to say so.
cut_says() {
    "$kest" call --json "$cutting" "$1" abcdefghij 2>/dev/null </dev/null |
        sed -n 's/.*"result":"\([0-9-]*\)".*/\1/p'
}
for cut_asking in "measured|10" "whole|10" "tail|8" "middle|8" "stepped|8"; do
    cut_name=${cut_asking%%|*}
    cut_wanted=${cut_asking#*|}
    cut_answered=$(cut_says "$cut_name")
    if [ "$cut_answered" != "$cut_wanted" ]; then
        complain "call: \`$cut_name\` of ten bytes is $cut_answered bytes \
and a cut is as long as it was asked for"
    fi
done

# Every cut costs what measuring costs, which is nothing: a piece of a piece of
# text is a place inside it and how many bytes of it. A cut out of the middle
# used to copy, because text was a pointer that had to end in a nought and a
# piece out of the middle of one does not.
if [ -z "$just_measured" ] || [ -z "$middle_cut" ]; then
    complain "call --json: a cut said nothing about what it cost"
elif [ "$whole_cut" != "$just_measured" ] || [ "$tail_cut" != "$just_measured" ] ||
     [ "$middle_cut" != "$just_measured" ]; then
    # Nothing has been made to say this: a cut that copies is a cut that
    # allocates, and the promise's two proofs catch that where it is written
    # rather than here. What is held by a hole is the length, above.
    complain "call: cuts cost $whole_cut, $tail_cut and $middle_cut where \
measuring costs $just_measured, and a cut copies nothing"
fi

# And the two beside it that step rather than cut. `rest` is a place inside the
# text it was given and `find` is a number, so neither has anything to copy --
# which is what ten of the library's `no.alloc` functions are built on. The
# proof that holds them says so out of a table in `contract.c`; this says the
# machine agrees, because a table saying a builtin reaches nothing and a
# machine reaching for something is a promise kept on paper.
stepped_cost=$(cut_heap stepped)
walked_cost=$(cut_heap walked)
looked_cost=$(cut_heap looked)
# What a run says it cost is already held to being there, a few lines up: an
# empty answer here reads as a cost that is not what measuring costs, which is
# what these two say.
if [ "$stepped_cost" != "$just_measured" ] ||
   [ "$looked_cost" != "$just_measured" ] ||
   [ "$walked_cost" != "$just_measured" ]; then
    complain "call: \`rest\` cost $stepped_cost, \`find\` cost $looked_cost \
and a walk keeping what is left cost $walked_cost over ten bytes, where \
measuring the same text cost $just_measured"
fi

# And the rest of the table the proof reads. `contract.c` says which builtins
# reach the heap and which do not, and every promise this language makes about
# allocation is proved against that list rather than against the machine. Ten of
# the fifteen reach nothing and five do, and what says the machine agrees is
# three numbers: making the containers, using them without growing them, and
# growing one past the block it started in. The first two are the same number
# or something in the second list is reaching; the third is bigger or something
# in the first is not.
mkdir "$scratch"/reaching
cat > "$scratch"/reaching/reaching.kest <<'KEST'
struct Thing {
    n: i32
}

fn made(t: text) -> i32 {
    let s: store<Thing> = store()
    let r = add(s, Thing(len(t)))
    let a: [i32] = array()
    push(a, 1)
    if let held = get(s, r) {
        return held.n + len(a)
    }
    return 0
}

fn used(t: text) -> i32 {
    let s: store<Thing> = store()
    let r = add(s, Thing(len(t)))
    let a: [i32] = array()
    push(a, 1)
    let _ = set(s, r, Thing(2))
    let seen = 0
    if matches(t, 0, "ab") {
        seen += 0
    }
    seen += i32(hash(t) >> 63) * 0
    if let held = get(s, r) {
        seen = held.n
    }
    let _ = remove(s, r)
    let _ = pop(a)
    clear(a)
    return seen + len(a)
}

fn grew(t: text) -> i32 {
    let s: store<Thing> = store()
    let r = add(s, Thing(len(t)))
    let a: [i32] = array()
    for i in 0..64 {
        push(a, i)
    }
    if let held = get(s, r) {
        return held.n + len(a)
    }
    return 0
}

fn gathered(t: text) -> i32 {
    let a: [u8] = array()
    for i in 0..10 {
        push(a, u8(97))
    }
    return len(a)
}

fn converted(t: text) -> i32 {
    let a: [u8] = array()
    for i in 0..10 {
        push(a, u8(97))
    }
    return len(text(a))
}
KEST
reach_heap() {
    "$kest" call --json "$scratch"/reaching/reaching.kest "$1" abcdefghij \
        2>/dev/null </dev/null |
        sed -n 's/.*"heap":\([0-9][0-9]*\).*/\1/p'
}
reach_made=$(reach_heap made)
reach_used=$(reach_heap used)
reach_grew=$(reach_heap grew)
if [ -z "$reach_made" ]; then
    complain "call --json: making what a builtin works on said nothing about \
what it cost"
elif [ "$reach_used" != "$reach_made" ]; then
    complain "call: \`set\`, \`get\`, \`remove\`, \`pop\`, \`clear\`, \
\`matches\`, \`hash\` and \`len\` cost $reach_used where making what they \
work on cost $reach_made, and the proof says they reach nothing"
elif [ "$reach_grew" -le "$reach_made" ]; then
    complain "call: growing an array past its first block cost $reach_grew \
against $reach_made for making it, and the proof says \`push\` reaches"
fi

# And which function a run of calls closes at, when there is no answer for what
# a program needs. Both forms say it and each is held to the other a few
# hundred lines below, which says they agree and not that either is right -- a
# name taken from the wrong function reads the same in both. A host reads it to
# know what to shorten, so it is held here to being the function the cycle is
# in rather than the one the walk started from or the one that happens to be
# first.
mkdir "$scratch"/closing
cat > "$scratch"/closing/closing.kest <<'KEST'
fn plain(n: i32) -> i32 {
    return n + 1
}

fn down(n: i32) -> i32 {
    if n <= 0 {
        return 0
    }
    return down(n - 1) + 1
}

fn main() -> i32 {
    return down(3) + plain(0) - 4
}
KEST
closing_said=$("$kest" emit --json "$scratch"/closing/closing.kest 2>/dev/null \
    </dev/null)
# The whole object is one line and every function says the same two names
# beside its own, so the one wanted is cut out before either is read: a pattern
# that walks the line takes the last pair on it and not this one.
closing_needs=$(printf '%s' "$closing_said" | grep -o '"needs":{[^}]*')
closing_why=$(printf '%s' "$closing_needs" |
    grep -o '"why":"[^"]*"' | head -1 | cut -d'"' -f4)
closing_where=$(printf '%s' "$closing_needs" |
    grep -o '"where":"[^"]*"' | head -1 | cut -d'"' -f4)
case "$closing_where" in
*down*) ;;
*)
    complain "emit --json: a program that reaches itself said \`$closing_why\` \
at \`$closing_where\`, where the run of calls closes at \`down\`"
    ;;
esac

# And the one reach the proof decides outside that table, because `text` is a
# conversion rather than a builtin -- it is not in the checker's list of
# builtins either, so being outside is what it is and not where it is written.
# What it costs is a place wide enough for the bytes it was given and the
# nought after them, which is a number rather than a direction: ten bytes
# gathered and then made into text is one place of sixteen more than gathering
# them. Sixteen rather than eleven because a place is as wide as the step above
# what was asked for, which is the price of being able to give one back.
reach_gathered=$(reach_heap gathered)
reach_converted=$(reach_heap converted)
if [ "$((reach_converted - reach_gathered))" != "16" ]; then
    complain "call: making text out of ten bytes cost \
$((reach_converted - reach_gathered)) over gathering them, where a place wide \
enough for the bytes and the nought after them is sixteen"
fi

# Text that begins or ends in the middle of a character, which is what a cut
# by byte makes. The library counts a character by its first byte, so the last
# one of a half-read line says it is three bytes wide when two are there -- and
# asking for it used to stop the program at a line it could not help. What is
# there is what comes back.
#
# Made with a cut rather than out of bytes, because bytes that are not UTF-8
# are not text and `text(a)` refuses them. A cut is by byte and may
# land anywhere, so it is where a half-read character still comes from.
mkdir "$scratch"/cut
cat > "$scratch"/cut/cut.kest <<'KEST'
import std.text

fn main() -> i32 {
    // `h` and then a character two bytes wide, cut one byte short of the end
    // of it: two characters by the library's counting, the second of them a
    // byte.
    let whole = "hı"
    let half = slice(whole, 0, 2)
    if len(half) != 2 {
        return 8
    }
    if text.chars(half) != 2 {
        return 1
    }
    if let last = text.charAt(half, 1) {
        if len(last) != 1 {
            return 2
        }
    } else {
        return 3
    }
    // And a character that says it is two bytes wide with something that is
    // not the middle of one after it: what ends it is that byte, so the `i`
    // is a character of its own rather than something swallowed by the one
    // before it.
    let three = "{half}i"
    if text.chars(three) != 3 {
        return 4
    }
    if let letter = text.charAt(three, 2) {
        if letter != "i" {
            return 5
        }
    } else {
        return 6
    }
    // And the walk back, which has to land where the walk forwards started --
    // on text somebody chose the bytes of and on text nobody did.
    if !walksBack("hız") || !walksBack(half) || !walksBack(three) {
        return 7
    }
    return 0
}

fn walksBack(subject: text) -> bool no.alloc {
    let at = 0
    let tail = subject
    while tail != "" {
        let wide = text.charWidth(tail)
        if text.charBack(subject, at + wide) != at {
            return false
        }
        at += wide
        tail = rest(tail, wide)
    }
    return true
}
KEST
"$kest" run "$scratch"/cut/cut.kest >"$scratch"/cut-said 2>&1 </dev/null
if [ $? -ne 0 ] || [ -s "$scratch"/cut-said ]; then
    complain "run: a character cut off at the end of what was read"
    sed 's/^/    /' "$scratch"/cut-said | head -4
fi

# What a shape is, asked of each of the three things it holds. A function value
# is what it takes, what it gives back and what it promises, and every one of
# those has to match where the value is handed over. Nothing in this tree ever
# hands one of the wrong shape -- a program that did would not compile, and
# every program here compiles -- so loosening any of the three refused nothing
# and the gate stayed green. These are written here because the tree cannot
# hold them.
mkdir "$scratch"/shapes
for shape in "fn other(word: text, also: text) -> bool no.alloc|takes two" \
             "fn other(word: text) -> i32 no.alloc|gives a number back" \
             "fn other(count: i32) -> bool no.alloc|takes a number"; do
    body=${shape%%|*}
    what=${shape#*|}
    cat > "$scratch"/shapes/shape.kest <<KEST
$body {
    return true
}

fn howMany(items: [text], keep: fn(text) -> bool no.alloc) -> i32 no.alloc {
    let found = 0
    for one in items {
        if keep(one) {
            found += 1
        }
    }
    return found
}

fn main() -> i32 {
    let words: [text] = array()
    push(words, "herald")
    return howMany(words, other) - 1
}
KEST
    shaped=$("$kest" check "$scratch"/shapes/shape.kest 2>&1 </dev/null)
    case "$shaped" in
    *"K0310"*"expects \`fn(text) -> bool no.alloc\`"*) ;;
    *)
        complain "check: a function that $what was taken for one that does \
not: \`$shaped\`"
        ;;
    esac
done

# And the shapes that are not functions. What is inside an array, a store, a
# reference or an optional is one line of the same reading, and how many a
# fixed one holds is the next: loosening either refused nothing in this tree.
# The same reason again -- every program here compiles, so a refusal is held by
# a program written where it can be refused.
for shape in "fn howMany(items: [text]) -> i32 no.alloc|of one thing for one of another|expects \`[text]\`, found \`[i32]\`" \
             "fn howMany(items: [i32; 8]) -> i32 no.alloc|of eight for one of four|expects \`[i32; 8]\`, found \`[i32; 4]\`"; do
    body=${shape%%|*}
    rest=${shape#*|}
    what=${rest%%|*}
    wanted=${rest#*|}
    cat > "$scratch"/shapes/held.kest <<KEST
$body {
    return len(items)
}

fn main() -> i32 {
    let four: [i32; 4] = [1, 2, 3, 4]
    let numbers: [i32] = array()
    push(numbers, 1)
    if len(four) == 0 {
        return howMany(numbers)
    }
    return howMany(four) - 4
}
KEST
    held=$("$kest" check "$scratch"/shapes/held.kest 2>&1 </dev/null)
    case "$held" in
    *"K0310"*"$wanted"*) ;;
    *)
        complain "check: an array $what was taken: \`$held\`"
        ;;
    esac
done

# The one conversion this language does. A value standing where an optional is
# wanted becomes one, and what makes that safe is that it has to be a value of
# what the optional holds. Loosening that let a piece of text stand where an
# `i32?` was wanted: the program compiled, and `main` answered
# 105265126565552, which is where the text was. Nothing in this tree noticed,
# because every program here compiles.
cat > "$scratch"/shapes/maybe.kest <<'KEST'
fn maybe() -> i32? {
    return "text"
}

fn main() -> i32 {
    if let n = maybe() {
        return n
    }
    return 0
}
KEST
became=$("$kest" check "$scratch"/shapes/maybe.kest 2>&1 </dev/null)
case "$became" in
*"K0310"*"expects \`i32?\`, found \`text\`"*) ;;
*)
    complain "check: text stood where a number that may be nothing was \
wanted: \`$became\`"
    ;;
esac

# A call no overload takes, of a type whose name is 300 bytes long. What was
# passed and what each one takes were written into 256 bytes, so the first
# name was cut where they ended and the second was left out. Both are said
# whole.
mkdir "$scratch"/overloads
thing=$(printf 'Thing%.0s' $(seq 60))
printf 'struct %s {\n    x: i32\n}\n\nfn f(a: %s, b: %s) -> i32 {\n    return a.x + b.x\n}\n\nfn f(a: i32) -> i32 {\n    return a\n}\n\nfn main() -> i32 {\n    let t = %s(1)\n    return f(t, t, 1)\n}\n' \
    "$thing" "$thing" "$thing" "$thing" > "$scratch"/overloads/long.kest
refused=$("$kest" check "$scratch"/overloads/long.kest 2>&1 </dev/null)
case "$refused" in
*"K0329"*"these are ($thing, $thing, a whole number)"*"this one takes ($thing, $thing)"*) ;;
*)
    complain "check: a call of long type names said \`$(printf '%s' "$refused" | head -1)\`"
    ;;
esac

# Every refusal a file can meet before it means anything, and every one the
# checker has for a program that parses and does not mean anything: the
# lexer's, the parser's and the checker's. A hundred and thirty-nine codes this
# compiler can say, and thirty-three were named in no document and in no check
# -- a message nobody has seen is a message nobody knows is there. These are the
# ones a reader meets first, where a file is refused for what it is rather than
# for what it says, so they are the ones to hold first.
#
# One line each, written into a whole file, because what refuses them is
# reading rather than meaning. `%b` turns the `\n` in the table into lines.
mkdir "$scratch"/refused
# And the other half of every one of them, which is that a program somebody
# wrote wrongly is not a compiler with a bug. `kest_diags_fault` is the one
# door those words come out of, and what is behind it is a stage disagreeing
# with the stage before it -- so a refused program carried on to the compiler
# and left a hole where a value belongs said it about the reader's mistake. A
# constant that could not be worked out did exactly that.
while IFS='|' read -r code body words; do
    printf '%b\n' "$body" > "$scratch"/refused/one.kest
    refused=$("$kest" check "$scratch"/refused/one.kest 2>&1 </dev/null)
    printf '%s\n' "$refused" >> "$scratch"/said
    case "$refused" in
    *"$code"*"$words"*) ;;
    *)
        complain "check: $code said \`$(printf '%s' "$refused" | head -1)\`"
        ;;
    esac
    emitted=$("$kest" emit "$scratch"/refused/one.kest 2>&1 </dev/null)
    case "$emitted" in
    *"which is a fault in the compiler"*)
        complain "emit: $code made this compiler say the fault was its own"
        ;;
    esac
done <<'REFUSED'
K0101|fn main() -> i32 {\n    let s = "unterminated\n    return 0\n}|string is not terminated
K0103|fn main() -> i32 {\n    let b = '\\q'\n    return 0\n}|unknown escape
K0105|fn main() -> i32 {\n    let a = 1; let b = 2\n    return a + b\n}|are not separated
K0106|fn main() -> i32 {\n    let b = 'a\n    return 0\n}|closing quote
K0112|/* a note */\nfn main() -> i32 {\n    return 0\n}|block comments are not part of the language
K0203|fn main() -> 3 {\n    return 0\n}|expected a type
K0206|fn Host.name() -> i32 {\n    return 0\n}|names a receiver
K0301|fn main() -> i32 {\n    let x: Nope = 1\n    return x\n}|unknown type `Nope`
K0302|struct Box<T> {\n    it: T\n}\n\nfn main() -> i32 {\n    let b: Box<i32, i32> = Box(1)\n    return b.it + 0\n}|takes 1 type, and 2 are written here
K0302|fn main() -> i32 {\n    let b: Nope<i32> = 1\n    return 0\n}|unknown generic type `Nope`
K0309|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let p = P(1, 2)\n    return p.x\n}|has 1 field, found 2
K0309|enum Door {\n    Open(i32, i32)\n}\n\nfn main() -> i32 {\n    let d = Door.Open(1, 2)\n    return match d {\n        Open(a) -> a\n    }\n}|carries 2 things, and 1 name was given
K0310|fn main() -> i32 {\n    let n = 1\n    return len(rest(n, 0))\n}|`rest` works on text, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    return i32(bits(n))\n}|`bits` is what an `f32` or an `f64` is made of, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    return i32(float(n))\n}|`float` is the float a `u32` or a `u64` holds the bits of, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    if matches(n, 0, "a") {\n        return 1\n    }\n    return 0\n}|`matches` works on text, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    return len(slice(n, 0, 1))\n}|`slice` works on text, found `i32`
K0207|fn main() -> i32 {\n    let s = "{}"\n    return len(s)\n}|hole is empty
K0209|extern fn Host.of<T>(one: T) -> T\n\nfn main() -> i32 {\n    return 0\n}|takes no types
K0210|fn main() -> i32 {\n    defer 1\n    return 0\n}|and this is not a call
K0210|fn main() -> i32 {\n    defer {\n        return 1\n    }\n    return 0\n}|and this is not a call
K0210|fn main() -> i32 {\n    let xs: [i32] = array()\n    defer let last = pop(xs)\n    return 0\n}|so the one `let` it takes is `let _ = `
K0102|fn main() -> i32 {\n    let a = 1 $ 2\n    return a\n}|unexpected character
K0104|fn main() -> i32 {\n    let a = 0x\n    return a\n}|literal has no digits
K0107|fn main() -> i32 {\n    let s = "\0377"\n    return len(s)\n}|starts no character
K0108|fn main() -> i32 {\n    let s = "\0357\0273\0277hi"\n    return len(s)\n}|a mark with no width
K0110|fn main() -> i32 {\n    let s = "\\u"\n    return len(s)\n}|written without a character after it
K0110|fn main() -> i32 {\n    let s = "\\u{}"\n    return len(s)\n}|hold no number
K0110|fn main() -> i32 {\n    let s = "\\u{1234567}"\n    return len(s)\n}|at most 6 digits
K0110|fn main() -> i32 {\n    let s = "\\u{41"\n    return len(s)\n}|are not closed
K0110|fn main() -> i32 {\n    let s = "\\u{d800}"\n    return len(s)\n}|is not a character
K0201|fn main() -> i32 \n    return 0\n}|expected
K0201|struct P {\n    none: i32\n}\n\nfn main() -> i32 {\n    return 0\n}|`none` is a word of the language, so nothing can be named it
K0201|fn main() -> i32 {\n    let match = 1\n    return 0\n}|`match` is a word of the language, so nothing can be named it
K0201|struct P {\n    break: i32\n}\n\nfn main() -> i32 {\n    return 0\n}|expected identifier, found `break`
K0202|what\n|expected a declaration
K0204|fn main() -> i32 {\n    let a = \n    return 0\n}|expected an expression
K0205|fn main() -> i32 {\n    1 = 2\n    return 0\n}|cannot be assigned to
K0208|enum Door {\n    Shut\n    Open(i32)\n}\n\nfn main() -> i32 {\n    let d = Door.Shut\n    match d {\n        Shut -> 0\n        Open(w) {\n            return w\n        }\n    }\n    return 0\n}|every arm gives a value
K0208|fn main() -> i32 {\n    let v = if true -> 1 else {\n        print("x")\n    }\n    return 0\n}|every arm gives a value or none does
K0211|fn firstOf<T>(a: T, b: T) -> T {\n    return a\n}\n\nfn main() -> i32 {\n    return firstOf<store<ref<i32>>>(1, 2)\n}|is not given its types
K0212|flags State {\n    Moving\n}\n\nfn main() -> i32 {\n    return 0\n}|says how wide it is
K0213|fn main() -> i32 {\n    if (1 < 3) {\n        return 0\n    }\n    return 1\n}|without brackets round the whole of it
K0216|fn f() -> i32 no.allocate {\n    return 0\n}|`no.allocate` is not a promise this language has
K0216|fn f() -> i32 alloc {\n    return 0\n}|a promise is written `no.alloc`
K0216|fn f() -> i32 no.alloc no.alloc {\n    return 0\n}|`no.alloc` is written once
K0401|extern fn Host.now() -> i64\n\nfn tick() -> i64 no.host {\n    return Host.now()\n}\n\nfn main() -> i32 {\n    return 0\n}|this calls the host, and `tick` promises `no.host`
K0401|extern fn Host.now() -> i64\n\nfn tick() -> i64 deterministic {\n    return Host.now()\n}\n\nfn main() -> i32 {\n    return 0\n}|this reaches outside the simulation profile, and `tick` promises `deterministic`
K0216|fn f() -> i32 deterministic deterministic {\n    return 0\n}|`deterministic` is written once
K0218|extern fn Clock.now() -> i32 requires true\n\nfn main() -> i32 {\n    return 0\n}|an extern function has no body to hold to `requires`
K0219|fn f(n: i32) -> i32 ensures result == n requires n > 0 {\n    return n\n}\n\nfn main() -> i32 {\n    return f(1) - 1\n}|a `requires` is written before every `ensures`
K0318|fn f(result: i32) -> i32 ensures result > 0 {\n    return result\n}\n\nfn main() -> i32 {\n    return f(1) - 1\n}|`result` is what `f` gives, in an `ensures`, and a parameter has its name
K0312|fn f(n: i32) -> i32 requires n {\n    return n\n}\n\nfn main() -> i32 {\n    return f(1) - 1\n}|a `requires` condition must be `bool`, found `i32`
K0306|fn f(n: i32) ensures result > 0 {\n    return\n}\n\nfn main() -> i32 {\n    f(1)\n    return 0\n}|unknown name `result`
K0403|fn heavy(n: i32) -> bool {\n    let xs: [i32] = array()\n    push(xs, n)\n    return len(xs) > 0\n}\n\nfn f(n: i32) -> i32 requires heavy(n) {\n    return n\n}\n\nfn main() -> i32 {\n    return f(1) - 1\n}|this allocates, and a contract of `f` keeps `no.alloc`
K0403|fn apply(f: fn(i32) -> bool, n: i32) -> i32 requires f(n) {\n    return n\n}\n\nfn positive(n: i32) -> bool {\n    return n > 0\n}\n\nfn main() -> i32 {\n    return apply(positive, 1) - 1\n}|write the promise into the shape: `fn(i32) -> bool no.alloc`
K0404|fn f(xs: [i32]) -> i32 requires fit(xs, 7) {\n    return len(xs)\n}\n\nfn main() -> i32 {\n    let xs: [i32] = array()\n    room(xs, 1)\n    return f(xs) - 1\n}|this writes into what it was handed, and a contract of `f` changes nothing
K0404|fn mark(xs: [i32]) -> bool {\n    xs[0] = 1\n    return true\n}\n\nfn f(xs: [i32]) -> i32 requires mark(xs) {\n    return xs[0]\n}\n\nfn main() -> i32 {\n    let xs = [0]\n    return f(xs) - 1\n}|this writes into what the caller holds too
K0404|fn apply(f: fn(i32) -> bool no.alloc no.host deterministic, n: i32) -> i32 requires f(n) {\n    return n\n}\n\nfn positive(n: i32) -> bool no.alloc no.host deterministic {\n    return n > 0\n}\n\nfn main() -> i32 {\n    return apply(positive, 1) - 1\n}|nothing says what it writes
K0214|fn main() -> i32 {\n    let n = 5\n    n %= 2\n    return n\n}|is not one of the four this language has
K0303|struct P {\n    x: i32\n    x: i32\n}\n\nfn main() -> i32 {\n    return 0\n}|declared twice
K0305|fn f(a: i32, a: i32) -> i32 {\n    return a\n}\n\nfn main() -> i32 {\n    return f(1, 2)\n}|declared twice
K0311|const N: i32 = 1\n\nfn main() -> i32 {\n    N = 2\n    return N\n}|is a constant
K0312|fn main() -> i32 {\n    if 1 {\n        return 1\n    }\n    return 0\n}|must be `bool`
K0313|fn main() -> i32 {\n    break\n    return 0\n}|outside a loop
K0315|fn main() -> i32 {\n    let a: [i32] = array()\n    return a["x"]\n}|must be an integer
K0316|fn f(n: i32) -> i32 {\n    if n > 0 {\n        return 1\n    }\n}\n\nfn main() -> i32 {\n    return f(1)\n}|can end without returning
K0316|fn f(n: i32) -> i32 {\n    while true {\n        if n > 3 {\n            break\n        }\n        n += 1\n    }\n}\n\nfn main() -> i32 {\n    return f(1)\n}|can end without returning
K0318|fn main() -> i32 {\n    let a = 1\n    let a = 2\n    return a\n}|already declared
K0319|struct P {\n    p: P\n}\n\nfn main() -> i32 {\n    return 0\n}|contains itself
K0320|fn main() -> i32 {\n    let a = []\n    return len(a)\n}|no element type
K0322|fn main() -> i32 {\n    let s = store()\n    return 0\n}|has no type here
K0323|fn main() -> i32 {\n    if let x = 1 {\n        return x\n    }\n    return 0\n}|opens an optional
K0324|struct P {\n    xs: [i32]\n}\n\nfn main() -> i32 {\n    let p = P(array())\n    let s = "{p}"\n    return len(s)\n}|no text for
K0329|import std.math\n\nfn main() -> i32 {\n    return math.min(1, "a")\n}|these are (a whole number, text)
K0329|fn pick(n: u8) -> i32 {\n    return 1\n}\n\nfn pick(n: u16) -> i32 {\n    return 2\n}\n\nfn main() -> i32 {\n    return pick(1)\n}|more than one `pick` takes these
K0329|fn put(x: i32) -> i32 {\n    return 1\n}\n\nfn put<T>(xs: [T]) -> i32 {\n    return len(xs)\n}\n\nfn main() -> i32 {\n    return put([1, 2])\n}|this one takes ([T]), and a call by name chooses no generic among several
K0329|fn put(x: i32) -> i32 {\n    return 1\n}\n\nfn put<T>(x: i64) -> i32 {\n    return 2\n}\n\nfn main() -> i32 {\n    let n: i64 = 3\n    return put(n)\n}|no `put` takes these
K0329|fn put(x: i32) -> i32 {\n    return 1\n}\n\nfn put<T>(x: T) -> i32 {\n    return 2\n}\n\nfn twice<T>(x: T) -> i32 {\n    return put(x) * 2\n}\n\nfn main() -> i32 {\n    return twice(1)\n}|no `put` takes these
K0329|fn f(n: i32) -> i32 {\n    return n\n}\n\nfn f(n: i32?) -> i32 {\n    return 1\n}\n\nfn main() -> i32 {\n    return f(none) - 1\n}|these are (none)
K0336|fn main() -> i32 {\n    return 1 << 1.0\n}|a shift counts
K0337|flags S: i8 {\n    A\n}\n\nfn main() -> i32 {\n    return 0\n}|unsigned integer
K0340|enum Door {\n    Shut\n    Open(i32)\n}\n\nfn main() -> i32 {\n    let d = Door.Shut\n    return match d {\n        Shut, Shut -> 0\n        Open(w) -> w\n    }\n}|chooses between
K0341|fn main() -> i32 {\n    let t = 0\n    let one: f32 = 1.0\n    for i in one..one {\n        t += 1\n    }\n    return t\n}|runs between integers
K0342|extern fn Host.now() -> i32 no.alloc\n\nfn main() -> i32 {\n    let f = Host.now\n    return 0\n}|is the host's, so it is called and not named
K0704|module one\n\nimport one\n\nfn main() -> i32 {\n    return 0\n}|imports itself
K0302|struct Box<T> {\n    it: T\n}\n\nfn main() -> i32 {\n    let b: Box = Box(1)\n    return b.it\n}|write a type for each of them: `T`
K0307|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let p = P(1)\n    return p.y\n}|has no field
K0308|fn main() -> i32 {\n    let a = 1\n    return a(2)\n}|is not a function
K0309|enum Door {\n    Open(i32)\n}\n\nfn main() -> i32 {\n    let d = Door.Open(1, 2)\n    return 0\n}|carries 1 thing, found 2
K0314|fn main() -> i32 {\n    let a = "x" - "y"\n    return len(a)\n}|does not apply to
K0317|fn main() -> i32 {\n    let t = 0\n    for i, j in 0..3 {\n        t += i\n    }\n    return t\n}|no positions to walk by
K0321|fn main() -> i32 {\n    let t = 0\n    for i in 0..3 {\n        i = 1\n    }\n    return t\n}|is the loop's own
K0331|fn main() -> i32 {\n    let a = 1\n    return match a {\n        else -> 0\n    }\n}|chooses between the cases
K0217|fn f<T: nope>(a: T) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return f(1)\n}|what this type has to be able to do
K0217|fn f<T: compares compares>(a: T, b: T) -> bool {\n    return a == b\n}\n\nfn main() -> i32 {\n    if f(1, 1) {\n        return 0\n    }\n    return 1\n}|`compares` is written twice
K0366|struct Bag {\n    xs: [i32]\n}\n\nfn same<T: compares>(a: T, b: T) -> bool no.alloc {\n    return a == b\n}\n\nfn main() -> i32 {\n    let b = Bag(array())\n    if same(b, b) {\n        return 1\n    }\n    return 0\n}|wants a `T` that compares
K0331|fn main() -> i32 {\n    let a = 1\n    return match a {\n        else -> 0\n    }\n}|there is no list of cases to exhaust here
K0331|fn held(n: i32) -> i32? {\n    return none\n}\n\nfn main() -> i32 {\n    return match held(1) {\n        else -> 0\n    }\n}|take what it holds out with `if let`
K0332|enum Door {\n    Shut\n    Open(i32)\n}\n\nfn main() -> i32 {\n    let d = Door.Shut\n    return match d {\n        else -> 0\n        else -> 1\n    }\n}|two `else` arms
K0334|fn main() -> i32 {\n    let a = if true -> 1\n    return a\n}|needs an `else`
K0335|fn main() -> i32 {\n    let a = array()\n    return len(a)\n}|has no type here
K0345|fn main() -> i32 {\n    1 + 2\n    return 0\n}|nothing takes it
K0347|fn main() -> f32 {\n    return 1.0\n}|is the exit
K0348|fn main(n: i32) -> i32 {\n    return n\n}|calls it with
K0350|fn one(n: i32) -> i32 {\n    return n\n}\n\nfn two(n: i32) -> i32 {\n    return n + 1\n}\n\nfn main() -> i32 {\n    let f = one\n    f = two\n    return f(1)\n}|a name for one is not
K0352|fn main() -> i32 {\n    let s = rest("abc", -1)\n    return len(s)\n}|is before it
K0353|import std.text\n\nfn main() -> i32 {\n    return text.nothing("a")\n}|has nothing called
K0355|fn main(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    return 0\n}|this file declares
K0330|enum Door {\n    Shut\n}\n\nfn main() -> i32 {\n    let d = Door.Open\n    return 0\n}|has no
K0338|flags S: u8 {\n    A\n    B\n    C\n    D\n    E\n    F\n    G\n    H\n    I\n}\n\nfn main() -> i32 {\n    return 0\n}|is flag 9, and a `u8` holds 8
K0327|flags Marks: u8 {\n    Seen\n    Read\n}\n\nfn main() -> i32 {\n    let m = Marks(1)\n    return 0\n}|is made from a `u8`, found `i32`
K0327|enum Door {\n    Shut\n    Open\n}\n\nfn main() -> i32 {\n    let d = Door(1)\n    return 0\n}|there is no way to make a `Door` from a value
K0327|fn main() -> i32 {\n    let xs: [i32] = array()\n    let n = i32(xs)\n    return n\n}|there is no `i32` for `[i32]`
K0327|struct Big {\n    xs: [i64; 8191]\n}\n\nfn main() -> i32 {\n    let bs: [Big?] = array()\n    return len(bs)\n}|`Big?` is 65536 bytes, and a value is at most 65535
K0327|enum One {\n    a\n}\n\nenum Wide {\n    a([One; 16000])\n    b([One; 16000])\n    c([One; 16000])\n    d([One; 16000])\n    e([One; 16000])\n    f([One; 16000])\n    g([One; 16000])\n    h([One; 16000])\n    i([One; 16000])\n}\n\nenum Wider {\n    a(Wide)\n    b(Wide)\n    c(Wide)\n    d(Wide)\n    e(Wide)\n    f(Wide)\n    g(Wide)\n    h(Wide)\n    i(Wide)\n}\n\nfn main() -> i32 {\n    return 0\n}|`Wider` is 2592100 values and cases with every one written out
K0327|fn two<T>(a: T, b: T) -> [T; 2] {\n    return [a, b]\n}\n\nfn pair(d: [i64; 4096]) -> i32 {\n    let p = two(d, d)\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|`[[i64; 4096]; 2]` is 65536 bytes, and a value is at most 65535
K0327|fn main() -> i32 {\n    let t = text(1)\n    return 0\n}|text is made from `[u8]`, found `i32`
K0327|flags A: u8 {\n    One\n}\n\nfn main() -> i32 {\n    let n = u16(A.One)\n    return 0\n}|`A` is 8 bits, and `u16` is not
K0314|fn main() -> i32 {\n    let v = vec2(1.0, 2.0) + vec3(1.0, 2.0, 3.0)\n    return 0\n}|`+` does not apply to `vec2` and `vec3`
K0314|fn main() -> i32 {\n    let v = vec2(1.0, 2.0) * 2\n    return 0\n}|`*` does not apply to `vec2` and `i32`
K0314|fn main() -> i32 {\n    let v = 2.0 - vec4(1.0, 2.0, 3.0, 4.0)\n    return 0\n}|`-` does not apply to `f32` and `vec4`
K0309|fn main() -> i32 {\n    let v = vec3(1.0, 2.0)\n    return 0\n}|`vec3` is made of `x`, `y` and `z`
K0310|fn main() -> i32 {\n    let v = vec2(1.0, 2.0)\n    v += 2.0\n    return 0\n}|this assignment expects `vec2`, found `f32`
K0307|struct Pot {\n    level: i32\n}\n\nfn main() -> i32 {\n    let p = Pot(1)\n    return p.fly(2)\n}|nothing called `fly` takes a `Pot` first
K0307|import std.math\n\nfn main() -> i32 {\n    return i32(math.PI.sqrt())\n}|`math.sqrt(...)` takes one
K0307|fn main() -> i32 {\n    let v = vec3(3.0, 4.0, 0.0)\n    return i32(v.length())\n}|this file does not import `std.vec`
K0367|fn main() -> i32 {\n    let f = \0174x\0174 x\n    return 0\n}|a block is handed to a function that takes one, and is nothing anywhere else
K0367|fn each(xs: [i32], body: block(i32)) {\n    let g = body\n}\n\nfn main() -> i32 {\n    return 0\n}|`body` is a block, which is called or handed on and nothing else
K0367|fn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn main() -> i32 {\n    let xs: [i32] = array()\n    each(xs, \0174x\0174 {\n        return 1\n    })\n    return 0\n}|so `return` has nowhere to go
K0367|fn half(n: i32) -> i32? {\n    if n % 2 == 0 {\n        return n / 2\n    }\n    return none\n}\n\nfn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn total(xs: [i32]) -> i32? {\n    let t = 0\n    each(xs, \0174x\0174 {\n        let h = try half(x)\n        t += h\n    })\n    return t\n}\n\nfn main() -> i32 {\n    let _ = total([2, 4])\n    return 0\n}|so `try` has nowhere to return to
K0313|fn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn main() -> i32 {\n    let xs: [i32] = array()\n    for y in xs {\n        each(xs, \0174x\0174 {\n            break\n        })\n    }\n    return 0\n}|`break` is outside a loop
K0367|fn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn main() -> i32 {\n    let xs: [i32] = array()\n    each(xs, \0174x, y\0174 x)\n    return 0\n}|this block takes 2, and it is called with 1
K0367|fn pick(keep: block(i32) -> bool) -> bool {\n    return keep(1)\n}\n\nfn main() -> i32 {\n    let a = pick(\0174x\0174 {\n        let y = x\n    })\n    return 0\n}|a block that gives `bool` gives it as `|x| value`
K0367|fn pick(keep: block(i32) -> bool) -> bool {\n    return keep(1)\n}\n\nfn yes(x: i32) -> bool {\n    return true\n}\n\nfn main() -> i32 {\n    let a = pick(yes)\n    return 0\n}|a block is written where it is handed over, and this is `fn(i32) -> bool`
K0367|fn down(n: i32, body: block(i32)) {\n    if n > 0 {\n        body(n)\n        down(n - 1, body)\n    }\n}\n\nfn main() -> i32 {\n    return 0\n}|so it cannot call itself
K0367|fn main() -> i32 {\n    let f: block(i32) -> i32 = 1\n    return 0\n}|a block is what a function takes, and nothing else is one
K0367|struct S {\n    f: block(i32)\n}\n\nfn main() -> i32 {\n    return 0\n}|a block is what a function takes, and nothing else is one
K0367|extern fn Host.each(body: block(i32))\n\nfn main() -> i32 {\n    return 0\n}|a block is what a function takes, and nothing else is one
K0367|fn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn main() -> i32 {\n    let f = each\n    return 0\n}|`each` takes a block, so it is written into where it is called and is not a value
K0201|fn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn main() -> i32 {\n    let xs: [i32] = array()\n    let t = 0\n    each(xs, \0174x\0174 t += x)\n    return t\n}|a block written without braces gives a value, and this assigns one
K0401|fn each(xs: [i32], body: block(i32)) no.alloc {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn quiet(xs: [i32], ys: [i32]) -> i32 no.alloc {\n    each(xs, \0174x\0174 {\n        push(ys, x)\n    })\n    return len(ys)\n}\n\nfn main() -> i32 {\n    return 0\n}|this allocates, and `quiet` promises `no.alloc`
K0367|fn pick(keep: block(i32) -> bool) -> bool {\n    return keep(1)\n}\n\nfn main() -> i32 {\n    let a = pick(3 > 2)\n    return 0\n}|a block is written where it is handed over, and this is `bool`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.at {\n    let x = 1\n    wait Walking\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`x` is in reach of this `wait`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.at {\n    wait Walking\n    wait Walking\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`Walking` is waited at twice
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.at {\n    wait Carrying\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`Carrying` carries something
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.at {\n    wait Flying\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`Flying` is not a case of `At`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C {\n    wait Walking\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`wait` is written in a body that resumes
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> i32 resumes c.at {\n    return 1\n}\n\nfn main() -> i32 {\n    return 0\n}|`f` resumes from `c`, so it gives back a `C`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.n {\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|a body resumes from a field that is an enum, and `n` is `i32`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes d.at {\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`d` is not something `f` takes
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.nope {\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`C` has no field `nope`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(n: i32) -> i32 resumes n.at {\n    return n\n}\n\nfn main() -> i32 {\n    return 0\n}|a body resumes from a struct it is handed
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn done(x: i32) {\n}\n\nfn f(c: C) -> C resumes c.at {\n    defer done(1)\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|a body that resumes runs no `defer`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.at {\n    scratch {\n        wait Walking\n    }\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|a `scratch` block is open at this `wait`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f(c: C) -> C resumes c.at {\n    for i in 0..3 {\n        wait Walking\n    }\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|`i` is in reach of this `wait`
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn f(c: C) -> C resumes c.at {\n    each([1], \0174x\0174 {\n        wait Walking\n    })\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|a block cannot wait
K0368|enum At {\n    Start\n    Walking\n    Carrying(i32)\n    Done\n}\n\nstruct C {\n    n: i32\n    at: At\n}\n\nfn f<T>(c: C, t: T) -> C resumes c.at {\n    return c\n}\n\nfn main() -> i32 {\n    return 0\n}|a body that resumes takes no types
K0369|fn main() -> i32 {\n    for v in fields(3) {\n    }\n    return 0\n}|`fields` walks a struct, and this is `i32`
K0369|struct P {\n    x: i32\n}\n\nfn make() -> P {\n    return P(1)\n}\n\nfn main() -> i32 {\n    for v in fields(make()) {\n    }\n    return 0\n}|`fields` walks a struct a name holds
K0371|fn odd() -> i32 fails {\n    return 1\n}\n\nfn main() -> i32 {\n    return odd()\n}|`fails` marks a `bool` saying whether the call worked, and this gives back `i32`
K0371|fn quiet() fails {\n}\n\nfn main() -> i32 {\n    quiet()\n    return 0\n}|an optional or an enum marked `failure` says whether it worked without it
K0372|fn half(n: i32) -> i32? {\n    if n % 2 == 0 {\n        return n / 2\n    }\n    return none\n}\n\nfn quarter(n: i32) -> i32? {\n    return (try half(n)) / 2\n}\n\nfn main() -> i32 {\n    let _ = quarter(8)\n    return 0\n}|`try` is written as the whole of a statement
K0373|fn half(n: i32) -> i32? {\n    if n % 2 == 0 {\n        return n / 2\n    }\n    return none\n}\n\nfn main() -> i32 {\n    let h = try half(4)\n    return h\n}|gives back `none` when there is none, and this function gives back `i32`
K0373|enum Answer<T> failure {\n    ok Held(T)\n    Trouble(text)\n}\n\nfn parse(t: text) -> Answer<i32> {\n    return Answer.Held(len(t))\n}\n\nfn main() -> i32 {\n    let n = try parse("abc")\n    return n\n}|hands its failure to the caller as it is, and this function gives back `i32`
K0373|enum Answer<T> failure {\n    ok Held(T)\n    Trouble(text)\n}\n\nfn parse(t: text) -> Answer<i32> {\n    return Answer.Held(len(t))\n}\n\nenum Other<T> failure {\n    ok Held(T)\n    Lost\n}\n\nfn twice(t: text) -> Other<i32> {\n    let n = try parse(t)\n    return Other.Held(n * 2)\n}\n\nfn main() -> i32 {\n    let _ = twice("ab")\n    return 0\n}|hands its failure to the caller as it is
K0373|fn main() -> i32 {\n    let out: [u8] = array(4, u8(0))\n    clear(out)\n    try fit(out, "ab")\n    return len(out)\n}|this function is not marked `fails`
K0373|fn main() -> i32 {\n    let n = try 3\n    return n\n}|and this is `i32`
K0374|enum Plain {\n    ok Done(i32)\n    Not\n}\n\nfn main() -> i32 {\n    return 0\n}|`ok` marks the case of a `failure` enum that says it worked, and `Plain` is not one
K0374|enum Saved failure {\n    ok Done(i32)\n    ok Also(i32)\n}\n\nfn main() -> i32 {\n    return 0\n}|has a second case marked `ok`
K0374|enum Saved failure {\n    ok Done(i32, i32)\n    Full\n}\n\nfn main() -> i32 {\n    return 0\n}|the `ok` case carries the one thing that worked, and `Done` carries 2
K0374|enum Kept<T> failure {\n    ok Done(T)\n    Spoiled(T)\n}\n\nfn main() -> i32 {\n    return 0\n}|what it carries cannot be one of
K0374|enum Saved failure {\n    Done(i32)\n    Full\n}\n\nfn main() -> i32 {\n    return 0\n}|is marked `failure` and no case is marked `ok`
K0375|fn boom<T>(x: T) -> i32 {\n    return boom([x])\n}\n\nfn main() -> i32 {\n    return boom(1)\n}|past the most a generic is copied over
K0375|struct Box<T> {\n    inner: Box<Box<T>>\n}\n\nfn main() -> i32 {\n    return 0\n}|`Box` is copied here over a type more than 32 deep
K0377|struct P<A, B> {\n    a: A\n    b: B\n}\n\nstruct Boom<T> {\n    next: Boom<P<T, T>>\n}\n\nfn main() -> i32 {\n    return 0\n}|`Boom` is copied here over a type written with more than 4096 types
K0377|struct P<A, B> {\n    a: A\n    b: B\n}\n\nfn a<T>(x: T) -> i32 {\n    return b(P(x, x))\n}\n\nfn b<T>(x: T) -> i32 {\n    return a(x)\n}\n\nfn main() -> i32 {\n    return a(1)\n}|doubles it at every copy
K0378|fn boom<T>(x: T) -> i32 {\n    let o: T? = x\n    return boom([x]) + boom(o)\n}\n\nfn main() -> i32 {\n    return boom(1)\n}|one more than the 256 copies of itself
K0376|fn step0<T>(x: T) -> i32 {\n    let o: T? = x\n    return step1([x]) + step1(o)\n}\n\nfn step1<T>(x: T) -> i32 {\n    let o: T? = x\n    return step2([x]) + step2(o)\n}\n\nfn step2<T>(x: T) -> i32 {\n    let o: T? = x\n    return step3([x]) + step3(o)\n}\n\nfn step3<T>(x: T) -> i32 {\n    let o: T? = x\n    return step4([x]) + step4(o)\n}\n\nfn step4<T>(x: T) -> i32 {\n    let o: T? = x\n    return step5([x]) + step5(o)\n}\n\nfn step5<T>(x: T) -> i32 {\n    let o: T? = x\n    return step6([x]) + step6(o)\n}\n\nfn step6<T>(x: T) -> i32 {\n    let o: T? = x\n    return step7([x]) + step7(o)\n}\n\nfn step7<T>(x: T) -> i32 {\n    let o: T? = x\n    return step8([x]) + step8(o)\n}\n\nfn step8<T>(x: T) -> i32 {\n    let o: T? = x\n    return step9([x]) + step9(o)\n}\n\nfn step9<T>(x: T) -> i32 {\n    let o: T? = x\n    return step10([x]) + step10(o)\n}\n\nfn step10<T>(x: T) -> i32 {\n    let o: T? = x\n    return step11([x]) + step11(o)\n}\n\nfn step11<T>(x: T) -> i32 {\n    let o: T? = x\n    return step12([x]) + step12(o)\n}\n\nfn step12<T>(x: T) -> i32 {\n    let o: T? = x\n    return step13([x]) + step13(o)\n}\n\nfn step13<T>(x: T) -> i32 {\n    let o: T? = x\n    return step14([x]) + step14(o)\n}\n\nfn step14<T>(x: T) -> i32 {\n    let o: T? = x\n    return step15([x]) + step15(o)\n}\n\nfn step15<T>(x: T) -> i32 {\n    return 1\n}\n\nfn main() -> i32 {\n    return step0(1)\n}|more than the 16384 a program may make
K0376|struct Two<A, B> {\n    a: A\n    b: B\n}\n\nfn step0<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step1(Two(x, 1)) + step1(Two(1, x))\n}\n\nfn step1<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step2(Two(x, 1)) + step2(Two(1, x))\n}\n\nfn step2<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step3(Two(x, 1)) + step3(Two(1, x))\n}\n\nfn step3<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step4(Two(x, 1)) + step4(Two(1, x))\n}\n\nfn step4<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step5(Two(x, 1)) + step5(Two(1, x))\n}\n\nfn step5<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step6(Two(x, 1)) + step6(Two(1, x))\n}\n\nfn step6<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step7(Two(x, 1)) + step7(Two(1, x))\n}\n\nfn step7<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step8(Two(x, 1)) + step8(Two(1, x))\n}\n\nfn step8<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step9(Two(x, 1)) + step9(Two(1, x))\n}\n\nfn step9<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step10(Two(x, 1)) + step10(Two(1, x))\n}\n\nfn step10<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step11(Two(x, 1)) + step11(Two(1, x))\n}\n\nfn step11<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step12(Two(x, 1)) + step12(Two(1, x))\n}\n\nfn step12<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step13(Two(x, 1)) + step13(Two(1, x))\n}\n\nfn step13<T>(x: T) -> i32 {\n    let left = Two([x], 1)\n    let right = Two(1, [x])\n    return len(left.a) + len(right.b) + step14(Two(x, 1)) + step14(Two(1, x))\n}\n\nfn step14<T>(x: T) -> i32 {\n    return 1\n}\n\nfn main() -> i32 {\n    return step0(1)\n}|`Two` would be one copy of a generic more than
K0327|struct Big {\n    cells: [i32; 20000]\n}\n\nfn take(b: Big) -> i32 {\n    return b.cells[0]\n}\n\nfn main() -> i32 {\n    return 0\n}|is 80000 bytes, and a value is at most 65535
K0327|struct Big {\n    cells: [i64; 8000]\n    more: [i64; 8000]\n}\n\nfn take(b: Big) -> i64 {\n    return b.cells[0]\n}\n\nfn main() -> i32 {\n    return 0\n}|Big` is 128000 bytes, and a value is at most 65535
K0327|enum Held {\n    Two([i64; 5000], [i64; 5000])\n    None\n}\n\nfn take(h: Held) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|Held` is 80008 bytes, and a value is at most 65535
K0327|struct Pair<A, B> {\n    first: A\n    second: B\n}\n\nfn wide(x: Pair<Pair<[i64; 3000], [i64; 3000]>, Pair<[i64; 3000], [i64; 3000]>>) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|is 96000 bytes, and a value is at most 65535
K0362|fn firstOf<T>(a: T) -> T {\n    return a\n}\n\nfn main() -> i32 {\n    let f = firstOf\n    return 0\n}|takes a type
K0349|fn main<T>() -> i32 {\n    return 0\n}|is generic
K0351|fn main() -> i32 {\n    let s: store<i32> = store(-1)\n    return 0\n}|cannot have room for
K0402|fn careful(f: fn(i32) -> i32, n: i32) -> i32 no.alloc {\n    return f(n)\n}\n\nfn one(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    return careful(one, 1) - 1\n}|nothing promises about what this calls
K0201|fn main() -> i32 {\n    let a = 1 let b = 2\n    return a + b\n}|expected end of line, found `let`
K0201|fn main() -> i32 {\n    let a: i32\n    return a\n}|a `let` gives its value where it is written
K0201|fn main() -> i32 {\n    let a = 1\n    return match a {\n        1 -> 1\n        else -> 0\n    }\n}|a `match` arm names a case of an enum, and `else` answers the rest
K0201|fn main() -> i32 {\n    let door: i32? = 1\n    if let 1 = door {\n        return 1\n    }\n    return 0\n}|`if let` names what is held rather than comparing with it
K0201|fn main() -> i32 {\n    let door: i32? = 1\n    if let Some(x) = door {\n        return 1\n    }\n    return 0\n}|`if let` names what an optional holds: `if let held = ...`
K0201|fn next() -> text? {\n    return "x"\n}\n\nfn main() -> i32 {\n    while let "x" = next() {\n        return 1\n    }\n    return 0\n}|`while let` names what is held rather than comparing with it
K0201|fn main() -> i32 {\n    for 1 in [1, 2] {\n        return 1\n    }\n    return 0\n}|a `for` names what it walks over: `for one in ...`
K0201|fn main() -> i32 {\n    let s = 7\n    let t = "[{s:4}]"\n    return len(t)\n}|expected the end of the hole, found `:`
K0201|fn main() -> i32 {\n    let s = 7\n    let t = "{s, s}"\n    return len(t)\n}|expected the end of the hole, found `,`
K0201|fn main() -> i32 {\n    let s = 7\n    let t = "{s s}"\n    return len(t)\n}|a hole holds one value
K0201|fn main() -> i32 {\n    for x, 1 in [1, 2] {\n        return 1\n    }\n    return 0\n}|a `for` names the position first and what it walks over second
K0201|struct P {\n    x i32\n}|a field is written `name: type`
K0201|const N = 1|a `const` is written with its type: `const N: i32 = 1`
K0201|const N: i32|a `const` gives its value where it is written
K0201|fn main() -> i32 {\n    let a = 1\n    return a.0\n}|a field is named, so there is nothing at a position to read
K0201|flags S u8 {\n    A\n}|a flag set says how wide it is: `flags Name: u8 {`
K0203|fn f(a: *i32) -> i32 {\n    return 0\n}|there are no pointers here: what names a slot in a store is `ref<T>`
K0203|fn f(a: (i32, i32)) -> i32 {\n    return 0\n}|there are no tuples here: a `struct` is what holds several things
K0203|fn f(a: 3) -> i32 {\n    return 0\n}|a type is a name, `[T]`, `[T; N]` or `fn(...)`, and `?` after any of them
K0204|fn main() -> i32 {\n    let a = {\n        1\n    }\n    return a\n}|a block is not a value: an `if` gives one with `->`
K0204|fn main() -> i32 {\n    let a = 1\n    let b = 2\n    if a >\n            b {\n        return 1\n    }\n    return 0\n}|a line may end after `>` because a type may
K0204|fn main() -> i32 {\n    let a = 1\n    let b = 2\n    if a\n            > b {\n        return 1\n    }\n    return 0\n}|a line may end after `>` because a type may
K0204|enum Door {\n    Shut\n    Locked(i32)\n}\n\nfn main() -> i32 {\n    let d = Door.Shut\n    match d {\n        Shut -> {\n            return 0\n        }\n        Locked(key) -> {\n            return key\n        }\n    }\n    return 1\n}|an arm that does something is a block with no `->` before it: `Locked(key) {`
K0201|struct P {\n    x: i32\n    y: i32\n}\n\nfn main() -> i32 {\n    let p = P { x: 1, y: 2 }\n    return p.x\n}|a struct is built by position, in the order its fields are declared: `P(...)`
K0201|struct P {\n    x: i32\n    y: i32\n}\n\nfn main() -> i32 {\n    let p = P(x: 1, y: 2)\n    return p.x\n}|nothing is passed by name: `P(...)` takes what it takes in the order it is declared
K0310|fn noon(at: f64) -> f64 {\n    return at\n}\n\nfn main() -> i32 {\n    let quarter = 1.5\n    return i32(noon(quarter))\n}|`quarter` is an `f32` because nothing says otherwise: `let quarter: f64 = ...`
K0310|fn seen(at: u64) -> u64 {\n    return at\n}\n\nfn main() -> i32 {\n    let first = 3 * 4\n    return i32(seen(first))\n}|`first` is an `i32` because nothing says otherwise: `let first: u64 = ...`
K0314|fn main() -> i32 {\n    let half = 0.5\n    let whole: f64 = 2.0\n    return i32(whole * half)\n}|`half` is an `f32` because nothing says otherwise: `let half: f64 = ...`
K0310|import std.io\n\nfn main() -> i32 {\n    io.print(3)\n    return 0\n}|a hole makes text of it
K0201|fn main() -> i32 {\n    let a = 1\n    let b = a > 0 ? 1 : 2\n    return b\n}|there is no ternary here and `?` means optional
K0314|fn main() -> i32 {\n    let a = "x" + "y"\n    return len(a)\n}|a hole joins them
K0345|fn main() -> i32 {\n    let a = if true { 1 } else { 2 }\n    return a\n}|this `if` gives nothing, and both its arms end in a value
K0356|fn note(n: i32) {\n}\n\nfn main() -> i32 {\n    let a = note(1)\n    return 0\n}|this gives nothing back, and a `let` names a value
K0356|fn note(n: i32) {\n}\n\nfn same<T>(x: T) -> T {\n    return x\n}\n\nfn main() -> i32 {\n    same(note(1))\n    return 0\n}|this gives nothing back, and what is passed is a value
K0356|fn note() {\n}\n\nfn named<T>(run: fn() -> T) {\n    let _: T = run()\n}\n\nfn main() -> i32 {\n    named(note)\n    return 0\n}|a `let` names a value, and what gives nothing back is no value
K0356|fn note() {\n}\n\nfn row<T>(run: fn() -> T) -> [T] {\n    return array()\n}\n\nfn main() -> i32 {\n    row(note)\n    return 0\n}|an array holds values, and what gives nothing back is no value
K0356|fn note(n: i32) {\n}\n\nfn main() -> i32 {\n    let a = [note(1)]\n    return len(a)\n}|this gives nothing back, and an array holds values
K0357|fn f() -> void {\n}\n\nfn main() -> i32 {\n    f()\n    return 0\n}|`void` is not a type this language writes
K0345|enum D {\n    A\n    B\n}\n\nfn main() -> i32 {\n    let d = D.A\n    let a = match d {\n        A { 1 }\n        B { 2 }\n    }\n    return a\n}|this `match` gives nothing, and every arm ends in a value
K0302|fn main() -> i32 {\n    let r: ref<i32, i32> = 0\n    return 0\n}|`ref` takes 1 type, and 2 are written here
K0304|struct A {\n    x: i32\n}\n\nstruct A {\n    y: i32\n}\n\nfn main() -> i32 {\n    return 0\n}|`A` is already declared
K0304|enum E {\n    One\n}\n\nenum E {\n    Two\n}\n\nfn main() -> i32 {\n    return 0\n}|`E` is already declared
K0303|enum D {\n    A\n    A\n}\n\nfn main() -> i32 {\n    let d = D.A\n    return 0\n}|case `A` is declared twice in `D`
K0303|flags S: u8 {\n    A\n    A\n}\n\nfn main() -> i32 {\n    let s = S.A\n    return 0\n}|flag `A` is declared twice in `S`
K0307|struct E {\n}\n\nfn main() -> i32 {\n    let e = E()\n    return e.x\n}|`E` has no field `x`
K0309|fn f(a: i32, b: i32) -> i32 {\n    return a + b\n}\n\nfn main() -> i32 {\n    return f(1)\n}|`f` takes 2 arguments, found 1
K0309|fn main() -> i32 {\n    let a: [i32] = array()\n    push(a)\n    return 0\n}|`push` takes 2 arguments, found 1
K0309|enum D {\n    A(i32)\n}\n\nfn main() -> i32 {\n    let d = D.A\n    return 0\n}|`A` carries 1 thing and was named with none
K0309|fn one(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    let f: fn(i32) -> i32 = one\n    return f(1, 2)\n}|expected 1 argument, found 2
K0310|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let p = P(1)\n    p.x = "a"\n    return p.x\n}|this assignment expects `i32`, found `text`
K0310|fn f(a: i32) -> i32 {\n    return a\n}\n\nfn main() -> i32 {\n    return f("x")\n}|`a` expects `i32`, found `text`
K0310|fn main() -> i32 {\n    let n = 1\n    return len(get(n, 0))\n}|`get` works on a store, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    return len(pop(n))\n}|`pop` works on an array, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    push(n, 1)\n    return 0\n}|`push` puts something on an array, found `i32`
K0310|fn main() -> i32 {\n    let n = 1\n    if fit(n, 1) {\n        return 1\n    }\n    return 0\n}|`fit` puts something on an array if there is room, found `i32`
K0310|fn main() -> i32 {\n    let a: [i32] = array()\n    let h = hash(a)\n    return i32(h)\n}|`hash` stands for what compares, and `[i32]` does not
K0310|fn main() -> i32 {\n    return len(1)\n}|`len` counts an array, a store or text, found `i32`
K0310|fn main() -> i32 {\n    let a: [i32] = array("x", 0)\n    return len(a)\n}|a count is an integer, found `text`
K0310|fn f() -> i32 {\n    return\n}\n\nfn main() -> i32 {\n    return f()\n}|this function returns `i32`, so `return` needs a value
K0310|fn f() {\n    return 1\n}\n\nfn main() -> i32 {\n    f()\n    return 0\n}|this function returns nothing, so `return` takes no value
K0310|fn main() -> i32 {\n    let a: [i32] = array()\n    return hash(a) + 0\n}|this return expects `i32`, found `u64`
K0314|fn main() -> i32 {\n    let a: text = "x"\n    let b: text = "y"\n    return len(a % b)\n}|`%` does not apply to `text`
K0314|fn main() -> i32 {\n    let a = 1.0\n    return i32(~a)\n}|`~` does not apply to `f32`
K0314|fn main() -> i32 {\n    let a: i32 = 1\n    let b: i64 = 2\n    return i32(a + b)\n}|`+` needs both sides to have one type, found `i32` and `i64`
K0315|fn main() -> i32 {\n    let v: [i32; 2] = [1, 2]\n    return v[5]\n}|5 is outside 2 of them
K0315|fn main() -> i32 {\n    let a = 1\n    return a[0]\n}|`i32` cannot be indexed
K0317|fn main() -> i32 {\n    let a = 1\n    for x in a {\n        return x\n    }\n    return 0\n}|`for` walks an array, text, a store or a set of bits, found `i32`
K0317|flags S: u8 {\n    A\n    B\n}\n\nfn main() -> i32 {\n    let s = S.A\n    for i, x in s {\n        return i\n    }\n    return 0\n}|a set of bits has no positions to walk by
K0317|struct N {\n    n: i32\n}\n\nfn main() -> i32 {\n    let w: store<N> = store()\n    for i, x in w {\n        return i\n    }\n    return 0\n}|a store has no positions to walk by
K0320|fn main() -> i32 {\n    let v: [i32; 2] = [1, 2, 3]\n    return v[0]\n}|this holds 2 and 3 are written
K0323|fn main() -> i32 {\n    let a = 1\n    while let x = a {\n        return x\n    }\n    return 0\n}|`while let` opens an optional, found `i32`
K0332|enum D {\n    A\n    B\n}\n\nfn main() -> i32 {\n    let d = D.A\n    return match d {\n        A -> 0\n        A -> 1\n        B -> 2\n    }\n}|this arm is already answered above
K0363|fn pair<A>(a: A, b: A) -> i32 {\n    return 1\n}\n\nfn main() -> i32 {\n    return pair(1, "x")\n}|two arguments disagree about what `A` is
K0363|fn pair<A>(a: A, b: A) -> i32 {\n    return 1\n}\n\nfn main() -> i32 {\n    return pair(1, "x")\n}|this one makes it `i32`
K0329|fn pick(a: i32, b: i32) -> i32 {\n    return 0\n}\n\nfn pick(a: f32, b: f32) -> i32 {\n    return 1\n}\n\nfn pick(a: f64, b: f64) -> i32 {\n    return 2\n}\n\nfn pick(a: u8, b: u8) -> i32 {\n    return 3\n}\n\nfn pick(a: u16, b: u16) -> i32 {\n    return 4\n}\n\nfn pick(a: u32, b: u32) -> i32 {\n    return 5\n}\n\nfn pick(a: u64, b: u64) -> i32 {\n    return 6\n}\n\nfn pick(a: i8, b: i8) -> i32 {\n    return 7\n}\n\nfn pick(a: i16, b: i16) -> i32 {\n    return 8\n}\n\nfn pick(a: text) -> i32 {\n    return 99\n}\n\nfn main() -> i32 {\n    return pick(true)\n}|this one takes (text)
K0329|fn pick(n: i32) -> i32 {\n    return 1\n}\n\nfn pick(n: f32) -> i32 {\n    return 1\n}\n\nfn pick(n: f64) -> i32 {\n    return 1\n}\n\nfn pick(n: u8) -> i32 {\n    return 1\n}\n\nfn pick(n: u16) -> i32 {\n    return 1\n}\n\nfn pick(n: u32) -> i32 {\n    return 1\n}\n\nfn pick(n: u64) -> i32 {\n    return 1\n}\n\nfn pick(n: i8) -> i32 {\n    return 1\n}\n\nfn pick(n: i16) -> i32 {\n    return 1\n}\n\nfn pick(n: i64) -> i32 {\n    return 1\n}\n\nstruct Named {\n    name: text\n}\n\nfn box<T>(x: T) -> i32 {\n    let all = 0\n    for name, value in fields(x) {\n        all += pick(value)\n    }\n    return all\n}\n\nfn main() -> i32 {\n    return box(Named("a"))\n}|this copy was asked for here
K0363|struct Pair<A> {\n    a: A\n    b: A\n}\n\nfn main() -> i32 {\n    let p = Pair(1, "x")\n    return 0\n}|two fields disagree about what `A` is
K0343|struct Box<T> {\n    it: T\n}\n\nfn main() -> i32 {\n    let b = Box()\n    return 0\n}|what `T` is here cannot be told from what this is built with
K0343|struct Holder<Held> {\n    it: Held\n}\n\nfn main() -> i32 {\n    let h = Holder()\n    return 0\n}|what tells `Held` is what is passed, or where the value is going
K0343|fn only<T>(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    return only(1)\n}|what `T` is here cannot be told from what was passed
K0351|fn main() -> i32 {\n    return len(slice("abc", 0, -1))\n}|a piece of text cannot be -1 bytes long
K0352|fn main() -> i32 {\n    let a: [i32] = array()\n    return a[-1]\n}|an index is nought or more, and -1 is not
K0307|fn main() -> i32 {\n    let n = 1\n    return n.x\n}|`i32` has no fields
K0307|struct Thing {\n    n: i32\n}\n\nfn main() -> i32 {\n    let s: store<Thing> = store()\n    let a = add(s, Thing(1))\n    for t in s {\n        return t.n\n    }\n    return 0\n}|read what it names with `get` and take `n` off that
K0307|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let p: P? = P(1)\n    return p.x\n}|take what it holds out with `if let`
K0314|fn main() -> i32 {\n    let a: i32? = 1\n    return a + 1\n}|take what it holds out with `if let`
K0314|fn main() -> i32 {\n    let a: i32? = 1\n    return a % 2\n}|take what it holds out with `if let`
K0314|fn main() -> i32 {\n    let a: i32? = 1\n    return a & 2\n}|take what it holds out with `if let`
K0310|fn f(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    let a: i32? = 1\n    return f(a)\n}|take what it holds out with `if let`
K0310|fn main() -> i32 {\n    let a: [i32]? = [1]\n    return len(a)\n}|take what it holds out with `if let`
K0317|fn main() -> i32 {\n    let a: [i32]? = [1]\n    for x in a {\n        return x\n    }\n    return 0\n}|take what it holds out with `if let`
K0315|fn main() -> i32 {\n    let a: [i32]? = [1]\n    return a[0]\n}|take what it holds out with `if let`
K0351|fn main() -> i32 {\n    let a: [i32] = array(-1, 0)\n    return len(a)\n}|an array cannot have -1 elements
K0314|fn main() -> i32 {\n    let a = "x"\n    return len(-a)\n}|`-` does not apply to `text`
K0314|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let a = P(1)\n    let b = P(2)\n    if a < b {\n        return 1\n    }\n    return 0\n}|there are as many orders as fields, so write the one you mean: `fn(P, P) -> bool`, handed to what sorts
K0314|enum Door {\n    Shut\n    Open\n}\n\nfn main() -> i32 {\n    let a = Door.Shut\n    let b = Door.Open\n    if a < b {\n        return 1\n    }\n    return 0\n}|a case is a name rather than a place in a line; `match` on it, or carry the number you mean
K0314|fn main() -> i32 {\n    let a = true\n    let b = false\n    if a < b {\n        return 1\n    }\n    return 0\n}|one of two is not an order; `!a && b` is the one somebody usually means
K0314|fn main() -> i32 {\n    let a: [i32] = array()\n    let b: [i32] = array()\n    if a < b {\n        return 1\n    }\n    return 0\n}|walk them and compare what they hold
K0326|fn main() -> i32 {\n    let x: i8 = 300\n    return i32(x)\n}|300 does not fit in `i8`
K0326|fn main() -> i32 {\n    let x: u8 = -1\n    return i32(x)\n}|`u8` holds no negative numbers
K0326|fn main() -> i32 {\n    let n = 2\n    let v: [i32; n] = [1, 2]\n    return v[0]\n}|a count is a number or a constant that is one
K0326|fn main() -> i32 {\n    let v: [i32; nope.N] = [1]\n    return v[0]\n}|reads no module called `nope`
K0326|const NAME: text = "x"\n\nfn main() -> i32 {\n    let v: [i32; NAME] = [1]\n    return v[0]\n}|is a constant and not a number
K0326|fn wide() -> i32 {\n    return 2\n}\n\nconst N: i32 = wide()\n\nfn main() -> i32 {\n    let v: [i32; N] = [1, 2]\n    return v[0]\n}|this count is not worked out where it is written
K0333|enum D {\n    A\n    B\n}\n\nfn main() -> i32 {\n    let d = D.A\n    return match d {\n        A -> 0\n    }\n}|this `match` does not answer `B`
K0401|fn grow() -> i32 no.alloc {\n    let xs: [i32] = array()\n    let ys: [i32] = array()\n    push(xs, 1)\n    return len(xs) + len(ys)\n}\n\nfn main() -> i32 {\n    return grow()\n}|and here: `push` grows what it is given
K0401|fn grow() -> i32 no.alloc {\n    let a0: [i32] = array()\n    let a1: [i32] = array()\n    let a2: [i32] = array()\n    let a3: [i32] = array()\n    let a4: [i32] = array()\n    let a5: [i32] = array()\n    let a6: [i32] = array()\n    let a7: [i32] = array()\n    let a8: [i32] = array()\n    let a9: [i32] = array()\n    let a10: [i32] = array()\n    let a11: [i32] = array()\n    return len(a0)\n}\n\nfn main() -> i32 {\n    return grow()\n}|and here, and 4 more places
K0333|enum D {\n    A\n    B\n    C\n}\n\nfn main() -> i32 {\n    let d = D.A\n    return match d {\n        A -> 0\n    }\n}|does not answer `B`, `C`
K0333|enum D {\n    A\n    B\n    C\n    D\n    E\n    F\n    G\n    H\n    I\n    J\n}\n\nfn main() -> i32 {\n    let d = D.A\n    return match d {\n        A -> 0\n    }\n}|`I` and 1 more
K0344|fn main() -> i32 {\n    let b = 'ab'\n    return i32(b)\n}|a byte literal holds one byte, and this is 2
K0344|fn main() -> i32 {\n    let b = ''\n    return i32(b)\n}|a byte literal holds one byte
K0326|const N: i32 = 2000000000\n\nfn main() -> i32 {\n    let v: [i64; N] = [1]\n    return i32(v[0])\n}|an array of that many has no size: 2000000000
K0344|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let a = P\n    return 0\n}|`P` is a type, and this wants a value
K0344|struct Box<T> {\n    it: T\n}\n\nfn main() -> i32 {\n    let b = Box\n    return 0\n}|a copy is made from what is passed
K0333|enum Four {\n    C0\n    C1\n    C2\n    C3\n}\n\nfn main() -> i32 {\n    let a = Four.C0\n    return match a, a, a, a, a {\n        _, _, _, _, _ -> 0\n    }\n}|combinations to answer, which is more than
K0201|fn main() -> i32 {\n    let v: [i32; -1] = [1]\n    return v[0]\n}|how many there are is more than nought
K0201|fn main() -> i32 {\n    let v: [i32; "a"] = [1]\n    return v[0]\n}|write how many there are, or the name of a constant that is one
K0207|fn main() -> i32 {\n    let s = "a{}b"\n    return len(s)\n}|write what fills it
K0310|fn main() -> i32 {\n    let a: i32 = 1\n    let b: i32?? = a\n    if let inner = b {\n        if let n = inner {\n            return n\n        }\n    }\n    return 0\n}|a value becomes an optional once
K0310|fn main() -> i32 {\n    let n = 1\n    room(n, 8)\n    return 0\n}|`room` makes room in an array or a store
K0310|fn main() -> i32 {\n    let s: store<i32> = store(1.5)\n    return 0\n}|a count is an integer, found `f32`
K0310|fn main() -> i32 {\n    let t = "abc"\n    let at = "x"\n    let s = slice(t, at, 1)\n    return len(s)\n}|`from` expects `i32`, found `text`
K0310|fn main() -> i32 {\n    let t = "abc"\n    let at = "x"\n    let s = rest(t, at)\n    return len(s)\n}|`at` expects `i32`, found `text`
K0310|fn main() -> i32 {\n    let t = "abc"\n    let n = 1\n    if matches(t, 0, n) {\n        return 1\n    }\n    return 0\n}|`needle` expects `text`, found `i32`
K0310|fn main() -> i32 {\n    let t = "abc"\n    let at = "x"\n    if matches(t, at, "b") {\n        return 1\n    }\n    return 0\n}|`at` expects `i32`, found `text`
K0314|fn main() -> i32 {\n    let a = true << 1\n    return 0\n}|`<<` does not apply to `bool`
K0314|fn main() -> i32 {\n    let xs: [i32] = array()\n    let ys: [i32] = array()\n    if xs == ys {\n        return 1\n    }\n    return 0\n}|`==` does not apply to `[i32]`
K0314|fn main() -> i32 {\n    let a = true % true\n    return 0\n}|`%` does not apply to `bool`
K0314|fn main() -> i32 {\n    let a = true\n    a += true\n    return 0\n}|`+=` does not apply to `bool`
K0344|fn main() -> i32 {\n    let b = '\\u{e9}'\n    return i32(b)\n}|a byte literal holds one byte
K0367|fn each(xs: [i32], body: block(i32)) {\n    for x in xs {\n        body(x)\n    }\n}\n\nfn main() -> i32 {\n    let f = each\n    return 0\n}|`each` takes a block, so it is written into where it is called
REFUSED

# Arithmetic on what has no order. The four suggestions above are about an
# order, and `+`, `-`, `*`, `/` and `%` on a struct, a case, a run or a `bool`
# were told to write one: a comparison function for two `P`, or to walk two
# arrays and compare them. Each is refused for the operator, and none of them
# is told about an order.
while IFS='|' read -r body words; do
    printf '%b\n' "$body" > "$scratch"/refused/unordered.kest
    refused=$("$kest" check "$scratch"/refused/unordered.kest 2>&1 </dev/null)
    case "$refused" in
    *"orders as fields"* | *"a place in a line"* | *"compare what they hold"* | \
        *"not an order"*)
        complain "check: arithmetic was told about an order: \
\`$(printf '%s\n' "$refused" | grep -m1 '\^ ')\`"
        ;;
    *"K0314"*"$words"*) ;;
    *)
        complain "check: arithmetic on what has no order said \
\`$(printf '%s' "$refused" | grep '^error' | head -1)\`"
        ;;
    esac
done <<'UNORDERED'
struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    let a = P(1)\n    let b = P(2)\n    let c = a + b\n    return c.x\n}|`+` does not apply to `P`
fn main() -> i32 {\n    let v = vec2(1.0, 2.0) % vec2(1.0, 1.0)\n    return i32(v.x)\n}|`%` does not apply to `vec2`
enum Door {\n    Shut\n    Open\n}\n\nfn main() -> i32 {\n    let c = Door.Shut - Door.Open\n    return 0\n}|`-` does not apply to `Door`
fn main() -> i32 {\n    let a: [i32] = array()\n    let b: [i32] = array()\n    let c = a * b\n    return len(c)\n}|`*` does not apply to `[i32]`
fn main() -> i32 {\n    let c = true / false\n    return 0\n}|`/` does not apply to `bool`
UNORDERED

# A `[T; N]` a literal makes too big, which is said at the literal, and what is
# said after it is said about the same file. The element is the literal's when
# the one written is not known, so two of 32768 bytes are 65536; it was sized
# with no place, so the K0327 had no file or line, and the file the checker
# reported into was left unset, so the K0310 on the next line had none either.
printf 'fn pair(d: [i64; 4096]) -> i32 {\n    let p: [Nope; 2] = [d, d]\n    let m: i32 = true\n    return len(p) + m\n}\n\nfn main() -> i32 {\n    return 0\n}\n' \
    > "$scratch"/refused/sized.kest
refused=$("$kest" check "$scratch"/refused/sized.kest 2>&1 </dev/null)
if ! printf '%s\n' "$refused" | grep -A1 '^error\[K0327\]' |
    grep -q -- '--> .*/sized.kest:2:'; then
    complain "check: a literal too big was not said at its line"
    printf '%s\n' "$refused" | sed 's/^/    /' | head -12
fi
if ! printf '%s\n' "$refused" | grep -A1 '^error\[K0310\]' |
    grep -q -- '--> .*/sized.kest:3:'; then
    complain "check: what was said after a literal too big had no file"
    printf '%s\n' "$refused" | sed 's/^/    /' | head -12
fi

# A `match` over two enums whose case names are long, which answers one of the
# four combinations. Each combination it leaves was written into 128 bytes and
# the list into 240, so the first was named with its second case cut to
# `BravoBravoBravoBravoBravo`, a case `Two` does not have, and the other two
# were counted as "2 more". Every one is named whole.
alpha=$(printf 'Alpha%.0s' $(seq 20))
bravo=$(printf 'Bravo%.0s' $(seq 20))
printf 'enum One {\n    %s\n    Short\n}\n\nenum Two {\n    %s\n    Small\n}\n\nfn main() -> i32 {\n    let a = One.Short\n    let b = Two.Small\n    return match a, b {\n        Short, Small -> 0\n    }\n}\n' \
    "$alpha" "$bravo" > "$scratch"/refused/long.kest
refused=$("$kest" check "$scratch"/refused/long.kest 2>&1 </dev/null)
case "$refused" in
*"K0333"*"does not answer \`$alpha, $bravo\`, \`$alpha, Small\`, \`Short, $bravo\`"*) ;;
*)
    complain "check: a match over long case names said \`$(printf '%s' "$refused" | head -1)\`"
    ;;
esac

# A backslash with nothing after it on its line or in its file, in a string or a
# byte, which is no escape. It was read as one: at the end of a file the token
# ran a byte past it, and `lex --json` wrote that byte into the token's text as
# `\u0000`; at the end of a line the line break was taken into the string and
# into the message about it, which `K0103` said with the break inside its
# quotes. The first is what a fuzz run over the lexer found, cut down.
printf 'fn main() -> i32 {\n    let a = " e\\' >"$scratch"/refused/ends.kest
ended=$("$kest" lex --json "$scratch"/refused/ends.kest 2>&1 </dev/null)
case "$ended" in
*'\u0000'*)
    complain "lex: a string ending the file with a backslash ran past the file"
    ;;
esac
ended=$("$kest" check "$scratch"/refused/ends.kest 2>&1 </dev/null)
case "$ended" in
*K0103*)
    complain "check: a backslash ending the file was read as an escape"
    ;;
esac
# And the same where lines end `\r\n`, which the lexer reads: the carriage
# return is the end of the line, not an escape and not a byte of the text.
for ending in 'let a = " e\\\n' "let b = '\\\\\n" 'let a = " e\\\r\n' \
              "let b = '\\\\\r\n" 'let a = " e\r\n' "let b = 'a\r\n"; do
    case "$ending" in
    *'\r\n') line='\r\n' ;;
    *) line='\n' ;;
    esac
    printf "%b" "fn main() -> i32 {$line    $ending    return 0$line}$line" \
        >"$scratch"/refused/ends.kest
    ended=$("$kest" check "$scratch"/refused/ends.kest 2>&1 </dev/null)
    case "$ended" in
    *K0103* | *K0109*)
        complain "check: a line ending a string or byte was read as part of \
it: \`$(printf '%s' "$ended" | grep -m 1 -e K0103 -e K0109)\`"
        ;;
    *K0101* | *K0106*) ;;
    *)
        complain "check: a string or byte left open at the end of a line did \
not say so"
        ;;
    esac
done

# And a nought byte, which the lexer reads as the end of its input: between two
# declarations, in a string, in a comment and between two tokens. Everything
# after it went unread: `check` came back 0 over a function that does not
# compile, and `fmt -w` wrote the file back without the rest. A fuzz run over
# the formatter found it in a comment. Each has to say `K0108` and come back 1,
# and `fmt -w` has to leave the file as it was, byte for byte. So does a control
# character, which is not on the screen either.
while IFS='|' read -r named body; do
    printf '%b' "$body" >"$scratch"/refused/nought.kest
    cp "$scratch"/refused/nought.kest "$scratch"/refused/nought.was
    nought=$("$kest" check "$scratch"/refused/nought.kest 2>&1 </dev/null)
    nought_was=$?
    case "$nought_was:$nought" in
    1:*K0108*) ;;
    *)
        complain "check: $named came back $nought_was without saying K0108"
        ;;
    esac
    "$kest" fmt -w "$scratch"/refused/nought.kest >/dev/null 2>&1 </dev/null
    if ! cmp -s "$scratch"/refused/nought.kest "$scratch"/refused/nought.was; then
        complain "fmt -w: $named was written over"
    fi
done <<'NOUGHT'
a nought between declarations|fn main() -> i32 {\n    return 0\n}\n\0\nfn broken() -> i32 {\n    return nothing_at_all\n}\n
a nought in a string|fn main() -> i32 {\n    let s = "a\0b"\n    return 0\n}\n
a nought in a comment|fn main() -> i32 {\n    // a\0b\n    return 0\n}\n
a nought between tokens|fn main() -> i32 {\n    let a = 1 \0 + 2\n    return a\n}\n
a control character in a comment|fn main() -> i32 {\n    // a\017b\n    return 0\n}\n
NOUGHT
# And what the formatter writes back other than as it was written, which `fmt`
# now holds to the words the file holds: brackets the tree does not need,
# outside a string's hole and inside one, and the spaces in a hole. Each is
# formatted, not refused as a fault in the formatter.
printf 'fn main() -> i32 {\n    let x = (1 + 2)\n    let s = "{(x)} { x  +  1 }"\n    return x\n}\n' \
    >"$scratch"/refused/reprinted.kest
reprinted=$("$kest" fmt "$scratch"/refused/reprinted.kest 2>&1 </dev/null)
case "$?:$reprinted" in
0:*'let x = 1 + 2'*'"{x} {x + 1}"'*) ;;
*)
    complain "fmt: brackets and spaces it writes back otherwise were refused: \
\`$(printf '%s' "$reprinted" | head -1)\`"
    ;;
esac

# And the one a command is refused for rather than a file: `call` with nothing
# to call.
cat > "$scratch"/refused/calling.kest <<'KEST'
fn main() -> i32 {
    return 0
}
KEST
nothing_named=$("$kest" call "$scratch"/refused/calling.kest 2>&1 </dev/null)
case "$nothing_named" in
*"K0626"*"no function to call"*) ;;
*)
    complain "check: \`call\` with no function said \
\`$(printf '%s' "$nothing_named" | head -1)\`"
    ;;
esac

# And the ones a command is refused for before there is a file at all: a
# mistake in the words themselves. These were bare sentences with no code and
# no JSON, so a run asked for JSON answered with a status and an empty stream.
# Each is asked in both forms, because the whole of what was wrong with them
# was that one of the two said nothing.
# And no words at all, which is the one of the seven with no `--json` to it:
# `--json` is a word, and there are none.
nothing_typed=$("$kest" 2>&1 </dev/null)
case "$nothing_typed" in
*"K0649"*"there is no command in what was typed"*) ;;
*)
    complain "check: \`kest\` with nothing after it said \
\`$(printf '%s' "$nothing_typed" | head -1)\`"
    ;;
esac

# The words each of them is refused with as well as the code, because `K0649`
# says seven things and a check that reads only the code reads none of them.
#
# How many events this command will lend is read out of the source rather than
# written here, and the whole sentence is asked for rather than the front of it.
# Stopping at `between 0 and` would let a refusal that stopped saying how many
# go on passing, as the check that holds the language's own ceilings knows.
most_events=$(sed -n 's/^#define MAX_EVENTS \([0-9][0-9]*\)$/\1/p' src/main.c)
if [ -z "$most_events" ]; then
    complain "check: \`MAX_EVENTS\` is not a number in src/main.c, so how many \
events a run may ask for is held to nothing"
fi
for asking in "nonsense@unknown command \`nonsense\`" \
        "check@\`check\` needs a file" \
        "fmt@\`fmt\` needs a file" \
        "tick $scratch/refused/calling.kest 2x@\`2x\` is not a number of events" \
        "tick $scratch/refused/calling.kest 99999999999@an event count is between 0 and $most_events" \
        "tick $scratch/refused/calling.kest 1,2 3@takes one count, and was given \`3\` as well" \
        "tick $scratch/refused/calling.kest 1,x@\`1,x\` is not a list of events" \
        "check --room@\`--room\` says how much, and there is nothing after it" \
        "check --room 4X $scratch/refused/calling.kest@\`4X\` is not an amount of room" \
        "check --room -1 $scratch/refused/calling.kest@\`-1\` is not an amount of room" \
        "check --fuel -100 $scratch/refused/calling.kest@\`-100\` is not a number of instructions"; do
    words=${asking%%@*}
    refused_with=${asking#*@}
    answered=$("$kest" $words 2>&1 </dev/null)
    case "$answered" in
    *"K0649"*"$refused_with"*) ;;
    *)
        complain "check: \`kest $words\` said \
\`$(printf '%s' "$answered" | head -1)\`"
        ;;
    esac
    # And the same words with `--json`, where the object is on the standard
    # output because that is where a tool is reading.
    answered=$("$kest" $words --json 2>/dev/null </dev/null)
    case "$answered" in
    '{"schema":'*',"diagnostics":[{"severity":"error","code":"K0649"'*) ;;
    *)
        complain "check: \`kest $words --json\` wrote \
\`$(printf '%s' "$answered" | head -1)\`"
        ;;
    esac
done

mkdir -p "$scratch"/room
cat > "$scratch"/room/hungry.kest <<'KEST'
fn main() -> i32 {
    let xs: [i64] = array()
    let n: i64 = 0
    while n < 2000000 {
        push(xs, n)
        n += 1
    }
    return len(xs) - 2000000
}
KEST

# What is after `--` is the program's rather than this command's, which is the
# one option here that changes what a program sees rather than what this command
# does. `std.os` is what a program asks for it through, and a host that binds
# none of those doors is a host a program that wants them is refused by.
#
# One line holding both halves of the answer -- how many there are and what they
# are -- because a program handed the right count and the wrong words is a
# program whose arguments went somewhere else.
mkdir -p "$scratch"/given
cat > "$scratch"/given/asking.kest <<'KEST'
module asking

import std.io
import std.os
import std.text

fn main() -> i32 {
    io.print("{os.argCount()}:{text.join(os.args(), " ")}")
    if os.exists("/definitely/not/a/file/anywhere") {
        return 1
    }
    return 0
}
KEST
for handing in "-- alpha beta@2:alpha beta" "@0:"; do
    given=${handing%@*}
    wanted=${handing#*@}
    # Unquoted on purpose: what is being handed over is a list of words.
    handed=$("$kest" run "$scratch"/given/asking.kest $given 2>&1 </dev/null)
    case "$handed" in
    "$wanted"*) ;;
    *)
        complain "run: \`--\` hands a program its own words and one given \
\`$given\` said \`$(printf '%s' "$handed" | head -1)\` rather than \`$wanted\`"
        ;;
    esac
    printf '%s\n' "$handed" >> "$scratch"/said
done

# A file holding a zero byte is read as the bytes it holds. Text carries its
# length and a zero is a character of it, and the file doors of this command
# line and of the host the C backend writes both answered `none` for such a
# file, which is what a file that is not there answers: a program could not
# read back what it had just written. Both engines, each in a room of its own,
# because each writes the file where it runs.
mkdir -p "$scratch"/zeroed/run "$scratch"/zeroed/built
cat > "$scratch"/zeroed/inside.kest <<'KEST'
module inside

import std.os

fn main() -> i32 {
    if !os.write("kest-zero-inside.txt", "a\0b") {
        return 1
    }
    if let back = os.read("kest-zero-inside.txt") {
        if back != "a\0b" {
            return 3
        }
        return 0
    }
    return 2
}
KEST
zero_ran=$(cd "$scratch"/zeroed/run &&
           "$kest" run ../inside.kest >/dev/null 2>&1 </dev/null
           echo $?)
zero_built=$(cd "$scratch"/zeroed/built &&
             "$kest" build --release ../inside.kest >/dev/null 2>&1 \
                 </dev/null &&
             ./inside >/dev/null 2>&1 </dev/null
             echo $?)
if [ "$zero_ran" != 0 ] || [ "$zero_built" != 0 ]; then
    complain "run: a file holding a zero byte, written and read back, \
answered $zero_ran run and $zero_built compiled to C rather than 0"
fi

# And the ceiling this command line can be given, which is the one wall between
# a broken compiler and the machine it is running on. Two ways to cross it and
# a different sentence for each: one where there was not enough to begin with,
# where the arena that would have said so was never made, and one where a build
# was under way and the allocation that crossed it is worth a number.
cramped=$("$kest" check --room 1 "$scratch"/room/hungry.kest 2>&1 </dev/null)
case "$cramped" in
*"K0658"*"is not enough to begin reading a program"*) ;;
*)
    complain "check: \`--room 1\` said \`$(printf '%s' "$cramped" | head -1)\`"
    ;;
esac
printf '%s\n' "$cramped" >> "$scratch"/said
# Three rungs rather than one, because a ceiling is crossed in three places and
# only one of them is the arena the ceiling is written on: the file is written
# down in the build's own arena, read into an arena of its own, and parsed into
# a third. A rung that stops at the first says nothing about the two under it,
# and the two under it said the machine had run out when nothing of the kind
# had happened.
#
# Walked rather than three numbers written here. Where each place is crossed
# moves with everything the build writes down before it gets there, the path
# of the file included, and the rungs this was once -- 1000, 2000 and 4000 --
# stepped clean over the reading arena whenever the gate ran from a room
# nested under `/tmp`: that place was the 1956 bytes from 2020 on, and a net
# with a hole in it said so on no rung at all. What does not move is how wide
# a place is, which is the block asked for there, and reading this file asks
# for nearly two thousand. So the ceiling goes up a quarter of a kilobyte at a
# time from nothing to where the file fits, and lands in every place wherever
# the path has pushed it. A megabyte still refused is a walk with no end,
# and is said as what the last rung said.
how_much=0
while :; do
    how_much=$((how_much + 256))
    if cramped=$("$kest" check --room $how_much "$scratch"/room/hungry.kest \
        2>&1 </dev/null); then
        break
    fi
    case "$cramped" in
    *"K0658"*"bytes it was given"* | \
    *"K0658"*"is not enough to begin reading a program"*)
        printf '%s\n' "$cramped" >> "$scratch"/said
        [ $how_much -lt 1048576 ] && continue
        ;;
    esac
    complain "check: \`--room $how_much\` said \
\`$(printf '%s' "$cramped" | head -1)\`"
    break
done
# And under `--json`, because the run that ran out is written out where the
# list is written rather than made and put in it, and that is two places.
# Which of the two sentences a thousand bytes gets depends on how long the path
# to this room is, so what is held is the refusal and its ceiling.
cramped=$("$kest" check --room 1000 --json "$scratch"/room/hungry.kest \
    2>/dev/null </dev/null)
case "$cramped" in
*'"code":"K0658"'*'1000 bytes it was given'*) ;;
*)
    complain "check: \`--room 1000 --json\` wrote \
\`$(printf '%s' "$cramped" | head -1)\`"
    ;;
esac
# And that the ceiling reaches the heap the program runs on as well as the
# reading of it, which is the whole of what one number covers: the same program
# under a ceiling it fits in runs, and under one it does not is refused at the
# line that asked rather than at the machine.
hungry=$("$kest" run --room 700K "$scratch"/room/hungry.kest 2>&1 </dev/null)
case "$hungry" in
*"K0617"*"bytes it was given"*) ;;
*)
    complain "check: a program run under \`--room\` that wants more heap than \
it was given said \`$(printf '%s' "$hungry" | head -1)\`"
    ;;
esac
printf '%s\n' "$hungry" >> "$scratch"/said
if ! "$kest" run --room 64M "$scratch"/room/hungry.kest >/dev/null 2>&1; then
    complain "check: a program run under a ceiling it fits in was refused"
fi

# And an answer longer than the command keeps for its own words: written out of
# what the program did not use, and refused where that is too little as well.
cat > "$scratch"/room/long.kest <<'KEST'
fn long() -> text {
    return text(array(100000, u8(65)))
}
KEST
answered=$("$kest" call --room 1M "$scratch"/room/long.kest long 2>&1 \
    </dev/null | wc -c)
if [ "$answered" -ne 100001 ]; then
    complain "call: of an answer of 100001 bytes under a megabyte, $answered \
were written"
fi
if unsaid=$("$kest" call --room 320K "$scratch"/room/long.kest long 2>&1 \
    </dev/null); then
    complain "call: an answer there was no room to write ended with nothing"
fi
case "$unsaid" in
*"K0658"*"are left of what this command was given"*) ;;
*)
    complain "call: an answer there was no room to write said \
\`$(printf '%s' "$unsaid" | head -c 200)\`"
    ;;
esac
printf '%s\n' "$unsaid" >> "$scratch"/said

# And a file the one form could not be written into, which is not a file that
# is in the wrong form: the object for it says `false` either way, so what
# happened is said beside it or nowhere.
mkdir -p "$scratch"/refused/sealed
printf 'fn  main( ) -> i32 {\n  return 0\n}\n' > "$scratch"/refused/sealed/badly.kest
# `fmt -w` writes beside the file and renames over it, so a directory standing
# where that file goes is a write nothing can make -- which is what this needs,
# because a run as the owner of everything can write through any permission.
mkdir -p "$scratch"/refused/sealed/badly.kest.kest-fmt
for form in "" "--json"; do
    sealed=$("$kest" fmt -w $form "$scratch"/refused/sealed/badly.kest 2>&1 \
        </dev/null)
    case "$sealed" in
    *"K0706"*) ;;
    *)
        complain "check: \`fmt -w $form\` where it cannot write said \
\`$(printf '%s' "$sealed" | head -1)\`"
        ;;
    esac
done
rmdir "$scratch"/refused/sealed/badly.kest.kest-fmt

# And the one that takes two files: a name is reachable from a module this file
# asked for, so being told it is not needs a module that was loaded by somebody
# else. The helper imports `std.text` and the program names `text` without
# asking for it.
mkdir -p "$scratch"/refused/asking
cat > "$scratch"/refused/asking/helper.kest <<'KEST'
module asking.helper

import std.text

fn wide(word: text) -> i32 no.alloc {
    return text.chars(word)
}
KEST
cat > "$scratch"/refused/asking/main.kest <<'KEST'
module asking.main

import asking.helper

fn main() -> i32 {
    return text.chars("a") + helper.wide("b")
}
KEST
unasked=$("$kest" check "$scratch"/refused/asking/main.kest 2>&1 </dev/null)
case "$unasked" in
*"K0325"*"does not import"*) ;;
*)
    complain "check: a name from a module this file did not ask for said \
\`$(printf '%s' "$unasked" | head -1)\`"
    ;;
esac

# And the refusals a program meets while it runs, or when a command asks it for
# something it has not got. These need a program that runs rather than one that
# is refused, so each says which command reaches it.
#
# The last nine are one sentence each that the machine can say and nothing had
# ever made it say. A code is asked for by something; a code the machine says
# in more than one place is asked for at one of them, and the others are
# reached by nothing -- an unsigned divide by nought, a shift by a negative
# count in each of its three widths, three walks over text that begin past the
# end of it, and a count of less than nothing for an array and for a store.
while IFS='|' read -r code command body words; do
    printf '%b\n' "$body" > "$scratch"/refused/running.kest
    # The file comes between the command and whatever the command is given, so
    # a command that takes a name carries it after the file rather than before.
    given=${command#* }
    [ "$given" = "$command" ] && given=""
    # shellcheck disable=SC2086
    ran=$("$kest" ${command%% *} "$scratch"/refused/running.kest $given \
          2>&1 </dev/null)
    printf '%s\n' "$ran" >> "$scratch"/said
    case "$ran" in
    *"$code"*"$words"*) ;;
    *)
        complain "$command: $code said \`$(printf '%s' "$ran" | head -1)\`"
        ;;
    esac
    # And the same thing asked here, because the one program in this tree that
    # reached it is on this table: a constant that cannot be worked out is
    # refused where it is declared, and every use of it used to leave a hole
    # where a value belongs.
    emitted=$("$kest" emit "$scratch"/refused/running.kest 2>&1 </dev/null)
    case "$emitted" in
    *"which is a fault in the compiler"*)
        complain "emit: $code made this compiler say the fault was its own"
        ;;
    esac
done <<'RUNNING'
K0506|check|extern fn Host.now() -> i32 no.alloc\n\nfn main() -> i32 {\n    return 0\n}|no host is asked for it
K0504|emit|const N: i32 = M + 1\nconst M: i32 = N + 1\n\nfn main() -> i32 {\n    return N\n}|`N` is not worked out where it is written
K0504|emit|const BIG: i32 = 2147483647 + 1\n\nfn main() -> i32 {\n    return BIG\n}|this does not fit in `i32`
K0504|emit|const LEAST: i64 = -9223372036854775807 - 1\nconst FLIPPED: i64 = LEAST / -1\n\nfn main() -> i32 {\n    return i32(FLIPPED % 7)\n}|this does not fit in `i64`
K0504|emit|const BYTE: u8 = u8(300)\n\nfn main() -> i32 {\n    return i32(BYTE)\n}|this does not fit in `u8`
K0504|emit|const GONE: i32 = 1 << 32\n\nfn main() -> i32 {\n    return GONE\n}|a shift as far as the width of its type or further
K0504|emit|const LEAST: i8 = -128\nconst UP: i8 = -LEAST\n\nfn main() -> i32 {\n    return i32(UP)\n}|this does not fit in `i8`
K0508|check|const N: i32 = 1\n\nfn main() -> i32 {\n    return 0\n}|nothing in this program reads
K0509|check|struct P {\n    x: i32\n}\n\nfn main() -> i32 {\n    return 0\n}|nothing in this program names
K0511|check|import std.sort\n\nfn main() -> i32 {\n    return 0\n}|nothing in this file writes
K0513|check|fn spare<T: orders>(a: T) -> i32 no.alloc {\n    return 1\n}\n\nfn main() -> i32 {\n    return spare(1) - 1\n}|nothing in this body orders
K0514|check|fn main() -> i32 {\n    return i32(f64(1.0 / 3.0))\n}|this is worked out in `f32` and only then made an `f64`
K0512|check|fn first(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    let spare = 5\n    return first(1)\n}|nothing in this body reads
K0512|check|fn held(n: i32) -> i32? no.alloc {\n    return n\n}\n\nfn main() -> i32 {\n    if let there = held(1) {\n        return 1\n    }\n    return 0\n}|ask whether it holds anything instead
K0512|check|fn main() -> i32 {\n    let xs: [i32] = array()\n    push(xs, 7)\n    let total = 0\n    for at, one in xs {\n        total += one\n    }\n    return total\n}|binds no position
K0308|check|fn size() -> i32 no.alloc {\n    return 3\n}\n\nfn main() -> i32 {\n    let size = 2\n    return size()\n}|this file calls something else by that name
K0310|check|fn len(xs: [i32]) -> i32 no.alloc {\n    return 99\n}\n\nfn main() -> i32 {\n    return len(3)\n}|this file calls something else by that name
K0306|check|import std.vec\n\nfn main() -> i32 {\n    let d = vec.dot(vec.Vec2(1.0, 0.0), vec.Vec2(1.0, 0.0))\n    return i32(round(d))\n}|and this file does not import
K0306|check|fn main() -> i32 {\n    io.print("hi")\n    return 0\n}|is in the library
K0301|check|fn area(v: vec.Vec2) -> f32 {\n    return v.x\n}\n\nfn main() -> i32 {\n    return 0\n}|is in the library
K0301|check|import std.random\n\nfn roll(s: random.Sorce) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|did you mean `random.Source`
K0301|check|import std.vec\n\nfn f(p: vec.Vec2) -> f32 {\n    return p.x\n}\n\nfn main() -> i32 {\n    return 0\n}|it is the language's own now: `vec2` is the same two `f32`s
K0353|check|import std.vec\n\nfn main() -> i32 {\n    let a = vec2(1.0, 2.0)\n    let b = vec.add(a, a)\n    return 0\n}|the language adds vectors now: write `a + b`
K0358|check|import std.io\n\nfn main() -> i32 {\n    return io\n}|is a module, and this wants a value
K0367|run|fn there(n: i32, body: block(i32)) {\n    if n > 0 {\n        back(n - 1, body)\n    }\n}\n\nfn back(n: i32, body: block(i32)) {\n    body(n)\n    there(n, body)\n}\n\nfn main() -> i32 {\n    let t = 0\n    there(3, \0174x\0174 {\n        t += x\n    })\n    return t\n}|is written into itself more than 16 deep
K0359|check|import std.vec\n\nfn area(v: vec) -> f32 {\n    return 1.0\n}\n\nfn main() -> i32 {\n    return 0\n}|is a module, and this wants a type
K0359|check|import std.io\n\nfn say(v: io) {\n    return\n}\n\nfn main() -> i32 {\n    return 0\n}|`io` is a module, and this wants a type
K0360|check|fn helper() -> i32 {\n    return 1\n}\n\nfn f(v: helper) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|is a function, and this wants a type
K0360|check|const SIZE: i32 = 4\n\nfn g(v: SIZE) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|a constant counts a run rather than naming one
K0361|check|fn f<T>(x: T) -> i32 {\n    let n = T\n    return n\n}\n\nfn main() -> i32 {\n    return f(1)\n}|is a type name, and this wants a value
K0302|check|struct Plain {\n    n: i32\n}\n\nfn take(p: Plain<i32>) -> i32 {\n    return p.n\n}\n\nfn main() -> i32 {\n    return 0\n}|takes no types, and 1 is written here
K0347|check|fn main() -> i32 {\n    let xs: [i32] = array()\n    fit(xs, 1)\n    return len(xs)\n}|has no room, so every `fit` into it writes nothing
K0347|check|fn main() -> i32 {\n    let xs: [i32] = array()\n    push(xs, 1)\n    fit(xs, 1)\n    return len(xs)\n}|make room for what is coming
K0370|check|fn found(n: i32) -> i32? {\n    if n > 0 {\n        return n\n    }\n    return none\n}\n\nfn main() -> i32 {\n    found(1)\n    return 0\n}|nothing looks at whether it is `none`
K0370|check|enum Answer<T> failure {\n    ok Held(T)\n    Trouble(text)\n}\n\nfn parse(t: text) -> Answer<i32> {\n    return Answer.Held(len(t))\n}\n\nfn main() -> i32 {\n    parse("abc")\n    return 0\n}|`Answer<i32>`, which says whether it worked
K0370|check|struct Box {\n    n: i32\n}\n\nfn saved(b: Box) -> bool fails {\n    return b.n > 0\n}\n\nfn main() -> i32 {\n    Box(1).saved()\n    return 0\n}|this gives back whether it worked, and nothing looks at it
K0370|check|import std.os\n\nfn main() -> i32 {\n    os.write("kest-dropped.txt", "x")\n    return 0\n}|write `let _ = ` in front to drop it on purpose
K0370|check|fn main() -> i32 {\n    let out: [u8] = array(4, u8(0))\n    clear(out)\n    fit(out, "five!")\n    return len(out)\n}|this gives back whether it worked, and nothing looks at it
K0370|check|import std.text\n\nfn main() -> i32 {\n    let out: [u8] = array(4, u8(0))\n    clear(out)\n    text.fitting(out, "five!")\n    return len(out)\n}|look with `if`, or write `let _ = ` in front
K0370|check|struct Npc {\n    hp: i32\n}\n\nfn main() -> i32 {\n    let npcs: store<Npc> = store()\n    let a = add(npcs, Npc(1))\n    defer remove(npcs, a)\n    return 0\n}|this runs on the way out and gives back whether it worked
K0370|check|import std.os\n\nfn main() -> i32 {\n    defer os.write("kest-deferred.txt", "x")\n    return 0\n}|write `defer let _ = ` to drop it on purpose
K0370|check|struct Npc {\n    hp: i32\n}\n\nfn main() -> i32 {\n    let npcs: store<Npc> = store()\n    let a = add(npcs, Npc(1))\n    set(npcs, a, Npc(2))\n    return len(npcs) - 1\n}|this gives back whether it worked, and nothing looks at it
K0370|check|struct Npc {\n    hp: i32\n}\n\nfn main() -> i32 {\n    let npcs: store<Npc> = store()\n    let a = add(npcs, Npc(1))\n    remove(npcs, a)\n    return len(npcs)\n}|write `let _ = ` in front to drop it on purpose
K0370|check|fn found(n: i32) -> i32?? {\n    if n > 1 {\n        return none\n    }\n    return n\n}\n\nfn look(n: i32) -> i32? {\n    try found(n)\n    return n\n}\n\nfn main() -> i32 {\n    let _ = look(1)\n    return 0\n}|this gives back `i32?` and nothing looks at whether it is `none`
K0370|check|enum Inner failure {\n    ok Fine(i32)\n    Broke\n}\n\nenum Outer failure {\n    ok Held(Inner)\n    Lost\n}\n\nfn fetch(n: i32) -> Outer {\n    return Outer.Held(Inner.Fine(n))\n}\n\nfn look(n: i32) -> Outer {\n    try fetch(n)\n    return Outer.Lost\n}\n\nfn main() -> i32 {\n    let _ = look(1)\n    return 0\n}|this gives back `Inner`, which says whether it worked
K0346|check|struct P {\n    x: i32\n}\n\nfn touch(p: P) {\n    p.x = 1\n}\n\nfn main() -> i32 {\n    let q = P(0)\n    touch(q)\n    return q.x\n}|is a value here, so this is discarded
K0346|check|struct W {\n    tick: i32\n}\n\nfn bump(w: W) -> i32 {\n    w.tick += 1\n    return w.tick\n}\n\nfn main() -> i32 {\n    let w = W(0)\n    bump(w)\n    return w.tick\n}|is a value here, so this is discarded
K0627|call count 3|fn count<T>(n: i32) -> i32 {\n    return n\n}\n\nfn main() -> i32 {\n    return 0\n}|takes types, and a copy of it exists where one is called
K0601|run|fn main() -> i32 {\n    let z = 0\n    return 1 / z\n}|division by zero
K0670|run|fn half(n: i32) -> i32 requires n % 2 == 0 {\n    return n / 2\n}\n\nfn main() -> i32 {\n    return half(5)\n}|a `requires` does not hold
K0670|run|fn next(n: i32) -> i32 ensures result > n {\n    return n\n}\n\nfn main() -> i32 {\n    return next(1)\n}|an `ensures` does not hold
K0670|run|enum At {\n    Start\n    Walking\n    Done\n}\n\nstruct Walker {\n    steps: i32\n    at: At\n}\n\nfn walk(w: Walker) -> Walker resumes w.at ensures result.steps == 0 {\n    while w.steps < 3 {\n        w.steps += 1\n        wait Walking\n    }\n    w.at = At.Done\n    return w\n}\n\nfn main() -> i32 {\n    let w = walk(Walker(0, At.Start))\n    return w.steps\n}|an `ensures` does not hold
K0606|run|extern fn Host.now() -> i32 no.alloc\n\nfn main() -> i32 {\n    return Host.now()\n}|does not provide
K0629|call shape|fn shape() -> [i32] {\n    let a: [i32] = array()\n    return a\n}\n\nfn main() -> i32 {\n    return len(shape())\n}|there is no text for
K0620|tick 2|fn onEvents(events: [i32]) -> f32 {\n    return 1.0\n}\n\nfn main() -> i32 {\n    return 0\n}|as a whole number
K0622|tick 2|fn onEvents<T>(events: [T]) -> i32 {\n    return len(events)\n}\n\nfn main() -> i32 {\n    return 0\n}|and tick has no type
K0619|tick 2|fn onEvents(events: [i32], more: i32) -> i32 {\n    return len(events) + more\n}\n\nfn main() -> i32 {\n    return 0\n}|and tick passes one
K0625|call wide 1|fn wide(n: i32) -> i32 {\n    return n\n}\n\nfn wide(word: text) -> i32 {\n    return len(word)\n}\n\nfn main() -> i32 {\n    return wide(1) + wide("") - 1\n}|more than one
K0601|run|fn main() -> i32 {\n    let a: u32 = 1\n    let z: u32 = 0\n    return i32(a / z)\n}|division by zero
K0604|run|fn main() -> i32 {\n    let by = 0 - 1\n    return 1 << by\n}|a shift of -1 is not a count
K0604|run|fn main() -> i32 {\n    let by = 8\n    let v: u8 = 1\n    return i32(v << u8(by))\n}|a shift of 8 is past the width of `u8`
K0671|run|fn main() -> i32 {\n    let n = 2147483647\n    return n + 1\n}|this does not fit in `i32`
K0671|run|fn main() -> i32 {\n    let n = 300\n    return i32(u8(n))\n}|this does not fit in `u8`
K0671|run|fn main() -> i32 {\n    let n: i64 = 9223372036854775807\n    return i32(n * 2 % 7)\n}|this does not fit in `i64`
K0671|run|fn main() -> i32 {\n    let n: u64 = 1\n    return i32(n - 2)\n}|this does not fit in `u64`
K0604|run|fn main() -> i32 {\n    let by = 0 - 1\n    let v: i64 = 8\n    return i32(v >> by)\n}|a shift of -1 is not a count
K0604|run|fn main() -> i32 {\n    let by = 0 - 1\n    let v: u64 = 8\n    return i32(v >> by)\n}|a shift of -1 is not a count
K0604|run|fn main() -> i32 {\n    let at = 5\n    return len(rest("ab", at))\n}|the rest from 5 is outside text of 2 bytes
K0604|run|fn main() -> i32 {\n    let at = 5\n    if matches("ab", at, "c") {\n        return 1\n    }\n    return 0\n}|looking at 5, which is outside text of 2 bytes
K0604|run|fn main() -> i32 {\n    let from = 5\n    if let at = find("ab", "b", from) {\n        return 1\n    }\n    return 0\n}|looking from 5, which is outside text of 2 bytes
K0604|run|fn main() -> i32 {\n    let n = 0 - 1\n    let a: [i32] = array(n, 0)\n    return len(a)\n}|an array cannot have -1 elements
K0604|run|fn main() -> i32 {\n    let n = 0 - 1\n    let s: store<i32> = store(n)\n    return 0\n}|a store cannot have room for -1
K0604|run|fn main() -> i32 {\n    let at = 1\n    return len(slice("ab", at, 9))\n}|9 bytes from 1 is outside text of 2 bytes
K0604|run|fn main() -> i32 {\n    let b: [u8] = array()\n    push(b, 255)\n    return len(text(b))\n}|byte 0 begins no character, and text is UTF-8
K0604|run|fn main() -> i32 {\n    let v: [i32; 2] = [1, 2]\n    let i = 5\n    return v[i]\n}|index 5 is outside 2 of them
K0604|run|struct Row {\n    tag: i32\n    count: [i32; 3]\n}\n\nfn main() -> i32 {\n    let rows: [Row] = array()\n    push(rows, Row(7, [1, 2, 3]))\n    let i = 3\n    rows[0].count[i] = 9\n    return 0\n}|index 3 is outside 3 of them
K0604|run|struct Row {\n    tag: i32\n    count: [i32; 3]\n}\n\nfn main() -> i32 {\n    let rows: [Row] = array()\n    push(rows, Row(7, [1, 2, 3]))\n    let i = 3\n    rows[0].count[i] += 9\n    return 0\n}|index 3 is outside 3 of them
K0604|run|struct Row {\n    tag: i32\n    count: [i32; 3]\n}\n\nfn main() -> i32 {\n    let rows: [Row] = array()\n    push(rows, Row(7, [1, 2, 3]))\n    let i = 3\n    let z = 0\n    rows[0].count[i] /= z\n    return 0\n}|index 3 is outside 3 of them
K0604|run|fn main() -> i32 {\n    let grid: [[i32; 3]; 2] = [[1, 2, 3], [4, 5, 6]]\n    let i = 2\n    let j = 0\n    grid[i][j] = 9\n    return 0\n}|index 2 is outside 2 of them
K0604|run|fn main() -> i32 {\n    let grid: [[i32; 3]; 2] = [[1, 2, 3], [4, 5, 6]]\n    let i = 0\n    let j = 3\n    grid[i][j] = 9\n    return grid[1][0]\n}|index 3 is outside 3 of them
K0604|run|struct Board {\n    tag: i32\n    grid: [[i32; 3]; 2]\n}\n\nfn main() -> i32 {\n    let boards: [Board] = array()\n    push(boards, Board(7, [[1, 2, 3], [4, 5, 6]]))\n    let i = 0\n    let j = 3\n    boards[0].grid[i][j] += 9\n    return 0\n}|index 3 is outside 3 of them
K0604|run|fn main() -> i32 {\n    let xs: [i32; 3] = [1, 2, 3]\n    let i = 3\n    xs[i] += 5\n    return 0\n}|index 3 is outside 3 of them
K0604|run|struct P {\n    x: i32\n    y: i32\n}\n\nfn main() -> i32 {\n    let ps: [P; 2] = [P(1, 2), P(3, 4)]\n    let i = 2\n    ps[i].y = 9\n    return 0\n}|index 2 is outside 2 of them
K0604|run|struct S {\n    tag: i32\n    xs: [i32; 4]\n}\n\nfn main() -> i32 {\n    let ss: [S; 2] = [S(1, [1, 2, 3, 4]), S(2, [5, 6, 7, 8])]\n    let i = 2\n    let j = 0\n    ss[i].xs[j] = 9\n    return 0\n}|index 2 is outside 2 of them
K0604|run|struct S {\n    tag: i32\n    xs: [i32; 4]\n}\n\nfn main() -> i32 {\n    let ss: [S; 2] = [S(1, [1, 2, 3, 4]), S(2, [5, 6, 7, 8])]\n    let i = 0\n    let j = 4\n    ss[i].xs[j] = 9\n    return ss[1].tag\n}|index 4 is outside 4 of them
K0604|run|struct S {\n    tag: i32\n    xs: [i32; 3]\n}\n\nstruct B {\n    a: i64\n    ss: [S; 2]\n}\n\nfn main() -> i32 {\n    let bs: [B] = array()\n    push(bs, B(1, [S(1, [1, 2, 3]), S(2, [4, 5, 6])]))\n    let i = 2\n    let j = 0\n    bs[0].ss[i].xs[j] = 9\n    return 0\n}|index 2 is outside 2 of them
K0604|run|struct S {\n    tag: i32\n    xs: [i32; 3]\n}\n\nstruct B {\n    a: i64\n    ss: [S; 2]\n}\n\nfn main() -> i32 {\n    let bs: [B] = array()\n    push(bs, B(1, [S(1, [1, 2, 3]), S(2, [4, 5, 6])]))\n    let i = 0\n    let j = 3\n    bs[0].ss[i].xs[j] += 9\n    return bs[0].ss[1].tag\n}|index 3 is outside 3 of them
K0604|run|struct S {\n    tag: i32\n    xs: [i32; 3]\n}\n\nstruct B {\n    a: i64\n    ss: [S; 2]\n}\n\nfn emptied(bs: [B]) -> i32 {\n    clear(bs)\n    return 9\n}\n\nfn main() -> i32 {\n    let bs: [B] = array()\n    push(bs, B(1, [S(1, [1, 2, 3]), S(2, [4, 5, 6])]))\n    let i = 1\n    let j = 2\n    bs[0].ss[i].xs[j] = emptied(bs)\n    return 0\n}|index 0 is outside an array of length 0
K0604|run|fn main() -> i32 {\n    let a: [i32] = array()\n    let i = 5\n    return a[i]\n}|index 5 is outside an array of length 0
K0604|run|fn main() -> i32 {\n    let i = 9\n    return i32("ab"[i])\n}|index 9 is outside text of 2 bytes
K0619|tick 2|fn onEvent(e: text) -> i32 {\n    return 0\n}\n\nfn main() -> i32 {\n    return 0\n}|`onEvent` takes `text`, and tick has `i32` to give it
RUNNING

# And one that takes two files, which the tables above cannot write: a count
# naming a constant in a module that has no such constant. The refusal is about
# two files at once, so it is asked here and what it said goes in with the rest.
mkdir -p "$scratch"/counting
cat > "$scratch"/counting/held.kest <<'KEST'
module counting.held

const ROOM: i32 = 4
KEST
cat > "$scratch"/counting/main.kest <<'KEST'
module counting.main

import counting.held

fn main() -> i32 {
    let grid: [i32; held.SPARE] = [1]
    return grid[0] - 1
}
KEST
counted=$("$kest" check "$scratch"/counting/main.kest 2>&1 </dev/null)
printf '%s\n' "$counted" >> "$scratch"/said


# Every way a refusal can be worded, held to having been seen. The tables above
# name a code and some of the words, and a code is a name the compiler chooses:
# `K0310` says fourteen different things and a check that asks for one of them
# leaves the other thirteen said by nothing. So the sentences are read out of
# the source and each is held against what these runs actually printed, which
# is the one comparison with nothing to guess about -- a rendered message either
# reads as a wording or it does not.
#
# Only the codes these tables ask for. What a host is refused and what a
# ceiling says are somebody else's to hold, and they are held where they
# happen.
seen_said=$(python3 - "$scratch"/said <<'SEEING'
import glob
import re
import sys

LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"')
# A conversion, in the shape C writes one. Reading `%zu` as `%z` and a `u`
# after it made every message with a size in it fail to read as itself.
CONVERSION = re.compile(
    r'%(?:%|[-+ #0]*[0-9*]*(?:\.[0-9*]+)?(?:hh|h|ll|l|j|z|t|L)?[a-zA-Z])')


def plain(piece):
    return (piece.replace('\\"', '"').replace('\\n', '\n')
            .replace('\\t', '\t').replace('\\\\', '\\'))


def sentences():
    """Every way each code can be worded, out of the source that says it."""
    out = {}
    for path in sorted(glob.glob('src/*.c')):
        text = re.sub(r'//[^\n]*', '', open(path).read())
        found = list(LITERAL.finditer(text))
        for i, one in enumerate(found):
            if not re.fullmatch(r'K0\d{3}', one.group(1)) or i + 1 >= len(found):
                continue
            words, j = found[i + 1].group(1), i + 1
            # Two literals with nothing but space between them are one string.
            while (j + 1 < len(found)
                   and text[found[j].end():found[j + 1].start()].strip() == ''):
                words += found[j + 1].group(1)
                j += 1
            out.setdefault(one.group(1), set()).add(plain(words))
            # And a colon between two of them is a message written as a choice,
            # which is two things one code can say.
            if (j + 1 < len(found)
                    and text[found[j].end():found[j + 1].start()].strip() == ':'):
                out[one.group(1)].add(plain(found[j + 1].group(1)))
    return out


def reads_as(form, line):
    """Whether a line printed reads as this wording, values and all."""
    pattern, at = '', 0
    for one in CONVERSION.finditer(form):
        pattern += re.escape(form[at:one.start()])
        pattern += re.escape('%') if one.group(0) == '%%' else '.*?'
        at = one.end()
    return re.fullmatch(pattern + re.escape(form[at:]), line, re.S) is not None


# Two nothing here can make happen, each beside the reason. A hole that is
# never closed runs to the end of the line, and a piece of text that runs to
# the end of the line is refused by the lexer before the parser reads a hole
# at all. A generic with no declaration behind it is a copy asked for from
# somewhere its own source is not, which is a fault's shape rather than a
# program's.
NOT_SEEN = (("K0207", "this hole is not closed"),
            ("K0364", "`%s` cannot be made here"))

SAID = re.compile(r'^(?:error|warning)\[(K0\d{3})\]: (.*)$', re.M)
printed = {}
for said in SAID.finditer(open(sys.argv[1], errors='replace').read()):
    printed.setdefault(said.group(1), set()).add(said.group(2).strip())

table = open('tools/check-commands.sh').read()
asked = set()
for kind in ('REFUSED', 'RUNNING'):
    body = re.search(r"<<'%s'\n(.*?)\n%s\n" % (kind, kind), table, re.S)
    if body is not None:
        asked |= set(re.findall(r'^(K0\d{3})\|', body.group(1), re.M))

says = sentences()
if not says or not printed or not asked:
    print("commands: nothing here reads as a table of refusals")
    raise SystemExit(1)

wrong = 0
held = 0
for code in sorted(asked):
    for form in sorted(says.get(code, ())):
        if (code, form) in NOT_SEEN:
            continue
        held += 1
        if not any(reads_as(form, line) for line in printed.get(code, ())):
            print("commands: %s can say `%s`, and nothing here has made it"
                  % (code, form))
            wrong = 1
print("%u wording(s) of %u refusal(s) seen, and 2 written down"
      % (held, len(asked)))
raise SystemExit(wrong)
SEEING
) || failed=1

# What a run says about a declaration, held to being so. `check --json` writes
# a `named` beside every function, shape, constant, case and bit, and what
# reads it is `check-dead.sh`, which holds a library to naming everything it
# declares. A compiler that said everything was named would make that rule
# pass over a library with a hole in it, and nothing said the flag was right --
# nor what a function takes, nor whether it is the host's. Each of them is
# written here with both answers in one file, because a flag that is always
# true and a flag that is right read the same until something is false.
mkdir -p "$scratch"/named
cat > "$scratch"/named/named.kest <<'KEST'
module named

extern fn Host.now() -> i32 no.alloc

struct Held {
    n: i32
}

struct Alone {
    n: i32
}

const READ: i32 = 1

const UNREAD: i32 = 2

enum Door {
    Shut
    Open
}

flags Marks: u8 {
    Seen
    Unseen
}

fn used(a: i32, b: text) -> i32 no.alloc {
    return a + len(b)
}

fn unused(a: i32) -> i32 {
    return a
}

fn main() -> i32 {
    let h = Held(READ)
    let d = Door.Shut
    let m = Marks.Seen
    return used(h.n, "x") + Host.now() + i32(u8(m)) - 2
}
KEST
if ! "$kest" check "$scratch"/named/named.kest --json 2>/dev/null </dev/null |
        python3 -c '
import json
import sys

said = json.load(sys.stdin)
WANTED = {
    "named.Host.now": (True, True, []),
    "named.used": (True, False, ["i32", "text"]),
    "named.unused": (False, False, ["i32"]),
    "named.main": (False, False, []),
}
SHAPES = {"named.Held": True, "named.Alone": False, "named.Door": True,
          "named.Marks": True}
HOLDS = {"named.READ": True, "named.UNREAD": False}
PARTS = {"Shut": True, "Open": False, "Seen": True, "Unseen": False}
wrong = 0
seen = 0
for one in said.get("functions", []):
    if one["name"] not in WANTED:
        continue
    seen += 1
    named, foreign, takes = WANTED[one["name"]]
    if one["named"] != named:
        print("%s says named is %s" % (one["name"], one["named"]))
        wrong = 1
    if one["foreign"] != foreign:
        print("%s says the host provides it: %s" % (one["name"], one["foreign"]))
        wrong = 1
    if one["parameters"] != takes:
        print("%s says it takes %s" % (one["name"], one["parameters"]))
        wrong = 1
for what, holds in (("types", SHAPES), ("constants", HOLDS)):
    for one in said.get(what, []):
        if one["name"] not in holds:
            continue
        seen += 1
        if one["named"] != holds[one["name"]]:
            print("%s says named is %s" % (one["name"], one["named"]))
            wrong = 1
        for part in one.get("cases", []) + one.get("bits", []):
            seen += 1
            if part["named"] != PARTS.get(part["name"]):
                print("%s.%s says named is %s"
                      % (one["name"], part["name"], part["named"]))
                wrong = 1
if seen != 14:
    print("a run said %u of the fourteen things this asks about" % seen)
    wrong = 1
raise SystemExit(wrong)
'; then
    complain "check: what a run says about a declaration is not what is so"
fi

# And which case of a `failure` enum says it worked, which `try` reads and a
# tool laying the enum out beside its own needs as much: the words mark it
# `ok` and so does the object, and no file the run above reads has one.
mkdir -p "$scratch"/worked
cat > "$scratch"/worked/worked.kest <<'KEST'
module worked

enum Read<T> failure {
    Empty
    ok Got(T)
    Unknown(text)
}

fn main() -> i32 {
    let r: Read<i32> = Read.Got(1)
    return match r {
        Got(n) -> n - 1
        else -> 1
    }
}
KEST
if ! "$kest" check "$scratch"/worked/worked.kest 2>/dev/null </dev/null |
        grep -q '^  1 ok Got slot' ||
   ! "$kest" check "$scratch"/worked/worked.kest --json 2>/dev/null </dev/null |
        python3 -c '
import json
import sys

said = json.load(sys.stdin)
oks = [[case["ok"] for case in one["cases"]]
       for one in said.get("types", []) if one["name"] == "worked.Read<i32>"]
raise SystemExit(oks != [[False, True, False]])
'; then
    complain "check: the case of a failure enum that says it worked is not marked ok"
fi

# And a file with no `module` line, which only another file can find out: a
# name has nowhere to live until a file says where it lives, and the file that
# imports it is where that is met.
mkdir -p "$scratch"/refused/nameless "$scratch"/refused/pack
cat > "$scratch"/refused/pack/helper.kest <<'KEST'
fn wide(n: i32) -> i32 {
    return n
}
KEST
cat > "$scratch"/refused/nameless/main.kest <<'KEST'
module nameless.main

import pack.helper

fn main() -> i32 {
    return helper.wide(1)
}
KEST
nameless=$("$kest" check "$scratch"/refused/nameless/main.kest 2>&1 </dev/null)
case "$nameless" in
*"K0702"*"names no module"*) ;;
*)
    complain "check: a file with no module line said \
\`$(printf '%s' "$nameless" | head -1)\`"
    ;;
esac

# And two modules that put their names in the same place. Where a module's
# names go is the program's rather than the file's -- `text.own` is one entry
# however many modules end in `text` -- so a file importing one of them would
# find the other's names without asking for them. It takes two files and one of
# them is the library's, which is why it is asked here rather than in the table
# above.
mkdir "$scratch"/refused/twice
cat > "$scratch"/refused/twice/text.kest <<'KEST'
module text

fn own() -> i32 {
    return 1
}
KEST
cat > "$scratch"/refused/twice/main.kest <<'KEST'
module main

import text
import std.text

fn main() -> i32 {
    return text.own() - 1
}
KEST
shared=$("$kest" check "$scratch"/refused/twice/main.kest 2>&1 </dev/null)
case "$shared" in
*"K0328"*"reaches two modules called"*) ;;
*)
    complain "check: two modules under one name said \
\`$(printf '%s' "$shared" | head -1)\`"
    ;;
esac

# Two files that say they are one module, which only a command that names both
# can bring together.
mkdir "$scratch"/refused/twice/again
cp "$scratch"/refused/twice/text.kest "$scratch"/refused/twice/again/text.kest
again=$("$kest" check "$scratch"/refused/twice/text.kest \
    "$scratch"/refused/twice/again/text.kest 2>&1 </dev/null)
case "$again" in
*"K0328"*"reaches two modules called"*) ;;
*)
    complain "check: two files of one module said \
\`$(printf '%s' "$again" | head -1)\`"
    ;;
esac

# And two modules of one last part that both have a function of one name, each
# imported by a file of its own: what the name is there is the one imported.
mkdir "$scratch"/apart "$scratch"/apart/one "$scratch"/apart/other
printf 'module one.count\n\nfn up() -> i32 {\n    return 1\n}\n' \
    > "$scratch"/apart/one/count.kest
printf 'module other.count\n\nfn up() -> i32 {\n    return 2\n}\n' \
    > "$scratch"/apart/other/count.kest
printf 'module by\n\nimport other.count\n\nfn up() -> i32 {\n    return count.up()\n}\n' \
    > "$scratch"/apart/by.kest
printf 'module main\n\nimport one.count\nimport by\n\nfn main() -> i32 {\n    return count.up() * 10 + by.up() - 12\n}\n' \
    > "$scratch"/apart/main.kest
apart=$("$kest" run "$scratch"/apart/main.kest 2>&1 </dev/null) ||
    complain "run: two modules of one last part, each imported by its own \
file, said \`$(printf '%s' "$apart" | head -1)\`"

# A field the module that declared it keeps to itself, reached from outside it.
# Both halves of the refusal are here because they are one rule seen from two
# sides: naming the field, and building the shape that holds it, which is
# naming every field it has. It takes two files, which is why it is asked here
# rather than in the table above.
mkdir "$scratch"/refused/kept
cat > "$scratch"/refused/kept/hold.kest <<'KEST'
module hold

struct Box {
    own inside: [i32]
}

fn make() -> Box {
    let inside: [i32] = array()
    push(inside, 1)
    return Box(inside)
}
KEST
cat > "$scratch"/refused/kept/main.kest <<'KEST'
module main

import hold

fn main() -> i32 {
    let box = hold.make()
    let held = len(box.inside)
    let other = hold.Box(array())
    return held + len(other.inside)
}
KEST
kept=$("$kest" check "$scratch"/refused/kept/main.kest 2>&1 </dev/null)
case "$kept" in
*"K0365"*"\`inside\` is \`hold\`'s own"*"K0365"*"holds \`inside\`, which is \`hold\`'s own"*) ;;
*)
    complain "check: a field its module keeps to itself said \
\`$(printf '%s' "$kept" | head -1)\`"
    ;;
esac

# A project with more than one place its modules come from, which is what a
# `source` line says and what a dependency is here. Two of them holding a
# module of one name is the thing a vendored copy is most likely to be, and
# which one an import means cannot be worked out from the line -- so it is
# refused rather than taken from whichever was looked in first. It takes a
# manifest and three files, which is why it is here rather than in the table
# above.
mkdir -p "$scratch"/refused/roots/one/pack "$scratch"/refused/roots/two/pack
cat > "$scratch"/refused/roots/kest.project <<'KEST'
project roots
entry one/main.kest
source one
source two
KEST
cat > "$scratch"/refused/roots/one/main.kest <<'KEST'
module main

import pack.thing

fn main() -> i32 {
    return thing.n() - 1
}
KEST
cat > "$scratch"/refused/roots/one/pack/thing.kest <<'KEST'
module pack.thing

fn n() -> i32 no.alloc no.host {
    return 1
}
KEST
cp "$scratch"/refused/roots/one/pack/thing.kest \
   "$scratch"/refused/roots/two/pack/thing.kest
twice=$("$kest" check "$scratch"/refused/roots/one/main.kest 2>&1 </dev/null)
case "$twice" in
*"K0707"*"under two of this project's sources"*) ;;
*)
    complain "check: a module under two of a project's sources said \
\`$(printf '%s' "$twice" | head -1)\`"
    ;;
esac

# And the other half: a module under none of them. What a reader needs is the
# list that was looked under, because a project says where its modules are and
# the one path that happened to be tried first says nothing about the rest.
rm -rf "$scratch"/refused/roots/two/pack "$scratch"/refused/roots/one/pack
nowhere_under=$("$kest" check "$scratch"/refused/roots/one/main.kest 2>&1 \
    </dev/null)
case "$nowhere_under" in
*"K0701"*"what this project says its sources are"*"\`one\`, \`two\`"*) ;;
*)
    complain "check: a module under none of a project's sources said \
\`$(printf '%s' "$nowhere_under" | tail -1)\`"
    ;;
esac
# And the list whole, however long its sources are. It was written into 512
# bytes, so two more of 300 bytes each stopped it inside the first of them,
# with no closing backtick and the last one missing.
far_root=$(printf 'far%.0s' $(seq 100))
near_root=$(printf 'near%.0s' $(seq 75))
printf 'project roots\nentry one/main.kest\nsource one\nsource two\nsource %s\nsource %s\n' \
    "$far_root" "$near_root" > "$scratch"/refused/roots/kest.project
nowhere_far=$("$kest" check "$scratch"/refused/roots/one/main.kest 2>&1 \
    </dev/null)
case "$nowhere_far" in
*"K0701"*"\`one\`, \`two\`, \`$far_root\`, \`$near_root\`"*) ;;
*)
    complain "check: a project with long sources said \
\`$(printf '%s' "$nowhere_far" | tail -1)\`"
    ;;
esac

# A manifest that is there and cannot be read as a project is said as that,
# by every command that reads one. It was taken for no manifest: its sources
# were never looked under, a program in it was read in the first edition
# whatever edition it named, `kest run` with no file said there was no project
# here, and `kest test` with no file ran nothing and answered nought.
mkdir -p "$scratch"/refused/broken/src "$scratch"/refused/broken/tests
cat > "$scratch"/refused/broken/kest.project <<'KEST'
project broken
entry src/main.kest
source src
tests tests
sources lib
KEST
cat > "$scratch"/refused/broken/src/main.kest <<'KEST'
module main

fn main() -> i32 {
    return 0
}
KEST
cp "$scratch"/refused/broken/src/main.kest "$scratch"/refused/broken/tests/
for asked in "check src/main.kest" "run" "build" "test" "test --json"; do
    # shellcheck disable=SC2086
    broken=$(cd "$scratch"/refused/broken && "$kest" $asked 2>&1 </dev/null)
    broken_was=$?
    case "$broken_was:$broken" in
    1:*"K0709"*"cannot be read as a project"*"does not know"*) ;;
    *)
        complain "$asked: a manifest with a line it does not know answered \
$broken_was and said \`$(printf '%s' "$broken" | head -1)\`"
        ;;
    esac
done
printf 'project broken\nsource src\nedition 1999\n' \
    >"$scratch"/refused/broken/kest.project
broken=$("$kest" check "$scratch"/refused/broken/src/main.kest 2>&1 </dev/null)
case "$broken" in
*"K0709"*"an edition this does not know"*) ;;
*)
    complain "check: a project naming an edition it does not know said \
\`$(printf '%s' "$broken" | head -1)\`"
    ;;
esac

# A value written where a statement belongs is a `return` with the word left
# off, and the function is told exactly that. What the arms are measured
# against is then what the function gives back rather than nothing, so `none`
# has a type there: a reader who forgot the word is told what to write and not
# also told that what they meant to give back is not a value at all. Asked for
# by what is missing, because a message that should not be said is held by
# nothing else.
mkdir "$scratch"/refused/forgot
cat > "$scratch"/refused/forgot/forgot.kest <<'KEST'
fn pick(a: i32) -> i32? {
    if a > 0 -> a else -> none
}

fn main() -> i32 {
    return 0
}
KEST
forgot=$("$kest" check "$scratch"/refused/forgot/forgot.kest 2>&1 </dev/null)
case "$forgot" in
*"K0322"*)
    complain "check: a value where a statement belongs was told about none as well"
    printf '%s\n' "$forgot" | sed 's/^/    /' | head -4
    ;;
esac

# And a copy of a generic struct, which exists because something asked for it:
# asking for it is naming it. Without that a program that declares one of its
# own and uses it is warned that nothing names the copy it has just made -- and
# no file in this tree can show it, because the one generic struct here is the
# library's and that warning is about the file that was named.
mkdir "$scratch"/refused/copy
cat > "$scratch"/refused/copy/copy.kest <<'KEST'
struct Box<T> {
    it: T
}

fn main() -> i32 {
    let b: Box<i32> = Box(1)
    return b.it - 1
}
KEST
copied=$("$kest" check "$scratch"/refused/copy/copy.kest 2>&1 </dev/null)
case "$copied" in
*"K0509"*)
    complain "check: a copy of a generic was said to be named by nothing"
    printf '%s\n' "$copied" | sed 's/^/    /' | head -4
    ;;
esac

# A comment written inside a hole in a string. A hole is code, and the
# formatter writes it back from what it means rather than copying it, so a
# comment in one is a comment nothing can put back -- and at the level of the
# file the whole string is one token, so no tool is told there is a comment
# there at all. It was accepted, and formatting the file quietly took it away.
mkdir "$scratch"/hole
cat > "$scratch"/hole/hole.kest <<'KEST'
import std.io

fn main() -> i32 {
    let a = 1
    io.print("A[{a // note}]")
    return 0
}
KEST
held=$("$kest" check "$scratch"/hole/hole.kest 2>&1 </dev/null)
case "$held" in
*"K0111"*"a comment inside a hole"*"write it above the line"*) ;;
*)
    complain "check: a comment inside a hole said \`$held\`"
    ;;
esac
# And the same comment where it can be kept, which is the line above.
cat > "$scratch"/hole/fine.kest <<'KEST'
import std.io

fn main() -> i32 {
    let a = 1
    // note
    io.print("A[{a}]")
    return 0
}
KEST
if ! "$kest" run "$scratch"/hole/fine.kest >/dev/null 2>&1 </dev/null; then
    complain "run: the same comment above the line was refused too"
fi

# What this host calls itself and what it decides, which is the rest of what
# the command line provides that no module declares. Every host binds what it
# likes beyond the library, so what this one binds is a thing a program can
# only find out by asking -- the reference says `kest` and 1, and nothing had
# ever asked.
mkdir "$scratch"/hosted
cat > "$scratch"/hosted/hosted.kest <<'KEST'
module hosted

import std.io

extern fn Engine.name() -> text
extern fn Engine.decide(health: i32) -> i32 no.alloc

fn main() -> i32 {
    io.print("{Engine.name()} decides {Engine.decide(7)}")
    return 0
}
KEST
hosted=$("$kest" run "$scratch"/hosted/hosted.kest 2>/dev/null </dev/null)
if [ "$hosted" != "kest decides 1" ]; then
    complain "run: this host says it is \`$hosted\`, and the reference says \
\`kest decides 1\`"
fi

# And what a program reads when the reading fails. `Io.read` gives back text
# and has no way to say that it could not, so a stream that would not be read
# hands over an empty piece: a closed stream and a directory both read as an
# empty input, and a program counting what it was given counts nought either
# way. The host finds out, the same way it does about writing.
mkdir "$scratch"/reading
cat > "$scratch"/reading/reading.kest <<'KEST'
module reading

extern fn Io.read() -> text

fn main() -> i32 {
    let all = Io.read()
    return len(all)
}
KEST
reading="$scratch"/reading/reading.kest
printf 'abc' | "$kest" run "$reading" >"$scratch"/reading-said 2>&1
if [ $? -ne 3 ] || [ -s "$scratch"/reading-said ]; then
    complain "run: three bytes on the standard input were not three"
    sed 's/^/    /' "$scratch"/reading-said | head -3
fi
"$kest" run "$reading" >"$scratch"/reading-said 2>&1 </dev/null
if [ $? -ne 0 ] || [ -s "$scratch"/reading-said ]; then
    complain "run: an empty standard input was read as something wrong"
    sed 's/^/    /' "$scratch"/reading-said | head -3
fi
# Something that is not a file at all, which reads as nothing and is not
# nothing: the one case a program cannot tell from an empty input.
unread=$("$kest" run "$reading" 2>&1 <"$scratch"/reading)
if [ $? -eq 0 ]; then
    complain "run: a standard input that would not be read answered nought"
fi
case "$unread" in
*K0642*"could not be read"*) ;;
*)
    complain "run: a standard input that would not be read said nothing"
    printf '%s\n' "$unread" | sed 's/^/    /' | head -3
    ;;
esac

# What a program says when the writing fails. `Io.write` gives nothing back, so
# a program cannot be told and does not know; the host is the one that finds
# out, and here the host is this command line. A run into a stream that will
# not take anything used to write nothing and answer nought, which is a script
# carrying on with an empty file.
mkdir "$scratch"/loud
cat > "$scratch"/loud/loud.kest <<'KEST'
module loud

import std.io

fn main() -> i32 {
    io.print("hello")
    return 0
}
KEST
if [ -w /dev/full ]; then
    refused_write=$("$kest" run "$scratch"/loud/loud.kest 2>&1 >/dev/full \
                    </dev/null)
    if [ $? -eq 0 ]; then
        complain "run: a program whose writing went nowhere answered nought"
    fi
    case "$refused_write" in
    *K0641*"could not be written"*) ;;
    *)
        complain "run: a program whose writing went nowhere said nothing"
        printf '%s\n' "$refused_write" | sed 's/^/    /' | head -3
        ;;
    esac
    # And the same run into somewhere that takes it, which has to say nothing
    # at all: a check for a failure that fires when nothing failed is worse
    # than none.
    into="$scratch"/loud/into
    if ! "$kest" run "$scratch"/loud/loud.kest >"$into" 2>"$into".err \
         </dev/null || [ -s "$into".err ] || [ "$(cat "$into")" != "hello" ]; then
        complain "run: a program whose writing arrived was told it had not"
        sed 's/^/    /' "$into".err | head -3
    fi
fi

# Which line of what a command printed is its answer. A program says things
# while it runs, and a command that answers with something of its own -- the
# value a call gave, the numbers a frame cost -- used to say both on the same
# stream with nothing between them: a shell reading `kest call` got the
# program's writing above the value and no way to tell them apart. What
# answers is on standard output and the program's writing is beside it now,
# which is what `--json` has always done.
mkdir "$scratch"/aside
cat > "$scratch"/aside/aside.kest <<'KEST'
module aside

import std.io

fn greet(name: text) -> i32 {
    io.print("hello {name}")
    return len(name)
}

fn onEvent(event: i32) -> i32 {
    io.print("event {event}")
    return event
}

fn main() -> i32 {
    return greet("x")
}
KEST
greeting="$scratch"/aside/aside.kest
answered=$("$kest" call "$greeting" aside.greet world 2>/dev/null </dev/null)
if [ "$answered" != "5" ]; then
    complain "call: what a program said is on the answer's stream: \
\`$answered\`"
fi
beside=$("$kest" call "$greeting" aside.greet world 2>&1 >/dev/null </dev/null)
if [ "$beside" != "hello world" ]; then
    complain "call: what a program said while it ran is not beside the \
answer: \`$beside\`"
fi

# And the other two, which answer with different things: what `run` answers
# with is what the program said, so that stays where a reader looks, and what
# `tick` answers with is a frame's cost, which a program writing into the
# middle of would spoil the same way.
ran=$("$kest" run "$greeting" 2>/dev/null </dev/null)
if [ "$ran" != "hello x" ]; then
    complain "run: what a program said is not what this answered: \`$ran\`"
fi
ticked=$("$kest" tick "$greeting" 2 2>/dev/null </dev/null)
case "$ticked" in
*"hello"*|*"event "*)
    complain "tick: what a program said is in the middle of what a frame cost"
    printf '%s\n' "$ticked" | sed 's/^/    /' | head -4
    ;;
esac

# The standard library from a command line, which nothing had ever tried. A
# program is the file named and everything it imports, so every function of the
# library is one `call` reaches, and what it can hand one is what a shell can
# type. The reference says `min 3 7` is the `i32` one and `min 3.5 7.5` is the
# `f32` one -- the overload settled by how the number is written rather than by
# what it could fit -- and that sentence had nothing behind it.
mkdir "$scratch"/library
cat > "$scratch"/library/using.kest <<'KEST'
module using

import std.math
import std.text
import std.sort

fn main() -> i32 {
    let names: [text] = array()
    push(names, "b")
    sort.by(names, sort.ascending)
    return len(text.upper("a")) + math.min(1, 2) + len(names)
}
KEST
using="$scratch"/library/using.kest
for asked_for in "math.min 3 7:3" \
                 "math.min 3.5 7.5:3.5" \
                 "math.clamp 5 0 3:3" \
                 "text.upper hi:HI" \
                 "text.number 42:42" \
                 "text.number abc:none" \
                 "text.number 2147483647:2147483647" \
                 "text.number 2147483648:none" \
                 "text.number -2147483648:-2147483648" \
                 "text.number -2147483649:none" \
                 "text.real 340282400000000000000000000000000000000:none" \
                 "math.isNumber 5.0:true" \
                 "text.starts hello he:true"; do
    asking=${asked_for%:*}
    wanted=${asked_for##*:}
    # shellcheck disable=SC2086
    answered=$("$kest" call "$using" $asking 2>&1 </dev/null)
    if [ "$answered" != "$wanted" ]; then
        complain "call $asking: answered \`$answered\` and not \`$wanted\`"
    fi
done

# And what a shell cannot type, which is most of what a library holds: the
# refusal says what could not be read and where the ones of that name are, so
# a reader is told which functions there were rather than that there was a
# problem.
handed=$("$kest" call "$using" sort.by 1 2 2>&1 </dev/null)
case "$handed" in
*K0624*"cannot be written as a word"*"sort.kest"*) ;;
*)
    complain "call sort.by: a function a shell cannot hand anything to was \
refused without saying which functions there were"
    printf '%s\n' "$handed" | sed 's/^/    /' | head -4
    ;;
esac

# And a whole number read the way the language writes one. `strtoll` read
# `010` as eight where the language reads ten, took a `+` and spaces nothing
# writes, and nothing past 2^63, so a `u64` could not be handed most of what
# it holds.
cat >"$scratch"/library/words.kest <<'KEST'
module words

fn same(x: u64) -> u64 {
    return x
}

fn small(x: i8) -> i8 {
    return x
}

fn main() -> i32 {
    return 0
}
KEST
for asked_for in "same 18446744073709551615:18446744073709551615" \
                 "same 010:10" \
                 "same 0XfF:255" \
                 "small -128:-128" \
                 "small -0x80:-128" \
                 "same 18446744073709551616:K0624" \
                 "same -1:K0624" \
                 "same +5:K0624" \
                 "small 128:K0624"; do
    asking=${asked_for%:*}
    wanted=${asked_for##*:}
    # shellcheck disable=SC2086
    answered=$("$kest" call "$scratch"/library/words.kest $asking 2>&1 \
                   </dev/null)
    case "$wanted" in
    K*) case "$answered" in *"$wanted"*) answered=$wanted ;; esac ;;
    esac
    if [ "$answered" != "$wanted" ]; then
        complain "call $asking: answered \`$(printf '%s' "$answered" | head -1)\` \
and not \`$wanted\`"
    fi
done

# A program of two files that works, which is the one thing this check had
# never written: everything here is a program written to be refused, and what a
# module boundary does when nothing is wrong was left to the examples. A struct
# made in one file and read in the other, an array grown there and counted
# here, a piece of text built there and compared here -- and a call from a
# command line into the imported module by the name somebody would type, which
# used to be a name this command line put its own module in front of and then
# said back.
mkdir "$scratch"/working
cat > "$scratch"/working/shapes.kest <<'KEST'
module shapes

struct Row {
    at: i32
    weight: f32
}

fn made(n: i32) -> Row {
    return Row(n, f32(n) * 0.5)
}

fn grown(n: i32) -> [i32] {
    let out: [i32] = array()
    for i in 0..n {
        push(out, i)
    }
    return out
}

fn named(r: Row) -> text {
    return "row {r.at}"
}

fn doubled(n: i32) -> i32 {
    return n * 2
}
KEST
cat > "$scratch"/working/working.kest <<'KEST'
module working

import shapes

fn main() -> i32 {
    let r = shapes.made(3)
    let xs = shapes.grown(4)
    let name = shapes.named(r)
    if r.at != 3 {
        return 1
    }
    if len(xs) != 4 {
        return 2
    }
    if name != "row 3" {
        return 3
    }
    return 7
}
KEST
working="$scratch"/working/working.kest
"$kest" run "$working" >"$scratch"/working-said 2>&1 </dev/null
crossing_status=$?
if [ $crossing_status -ne 7 ] || [ -s "$scratch"/working-said ]; then
    complain "run: a program of two files that works answered $crossing_status"
    sed 's/^/    /' "$scratch"/working-said | head -4
fi
doubled=$("$kest" call "$working" shapes.doubled 4 2>&1 </dev/null)
if [ "$doubled" != "8" ]; then
    complain "call: a function of an imported module answered \`$doubled\`"
fi
missing=$("$kest" call "$working" shapes.nope 1 2>&1 </dev/null)
case "$missing" in
*"\`shapes.nope\`"*) ;;
*)
    complain "call: a name that is not there was said back as something else"
    printf '%s\n' "$missing" | sed 's/^/    /' | head -3
    ;;
esac

# And the same thing across two files, which is where a note has something to
# say that a line number on its own cannot: the promise is in one module and
# what breaks it is in another, so the diagnostic is about one file and its
# notes are about the other. Every note carries the file it is in for exactly
# this, and nothing here had ever made one.
mkdir "$scratch"/crossed
cat > "$scratch"/crossed/helper.kest <<'KEST'
module helper

fn grow(n: i32) -> i32 {
    let trail = [n, n, n]
    return len(trail) + n
}
KEST
cat > "$scratch"/crossed/world.kest <<'KEST'
module world

import helper

fn stepFrame(n: i32) -> i32 no.alloc {
    return helper.grow(n)
}

fn main() -> i32 {
    return stepFrame(1)
}
KEST
worlds="$scratch"/crossed/world.kest
if ! python3 - "$kest" "$carrying" "$worlds" <<'NOTES' >"$scratch"/carried-notes 2>&1
import json
import os
import re
import subprocess
import sys

asked = sys.argv[1]
read = {}


def held(path):
    """The lines of a file a note says it is about."""
    if path not in read:
        read[path] = open(path).read().split("\n")
    return read[path]


looked = 0
crossed = 0
for where in sys.argv[2:]:
    ran = subprocess.run([asked, "check", "--json", where],
                         capture_output=True, text=True,
                         stdin=subprocess.DEVNULL)
    said = json.loads(ran.stdout)
    for diagnostic in said["diagnostics"]:
        for note in diagnostic.get("notes", []):
            # The file the note says it is in rather than the one the
            # diagnostic is about: a promise in one module broken in another
            # is one diagnostic about two files, and a note read out of the
            # wrong one of them points at whatever is on that line.
            if note["file"] != diagnostic["file"]:
                crossed += 1
            named = re.findall(r"`([^`]+)`", note["message"])
            if not named:
                # `the first one` and its like: a note that names nothing is
                # about a place rather than about a thing, and the place is
                # all there is to check.
                continue
            looked += 1
            # The last part of it, because a note says what the checker calls
            # a function -- module and all -- and the line says what somebody
            # wrote.
            want = named[0].split(".")[-1]
            line = held(note["file"])[note["line"] - 1]
            if want not in line:
                print("a note says `%s` and points at a line of %s without "
                      "it: %s" % (note["message"],
                                  os.path.basename(note["file"]),
                                  line.strip()))
                raise SystemExit(1)
if looked == 0:
    print("nothing here has a note that names anything")
    raise SystemExit(1)
if crossed == 0:
    print("nothing here has a note about a file other than its own")
    raise SystemExit(1)
NOTES
then
    complain "check --json: a note points somewhere its own words are not"
    sed 's/^/    /' "$scratch"/carried-notes | head -4
fi

# The two things the command line answers that are not commands and take no
# file. A tool that wants to know what it is talking to reads the first, and a
# person who has typed the wrong thing reads the second: both were held to
# nothing, so a version that printed nothing and a `-h` that printed the usage
# to nowhere would each have been a run that looked like it worked.
# The heap a program keeps between events, and the same run with it thrown
# away. It is the one option that changes what a program is standing on rather
# than what this prints about it, and it was printed, answered, and run by
# nothing: a `--reset` that reset nothing would have said the same words as one
# that worked, because what says it happened is the number beside them.
mkdir "$scratch"/ticking
cat > "$scratch"/ticking/ticking.kest <<'KEST'
fn onEvent(event: i32) -> i32 {
    let all: [i32] = array()
    push(all, event)
    return len(all)
}

fn main() -> i32 {
    return 0
}
KEST
kept=$("$kest" tick "$scratch"/ticking/ticking.kest 3 2>&1 </dev/null)
threw=$("$kest" tick "$scratch"/ticking/ticking.kest 3 --reset 2>&1 </dev/null)
# The number rather than the words, because the words are what a heap thrown
# away by nobody would say too: what is left on the heap is nought when it has
# been thrown away and is not when it has not.
kept_bytes=$(printf '%s\n' "$kept" |
             sed -n 's/^heap *\([0-9][0-9]*\) bytes, [0-9][0-9]* taken$/\1/p')
threw_bytes=$(printf '%s\n' "$threw" |
              sed -n 's/^heap *\([0-9][0-9]*\) bytes, thrown away 3 times$/\1/p')
if [ -z "$kept_bytes" ] || [ "$kept_bytes" -eq 0 ]; then
    complain "tick: a heap nobody threw away is not still there"
    printf '%s\n' "$kept" | sed 's/^/    /' | head -4
fi
if [ -z "$threw_bytes" ] || [ "$threw_bytes" -ne 0 ]; then
    complain "tick --reset: a heap thrown away between events is still there"
    printf '%s\n' "$threw" | sed 's/^/    /' | head -4
fi

told=$("$kest" --version 2>&1 </dev/null)
if [ $? -ne 0 ]; then
    complain "--version: came back with something to say and a number"
    printf '%s\n' "$told" | sed 's/^/    /' | head -3
fi
case "$told" in
"kest "[0-9]*) ;;
*)
    complain "--version: said \`$told\`, which is not this being named and \
numbered"
    ;;
esac

# What says a file is the same file. A build says how many bytes each file it
# read is, and a size is not an answer to whether anything changed: two edits
# that keep the length are the same size and a different program. So it says a
# mark as well, and what holds it is a file edited without changing its length
# -- a mark that did not move there is a mark that moves with nothing a host
# could not already see.
mkdir "$scratch"/marking
cat > "$scratch"/marking/marking.kest <<'KEST'
fn main() -> i32 {
    let n = 1234
    return n - n
}
KEST
marked_first=$("$kest" check --json "$scratch"/marking/marking.kest 2>&1 \
               </dev/null | sed -n 's/.*"source":[0-9]*,"mark":"\([0-9a-f]*\)".*/\1/p')
was=$(wc -c <"$scratch"/marking/marking.kest)
sed 's/let n = 1234/let n = 4321/' "$scratch"/marking/marking.kest \
    >"$scratch"/marking/edited.kest
mv "$scratch"/marking/edited.kest "$scratch"/marking/marking.kest
marked_again=$("$kest" check --json "$scratch"/marking/marking.kest 2>&1 \
               </dev/null | sed -n 's/.*"source":[0-9]*,"mark":"\([0-9a-f]*\)".*/\1/p')
now=$(wc -c <"$scratch"/marking/marking.kest)
if [ -z "$marked_first" ] || [ "$was" -ne "$now" ] ||
   [ "$marked_first" = "$marked_again" ]; then
    complain "check: a file edited to the same length marks the same"
    printf '    %s bytes marked %s, then %s bytes marked %s\n' \
           "$was" "${marked_first:-nothing}" "$now" "${marked_again:-nothing}"
fi

# And what says two files are the same program to run, which is not the same
# question. A comment added moves every byte after it and moves the mark over
# the file; what the machine will run is what it was. A host caching what it
# compiled asks the second question, and a mark that could not tell the two
# apart would have it throw the cache away for a reformat.
cat > "$scratch"/marking/running.kest <<'KEST'
fn main() -> i32 {
    let n = 12
    return n - 12
}
KEST
marks_of() {
    "$kest" emit --json "$1" 2>&1 </dev/null |
    sed -n 's/.*"codeMark":"\([0-9a-f]*\)".*/\1/p'
}
runs=$(marks_of "$scratch"/marking/running.kest)
# Neither mark is about where the file is. A host that copied a program
# somewhere else, or built it from a directory of its own, is running the same
# program -- and a mark that said otherwise would have every host that moves its
# files rebuild everything once and never learn why.
mkdir "$scratch"/marking/deeper
cp "$scratch"/marking/running.kest "$scratch"/marking/deeper/moved.kest
moved=$(marks_of "$scratch"/marking/deeper/moved.kest)
if [ -z "$runs" ] || [ "$runs" != "$moved" ]; then
    complain "emit: the same program at another path runs differently"
    printf '    marked %s here and %s there\n' \
           "${runs:-nothing}" "${moved:-nothing}"
fi
# And a comment above it, written over the same file so that nothing but the
# comment is different.
{
    echo "// a comment nobody reads"
    cat "$scratch"/marking/running.kest
} >"$scratch"/marking/commented.kest
mv "$scratch"/marking/commented.kest "$scratch"/marking/running.kest
commented=$(marks_of "$scratch"/marking/running.kest)
if [ "$runs" != "$commented" ]; then
    complain "emit: a comment moved what the program runs"
    printf '    marked %s, and with a comment above it %s\n' \
           "${runs:-nothing}" "${commented:-nothing}"
fi
sed 's/return n - 12/return n + 12/' "$scratch"/marking/running.kest \
    >"$scratch"/marking/other.kest
other=$(marks_of "$scratch"/marking/other.kest)
if [ -z "$other" ] || [ "$runs" = "$other" ]; then
    complain "emit: two programs that run differently mark alike"
    printf '    both marked %s\n' "${runs:-nothing}"
fi

# And the one arithmetic all of this is made of, held where it is written twice.
# A mark over a file is FNV-1a over its bytes and `hash` over text in the
# language is FNV-1a over its bytes, and the second is written out in the
# machine's own loop because it walks to a nought rather than to a length --
# so the two are one number written in two places, and this is what says they
# still agree.
printf 'abc' >"$scratch"/marking/bytes.kest
marked_bytes=$("$kest" check --json "$scratch"/marking/bytes.kest 2>&1 \
               </dev/null | sed -n 's/.*"bytes":3,"mark":"\([0-9a-f]*\)".*/\1/p')
cat > "$scratch"/marking/hashing.kest <<'KEST'
import std.io

// Handed through a call, because a hash of a piece of text written
// down is a number the compiler works out where it stands -- and a number in
// the chunk is the folder's arithmetic, which is the half this already has.
// What is wanted here is the machine's.
fn spoken(t: text) -> text {
    return t
}

fn main() -> i32 {
    io.print("{hash(spoken("abc"))}")
    return 0
}
KEST
hashed=$("$kest" run "$scratch"/marking/hashing.kest 2>&1 </dev/null)
hashed_as_hex=$(printf '%016x' "$hashed" 2>/dev/null)
if [ -z "$marked_bytes" ] || [ "$marked_bytes" != "$hashed_as_hex" ]; then
    complain "check: a file's mark and the language's hash of its bytes differ"
    printf '    the file marked %s and `hash` said %s\n' \
           "${marked_bytes:-nothing}" "${hashed_as_hex:-nothing}"
fi

# Where the folder stops on purpose. A constant is worked out where it is
# written -- arithmetic, conversions, a case of an enum, `len`, `hash` -- and a
# choice is not one of those: it is made while running. What a reader is told
# has to say which of the two it met, because "not worked out where it is
# written" about a `match` reads like a thing that was nearly folded.
cat > "$scratch"/marking/choosing.kest <<'KEST'
const WIDE: i32 = 12
const PICKED: i32 = if WIDE > 10 -> 1 else -> 2

fn main() -> i32 {
    return PICKED
}
KEST
chose=$("$kest" emit "$scratch"/marking/choosing.kest 2>&1 </dev/null)
case "$chose" in
*"error[K0510]"*"a choice is made while running"*) ;;
*)
    complain "check: a constant that picks is refused without saying so"
    printf '%s\n' "$chose" | sed 's/^/    /' | head -4
    ;;
esac

# What is wrong in a generic's body is said once, however many copies of it there
# are, and says nothing of them. What is wrong only in copies is said of the first
# and counts the others.
{
    printf 'fn both<T>(a: T, b: T) -> T {\n    let spare = 1\n'
    printf '    return a + b\n}\n\n'
    printf 'fn kept<T, N>(run: fn() -> T, n: N) -> N {\n'
    printf '    push([run()], run())\n    return n\n}\n\n'
    printf 'fn quiet() {\n    return\n}\n\nfn main() -> i32 {\n'
    printf '    both(true, false)\n    both("a", "b")\n'
    printf '    kept(quiet, true)\n    kept(quiet, 1.0)\n'
    printf '    return both(1, 2) + kept(quiet, 1)\n}\n'
} >"$scratch"/copies.kest
"$kest" check "$scratch"/copies.kest >"$scratch"/copies.said 2>&1 </dev/null
if [ "$(grep -c 'reads `spare`' "$scratch"/copies.said)" != 1 ] ||
    [ "$(grep -c 'does not apply to `T`' "$scratch"/copies.said)" != 1 ] ||
    [ "$(grep -c 'this copy was asked for' "$scratch"/copies.said)" != 1 ] ||
    [ "$(grep -c '`N` is `bool`; 2 more copies are wrong here too' \
              "$scratch"/copies.said)" != 1 ]; then
    complain "check: what is wrong in three copies of a generic was not said once"
    sed 's/^/    /' "$scratch"/copies.said | head -30
fi

# What a refused call says of its arguments: what is wrong in one, never that a
# right one is wrong alone, and a ceiling on copies though the call that reaches
# it is inside another. Each is the codes of its errors, in order, and what
# `main` returns.
wrong=""
while IFS='|' read -r codes call; do
    cat >"$scratch"/inside.kest <<EOF
struct Two<A, B> {
    a: A
    b: B
}

fn id<T>(x: T) -> T {
    return x
}

fn less<T: orders>(a: T, b: T) -> bool {
    return a < b
}

fn all<T>(a: T, b: T, n: i64, o: i32?, f: fn(T, T) -> bool, g: block(T)) -> i32 {
    return 1
}

fn made<A, B>(b: B) -> Two<A, B> {
    return made(b)
}

fn takes(p: Two<text, text>) -> i32 {
    return 1
}

fn deeper<T>(x: T) -> i32 {
    return id(deeper([x]))
}

fn main() -> i32 {
    let v = 1
    return $call
}
EOF
    said=$("$kest" check "$scratch"/inside.kest 2>&1 </dev/null |
        sed -n 's/^error\[\(K[0-9]*\)\].*/\1/p' | tr '\n' ' ')
    [ "$said" = "$codes " ] || wrong="$wrong \`$call\` said \`$said\`"
done <<'EOF'
K0306|all(missing, v, 3000000000, none, if v == 1 -> less else -> less, |x| id(x))
K0310 K0307|takes(v).nosuch()
K0308 K0306|v(missing)
K0322|id(none)
K0310|takes(made(v))
K0375|deeper(v)
EOF
if [ -n "$wrong" ]; then
    complain "check: a call that is refused, inside:$wrong"
fi

# What the first word of a call stands for, where one file has it mean two
# things: a name the body holds, a parameter, a constant, an enum, a function,
# a host type, an imported module, or the file's own module. A row is the two,
# the call, what 0.15.0 took it for and what it is: one of the two, or the code
# that refuses it. What 0.15.0 accepted has to stay what it was, since a call
# that changes its meaning changes it in silence. `less` is `over` without a
# function of the file's that takes a function, which is what lets a function
# named like a module give way to it. The order is written over
# `is_method_call`.
mkdir -p "$scratch"/words/far
if ! python3 - "$kest" "$scratch"/words >"$scratch"/words/said 2>&1 <<'WORDS'; then
import re, subprocess, sys
kest, room = sys.argv[1:3]
ROWS = """
body param | parts.over(6) | K0318 | K0318
body const | parts.over(6) | body | body
body enum | parts.over(6) | body | body
body fn | parts.over(6) | body | body
body host | parts.over(6) | body | body
body import | parts.over(6) | body | body
body own | parts.over(6) | body | body
param const | parts.over(6) | param | param
param enum | parts.over(6) | param | param
param fn | parts.over(6) | param | param
param host | parts.over(6) | param | param
param import | parts.over(6) | param | param
param own | parts.over(6) | param | param
const enum | parts.over(6) | const | const
const fn | parts.over(6) | K0304 | K0304
const host | parts.over(6) | const | const
const import | parts.over(6) | const | const
const own | parts.over(6) | const | const
fn enum | parts.over(6) | fn | fn
fn host | parts.over(6) | fn | fn
fn import | parts.over(6) | fn | fn
fn own | parts.over(6) | fn | fn
fn enum | parts.less(6) | K0329 | enum
fn host | parts.less(6) | K0307 | host
fn import | parts.less(6) | K0307 | import
fn own | parts.less(6) | K0307 | own
enum host | parts.over(6) | enum | enum
enum import | parts.over(6) | enum | enum
enum own | parts.over(6) | enum | enum
host import | parts.over(6) | host | host
host own | parts.over(6) | K0304 | K0304
import own | parts.over(6) | K0328 | K0328
import | parts.NONE.over(6) | K0307 | import
fn import | parts.NONE.over(6) | import | import
import | parts.Kind.over(6) | import | import
fn import | parts.Kind.over(6) | a constant | a constant
import | parts.Plain.less.over(6) | K0307 | K0307
fn import | parts.Plain.less.over(6) | import | import
import | parts.Marks.Seen.over(6) | K0307 | K0307
fn import | parts.Marks.Seen.over(6) | import | import
import | parts.NONE.held.over(6) | K0307 | import
fn import | parts.NONE.held.over(6) | import | import
import | parts.RUN[0].over(6) | K0307 | import
fn import | parts.RUN[0].over(6) | import | import
"""
OF_A_VALUE = """struct Held {
    what: text
}

fn over(h: Held, n: i32) -> text {
    return h.what
}

fn over(f: fn(i32) -> text, n: i32) -> text {
    return f(n)
}

fn said(what: text) -> text {
    return what
}
"""
NAMES = """
fn over(n: i32) -> text {
    return "%s"
}

fn less(n: i32) -> text {
    return "%s"
}
"""
# `Kind` is an enum and a constant there. A case comes before a method on the
# constant, except beside a function of the file's, where 0.15.0 had it so.
IMPORTED = """
struct Held {
    what: text
}

struct Kept {
    what: text
    held: Held
}

enum Plain {
    more
    less
}

flags Marks: u8 {
    Seen
}

const NONE: Kept = Kept("import", Held("import"))

const RUN: [Kept; 1] = [Kept("import", Held("import"))]

const Kind: Kept = Kept("a constant", Held(""))

enum Kind {
    over(i32)
}

fn over(k: Kept, n: i32) -> text {
    return k.what
}

fn over(h: Held, n: i32) -> text {
    return h.what
}

fn over(p: Plain, n: i32) -> text {
    return "import"
}

fn over(m: Marks, n: i32) -> text {
    return "import"
}
"""
CASES = """
fn said(what: %s) -> text {
    return "%s"
}
"""
DECLARED = {
    "const": 'const parts: Held = Held("const")\n',
    "enum": "enum parts {\n    over(i32)\n    less(i32)\n}\n"
            + CASES % ("parts", "enum"),
    "fn": 'fn parts(n: i32) -> text {\n    return "fn"\n}\n',
    "host": "extern fn parts.over(n: i32) -> text\n"
            "extern fn parts.less(n: i32) -> text\n",
    "own": NAMES % ("own", "own"),
}
wrong = 0
for row in ROWS.strip().split("\n"):
    means, call, was, now = [each.strip() for each in row.split("|")]
    means = means.split()
    module = "parts" if "own" in means else "main"
    path = "far.parts" if module == "parts" else "parts"
    text = "module %s\n\nimport std.io\n" % module
    if "import" in means:
        text += "import %s\n" % path
        with open("%s/%s.kest" % (room, path.replace(".", "/")), "w") as out:
            out.write("module %s\n" % path + IMPORTED
                      + NAMES % ("import", "import"))
    text += "\n" + OF_A_VALUE
    text += "".join("\n" + DECLARED[each] for each in means if each in DECLARED)
    if "Kind" in call:
        text += CASES % ("parts.Kind", "import")
    handed = "param" in means
    text += "\nfn tried(%s) {\n" % ("parts: Held" if handed else "")
    if "body" in means:
        text += '    let parts = Held("body")\n'
    text += "    io.print(said(%s))\n}\n" % call
    text += "\nfn main() {\n    tried(%s)\n}\n" % (
        'Held("param")' if handed else "")
    with open(room + "/start.kest", "w") as out:
        out.write(text)
    ran = subprocess.run([kest, "run", room + "/start.kest"],
                         capture_output=True, text=True, encoding="utf-8")
    refused = re.search(r"^error\[(K\d+)\]", ran.stderr, re.M)
    found = refused.group(1) if refused else ran.stdout.strip()
    if "the host does not provide `parts." in ran.stderr:
        found = "host"
    if found != now or (was != now and not was.startswith("K")):
        print("`%s` where `parts` is %s was %s, should be %s and is %s"
              % (call, " and ".join(means), was, now, found or ran.stderr))
        wrong += 1
sys.exit(wrong > 0)
WORDS
    complain "check: a word that stands for two things:
$(sed 's/^/    /' "$scratch"/words/said)"
fi

# A project made, built, tested and looked over, which is the workflow section
# 22 asks for and the first thing a reader does. It is made in a room of this
# check's own, because `new` refuses a directory that is already there -- which
# is the whole of how somebody does not lose a project.
#
# One sentence for all of it, because what went wrong is written into it and a
# sentence per case is a sentence per case to be seen said.
mkdir -p "$scratch"/projects
here=$(pwd)
wrong=""
(cd "$scratch"/projects && "$kest" new demo) >"$scratch"/projects/made 2>&1 ||
    wrong="a project could not be made"
if [ -z "$wrong" ] && [ ! -f "$scratch"/projects/demo/kest.project ]; then
    wrong="a project was made with no manifest in it"
fi
if [ -z "$wrong" ] && [ ! -f "$scratch"/projects/demo/src/main.kest ]; then
    wrong="a project was made with no program in it"
fi
if [ -z "$wrong" ]; then
    case "$(cd "$scratch"/projects/demo && "$kest" doctor 2>&1)" in
    *"nothing here is wrong"*) ;;
    *) wrong="a project this command line just made is wrong" ;;
    esac
fi
if [ -z "$wrong" ]; then
    # A project written under another deterministic profile, which is said and
    # is no fault, and one that names none, which has nothing to be told.
    mkdir -p "$scratch"/projects/older/src "$scratch"/projects/unsaid/src
    cp "$scratch"/projects/demo/src/main.kest "$scratch"/projects/older/src/
    cp "$scratch"/projects/demo/src/main.kest "$scratch"/projects/unsaid/src/
    sed 's/^profile .*/profile kest-det 1/' \
        "$scratch"/projects/demo/kest.project \
        >"$scratch"/projects/older/kest.project
    sed '/^profile /d' "$scratch"/projects/demo/kest.project \
        >"$scratch"/projects/unsaid/kest.project
    if ! (cd "$scratch"/projects/older && "$kest" doctor) \
            >"$scratch"/projects/told 2>&1; then
        wrong="another profile was called a fault"
    elif ! grep -q "written under kest-det 1$" "$scratch"/projects/told; then
        wrong="a project written under another profile was not told so"
    fi
    for one in demo:true older:false unsaid:null; do
        said=$(cd "$scratch"/projects/"${one%%:*}" && "$kest" doctor --json)
        case "$said" in
        *"\"profileSame\":${one#*:},"*) ;;
        *) wrong="\`kest doctor --json\` misread the profile of ${one%%:*}" ;;
        esac
        if [ "${one#*:}" != false ] &&
            (cd "$scratch"/projects/"${one%%:*}" && "$kest" doctor) |
            grep -q "^profile "; then
            wrong="\`kest doctor\` told ${one%%:*} of a profile it is not under"
        fi
    done
fi
if [ -z "$wrong" ]; then
    # `build` with no file at all, which is what being inside a project means,
    # and nothing said, which is what a build that worked says.
    if ! (cd "$scratch"/projects/demo && "$kest" build) \
            >"$scratch"/projects/built 2>&1; then
        wrong="a project this command line just made will not build"
    elif [ -s "$scratch"/projects/built ]; then
        wrong="a build that worked said something"
    fi
fi
if [ -z "$wrong" ]; then
    case "$(cd "$scratch"/projects/demo &&
            "$kest" test tests/adding.kest 2>&1)" in
    *"1 of 1 passed"*) ;;
    *) wrong="a test this command line just wrote does not pass" ;;
    esac
fi
if [ -z "$wrong" ]; then
    # And without naming one, which is what the manifest's `tests` line says:
    # a project is a thing to be inside. A line that is read and never asked
    # for runs nothing and says so as a pass.
    case "$(cd "$scratch"/projects/demo && "$kest" test 2>&1)" in
    *"tests/adding.kest"*"1 of 1 passed"*) ;;
    *) wrong="a project's own tests do not run when none is named" ;;
    esac
fi
if [ -z "$wrong" ]; then
    # And a project that says where its tests are and has none there, which is
    # a project saying something that is not so.
    mv "$scratch"/projects/demo/tests/adding.kest \
        "$scratch"/projects/demo/adding.kest.kept
    said_it=$(cd "$scratch"/projects/demo && "$kest" test 2>&1) &&
        said_it="$said_it and came back nought"
    case "$said_it" in
    *"K0649"*"no program there"*) ;;
    *) wrong="a project with no program where its tests are said nothing" ;;
    esac
    mv "$scratch"/projects/demo/adding.kest.kept \
        "$scratch"/projects/demo/tests/adding.kest
fi
if [ -z "$wrong" ]; then
    # And a test that fails, which is what a runner is for.
    printf 'fn main() -> i32 {\n    return 7\n}\n' \
        > "$scratch"/projects/demo/tests/failing.kest
    said_it=$(cd "$scratch"/projects/demo &&
        "$kest" test tests/failing.kest 2>&1) &&
        said_it="$said_it and came back nought"
    case "$said_it" in
    *FAILED*"answered 7"*) ;;
    *) wrong="a test that fails is not said to have" ;;
    esac
fi
if [ -z "$wrong" ]; then
    # And names a project can have that a fixed buffer could not: a quote and
    # a backslash, which the JSON answer printed as typed, and 240 bytes,
    # whose manifest did not fit in 1024 and was made as nothing, said by
    # nothing.
    mkdir -p "$scratch"/named
    long=$(printf '%240s' '' | tr ' ' q)
    if ! (cd "$scratch"/named && "$kest" new --json 'a"b\c') \
            >"$scratch"/named/said 2>&1 ||
       ! python3 -c '
import json
import sys

if json.load(open(sys.argv[1])).get("made") != "a\"b\\c":
    sys.exit(1)' "$scratch"/named/said 2>/dev/null; then
        wrong="\`kest new --json\` wrote a name with a quote in it as broken JSON"
    elif ! (cd "$scratch"/named && "$kest" new "$long") \
            >"$scratch"/named/said 2>&1 ||
       [ ! -f "$scratch/named/$long/kest.project" ] ||
       [ ! -f "$scratch/named/$long/src/main.kest" ] ||
       [ ! -f "$scratch/named/$long/tests/adding.kest" ]; then
        wrong="a project with a 240-byte name was not made whole"
    fi
    # And names a manifest line or a file system cannot hold, each refused
    # with its own code before anything is made: a byte that is not UTF-8,
    # which the JSON answer printed raw; a line break, which wrote the rest of
    # the name into the manifest as lines of its own; and a directory of 256
    # bytes, one more than a file system names, whose reason was cut inside a
    # character once it ran past 512 bytes. 255 bytes is a name.
    rm -rf "$scratch"/named/*
    for refused in "$(printf 'a\377b')" "$(printf 'a\nedition 9')" \
            "$(printf '%256s' '' | tr ' ' q)" \
            "q/$(i=0; while [ $i -lt 128 ]; do printf '\303\251'; i=$((i + 1)); done)"; do
        [ -n "$wrong" ] && break
        if (cd "$scratch"/named && "$kest" new --json "$refused") \
                >"$scratch"/named/said 2>&1; then
            wrong="\`kest new\` made a project of a name it cannot hold"
        elif ! python3 -c '
import json
import sys

said = json.load(open(sys.argv[1]))
if said["diagnostics"][0]["code"] != "K0667":
    sys.exit(1)' "$scratch"/named/said 2>/dev/null; then
            wrong="\`kest new\` refused a name it cannot hold without K0667 in JSON"
        elif [ -n "$(ls -A "$scratch"/named | grep -vx said)" ]; then
            wrong="\`kest new\` refused a name and left something made"
        fi
    done
    at_most=$(printf '%255s' '' | tr ' ' q)
    if [ -z "$wrong" ] &&
       ! (cd "$scratch"/named && "$kest" new "$at_most") >/dev/null 2>&1; then
        wrong="\`kest new\` refused a 255-byte name"
    fi
fi
if [ -z "$wrong" ]; then
    # And a manifest with a line nothing knows, which is refused rather than
    # read past: a misspelt line reads exactly like one that is not there.
    printf 'project one\nentyr src/main.kest\n' \
        > "$scratch"/projects/kest.project
    case "$(cd "$scratch"/projects && "$kest" doctor 2>&1)" in
    *"says something this does not know"*) ;;
    *) wrong="a project with a line nothing knows is read anyway" ;;
    esac
    # And the same asked for as JSON, which looked for a project in a
    # directory called `--json` and said nothing was wrong.
    case "$(cd "$scratch"/projects && "$kest" doctor --json 2>&1)" in
    *'"projectSaid":"a project says something this does not know","wrong":true'*) ;;
    *) wrong="\`kest doctor --json\` read past a project it could not read" ;;
    esac
    rm -f "$scratch"/projects/kest.project
fi
if [ -z "$wrong" ] && [ -z "$no_deep" ]; then
    # A project under a directory whose path is longer than the 1024
    # bytes its manifest's path was cut to, named by that whole path: the cut
    # path named no manifest, so its sources were never looked under and the
    # import was refused.
    deep="$scratch"/deep
    for piece in 1 2 3 4 5 6; do
        deep="$deep/$(printf '%190s' '' | tr ' ' d)"
    done
    mkdir -p "$deep"/src "$deep"/lib/dep
    printf 'project deep\nentry src/main.kest\nsource lib\n' \
        >"$deep"/kest.project
    printf 'module dep.thing\n\nfn seven() -> i32 {\n    return 7\n}\n' \
        >"$deep"/lib/dep/thing.kest
    printf 'module src.main\n\nimport dep.thing\n\nfn main() -> i32 {\n    return thing.seven()\n}\n' \
        >"$deep"/src/main.kest
    "$kest" run "$deep"/src/main.kest >/dev/null 2>&1
    if [ $? -ne 7 ]; then
        wrong="a project under a path longer than 1024 bytes was not found"
    fi
fi
if [ -z "$wrong" ] && [ -z "$no_deep" ]; then
    # And a standard library under that directory, named by `KEST_LIB`: the
    # paths that asked for it were cut to 1024 bytes, so `doctor` said it was
    # not found, a file that used `io` without importing it was given no hint,
    # and a release said `kest.h` and the archive were not there. A compiler
    # that writes down what it was handed stands in for one, because what is
    # asked here is where the release looked.
    deep_lib="$deep/library/lib/"
    mkdir -p "$deep_lib" "$deep"/library/include
    cp -r "$here"/lib/std "$deep_lib"std
    : >"$deep"/library/include/kest.h
    : >"$deep"/library/libkest.a
    printf 'module plain\n\nfn main() -> i32 {\n    io.print("x")\n    return 0\n}\n' \
        >"$deep"/plain.kest
    printf 'module handed\n\nfn main() -> i32 {\n    return 0\n}\n' \
        >"$deep"/handed.kest
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" >"$LONG_HANDED"\nexit 1\n' \
        >"$scratch"/long-handed-cc
    chmod +x "$scratch"/long-handed-cc
    case "$(cd "$deep" && KEST_LIB="$deep_lib" "$kest" doctor 2>&1)" in
    *"found, and \`import std.io\` will resolve"*) ;;
    *) wrong="\`kest doctor\` did not find a library under a path longer than 1024 bytes" ;;
    esac
    case "$(KEST_LIB="$deep_lib" "$kest" check "$deep"/plain.kest 2>&1)" in
    *"\`std.io\` is in the library, and this file does not import it"*) ;;
    *) wrong="a library under a path longer than 1024 bytes did not say \`std.io\` was in it" ;;
    esac
    (cd "$deep" && LONG_HANDED="$scratch"/long-handed CC="$scratch"/long-handed-cc \
        KEST_LIB="$deep_lib" "$kest" build --release handed.kest \
        >/dev/null 2>&1 </dev/null)
    if ! grep -qxF -- "-I$deep_lib../include/" "$scratch"/long-handed 2>/dev/null ||
       ! grep -qxF -- "$deep_lib../libkest.a" "$scratch"/long-handed; then
        wrong="a release did not find \`kest.h\` and the archive beside a library under a path longer than 1024 bytes"
    fi
fi
if [ -z "$wrong" ]; then
    # An edition this compiler has not got is refused rather than read as
    # the nearest one, and a manifest that names none was written against
    # the first: what it meant the day it was written is what it means. And
    # `kest new` writes the line.
    printf 'project one\nentry src/main.kest\nedition 2099\n' \
        > "$scratch"/projects/kest.project
    case "$(cd "$scratch"/projects && "$kest" doctor 2>&1)" in
    *"says an edition this does not know"*) ;;
    *) wrong="a project written in an edition nobody has was read anyway" ;;
    esac
    printf 'project one\nentry src/main.kest\n' \
        > "$scratch"/projects/kest.project
    case "$(cd "$scratch"/projects && "$kest" doctor --json 2>&1)" in
    *'"edition":"2026"'*) ;;
    *) wrong="a project that names no edition is not read as the first" ;;
    esac
    rm -f "$scratch"/projects/kest.project
    case "$(cat "$scratch"/projects/demo/kest.project)" in
    *"
edition 2026"*) ;;
    *) wrong="\`kest new\` wrote a project that names no edition" ;;
    esac
fi
if [ -z "$wrong" ]; then
    # And the way somebody who unpacked an archive runs it: `bin` on the path
    # and nothing installed, which is what the README says is all it takes. A
    # shell that finds `kest` on the path hands over the bare name, so probing
    # beside "the program" probes beside whatever directory the caller is
    # standing in -- and the library sitting next to the binary is not found.
    # Standing somewhere else on purpose, because standing in the archive
    # would pass either way.
    unpacked="$scratch"/unpacked
    rm -rf "$unpacked"
    mkdir -p "$unpacked"/bin "$unpacked"/lib/kest
    cp "$kest" "$unpacked"/bin/kest
    cp -r lib/std "$unpacked"/lib/kest/std
    mkdir -p "$scratch"/elsewhere
    printf 'import std.io\n\nfn main() -> i32 {\n    io.print("unpacked")\n    return 0\n}\n' > "$scratch"/elsewhere/first.kest
    said=$(cd "$scratch"/elsewhere &&
        PATH="$unpacked/bin:$PATH" KEST_LIB= kest run first.kest 2>&1)
    case "$said" in
    *unpacked*) ;;
    *) wrong="an unpacked archive with its \`bin\` on the path cannot find the library beside it: $said" ;;
    esac
    if [ -z "$wrong" ]; then
        said=$(cd "$scratch"/elsewhere &&
            PATH="$unpacked/bin:$PATH" KEST_LIB= kest doctor 2>&1)
        case "$said" in
        *"found, and \`import std.io\` will resolve"*) ;;
        *) wrong="an unpacked archive on the path says its library is not there: $said" ;;
        esac
    fi
fi
if [ -n "$wrong" ]; then
    complain "project: the workflow a reader starts with does not work: $wrong"
fi

# What `kest profile` says a run did, held to the two things it is: counts and
# no durations. A program that calls a body four times is said to have called
# it four times, and a run says the same numbers in both forms -- the object a
# run writes carries the profile rather than a second object on another
# stream.
mkdir -p "$scratch"/counting
cat > "$scratch"/counting/counting.kest <<'KEST'
fn twice(n: i32) -> i32 {
    return n * 2
}

fn main() -> i32 {
    let total = 0
    for i in 0..4 {
        total += twice(i)
    }
    if total != 12 {
        return 1
    }
    return 0
}
KEST
"$kest" profile "$scratch"/counting/counting.kest \
    >"$scratch"/counting/out 2>"$scratch"/counting/said </dev/null
case "$(cat "$scratch"/counting/said)" in
*"twice#i32"*"4 call(s)"*) ;;
*)
    complain "profile: a body called four times is not said to be"
    sed 's/^/    /' "$scratch"/counting/said | head -4
    ;;
esac
case "$(cat "$scratch"/counting/said)" in
*ns*|*second*|*millisecond*)
    complain "profile: a count was written as a duration, and a clock is the \
host's"
    ;;
esac
if [ -s "$scratch"/counting/out ]; then
    complain "profile: what a run did was written where the program writes"
fi
# And the same run read the other way. The Python answers with a word rather
# than a sentence, because a sentence written in a check is a sentence that has
# to have been seen said and this is the same complaint as the ones above.
agreed=$("$kest" profile --json "$scratch"/counting/counting.kest \
    2>/dev/null </dev/null | python3 -c '
import json, sys
held = json.load(sys.stdin)
profile = held.get("profile")
answer = "no"
if profile is not None and profile["calls"] >= 4 and profile["steps"] > 0:
    named = [one for one in profile["bodies"]
             if one["name"].startswith("twice")]
    if len(named) == 1 and named[0]["calls"] == 4:
        answer = "yes"
print(answer)
')
if [ "$agreed" != "yes" ]; then
    complain "profile: a body called four times is not said to be"
fi

# The debugger, driven the way a person drives it: a breakpoint at a line, a
# run that stops there, the frames, what the body called its slots and what is
# in them, a step that moves a line, and a run to the end. What it holds is
# that a breakpoint stops the machine where the line is and that carrying on
# from one goes somewhere else -- which is the whole of what a breakpoint in a
# loop needs and the thing that is easy to get wrong.
#
# One sentence, because what went wrong is written into it.
mkdir -p "$scratch"/stopping
cat > "$scratch"/stopping/stopping.kest <<'KEST'
fn counted(upto: i32) -> i32 {
    let total = 0
    for i in 0..upto {
        total += i
    }
    return total
}

fn main() -> i32 {
    if counted(4) != 6 {
        return 1
    }
    return 0
}
KEST
# Written to a file and read from it rather than piped in: a debugger stops
# reading the moment it is told to quit, and a `printf` still holding bytes for
# a pipe nobody is reading is a `printf` that fails -- which is a check that
# refuses for a reason that has nothing to do with what it is checking.
cat > "$scratch"/stopping/asking <<'STOPPING'
break 4
run
where
locals
next
locals
continue
locals
continue
continue
continue
quit
STOPPING
"$kest" debug "$scratch"/stopping/stopping.kest \
    <"$scratch"/stopping/asking >"$scratch"/stopping/said 2>&1
debug_wrong=""
case "$(cat "$scratch"/stopping/said)" in
*"stopping.kest:4:"*) ;;
*) debug_wrong="a breakpoint at a line did not stop where the line is" ;;
esac
if [ -z "$debug_wrong" ]; then
    case "$(cat "$scratch"/stopping/said)" in
    *"-> "*"in counted"*"   "*"in main"*) ;;
    *) debug_wrong="the frames do not say what called what" ;;
    esac
fi
if [ -z "$debug_wrong" ]; then
    case "$(cat "$scratch"/stopping/said)" in
    *"total"*"slot"*|*"upto"*"slot"*) ;;
    *) debug_wrong="a stopped machine does not say what the body called its \
slots" ;;
    esac
fi
if [ -z "$debug_wrong" ]; then
    # Four turns of the loop and a run to the end: a breakpoint in a loop that
    # could not be carried on from would stop at the same place for ever.
    seen=$(grep -c 'stopped at' "$scratch"/stopping/said)
    case "$(cat "$scratch"/stopping/said)" in
    *"the program finished"*)
        if [ "$seen" -lt 4 ]; then
            debug_wrong="a breakpoint in a loop was met $seen time(s)"
        fi
        ;;
    *) debug_wrong="a program under the debugger did not finish" ;;
    esac
fi
# And the program itself, which a breakpoint written into it and taken out
# again must leave exactly as it was.
if [ -z "$debug_wrong" ]; then
    if ! "$kest" run "$scratch"/stopping/stopping.kest >/dev/null 2>&1; then
        debug_wrong="a program that had been debugged does not run"
    fi
fi
# And a local the body has not reached yet, which holds whatever the frame
# before it left: `other` leaves numbers where `later` keeps `s`, so `locals`
# at line 11 read a number as where a piece of text is and the debugger died
# on it. A slot is said only where the proof says the body wrote it, and text
# only where it says the two slots are one piece.
cat > "$scratch"/stopping/early.kest <<'KEST'
import std.io

fn other() -> i64 {
    let a: i64 = 123456
    let b: i64 = 7
    let c: i64 = a * b
    return a + b + c
}

fn later(n: i64) -> i64 {
    let k: i64 = n + 1
    let s = "seen {n} here"
    io.print(s)
    return k
}

fn main() -> i32 {
    let x = other()
    if later(x) != 987656 {
        return 1
    }
    return 0
}
KEST
cat > "$scratch"/stopping/early-asking <<'STOPPING'
break 11
run
locals
next
next
locals
continue
quit
STOPPING
"$kest" debug "$scratch"/stopping/early.kest \
    <"$scratch"/stopping/early-asking >"$scratch"/stopping/early-said 2>&1
if [ -z "$debug_wrong" ]; then
    case "$(cat "$scratch"/stopping/early-said)" in
    *"s "*"not written yet"*"s "*'"seen 987655 here"'*"the program finished"*)
        ;;
    *) debug_wrong="a local the body had not written yet was read as what the \
frame before it left" ;;
    esac
fi
# And a breakpoint named by a full path longer than the 512 bytes a command
# was read in: the start of the path was taken for a line in this file and
# refused, and the rest of it was run as a word of its own.
if [ -z "$debug_wrong" ]; then
    far="$scratch"/stopping
    for piece in 1 2 3; do
        far="$far/$(printf '%190s' '' | tr ' ' d)"
    done
    mkdir -p "$far"
    cp "$scratch"/stopping/stopping.kest "$far"/stopping.kest
    printf 'break %s/stopping.kest:4\nrun\nquit\n' "$far" |
        "$kest" debug "$far"/stopping.kest >"$scratch"/stopping/far-said 2>&1
    case "$(cat "$scratch"/stopping/far-said)" in
    *"not a word here"*) debug_wrong="a long command was run as two" ;;
    *"stopped at"*) ;;
    *) debug_wrong="a breakpoint named by a long path did not stop" ;;
    esac
fi
# And a line past the most a command may be, which is read through and
# refused rather than held, however long it goes on: the commands after it
# are still read, and the program still runs.
if [ -z "$debug_wrong" ]; then
    most_command=$(sed -n 's/^#define KEST_MOST_COMMAND_BYTES \([0-9]*\)$/\1/p' \
                       src/debug.c)
    {
        printf 'break '
        head -c $((${most_command:-0} + 10)) /dev/zero | tr '\0' 4
        printf '\nrun\nquit\n'
    } | "$kest" debug "$scratch"/stopping/stopping.kest \
        >"$scratch"/stopping/long-said 2>&1
    case "$(cat "$scratch"/stopping/long-said)" in
    *"a command is at most ${most_command:-?} bytes"*"the program finished"*) ;;
    *) debug_wrong="a command past the most a command may be was not refused" ;;
    esac
fi
# And everything the conversation says back when asked what it cannot do:
# `help`, a `break` with no line or a line nothing came from, a step and the
# frames before anything runs, a word it does not know, a second `run`, a
# name the body does not have. A float and a truth said as values, and a run
# that ends in a refusal, which is reported and leaves nothing running.
if [ -z "$debug_wrong" ]; then
    cat > "$scratch"/stopping/wording.kest <<'KEST'
fn halved(x: f64, on: bool) -> f64 {
    if on {
        return x / 2.0
    }
    return x
}

fn broken(at: i32) -> i32 {
    let xs = [1, 2]
    return xs[at]
}

fn main() -> i32 {
    let half = halved(5.0, true)
    if half != 2.5 {
        return 1
    }
    return broken(7)
}
KEST
    printf '%s\n' help '' break 'break 99' next where locals frobnicate \
        'break 2' run run locals 'locals nosuch' continue continue where \
        locals quit >"$scratch"/stopping/wording-asking
    "$kest" debug "$scratch"/stopping/wording.kest \
        <"$scratch"/stopping/wording-asking \
        >"$scratch"/stopping/wording-said 2>&1
    case "$(cat "$scratch"/stopping/wording-said)" in
    *"break <line>   stop where that line is run"*"\`break\` wants a line"*"no instruction came from line 99"*"nothing is running: \`run\` first"*"nothing is running"*"nothing is running"*"\`frobnicate\` is not a word here"*"stopped at "*"wording.kest:2:"*"it is already running"*"x "*"slot 0  5"*"on "*"slot 1  true"*"no name here is that"*"K0604"*"the program stopped and did not finish"*"nothing is running: \`run\` first"*"nothing is running"*"nothing is running"*) ;;
    *) debug_wrong="what the conversation says when asked what it cannot do, \
or a float, a truth or a refusal, was not said" ;;
    esac
fi
# And a line that is not one: `4x` was line 4, and so was 2^32 + 4, because the
# number was read as far as it was digits and wrapped where a line number
# does. Line 4 is the one the breakpoint above stops at, so either would have
# stopped there.
if [ -z "$debug_wrong" ]; then
    for wrongly in 4x 4294967300 +4; do
        printf 'break %s\nrun\nquit\n' "$wrongly" |
            "$kest" debug "$scratch"/stopping/stopping.kest \
                >"$scratch"/stopping/wrongly-said 2>&1
        case "$(cat "$scratch"/stopping/wrongly-said)" in
        *"breakpoint at"*|*"stopped at"*)
            debug_wrong="\`break $wrongly\` set a breakpoint"
            ;;
        *"\`$wrongly\` is not a line"*) ;;
        *) debug_wrong="\`break $wrongly\` was not refused as a line" ;;
        esac
    done
fi
# And a line with a call on it, stepped from both ways: `next` carries on while
# the machine is deeper than it was, so it goes over `counted` to the line
# after, and `step` stops in `counted` at its first line. Every step above was
# from a line with no call on it, where the two cannot be told apart.
if [ -z "$debug_wrong" ]; then
    for how in next step; do
        printf 'break 10\nrun\n%s\nquit\n' "$how" |
            "$kest" debug "$scratch"/stopping/stopping.kest \
                >"$scratch"/stopping/"$how"-said 2>&1
    done
    case "$(cat "$scratch"/stopping/next-said)" in
    *"stopped at "*"stopping.kest:10:"*"in main"*"stopped at "*"stopping.kest:13:"*"in main"*) ;;
    *) debug_wrong="\`next\` from a line with a call on it did not go over the \
call to the line after" ;;
    esac
    case "$(cat "$scratch"/stopping/step-said)" in
    *"stopped at "*"stopping.kest:10:"*"in main"*"stopped at "*"stopping.kest:2:"*"in counted"*) ;;
    *) debug_wrong="\`step\` from a line with a call on it did not stop in what \
it called" ;;
    esac
fi
if [ -n "$debug_wrong" ]; then
    complain "debug: a machine stopped and asked about: $debug_wrong"
    sed 's/^/    /' "$scratch"/stopping/said | head -8
fi

# And a slot that holds where the value is rather than the value, which a `for`
# binds its element as where the body never writes it: a copy a turn saved and
# nothing a program can tell. What a debugger printed for one was the address
# as a decimal number, which reads as a `Body` with 94381350649872 in it.
cat > "$scratch"/stopping/walking.kest <<'KEST'
struct Body {
    x: i32
    y: i32
}

fn total(bodies: [Body]) -> i32 {
    let sum = 0
    for b in bodies {
        sum += b.x
    }
    return sum
}

fn main() -> i32 {
    let bodies: [Body] = array()
    push(bodies, Body(2, 3))
    push(bodies, Body(4, 5))
    if total(bodies) != 6 {
        return 1
    }
    return 0
}
KEST
cat > "$scratch"/stopping/walking-asking <<'STOPPING'
break 9
run
locals
continue
continue
quit
STOPPING
"$kest" debug "$scratch"/stopping/walking.kest \
    <"$scratch"/stopping/walking-asking >"$scratch"/stopping/walking-said 2>&1
case "$(cat "$scratch"/stopping/walking-said)" in
*"b "*"at 0x"*) ;;
*)
    complain "debug: a slot that holds where a value is was shown as though \
it held the value"
    sed 's/^/    /' "$scratch"/stopping/walking-said | head -8
    ;;
esac

# A local holding 400 bytes of text. What a slot holds was written into 256
# bytes, so `locals` showed the text cut short, with no closing quote and
# nothing to say there was more. It is shown whole.
long_text=$(printf 'word%.0s' $(seq 100))
printf 'fn show(s: text) -> i32 {\n    let n = len(s)\n    return n - 400\n}\n\nfn main() -> i32 {\n    return show("%s")\n}\n' \
    "$long_text" >"$scratch"/stopping/long.kest
printf 'break 2\nrun\nlocals\ncontinue\nquit\n' >"$scratch"/stopping/long-asking
"$kest" debug "$scratch"/stopping/long.kest \
    <"$scratch"/stopping/long-asking >"$scratch"/stopping/long-said 2>&1
case "$(cat "$scratch"/stopping/long-said)" in
*"slot 0  \"$long_text\""*) ;;
*)
    complain "debug: a long piece of text was not shown whole"
    ;;
esac

# And the same debugger driven the way an editor drives it, over the Debug
# Adapter Protocol: launched on a file, a breakpoint set on a line inside a
# loop, the frames and a frame's variables asked for, stepped, carried on to the
# end, and a file that does not compile launched too. What it holds is what an
# editor shows: where it stopped, what a body called its slots, what the program
# wrote, what `main` answered, and a launch that cannot run saying so. And
# what it answers when asked what it cannot do, where `stepIn` and `stepOut`
# stop, and a program refused while running, which says why and ends with 1.
mkdir -p "$scratch"/adapting
cat > "$scratch"/adapting/walk.kest <<'KEST'
import std.io

fn counted(upto: i32) -> i32 {
    let total = 0
    for i in 0..upto {
        total += i
    }
    return total
}

fn main() -> i32 {
    let a = counted(3)
    io.print("a is {a}")
    let b = counted(4)
    return a + b - 5
}
KEST
printf 'fn show(s: text) -> i32 {\n    let n = len(s)\n    return n - 400\n}\n\nfn main() -> i32 {\n    return show("%s")\n}\n' \
    "$(printf 'word%.0s' $(seq 100))" >"$scratch"/adapting/long.kest
cat > "$scratch"/adapting/broken.kest <<'KEST'
fn main() -> i32 {
    return missing(1)
}
KEST
cat > "$scratch"/adapting/failing.kest <<'KEST'
fn picked(at: i32) -> i32 {
    let xs = [1, 2]
    return xs[at]
}

fn main() -> i32 {
    return picked(7)
}
KEST
adapted=$(sh tools/within.sh 300 python3 - "$kest" "$scratch"/adapting <<'PYEOF_DAP'
import json
import subprocess
import sys

command = sys.argv[1]
room = sys.argv[2]


def talk():
    """An adapter started, everything it says kept in the order it said it,
    and the ways to ask it something, wait for an answer and leave."""
    adapter = subprocess.Popen([command, "dap"], stdin=subprocess.PIPE,
                               stdout=subprocess.PIPE)
    heard = []
    counter = [0]

    def ask(verb, arguments=None):
        counter[0] += 1
        body = json.dumps({"seq": counter[0], "type": "request",
                           "command": verb,
                           "arguments": arguments or {}}).encode()
        adapter.stdin.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
        adapter.stdin.flush()

    def hear():
        wanted = 0
        while True:
            header = adapter.stdout.readline()
            if not header:
                return None
            if header in (b"\r\n", b"\n"):
                break
            if header.lower().startswith(b"content-length:"):
                wanted = int(header.split(b":")[1])
        message = json.loads(adapter.stdout.read(wanted))
        heard.append(message)
        return message

    # What was waited for, or nothing once the program is over: a debugger
    # that never stopped where it was asked to is a session that ends rather
    # than one waited on for ever.
    def until(kind, name):
        while True:
            message = hear()
            if message is None:
                return None
            if message["type"] == kind and name in (message.get("command"),
                                                    message.get("event")):
                return message
            if message.get("event") == "terminated":
                return None

    def leave():
        ask("disconnect")
        until("response", "disconnect")
        adapter.wait(timeout=30)

    ask("initialize", {"adapterID": "kest"})
    until("event", "initialized")
    return heard, ask, until, leave


def session(program, lines):
    """Everything the adapter said over one launch, in the order it said it."""
    heard, ask, until, leave = talk()
    ask("launch", {"program": program})
    launched = until("response", "launch")
    if launched is None or not launched["success"]:
        leave()
        return heard, None, None
    ask("setBreakpoints", {"source": {"path": program},
                           "breakpoints": [{"line": line} for line in lines]})
    until("response", "setBreakpoints")
    ask("configurationDone")
    if until("event", "stopped") is None:
        leave()
        return heard, None, None
    ask("stackTrace", {"threadId": 1})
    frames = until("response", "stackTrace")
    inner = frames["body"]["stackFrames"][0]["id"]
    ask("variables", {"variablesReference": inner})
    held = until("response", "variables")
    ask("next", {"threadId": 1})
    until("event", "stopped")
    ask("setBreakpoints", {"source": {"path": program}, "breakpoints": []})
    until("response", "setBreakpoints")
    ask("continue", {"threadId": 1})
    until("event", "terminated")
    leave()
    return heard, frames, held


def refused_then_stepped(program):
    """What the adapter answers before anything is launched -- a step with
    nothing to move, a launch with nothing named, a command it does not know --
    and where `stepIn` and `stepOut` stop from `main`'s first line."""
    heard, ask, until, leave = talk()
    ask("next", {"threadId": 1})
    early = until("response", "next")
    ask("launch", {})
    unnamed = until("response", "launch")
    ask("frobnicate")
    unknown = until("response", "frobnicate")
    ask("launch", {"program": program})
    until("response", "launch")
    ask("setBreakpoints", {"source": {"path": program},
                           "breakpoints": [{"line": 12}]})
    until("response", "setBreakpoints")
    ask("configurationDone")
    until("event", "stopped")
    ask("setBreakpoints", {"source": {"path": program}, "breakpoints": []})
    until("response", "setBreakpoints")
    # A step that ran the program to its end stopped nowhere, and there is
    # no frame to ask about.
    frames = []
    for verb in ("stepIn", "stepOut"):
        ask(verb, {"threadId": 1})
        if until("event", "stopped") is None:
            break
        ask("stackTrace", {"threadId": 1})
        frames.append(until("response", "stackTrace"))
    leave()
    frames += [None] * (2 - len(frames))
    return [early, unnamed, unknown], frames[0], frames[1]


def run_to_the_end(program):
    """Everything the adapter said over a launch with no breakpoint."""
    heard, ask, until, leave = talk()
    ask("launch", {"program": program})
    until("response", "launch")
    ask("configurationDone")
    until("event", "terminated")
    leave()
    return heard


def innermost(frames):
    listed = (frames or {}).get("body", {}).get("stackFrames") or [{}]
    return listed[0]


wrong = []
heard, frames, held = session(room + "/walk.kest", [6])
top = frames["body"]["stackFrames"][0] if frames else {}
if top.get("line") != 6 or not top.get("name", "").startswith("counted"):
    wrong.append("line")
named = dict((one["name"], one["value"])
             for one in (held["body"]["variables"] if held else []))
if named.get("upto") != "3" or named.get("total") != "0":
    wrong.append("slots")
console = "".join(one["body"]["output"] for one in heard
                  if one.get("event") == "output")
if "a is 3" not in console:
    wrong.append("console")
ended = [one["body"]["exitCode"] for one in heard
         if one.get("event") == "exited"]
if ended != [4]:
    wrong.append("answer")
# A local holding 400 bytes of text, which was cut at 253 of them with no
# closing quote.
heard, frames, held = session(room + "/long.kest", [2])
named = dict((one["name"], one["value"])
             for one in (held["body"]["variables"] if held else []))
if named.get("s") != '"' + "word" * 100 + '"':
    wrong.append("text")
heard, frames, held = session(room + "/broken.kest", [2])
launch = [one for one in heard if one.get("command") == "launch"]
console = "".join(one["body"]["output"] for one in heard
                  if one.get("event") == "output")
if not launch or launch[0]["success"] or "K0306" not in console:
    wrong.append("launched")
answers, inside, outside = refused_then_stepped(room + "/walk.kest")
said = [one.get("message", "") if one and not one["success"] else None
        for one in answers]
if said != ["nothing is running",
            "`launch` names the program to run as `program`",
            "this adapter does not do that"]:
    wrong.append("refused")
if (innermost(inside).get("line") != 4 or
        not innermost(inside).get("name", "").startswith("counted") or
        not innermost(outside).get("name", "").startswith("main")):
    wrong.append("stepped")
# A program the machine refuses while running: the editor's console says why,
# and the program ends with 1 as it does at a terminal.
heard = run_to_the_end(room + "/failing.kest")
console = "".join(one["body"]["output"] for one in heard
                  if one.get("event") == "output")
ended = [one["body"]["exitCode"] for one in heard
         if one.get("event") == "exited"]
if "K0604" not in console or ended != [1]:
    wrong.append("failed")
# Said last, so a script that died part of the way through, with nothing
# written, is not a conversation in which nothing went wrong.
sys.stdout.write(" ".join(wrong + ["finished"]))
PYEOF_DAP
)
case " $adapted " in
*" finished "*) ;;
*)
    complain "dap: the conversation with the adapter did not run to its end"
    ;;
esac
case " $adapted " in
*" line "*)
    complain "dap: an editor was not stopped at the line its breakpoint is on"
    ;;
esac
case " $adapted " in
*" slots "*)
    complain "dap: a frame's variables were not what its body called its slots"
    ;;
esac
case " $adapted " in
*" console "*)
    complain "dap: what the program wrote did not reach the editor's console"
    ;;
esac
case " $adapted " in
*" answer "*)
    complain "dap: a finished program did not say what \`main\` answered"
    ;;
esac
case " $adapted " in
*" text "*)
    complain "dap: a long piece of text in a variable was not shown whole"
    ;;
esac
case " $adapted " in
*" launched "*)
    complain "dap: a program that does not compile was launched anyway, or \
said nothing about why"
    ;;
esac
case " $adapted " in
*" refused "*)
    complain "dap: a step before a launch, a launch naming nothing or a \
command it does not know was not answered with why"
    ;;
esac
case " $adapted " in
*" stepped "*)
    complain "dap: \`stepIn\` did not stop in what was called, or \`stepOut\` \
did not stop back in what called it"
    ;;
esac
case " $adapted " in
*" failed "*)
    complain "dap: a program refused while running did not say why on the \
console or did not end with 1"
    ;;
esac
# A second `launch` in one adapter session frees the prior session and resets
# its read offset and exit status, including when the replacement program does
# not exist.
cat > "$scratch"/adapting/short.kest <<'KEST'
import std.io

fn main() {
    io.print("hi")
}
KEST
relaunched=$(sh tools/within.sh 300 python3 - "$build_dir"/kest-debug \
    "$scratch"/adapting/walk.kest "$scratch"/adapting/short.kest \
    "$scratch"/adapting/missing.kest <<'PYEOF_DAP_RELAUNCH'
import json
import subprocess
import sys

command, first, second, missing = sys.argv[1:5]


def framed(obj):
    body = json.dumps(obj).encode()
    return b"Content-Length: %d\r\n\r\n" % len(body) + body


def heard(out):
    said, at = [], 0
    while True:
        head = out.find(b"Content-Length: ", at)
        blank = out.find(b"\r\n\r\n", head)
        if head < 0 or blank < 0:
            return said
        many = int(out[head + 16:blank])
        said.append(json.loads(out[blank + 4:blank + 4 + many]))
        at = blank + 4 + many


def exchange(messages):
    ran = subprocess.run([command, "dap"], capture_output=True, timeout=60,
                         input=b"".join(framed(one) for one in messages))
    return ran, heard(ran.stdout)


wrong = []
ran, said = exchange([
    {"seq": 1, "type": "request", "command": "initialize",
     "arguments": {"adapterID": "kest"}},
    {"seq": 2, "type": "request", "command": "launch",
     "arguments": {"program": first}},
    {"seq": 3, "type": "request", "command": "configurationDone"},
    {"seq": 4, "type": "request", "command": "launch",
     "arguments": {"program": second}},
    {"seq": 5, "type": "request", "command": "configurationDone"},
    {"seq": 6, "type": "request", "command": "disconnect"},
])
if ran.returncode != 0 or b"Sanitizer" in ran.stderr or \
        b"runtime error" in ran.stderr:
    wrong.append("relaunch-sanitizer")
launches = [one for one in said if one.get("command") == "launch"]
console = "".join(one["body"]["output"] for one in said
                  if one.get("event") == "output")
ended = [one["body"]["exitCode"] for one in said
         if one.get("event") == "exited"]
if len(launches) != 2 or not all(one["success"] for one in launches):
    wrong.append("relaunch-status")
if "hi" not in console or ended != [4, 0]:
    wrong.append("relaunch-reset")

ran, said = exchange([
    {"seq": 1, "type": "request", "command": "initialize",
     "arguments": {"adapterID": "kest"}},
    {"seq": 2, "type": "request", "command": "launch",
     "arguments": {"program": first}},
    {"seq": 3, "type": "request", "command": "launch",
     "arguments": {"program": missing}},
    {"seq": 4, "type": "request", "command": "configurationDone"},
    {"seq": 5, "type": "request", "command": "disconnect"},
])
if ran.returncode != 0 or b"Sanitizer" in ran.stderr or \
        b"runtime error" in ran.stderr:
    wrong.append("missing-sanitizer")
launches = [one for one in said if one.get("command") == "launch"]
ended = [one for one in said if one.get("event") == "exited"]
if len(launches) != 2 or not launches[0]["success"] or launches[1]["success"]:
    wrong.append("missing-status")
if ended:
    wrong.append("missing-stale")
sys.stdout.write(" ".join(wrong + ["finished"]))
PYEOF_DAP_RELAUNCH
)
case " $relaunched " in
*" finished "*) ;;
*)
    complain "dap: the relaunch conversation did not run to its end"
    ;;
esac
case " $relaunched " in
*" relaunch-sanitizer "* | *" missing-sanitizer "*)
    complain "dap: relaunching a session leaked or tripped the sanitizer"
    ;;
esac
case " $relaunched " in
*" relaunch-status "* | *" missing-status "*)
    complain "dap: a relaunch did not report whether it succeeded"
    ;;
esac
case " $relaunched " in
*" relaunch-reset "*)
    complain "dap: a relaunch kept the prior session's read offset or exit code"
    ;;
esac
case " $relaunched " in
*" missing-stale "*)
    complain "dap: a failed relaunch left the prior program runnable"
    ;;
esac
# A list in a message cut where a whole character ends. A name is any UTF-8,
# and the shapes a call's candidates take were cut at the last byte of 256
# that fit, in the middle of an `e` with an accent, and the message was not
# UTF-8.
mkdir -p "$scratch"/cut
python3 - "$scratch"/cut/cut.kest <<'PY'
import sys
named = "T" + "é" * 60
open(sys.argv[1], "w", encoding="utf-8").write(
    "struct %s {\n    x: i32\n}\n\n"
    "fn f(a: %s, b: %s, c: %s) -> i32 {\n    return a.x\n}\n\n"
    "fn f(a: i32) -> i32 {\n    return a\n}\n\n"
    "fn main() -> i32 {\n    return f(true)\n}\n" % ((named,) * 4))
PY
"$kest" check "$scratch"/cut/cut.kest >"$scratch"/cut/said 2>&1 </dev/null
cut_read=$(python3 -c '
import sys
said = open(sys.argv[1], "rb").read()
try:
    text = said.decode("utf-8")
except UnicodeDecodeError:
    print("not UTF-8")
    sys.exit()
print("yes" if "K0329" in text else "no K0329")
' "$scratch"/cut/said)
if [ "$cut_read" != "yes" ]; then
    complain "check: a message listing long names: $cut_read"
fi

# The language server, driven the way an editor drives it: opened, asked what a
# name is, asked where it was declared, asked what else names it, asked what the
# file declares, asked for the one form, and then handed a buffer with a mistake
# in it that is not on the disk. The last is the one that says the overlay
# works: a server answering about the saved copy would say the file is fine.
mkdir -p "$scratch"/serving
cat > "$scratch"/serving/serving.kest <<'KEST'
fn doubled(n: i32) -> i32 {
    return n * 2
}

fn main() -> i32 {
    return doubled(0)
}
KEST
served=$(python3 - "$kest" "$scratch"/serving/serving.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
text = open(path).read()
broken = text.replace("doubled(0)", "nothing_at_all(0)")
uri = "file://" + path
where = {"textDocument": {"uri": uri}, "position": {"line": 5, "character": 12}}
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
    {"jsonrpc": "2.0", "id": 2, "method": "textDocument/hover",
     "params": where},
    {"jsonrpc": "2.0", "id": 3, "method": "textDocument/definition",
     "params": where},
    {"jsonrpc": "2.0", "id": 4, "method": "textDocument/references",
     "params": where},
    {"jsonrpc": "2.0", "id": 5, "method": "textDocument/documentSymbol",
     "params": {"textDocument": {"uri": uri}}},
    {"jsonrpc": "2.0", "id": 6, "method": "textDocument/formatting",
     "params": {"textDocument": {"uri": uri}, "options": {}}},
    {"jsonrpc": "2.0", "method": "textDocument/didChange",
     "params": {"textDocument": {"uri": uri, "version": 2},
                "contentChanges": [{"text": broken}]}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
ran = subprocess.run([kest, "lsp"], input=body, capture_output=True)

answers = {}
published = []
out = ran.stdout
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    if head < 0:
        break
    blank = out.find(b"\r\n\r\n", head)
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if "id" in said:
        answers[said["id"]] = said.get("result")
    elif said.get("method") == "textDocument/publishDiagnostics":
        published.append(said["params"]["diagnostics"])

wrong = []
if not answers.get(1, {}).get("capabilities", {}).get("hoverProvider"):
    wrong.append("it says it cannot answer what a name is")
told = answers.get(2)
if not told or "doubled" not in json.dumps(told):
    wrong.append("it does not say what a name is")
if not answers.get(3) or answers[3].get("range", {}).get("start", {}).get(
        "line") != 0:
    wrong.append("it does not say where a name was declared")
if len(answers.get(4) or []) != 1:
    wrong.append("it does not say what else names one")
if len(answers.get(5) or []) != 2:
    wrong.append("it does not say what the file declares")
formatted = answers.get(6)
if not formatted or "fn doubled" not in formatted[0].get("newText", ""):
    wrong.append("it does not give back the one form")
if len(published) != 2 or published[0] or not published[1]:
    wrong.append("it does not answer about the buffer it was handed")
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$served" != "yes" ]; then
    complain "lsp: the editor was not answered by this compiler: $served"
fi

# What completion offers is what the file writes. It offered every name under
# its module's whole name, so `m.twice` for the file's own function,
# `std.math.min` for an imported one (warned about as an import nothing
# writes) and `std.io.Io.write`, a door only `std.io` may call, once for every
# function of the name.
mkdir -p "$scratch"/offering
cat > "$scratch"/offering/offer.kest <<'KEST'
module offer

import std.io
import std.math

fn twice(n: i32) -> i32 {
    return n * 2
}

fn twice(n: f32) -> f32 {
    return n * 2.0
}

fn main() -> i32 {
    io.print("")
    return twice(3) + math.max(1, 2) - 8
}
KEST
offered=$(python3 - "$kest" "$scratch"/offering/offer.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
text = open(path).read()
uri = "file://" + path
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
    {"jsonrpc": "2.0", "id": 2, "method": "textDocument/completion",
     "params": {"textDocument": {"uri": uri},
                "position": {"line": 14, "character": 4}}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
labels = None
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head)
    if head < 0 or blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if said.get("id") == 2:
        labels = [one["label"] for one in said["result"]["items"]]
wrong = []
if labels is None:
    wrong.append("it was not answered")
else:
    for label in ("twice", "main", "math.max", "io.print", "while"):
        if labels.count(label) != 1:
            wrong.append("`%s` is offered %d times" % (label,
                                                       labels.count(label)))
    for label in labels:
        if label.startswith(("offer.", "std.", "io.Io.", "Io.", "fdlibm.")):
            wrong.append("`%s` is not what the file writes" % label)
            break
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$offered" != "yes" ]; then
    complain "lsp: completion offers what the file cannot write: $offered"
fi

# A buffer closed is told it has nothing wrong with it. A client keeps the last
# list it was sent for a file, so a buffer with a mistake in it that was closed
# without being saved left the mistake on the screen against a saved copy
# without it.
mkdir -p "$scratch"/closing
cat > "$scratch"/closing/closing.kest <<'KEST'
fn main() -> i32 {
    return 0
}
KEST
closing=$(python3 - "$kest" "$scratch"/closing/closing.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
text = open(path).read()
uri = "file://" + path
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
    {"jsonrpc": "2.0", "method": "textDocument/didChange",
     "params": {"textDocument": {"uri": uri, "version": 2},
                "contentChanges": [{"text": text.replace("0", "nothing")}]}},
    {"jsonrpc": "2.0", "method": "textDocument/didClose",
     "params": {"textDocument": {"uri": uri}}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
published = []
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head)
    if head < 0 or blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if said.get("method") == "textDocument/publishDiagnostics":
        published.append(said["params"]["diagnostics"])
if len(published) != 3 or not published[1]:
    print("it was told %d lists, not a clean one, a wrong one and a clean "
          "one" % len(published))
elif published[2]:
    print("a closed buffer kept %d mistakes" % len(published[2]))
else:
    print("yes")
PY
)
if [ "$closing" != "yes" ]; then
    complain "lsp: a closed buffer was not told it is clean: $closing"
fi

# And the module a declaration is under, written whole however long its name:
# a copy into 256 bytes wrote `null` for a module named in more, which is a
# declaration listed as under no module.
mkdir -p "$scratch"/listed
long_listed=$(printf 'abcd.%.0s' $(seq 51))z
printf 'module %s\n\nstruct P {\n    x: i32\n}\n\nfn two() -> i32 {\n    return 2\n}\n\nfn main() -> i32 {\n    return two() - 2\n}\n' \
    "$long_listed" >"$scratch"/listed/long.kest
listed_under=$("$kest" check --json "$scratch"/listed/long.kest 2>/dev/null |
               python3 -c '
import json, sys
said = json.load(sys.stdin)
under = set()
for what in ("types", "functions"):
    for one in said.get(what, []):
        if one.get("name", "").endswith((".P", ".two")):
            under.add(one.get("module"))
print(" ".join(sorted(str(one) for one in under)))
')
if [ "$listed_under" != "$long_listed" ]; then
    complain "check --json: what a module named in 256 bytes declares was \
listed under \`$(printf '%s' "$listed_under" | cut -c1-40)\`"
fi

# A header line is read whole, however long. It was read 512 bytes at a time
# and the rest of a longer line read as a line of its own: a line of 512 bytes
# left `\n` behind, which ended the header before its length, and the server
# stopped without a word; a rest that began `Content-Length: ` was taken for
# the length, after the real one, and the body was read out of step.
headed=$(python3 - "$kest" <<'PY'
import json, subprocess, sys

kest = sys.argv[1]
asked = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "initialize",
                    "params": {}}).encode()
wrong = []
for pad in (502, 503, 4000):
    line = b"X-Note: " + b"a" * pad + b"\r\n"
    body = line + b"Content-Length: %d\r\n\r\n" % len(asked) + asked
    ran = subprocess.run([kest, "lsp"], input=body, capture_output=True)
    if b'"id":1' not in ran.stdout:
        wrong.append("a header line of %d bytes" % len(line))
# The rest of a long line, cut where 512 bytes were, that reads as a length.
cut = b"X-Note: " + b"a" * (511 - 8) + b"Content-Length: 1\r\n"
body = b"Content-Length: %d\r\n" % len(asked) + cut + b"\r\n" + asked
ran = subprocess.run([kest, "lsp"], input=body, capture_output=True)
if b'"id":1' not in ran.stdout:
    wrong.append("a long line with a length at its end")
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$headed" != "yes" ]; then
    complain "lsp: a message with a long header line was not answered: $headed"
fi

# And text that is not UTF-8 in what is written as JSON. A file name is any
# bytes, and one with 0xFF in it was written raw into `check --json` and into
# what the server said about a file under it, which no reader can decode. What
# is not a character is one U+FFFD for each maximal subpart, as the Unicode
# Standard and WHATWG's decoder replace it: the start of an emoji cut short by
# an `A` is one U+FFFD and the `A`, and a lone continuation byte is one. A name
# in UTF-8 is written as it is.
mkdir -p "$scratch"/unread
unread=$(cd "$scratch"/unread && python3 - "$kest" "$scratch"/unread <<'PY'
import errno, json, os, subprocess, sys

kest, where = sys.argv[1], sys.argv[2]
wrong = []
for name, wanted in ((b"bad\xff.kest", "bad\ufffd.kest"),
                     (b"x\xf0\x9f\x98A.kest", "x\ufffdA.kest"),
                     (b"y\x80.kest", "y\ufffd.kest"),
                     ("caf\u00e9.kest".encode(), "caf\u00e9.kest")):
    try:
        with open(name, "wb") as made:
            made.write(b"fn main() -> i32 {\n    return x\n}\n")
    except OSError as no:
        # A file name is UTF-8 on macOS, so there is no such file to ask about.
        if no.errno == errno.EILSEQ:
            continue
        raise
    out = subprocess.run([kest, "check", "--json", name],
                         capture_output=True).stdout
    try:
        said = json.loads(out.decode("utf-8"))
    except ValueError:
        wrong.append("`check --json` on %r was not JSON" % name)
        continue
    files = [one.get("file") for one in said.get("diagnostics", [])]
    if wanted not in files:
        wrong.append("`check --json` named %r as %r" % (name, files[:1]))


def framed(text):
    body = text.encode()
    return b"Content-Length: %d\r\n\r\n" % len(body) + body


uri = "file://" + os.path.abspath(where) + "/d%FF/m.kest"
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {
         "uri": uri, "languageId": "kest", "version": 1,
         "text": "module m\n\nimport nothing.here\n\nfn main() -> i32 {\n"
                 "    return 0\n}\n"}}},
]
out = subprocess.run([kest, "lsp"], capture_output=True,
                     input=b"".join(framed(json.dumps(m))
                                    for m in messages)).stdout
at, read, unreadable = 0, 0, 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head)
    if head < 0 or blank < 0:
        break
    many = int(out[head + 16:blank])
    try:
        json.loads(out[blank + 4:blank + 4 + many].decode("utf-8"))
        read += 1
    except ValueError:
        unreadable += 1
    at = blank + 4 + many
if unreadable or read < 2:
    wrong.append("the server sent %d message(s) no reader can decode" %
                 unreadable)
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$unread" != "yes" ]; then
    complain "json: text that is not UTF-8: $unread"
fi

# And numbers a client chose, read by the checking build: a request id, a
# position, a `seq`, a breakpoint's line and a frame, each out of what an
# integer holds. Each was cast to one, which is undefined, and the checking
# build stopped on it. Each is answered, and an id comes back as it was sent.
far_numbers=$(python3 - "$build_dir"/kest-debug <<'PY'
import json, subprocess, sys

command = sys.argv[1]


def framed(text):
    body = text.encode()
    return b"Content-Length: %d\r\n\r\n" % len(body) + body


def heard(out):
    said, at = [], 0
    while True:
        head = out.find(b"Content-Length: ", at)
        blank = out.find(b"\r\n\r\n", head)
        if head < 0 or blank < 0:
            return said
        many = int(out[head + 16:blank])
        said.append(json.loads(out[blank + 4:blank + 4 + many]))
        at = blank + 4 + many


uri = "file:///numbers.kest"
lsp = [
    '{"jsonrpc":"2.0","id":1e300,"method":"initialize","params":{}}',
    json.dumps({"jsonrpc": "2.0", "method": "textDocument/didOpen",
                "params": {"textDocument": {
                    "uri": uri, "languageId": "kest", "version": 1,
                    "text": "fn main() -> i32 {\n    return 0\n}\n"}}}),
    '{"jsonrpc":"2.0","id":2,"method":"textDocument/hover","params":'
    '{"textDocument":{"uri":"%s"},"position":{"line":-1e300,'
    '"character":1e300}}}' % uri,
    '{"jsonrpc":"2.0","id":3,"method":"textDocument/hover","params":'
    '{"textDocument":{"uri":"%s"},"position":{"line":-1,'
    '"character":0.5}}}' % uri,
]
dap = [
    '{"seq":1e300,"type":"request","command":"initialize","arguments":{}}',
    '{"seq":2,"type":"request","command":"setBreakpoints","arguments":'
    '{"source":{"path":"numbers.kest"},"breakpoints":[{"line":-1e300},'
    '{"line":1e300}]}}',
    '{"seq":3,"type":"request","command":"scopes","arguments":'
    '{"frameId":-1e300}}',
    '{"seq":4,"type":"request","command":"variables","arguments":'
    '{"variablesReference":1e300}}',
]
wrong = []
ran = subprocess.run([command, "lsp"], capture_output=True, timeout=120,
                     input=b"".join(framed(m) for m in lsp))
answered = {one.get("id") for one in heard(ran.stdout) if "id" in one}
if b"runtime error" in ran.stderr or b"Sanitizer" in ran.stderr:
    wrong.append("lsp: " + ran.stderr.decode(errors="replace")
                 .split("runtime error")[-1][:80].strip())
if 1e300 not in answered or 2 not in answered or 3 not in answered:
    wrong.append("lsp answered %s" % sorted(map(str, answered)))
ran = subprocess.run([command, "dap"], capture_output=True, timeout=120,
                     input=b"".join(framed(m) for m in dap))
replies = [one for one in heard(ran.stdout) if one.get("type") == "response"]
if b"runtime error" in ran.stderr or b"Sanitizer" in ran.stderr:
    wrong.append("dap: " + ran.stderr.decode(errors="replace")
                 .split("runtime error")[-1][:80].strip())
if [one.get("request_seq") for one in replies] != [0, 2, 3, 4]:
    wrong.append("dap answered %s" % [one.get("request_seq")
                                       for one in replies])
# And numbers JSON does not write, which the reader took the way `strtod`
# does: `1e400` and `inf` as infinity and `NaN` as itself, written back in
# the reply as `"id":inf`, which is not JSON either. Each is a message that is
# not JSON, answered with a parse error and no id, and so is a word that only
# starts like one.
for written in ("1e400", "-1e400", "inf", "Infinity", "NaN", "0x10", "+1",
                "01", "1.", "tru"):
    ran = subprocess.run(
        [command, "lsp"], capture_output=True, timeout=120,
        input=framed('{"jsonrpc":"2.0","id":%s,"method":"initialize",'
                     '"params":{}}' % written))
    said = heard(ran.stdout)
    first = said[0] if said else {}
    if (len(said) != 1 or "id" not in first or first["id"] is not None or
            first.get("error", {}).get("code") != -32700):
        wrong.append("an id of %s was answered %s" %
                     (written, ran.stdout[-60:]))
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$far_numbers" != "yes" ]; then
    complain "lsp and dap: numbers out of range: $far_numbers"
fi

# And half of a UTF-16 pair with no other half, which an editor holding its
# buffer as UTF-16 can hold and sends as `\ud800`. It was read as the three
# bytes UTF-8 would use for that number, which no character is spelled with,
# and the buffer was refused with `K0107` three times where the file the
# editor saves, with U+FFFD in its place, checks with nothing to say. Alone,
# low before high, and a whole pair beside them for the reading that works.
lone_halves=$(python3 - "$build_dir"/kest-debug <<'PY'
import json, subprocess, sys

command = sys.argv[1]


def framed(text):
    body = text.encode()
    return b"Content-Length: %d\r\n\r\n" % len(body) + body


def heard(out):
    said, at = [], 0
    while True:
        head = out.find(b"Content-Length: ", at)
        blank = out.find(b"\r\n\r\n", head)
        if head < 0 or blank < 0:
            return said
        many = int(out[head + 16:blank])
        said.append(json.loads(out[blank + 4:blank + 4 + many]))
        at = blank + 4 + many


# Each `@` is a half, put into the JSON as its escape once the rest of the
# text is written, since JSON is the only place a half can be spelled.
text = ('fn main() -> i32 {\n'
        '    let t = "a@d800b @dc00 @de00@d83d @d83d@de00"\n'
        '    return len(t)\n'
        '}\n')
opened = json.dumps({"jsonrpc": "2.0", "method": "textDocument/didOpen",
                     "params": {"textDocument": {
                         "uri": "file:///halves.kest", "languageId": "kest",
                         "version": 1, "text": text}}})
lsp = [
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
    opened.replace("@", "\\u"),
]
ran = subprocess.run([command, "lsp"], capture_output=True, timeout=120,
                     input=b"".join(framed(m) for m in lsp))
published = [one["params"]["diagnostics"] for one in heard(ran.stdout)
             if one.get("method") == "textDocument/publishDiagnostics"]
if b"runtime error" in ran.stderr or b"Sanitizer" in ran.stderr:
    print("lsp: " + ran.stderr.decode(errors="replace")
          .split("runtime error")[-1][:80].strip())
elif published != [[]]:
    print("the buffer was answered %s" %
          [(d.get("code"), d.get("message")) for one in published
           for d in one])
else:
    print("yes")
PY
)
if [ "$lone_halves" != "yes" ]; then
    complain "lsp: half of a UTF-16 pair: $lone_halves"
fi

# And the same asked from where each name is declared rather than where it is
# used: a rename or a reference list asked from the `n` of `fn doubled(n:` or
# the `twice` of `let twice` was answered with nothing, because the index
# holds the places a name is used and a declaration is not one. And a list
# asked with `includeDeclaration` has the declaration in it.
cat > "$scratch"/serving/declared.kest <<'KEST'
fn doubled(n: i32) -> i32 {
    let twice = n * 2
    return twice
}

fn main() -> i32 {
    return doubled(0)
}
KEST
declared=$(python3 - "$kest" "$scratch"/serving/declared.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
text = open(path).read()
uri = "file://" + path


def place(line, column):
    return {"textDocument": {"uri": uri},
            "position": {"line": line, "character": column}}


def listed(line, column, declaration):
    return dict(place(line, column),
                context={"includeDeclaration": declaration})


asked = {
    1: ("textDocument/rename", dict(place(0, 11), newName="m")),
    2: ("textDocument/rename", dict(place(1, 8), newName="t")),
    3: ("textDocument/references", listed(0, 11, True)),
    4: ("textDocument/references", listed(0, 11, False)),
    5: ("textDocument/references", listed(0, 3, True)),
    6: ("textDocument/references", listed(0, 3, False)),
    7: ("textDocument/references", listed(2, 11, True)),
}
messages = [
    {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
] + [{"jsonrpc": "2.0", "id": number, "method": method, "params": params}
     for number, (method, params) in sorted(asked.items())]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
heard = {}
for chunk in out.split(b"Content-Length: ")[1:]:
    one = json.loads(chunk.split(b"\r\n\r\n", 1)[1])
    if "id" in one:
        heard[one["id"]] = one.get("result")


def starts(answer):
    if isinstance(answer, dict):
        answer = [e for edits in answer.get("changes", {}).values()
                  for e in edits]
    return sorted((e["range"]["start"]["line"],
                   e["range"]["start"]["character"]) for e in answer or [])


wanted = {1: [(0, 11), (1, 16)], 2: [(1, 8), (2, 11)],
          3: [(0, 11), (1, 16)], 4: [(1, 16)], 5: [(0, 3), (6, 11)],
          6: [(6, 11)], 7: [(1, 8), (2, 11)]}
wrong = ["%s from %s answered %s" % (asked[number][0].split("/")[1],
                                      asked[number][1]["position"],
                                      json.dumps(heard.get(number)))
         for number in sorted(wanted)
         if starts(heard.get(number)) != wanted[number]]
print("; ".join(wrong[:3]) if wrong else "yes")
PY
)
if [ "$declared" != "yes" ]; then
    complain "lsp: a name asked about where it is declared: $declared"
fi

# And a file in a project whose manifest cannot be read. What is wrong is about
# no file, and the server published only what was about the open one, so the
# editor showed a file nothing could be read of as one with nothing wrong.
mkdir -p "$scratch"/serving/broken/src
printf 'project broken\nsource src\nsources lib\n' \
    >"$scratch"/serving/broken/kest.project
cp "$scratch"/serving/serving.kest "$scratch"/serving/broken/src/main.kest
told=$(python3 - "$kest" "$scratch"/serving/broken/src/main.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
uri = "file://" + path
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": open(path).read()}}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
codes = []
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if said.get("method") == "textDocument/publishDiagnostics":
        codes += [one.get("code") for one in said["params"]["diagnostics"]]
print(" ".join(codes) if codes else "nothing")
PY
)
case " $told " in
*" K0709 "*) ;;
*)
    complain "lsp: a file in a project whose manifest cannot be read was \
published with $told"
    ;;
esac

# And a build that ran out. Running out is a bit beside the list rather than an
# item in it, and the server published only the list, so a file whose build ran
# out was published with nothing wrong, or with only what it found first; and
# one that could not begin, with no list at all, was published as an empty one.
# In the build that checks itself, every allocation is refused from each point
# in turn of a session that opens a file with one mistake in it, which is about
# a hundred and twenty: every list published has to be the one published with
# nothing refused, or say it ran out.
printf 'fn main() -> i32 {\n    return nothing_at_all(0)\n}\n' \
    >"$scratch"/serving/wrong.kest
starved=$(sh tools/within.sh 600 python3 - "$build_dir"/kest-debug \
        "$scratch"/serving/wrong.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
uri = "file://" + path
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": open(path).read()}}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written


def published(refused_at):
    env = dict(os.environ)
    if refused_at:
        env["KEST_REFUSE_AT"] = str(refused_at)
    out = subprocess.run([kest, "lsp"], input=body, capture_output=True,
                         env=env).stdout
    lists = []
    at = 0
    while True:
        head = out.find(b"Content-Length: ", at)
        blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
        if blank < 0:
            break
        many = int(out[head + 16:blank])
        said = json.loads(out[blank + 4:blank + 4 + many])
        at = blank + 4 + many
        if said.get("method") == "textDocument/publishDiagnostics":
            lists.append(sorted(d["code"] for d in
                                said["params"]["diagnostics"]))
    return lists


whole = published(0)
if len(whole) != 1 or not whole[0]:
    print("with nothing refused it published %s" % whole)
    sys.exit(0)
low, high = 1, 1 << 20
while high - low > 1:
    middle = (low + high) // 2
    if published(middle) == whole:
        high = middle
    else:
        low = middle
wrong = []
for refused_at in range(1, high + 1):
    for got in published(refused_at):
        if got != whole[0] and not {"K0639", "K0658", "K0705"} & set(got):
            wrong.append("%d: %s" % (refused_at, got))
print("; ".join(wrong[:3]) if wrong else "yes")
PY
)
if [ "$starved" != "yes" ]; then
    complain "lsp: a build that ran out was published without saying so: \
$starved"
fi

# And a file whose own lines are fine and which imports a module that does not
# build. The server published only what was wrong with the open file, so it
# was shown clean while `kest check` of it failed. The open file has to be told
# on its import line, and the module's own file what is wrong with it; and once
# the module is mended in a buffer, the module's file has to be told it is
# clean.
mkdir -p "$scratch"/serving/importing/src/pack
printf 'project importing\nsource src\n' \
    >"$scratch"/serving/importing/kest.project
# With enough files beside it that the list of them grows after this one is read.
many=""
for one in 1 2 3 4 5 6 7 8 9 10 11 12; do
    printf 'module pack.more%s\n\nfn n() -> i32 {\n    return %s\n}\n' "$one" \
        "$one" >"$scratch"/serving/importing/src/pack/more$one.kest
    many="${many}import pack.more$one
"
done
printf 'module main\n\nimport pack.thing\n%s\nfn main() -> i32 {\n    return thing.n()\n}\n' \
    "$many" >"$scratch"/serving/importing/src/main.kest
printf 'module pack.thing\n\nfn n() -> i32 {\n    return 1 +\n}\n' \
    >"$scratch"/serving/importing/src/pack/thing.kest
imported=$(python3 - "$kest" "$scratch"/serving/importing/src <<'PY'
import json, os, subprocess, sys

kest, root = sys.argv[1], os.path.abspath(sys.argv[2])
main = os.path.join(root, "main.kest")
thing = os.path.join(root, "pack", "thing.kest")
mended = "module pack.thing\n\nfn n() -> i32 {\n    return 1\n}\n"
# What is found only while a body is compiled.
leaving = open(main).read().replace(
    "    return", "    let name = \"\"\n    scratch {\n"
    "        name = \"{thing.n()}\"\n    }\n    return len(name) +")


def opened(path, text):
    return {"jsonrpc": "2.0", "method": "textDocument/didOpen",
            "params": {"textDocument": {"uri": "file://" + path,
                                        "languageId": "kest", "version": 1,
                                        "text": text}}}


messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    opened(main, open(main).read()),
    opened(thing, mended),
    {"jsonrpc": "2.0", "method": "textDocument/didChange",
     "params": {"textDocument": {"uri": "file://" + main, "version": 2},
                "contentChanges": [{"text": open(main).read()}]}},
    {"jsonrpc": "2.0", "method": "textDocument/didChange",
     "params": {"textDocument": {"uri": "file://" + main, "version": 3},
                "contentChanges": [{"text": leaving}]}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
published = []
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if said.get("method") == "textDocument/publishDiagnostics":
        published.append((said["params"]["uri"],
                          said["params"]["diagnostics"]))
wrong = []
last_main = [d for u, d in published if u.endswith("/main.kest")][-1:]
if not last_main or [d.get("code") for d in last_main[0]
                     if d["severity"] == 1] != ["K0507"]:
    wrong.append("a block that lets something out was not shown")
first_main = [d for u, d in published if u.endswith("/main.kest")][:1]
if not first_main or not any(
        "`pack.thing` does not build" in d["message"] and
        d["range"]["start"]["line"] == 2 for d in first_main[0]):
    wrong.append("the open file was not told on its import line")
thing_said = [d for u, d in published if u.endswith("/thing.kest")]
if not thing_said or not any(d.get("code") == "K0204" for d in thing_said[0]):
    wrong.append("the module's file was not told what is wrong with it")
if not thing_said or thing_said[-1]:
    wrong.append("the module's file was not told it is clean once mended")
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$imported" != "yes" ]; then
    complain "lsp: a file importing a module that does not build: $imported"
fi

# And a name written under the module it came from. The checker kept where a
# name was written only for one it found by its bare name, so a function or a
# constant named through an import, and a call settled among overloads, had no
# definition and no other uses: an editor answered `null` for `thing.n()` and
# for `math.min(1, 2)`, the standard library's. A function of several named as
# a value is the one the type it is wanted as settles on, and not the first of
# them a lookup meets.
mkdir -p "$scratch"/serving/reaching/src/pack
printf 'project reaching\nsource src\n' \
    >"$scratch"/serving/reaching/kest.project
cat >"$scratch"/serving/reaching/src/main.kest <<'KEST'
module main

import pack.thing
import std.math

fn two() -> i32 {
    return 2
}

fn two(a: i32) -> i32 {
    return a
}

fn main() -> i32 {
    let f: fn() -> i32 = thing.n
    let g: fn(i32) -> i32 = thing.n
    let h: fn(i32) -> i32 = two
    return thing.n() + thing.c + f() + g(1) + h(2) + math.min(1, 2)
}
KEST
cat >"$scratch"/serving/reaching/src/pack/thing.kest <<'KEST'
module pack.thing

const c: i32 = 4

fn n() -> i32 {
    return 1
}

fn n(a: i32) -> i32 {
    return a
}
KEST
reached=$(python3 - "$kest" "$scratch"/serving/reaching/src <<'PY'
import json, os, subprocess, sys

kest, root = sys.argv[1], os.path.abspath(sys.argv[2])
main = os.path.join(root, "main.kest")
text = open(main).read()
lines = text.split("\n")
uri = "file://" + main


def at(line, written, back):
    column = lines[line].index(written) + len(written) - back
    return {"textDocument": {"uri": uri},
            "position": {"line": line, "character": column}}


# What is asked about, where it is written, and the file and line it is
# declared on.
with open("lib/std/math.kest") as library:
    least = next(i for i, line in enumerate(library)
                 if line.startswith("fn min(a: i32,"))
asked = [
    ("thing.n()", at(17, "thing.n(", 2), "/pack/thing.kest", 4),
    ("thing.c", at(17, "thing.c", 1), "/pack/thing.kest", 2),
    ("thing.n as a fn() -> i32", at(14, "thing.n", 1), "/pack/thing.kest", 4),
    ("thing.n as a fn(i32) -> i32", at(15, "thing.n", 1), "/pack/thing.kest",
     8),
    ("two as a fn(i32) -> i32", at(16, "two", 1), "/main.kest", 9),
    ("math.min(1, 2)", at(17, "math.min(", 2), "/std/math.kest", least),
]
messages = [
    {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
]
for i, (_, where, _, _) in enumerate(asked):
    messages.append({"jsonrpc": "2.0", "id": i + 1,
                     "method": "textDocument/definition", "params": where})
messages.append({"jsonrpc": "2.0", "id": 99,
                 "method": "textDocument/references", "params": asked[0][1]})
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
answers = {}
at_byte = 0
while True:
    head = out.find(b"Content-Length: ", at_byte)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at_byte = blank + 4 + many
    if "id" in said:
        answers[said["id"]] = said.get("result")
wrong = []
for i, (what, _, ends, line) in enumerate(asked):
    got = answers.get(i + 1)
    if not got or not got["uri"].endswith(ends) or \
            got["range"]["start"]["line"] != line:
        wrong.append("the definition of %s was %s" % (what, json.dumps(got)))
named = sorted(one["range"]["start"]["line"] for one in answers.get(99) or []
               if one["uri"] == uri)
if named != [14, 17]:
    wrong.append("thing.n was named on lines %s of main.kest" % named)
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$reached" != "yes" ]; then
    complain "lsp: a name written under its module: $reached"
fi

# And the name of a type, wherever it is written: in a type, in what builds
# one, and under the module it came from. The index kept values only, so an
# editor answered `null` for every one of them, and references found none.
# Each is kept once: a signature is read more than once on the way to a
# program, and a reference listed twice is a rename that writes twice.
mkdir -p "$scratch"/serving/typing/src/pack
printf 'project typing\nsource src\n' >"$scratch"/serving/typing/kest.project
cat >"$scratch"/serving/typing/src/main.kest <<'KEST'
module main

import pack.thing

struct Here {
    a: i32
}

fn make(h: Here) -> thing.Point {
    return thing.Point(h.a)
}

fn main() -> i32 {
    let h: Here = Here(1)
    let p: thing.Point = make(h)
    let d = thing.Door.Open
    let l = thing.Door.Locked(2)
    return p.x + len("{d}{l}")
}
KEST
cat >"$scratch"/serving/typing/src/pack/thing.kest <<'KEST'
module pack.thing

struct Point {
    x: i32
}

enum Door {
    Open
    Locked(i32)
}
KEST
typed=$(python3 - "$kest" "$scratch"/serving/typing/src <<'PY'
import json, os, subprocess, sys

kest, root = sys.argv[1], os.path.abspath(sys.argv[2])
main = os.path.join(root, "main.kest")
text = open(main).read()
lines = text.split("\n")
uri = "file://" + main


def at(line, written, back):
    column = lines[line].index(written) + len(written) - back
    return {"textDocument": {"uri": uri},
            "position": {"line": line, "character": column}}


# What is asked about, where it is written, and the file and line it is
# declared on.
asked = [
    ("Here as a parameter", at(8, "h: Here", 1), "/main.kest", 4),
    ("thing.Point as a result", at(8, "thing.Point", 1), "/pack/thing.kest",
     2),
    ("thing.Point(h.a)", at(9, "thing.Point(", 2), "/pack/thing.kest", 2),
    ("Here in a let", at(13, ": Here", 1), "/main.kest", 4),
    ("Here(1)", at(13, "= Here(", 2), "/main.kest", 4),
    ("thing.Point in a let", at(14, "thing.Point", 1), "/pack/thing.kest", 2),
    ("thing.Door.Open", at(15, "thing.Door", 1), "/pack/thing.kest", 6),
    ("thing.Door.Locked(2)", at(16, "thing.Door", 1), "/pack/thing.kest", 6),
]
messages = [
    {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
]
for i, (_, where, _, _) in enumerate(asked):
    messages.append({"jsonrpc": "2.0", "id": i + 1,
                     "method": "textDocument/definition", "params": where})
messages.append({"jsonrpc": "2.0", "id": 98,
                 "method": "textDocument/references", "params": asked[3][1]})
messages.append({"jsonrpc": "2.0", "id": 99,
                 "method": "textDocument/references", "params": asked[1][1]})
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
answers = {}
at_byte = 0
while True:
    head = out.find(b"Content-Length: ", at_byte)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at_byte = blank + 4 + many
    if "id" in said:
        answers[said["id"]] = said.get("result")
wrong = []
for i, (what, _, ends, line) in enumerate(asked):
    got = answers.get(i + 1)
    if not got or not got["uri"].endswith(ends) or \
            got["range"]["start"]["line"] != line:
        wrong.append("the definition of %s was %s" % (what, json.dumps(got)))
for asking, name, want in ((98, "Here", [8, 13, 13]),
                           (99, "Point", [8, 9, 14])):
    named = sorted(one["range"]["start"]["line"]
                   for one in answers.get(asking) or [] if one["uri"] == uri)
    if named != want:
        wrong.append("%s was named on lines %s of main.kest" % (name, named))
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$typed" != "yes" ]; then
    complain "lsp: the name of a type: $typed"
fi

# And each use once, where what was written is read more than once on the way
# to a program: a constant's type where it is declared and where it is checked,
# a field of a generic struct for every copy of it, and a generic function's
# body for itself and for every copy. Every reading kept its own, so `n` below
# was named five times on one line, and a rename sent five edits to it.
mkdir -p "$scratch"/serving/again/src
printf 'project again\nsource src\n' >"$scratch"/serving/again/kest.project
cat >"$scratch"/serving/again/src/main.kest <<'KEST'
module main

struct Here {
    a: i32
}

const ORIGIN: Here = Here(0)

struct Box<T> {
    held: T
    at: Here
}

fn first<T>(xs: [T]) -> Here {
    let n = len(xs)
    return Here(n)
}

fn main() -> i32 {
    let a: Box<i32> = Box(1, ORIGIN)
    let b: Box<text> = Box("x", ORIGIN)
    let xs: [i32] = array()
    let ys: [text] = array()
    return a.at.a + b.at.a + first(xs).a + first(ys).a
}
KEST
again=$(python3 - "$kest" "$scratch"/serving/again/src/main.kest <<'PY'
import json, os, subprocess, sys

kest, main = sys.argv[1], os.path.abspath(sys.argv[2])
text = open(main).read()
lines = text.split("\n")
uri = "file://" + main


def at(line, written, back):
    column = lines[line].index(written) + len(written) - back
    return {"textDocument": {"uri": uri},
            "position": {"line": line, "character": column}}


# What is asked about, where, and every line it is named on, once each.
asked = [
    ("Here", at(6, ": Here", 1), [6, 6, 10, 13, 15]),
    ("Box", at(19, ": Box", 1), [19, 19, 20, 20]),
    ("n", at(15, "Here(n", 1), [15]),
    ("ORIGIN", at(19, "ORIGIN", 1), [19, 20]),
]
messages = [
    {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
]
for i, (_, where, _) in enumerate(asked):
    messages.append({"jsonrpc": "2.0", "id": i + 1,
                     "method": "textDocument/references", "params": where})
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
answers = {}
at_byte = 0
while True:
    head = out.find(b"Content-Length: ", at_byte)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at_byte = blank + 4 + many
    if "id" in said:
        answers[said["id"]] = said.get("result")
wrong = []
for i, (name, _, want) in enumerate(asked):
    named = sorted(one["range"]["start"]["line"]
                   for one in answers.get(i + 1) or [])
    if named != want:
        wrong.append("%s was named on lines %s" % (name, named))
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$again" != "yes" ]; then
    complain "lsp: a name read more than once on the way to a program: $again"
fi

# And a rename of a name another file declares. It edited the open file alone,
# and the program it left named what nothing declared: every file of the
# project that names it has to be edited, the declaring one and one the open
# file never reaches included, and the program has to compile after. A name
# the person cannot change -- the standard library's, or a dependency's put
# outside the project -- is refused with a reason. And a rename is never part
# of one: with the build that checks itself refused from points spread over a
# session, every answer is a refusal, nothing, or the whole of what it answers
# with room. A link to a directory is not part of the project: two in `src`
# lead back into it, and the walk passes over them and finds the same files;
# one leads out of it, to a checkout of other modules, and the walk passes
# over that too, so a file there naming `Point` is not edited, and a name
# declared there and reached through the link is refused as outside. And a
# file in no project is refused a rename of a name it does not declare in a
# body: two files importing a third are two programs, and a rename made from
# one left the other naming what was not there.
mkdir -p "$scratch"/renaming/ren/src/pack "$scratch"/renaming/dep/lib \
    "$scratch"/renaming/shared "$scratch"/renaming/loose
ln -s .. "$scratch"/renaming/ren/src/up
ln -s . "$scratch"/renaming/ren/src/here
ln -s ../../shared "$scratch"/renaming/ren/src/shared
cat >"$scratch"/renaming/shared/x.kest <<'KEST'
module shared.x

fn g() -> i32 {
    return 1
}
KEST
cat >"$scratch"/renaming/shared/y.kest <<'KEST'
module shared.y

import pack.thing

fn h() -> thing.Point {
    return thing.Point(1)
}
KEST
cat >"$scratch"/renaming/loose/util.kest <<'KEST'
module util

fn helper(n: i32) -> i32 {
    return n
}
KEST
for one in a b; do
    printf 'module %s\n\nimport util\n\nfn main() -> i32 {\n    let n = 2\n    return util.helper(n)\n}\n' \
        "$one" >"$scratch"/renaming/loose/$one.kest
done
printf 'project ren\nsource src\nsource ../dep\n' \
    >"$scratch"/renaming/ren/kest.project
cat >"$scratch"/renaming/ren/src/main.kest <<'KEST'
module main

import pack.thing
import lib.far
import shared.x
import std.math

fn main() -> i32 {
    let p: thing.Point = thing.Point(2)
    return math.min(p.x, far.f()) + x.g()
}
KEST
cat >"$scratch"/renaming/ren/src/other.kest <<'KEST'
module other

import pack.thing

fn far() -> thing.Point {
    return thing.Point(5)
}
KEST
cat >"$scratch"/renaming/ren/src/pack/thing.kest <<'KEST'
module pack.thing

struct Point {
    x: i32
}
KEST
cat >"$scratch"/renaming/dep/lib/far.kest <<'KEST'
module lib.far

fn f() -> i32 {
    return 3
}
KEST
renamed=$(sh tools/within.sh 600 python3 - "$kest" "$build_dir"/kest-debug \
        "$scratch"/renaming <<'PY'
import json, os, shutil, subprocess, sys

kest, checking, top = sys.argv[1], sys.argv[2], os.path.abspath(sys.argv[3])
root = os.path.join(top, "ren", "src")
main = os.path.join(root, "main.kest")
text = open(main).read()
lines = text.split("\n")
uri = "file://" + main


def at(line, written, back):
    column = lines[line].index(written) + len(written) - back
    return {"textDocument": {"uri": uri},
            "position": {"line": line, "character": column}}


def renaming(where, fresh):
    return dict(where, newName=fresh)


session = [
    {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
    {"jsonrpc": "2.0", "id": 1, "method": "textDocument/rename",
     "params": renaming(at(8, "thing.Point", 1), "Spot")},
    {"jsonrpc": "2.0", "id": 2, "method": "textDocument/rename",
     "params": renaming(at(9, "math.min", 1), "least")},
    {"jsonrpc": "2.0", "id": 3, "method": "textDocument/rename",
     "params": renaming(at(9, "far.f", 1), "g")},
    {"jsonrpc": "2.0", "id": 4, "method": "textDocument/references",
     "params": at(8, "thing.Point", 1)},
    {"jsonrpc": "2.0", "id": 5, "method": "textDocument/rename",
     "params": renaming(at(9, "x.g", 1), "k")},
]
body = b""
for one in session:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written


def talk(command, refuse=None):
    env = dict(os.environ)
    if refuse is not None:
        env["KEST_REFUSE_AT"] = str(refuse)
    ran = subprocess.run([command, "lsp"], input=body, capture_output=True,
                         env=env, timeout=120)
    said, at_byte = {}, 0
    while True:
        head = ran.stdout.find(b"Content-Length: ", at_byte)
        blank = ran.stdout.find(b"\r\n\r\n", head) if head >= 0 else -1
        if blank < 0:
            break
        many = int(ran.stdout[head + 16:blank])
        one = json.loads(ran.stdout[blank + 4:blank + 4 + many])
        at_byte = blank + 4 + many
        if "id" in one:
            said[one["id"]] = one
    return ran, said


wrong = []
ran, said = talk(kest)
changes = said.get(1, {}).get("result", {}).get("changes", {})
edited = {os.path.relpath(u[len("file://"):], root):
          sorted(e["range"]["start"]["line"] for e in edits)
          for u, edits in changes.items()}
if edited != {"main.kest": [8, 8], "other.kest": [4, 5],
              "pack/thing.kest": [2]}:
    wrong.append("renaming thing.Point edited %s" % edited)
for asked, words in ((2, "standard library"), (3, "outside the project"),
                     (5, "outside the project")):
    error = said.get(asked, {}).get("error", {})
    if error.get("code") != -32803 or words not in error.get("message", ""):
        wrong.append("request %d was answered %s" %
                     (asked, json.dumps(said.get(asked))))

# The edits made, in a copy, and the program after them.
copy = os.path.join(top, "after")
shutil.copytree(os.path.join(top, "ren"), os.path.join(copy, "ren"),
                symlinks=True)
shutil.copytree(os.path.join(top, "dep"), os.path.join(copy, "dep"))
shutil.copytree(os.path.join(top, "shared"), os.path.join(copy, "shared"))
for u, edits in changes.items():
    path = os.path.join(copy, "ren", "src",
                        os.path.relpath(u[len("file://"):], root))
    held = open(path).read().split("\n")
    for e in sorted(edits, key=lambda e: (e["range"]["start"]["line"],
                                          e["range"]["start"]["character"]),
                    reverse=True):
        start, end = e["range"]["start"], e["range"]["end"]
        line = held[start["line"]]
        held[start["line"]] = (line[:start["character"]] + e["newText"] +
                               line[end["character"]:])
    open(path, "w").write("\n".join(held))
for name in ("main.kest", "other.kest"):
    checked = subprocess.run([kest, "check",
                              os.path.join(copy, "ren", "src", name)],
                             capture_output=True, text=True)
    if checked.returncode != 0:
        wrong.append("%s after the rename: %s" %
                     (name, (checked.stdout + checked.stderr).strip()
                      .splitlines()[-1:]))

# A file in no project: the name from the third file is refused, saying what
# would make it a project, and a local is renamed where it is.
loose = os.path.join(top, "loose", "a.kest")
loose_text = open(loose).read()
loose_uri = "file://" + loose
alone = b""
for one in (
        {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {}},
        {"jsonrpc": "2.0", "method": "textDocument/didOpen",
         "params": {"textDocument": {"uri": loose_uri, "languageId": "kest",
                                     "version": 1, "text": loose_text}}},
        {"jsonrpc": "2.0", "id": 1, "method": "textDocument/rename",
         "params": {"textDocument": {"uri": loose_uri},
                    "position": {"line": 6, "character": 16},
                    "newName": "aid"}},
        {"jsonrpc": "2.0", "id": 2, "method": "textDocument/rename",
         "params": {"textDocument": {"uri": loose_uri},
                    "position": {"line": 6, "character": 23},
                    "newName": "m"}}):
    written = json.dumps(one).encode()
    alone += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=alone, capture_output=True).stdout
heard = {}
for chunk in out.split(b"Content-Length: ")[1:]:
    one = json.loads(chunk.split(b"\r\n\r\n", 1)[1])
    if "id" in one:
        heard[one["id"]] = one
error = heard.get(1, {}).get("error", {})
if error.get("code") != -32803 or "kest.project" not in error.get("message",
                                                                   ""):
    wrong.append("a rename in no project was answered %s" %
                 json.dumps(heard.get(1)))
local = heard.get(2, {}).get("result", {}).get("changes", {})
if sorted(local) != [loose_uri] or sorted(
        e["range"]["start"]["line"] for e in local[loose_uri]) != [5, 6]:
    wrong.append("a local renamed in no project was answered %s" %
                 json.dumps(heard.get(2)))

# Refused from points spread over the session, in the build that checks
# itself: a rename or a reference list is refused, answers nothing, or answers
# what it answers with room.
_, whole = talk(checking)
low, high = 1, 400000
while high - low > 1:
    middle = (low + high) // 2
    if talk(checking, middle)[1] == whole:
        high = middle
    else:
        low = middle
for step in range(1, 25):
    point = max(1, high * step // 25)
    ran, said = talk(checking, point)
    if ran.returncode >= 128 or ran.returncode < 0 or \
            b"Sanitizer" in ran.stderr:
        wrong.append("with allocation %d of %d refused it died" %
                     (point, high))
        break
    for asked in (1, 4):
        one = said.get(asked)
        if one is None or "error" in one or one.get("result") in (None, []):
            continue
        if one != whole.get(asked):
            wrong.append("with allocation %d of %d refused, request %d was "
                         "answered with part of it" % (point, high, asked))
print("; ".join(wrong[:3]) if wrong else "yes")
PY
)
if [ "$renamed" != "yes" ]; then
    complain "lsp: a rename across files: $renamed"
fi

# And a rename in a project that does not build. What a file with a mistake in
# it names cannot be known, so an edit made without it may leave one place
# naming the old word: the rename is refused, saying why.
mkdir -p "$scratch"/unbuilt/src
printf 'project unbuilt\nsource src\n' >"$scratch"/unbuilt/kest.project
cat >"$scratch"/unbuilt/src/main.kest <<'KEST'
module main

import shape

fn main() -> i32 {
    return shape.side(2) - 2
}
KEST
cat >"$scratch"/unbuilt/src/shape.kest <<'KEST'
module shape

fn side(n: i32) -> i32 {
    return n
}
KEST
cat >"$scratch"/unbuilt/src/broken.kest <<'KEST'
module broken

import shape

fn wrong() -> bool {
    return shape.side(1)
}
KEST
unbuilt=$(python3 - "$kest" "$scratch"/unbuilt/src/main.kest <<'PY'
import json, os, subprocess, sys

kest, path = sys.argv[1], os.path.abspath(sys.argv[2])
text = open(path).read()
uri = "file://" + path
where = {"textDocument": {"uri": uri},
         "position": {"line": 5, "character": 18}}
body = b""
for one in (
        {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
        {"jsonrpc": "2.0", "method": "textDocument/didOpen",
         "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                     "version": 1, "text": text}}},
        {"jsonrpc": "2.0", "id": 2, "method": "textDocument/rename",
         "params": dict(where, newName="edge")}):
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
heard = {}
for chunk in out.split(b"Content-Length: ")[1:]:
    one = json.loads(chunk.split(b"\r\n\r\n", 1)[1])
    if "id" in one:
        heard[one["id"]] = one
error = heard.get(2, {}).get("error", {})
if error.get("code") != -32803 or "does not build" not in error.get(
        "message", ""):
    print("it was answered %s" % json.dumps(heard.get(2)))
else:
    print("yes")
PY
)
if [ "$unbuilt" != "yes" ]; then
    complain "lsp: a rename in a project that does not build: $unbuilt"
fi

# And two open files, one importing the other, over a module that does not
# build. Each open file's list is its own build's to send: the one in between
# is told on its own import line that the module does not build, and a build
# of the file that imports it, which reads the same file, has no business
# putting back only that file's own lines in place of that note. The file on
# top never names the module, so it is told on the import that leads there.
# And a standard library found from a relative `KEST_LIB` is named from the
# root in a URI: `file://lib/std/hash.kest` names a machine called `lib`.
mkdir -p "$scratch"/serving/between/src/pack "$scratch"/serving/between/lib
cp -r "$here"/lib/std "$scratch"/serving/between/lib/std
printf 'project between\nsource src\n' \
    >"$scratch"/serving/between/kest.project
printf 'module main\n\nimport pack.mid\n\nfn main() -> i32 {\n    return mid.m()\n}\n' \
    >"$scratch"/serving/between/src/main.kest
printf 'module pack.mid\n\nimport pack.thing\n\nfn m() -> i32 {\n    return thing.n() *\n}\n' \
    >"$scratch"/serving/between/src/pack/mid.kest
printf 'module pack.thing\n\nfn n() -> i32 {\n    return 1 +\n}\n' \
    >"$scratch"/serving/between/src/pack/thing.kest
printf 'module clean\n\nimport std.hash\n\nfn main() -> i32 {\n    return i32(hash.start %% 7)\n}\n' \
    >"$scratch"/serving/between/clean.kest
between=$(cd "$scratch"/serving/between && KEST_LIB=lib python3 - "$kest" src <<'PY'
import json, os, subprocess, sys

kest, root = sys.argv[1], os.path.abspath(sys.argv[2])
main = os.path.join(root, "main.kest")
mid = os.path.join(root, "pack", "mid.kest")
clean = os.path.abspath("clean.kest")


def opened(path):
    return {"jsonrpc": "2.0", "method": "textDocument/didOpen",
            "params": {"textDocument": {"uri": "file://" + path,
                                        "languageId": "kest", "version": 1,
                                        "text": open(path).read()}}}


messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    opened(mid),
    opened(main),
    {"jsonrpc": "2.0", "method": "textDocument/didChange",
     "params": {"textDocument": {"uri": "file://" + main, "version": 2},
                "contentChanges": [{"text": open(main).read() + "\n"}]}},
    opened(clean),
    {"jsonrpc": "2.0", "id": 2, "method": "workspace/symbol",
     "params": {"query": "start"}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
published = []
answers = {}
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if said.get("method") == "textDocument/publishDiagnostics":
        published.append((said["params"]["uri"],
                          said["params"]["diagnostics"]))
    elif "id" in said:
        answers[said["id"]] = said.get("result")
wrong = []
mid_said = [d for u, d in published if u.endswith("/mid.kest")]
if not mid_said or not any("`pack.thing` does not build" in d["message"]
                           for d in mid_said[-1]):
    wrong.append("the file in between lost its note about the module")
main_said = [d for u, d in published if u.endswith("/main.kest")]
if not main_said or not any("`pack.thing` does not build" in d["message"] and
                            d["range"]["start"]["line"] == 2
                            for d in main_said[-1]):
    wrong.append("the file on top was not told on the import leading there")
found = answers.get(2) or [{}]
uri = found[0].get("location", {}).get("uri", "")
if not uri.startswith("file:///") or not os.path.isfile(uri[7:]):
    wrong.append("the library's file was named as " + repr(uri))
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$between" != "yes" ]; then
    complain "lsp: two open files over a module that does not build: $between"
fi

# And the same from a working directory deeper than the 2048 bytes it was read
# into: one that did not fit left the library relative, and its files were
# named `file://lib/...` again.
deeper="$scratch"/serving/deeper
for piece in 1 2 3 4 5 6 7 8 9 10 11 12; do
    deeper="$deeper/$(printf '%190s' '' | tr ' ' d)"
done
deeply=yes
if [ -z "$no_deep" ]; then
    mkdir -p "$deeper"/lib
    cp -r "$here"/lib/std "$deeper"/lib/std
    cp "$scratch"/serving/between/clean.kest "$deeper"/clean.kest
    deeply=$(cd "$deeper" && KEST_LIB=lib python3 - "$kest" <<'PY'
import json, os, subprocess, sys

kest = sys.argv[1]
clean = os.path.abspath("clean.kest")
messages = [
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": "file://" + clean,
                                 "languageId": "kest", "version": 1,
                                 "text": open(clean).read()}}},
    {"jsonrpc": "2.0", "id": 2, "method": "workspace/symbol",
     "params": {"query": "start"}},
]
body = b""
for one in messages:
    written = json.dumps(one).encode()
    body += b"Content-Length: %d\r\n\r\n" % len(written) + written
out = subprocess.run([kest, "lsp"], input=body, capture_output=True).stdout
uri = ""
at = 0
while True:
    head = out.find(b"Content-Length: ", at)
    blank = out.find(b"\r\n\r\n", head) if head >= 0 else -1
    if blank < 0:
        break
    many = int(out[head + 16:blank])
    said = json.loads(out[blank + 4:blank + 4 + many])
    at = blank + 4 + many
    if said.get("id") == 2 and said.get("result"):
        uri = said["result"][0].get("location", {}).get("uri", "")
if uri.startswith("file:///") and os.path.isfile(uri[7:]):
    print("yes")
else:
    print("the library's file was named as " + repr(uri[:40]))
PY
    )
fi
if [ "$deeply" != "yes" ]; then
    complain "lsp: a library under a working directory past 2048 bytes: $deeply"
fi

# And every request answered, whatever happened to it. A client that sends a
# request waits for its answer, so a message the server could not read -- one
# that is not JSON, or one there was no memory to read into its tree -- and an
# answer there was no memory to write are each answered all the same: the
# second with an error under the request's id, the first with one under no id,
# which is all JSON-RPC can name a message it could not read. The debugger has
# no such answer, since a reply names its request; it says in the console what
# it could not read, and answers every request it did read. Asked of both
# servers as they come, and again in the build that checks itself with every
# allocation refused from points spread over a session: both used to drop such
# a message without a word, and an editor sat waiting.
answered=$(sh tools/within.sh 600 python3 - "$kest" "$build_dir"/kest-debug \
        "$scratch"/serving/serving.kest <<'PY'
import json, os, subprocess, sys

kest, checking, path = sys.argv[1], sys.argv[2], os.path.abspath(sys.argv[3])
text = open(path).read()
uri = "file://" + path
where = {"textDocument": {"uri": uri}, "position": {"line": 5, "character": 12}}


def framed(bodies):
    out = b""
    for body in bodies:
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
        out += b"Content-Length: %d\r\n\r\n" % len(body) + body
    return out


def heard(out):
    said, at = [], 0
    while True:
        head = out.find(b"Content-Length: ", at)
        blank = out.find(b"\r\n\r\n", head)
        if head < 0 or blank < 0:
            return said
        many = int(out[head + 16:blank])
        said.append(json.loads(out[blank + 4:blank + 4 + many]))
        at = blank + 4 + many


served = framed([
    {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
    b"{this is not",
    {"jsonrpc": "2.0", "method": "textDocument/didOpen",
     "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                 "version": 1, "text": text}}},
    {"jsonrpc": "2.0", "id": 2, "method": "textDocument/hover",
     "params": where},
    {"jsonrpc": "2.0", "id": 3, "method": "textDocument/definition",
     "params": where},
    {"jsonrpc": "2.0", "id": 4, "method": "textDocument/references",
     "params": where},
    {"jsonrpc": "2.0", "id": "five", "method": "textDocument/documentSymbol",
     "params": {"textDocument": {"uri": uri}}},
    {"jsonrpc": "2.0", "id": 6, "method": "textDocument/formatting",
     "params": {"textDocument": {"uri": uri}, "options": {}}},
    {"jsonrpc": "2.0", "id": 7, "method": "shutdown"},
    {"jsonrpc": "2.0", "method": "exit"},
])
asked = [1, 2, 3, 4, "five", 6, 7]
debugged = framed([
    {"seq": 1, "type": "request", "command": "initialize", "arguments": {}},
    b"[nor is this",
    {"seq": 2, "type": "request", "command": "threads", "arguments": {}},
    {"seq": 3, "type": "request", "command": "setExceptionBreakpoints",
     "arguments": {"filters": []}},
    {"seq": 4, "type": "request", "command": "disconnect", "arguments": {}},
])
requested = [1, 2, 3, 4]


def lsp(command, refuse=None):
    env = dict(os.environ)
    if refuse is not None:
        env["KEST_REFUSE_AT"] = str(refuse)
    ran = subprocess.run([command, "lsp"], input=served, capture_output=True,
                         env=env, timeout=120)
    return ran, heard(ran.stdout)


def dap(command, refuse=None):
    env = dict(os.environ)
    if refuse is not None:
        env["KEST_REFUSE_AT"] = str(refuse)
    ran = subprocess.run([command, "dap"], input=debugged,
                         capture_output=True, env=env, timeout=120)
    return ran, heard(ran.stdout)


def lsp_wrong(ran, said, whole):
    if ran.returncode >= 128 or ran.returncode < 0 or b"Sanitizer" in ran.stderr:
        return "it died"
    ids = [one.get("id") for one in said if "id" in one]
    unread = [one for one in said if "id" in one and one["id"] is None]
    left = [one for one in asked if one not in ids]
    if len(left) > len(unread):
        return "requests %s were never answered" % left
    for one in said:
        if one.get("id") in asked and "result" not in one and (
                one.get("error", {}).get("code") != -32603):
            return "request %s was answered with neither a result nor an " \
                   "error saying there was no memory" % one["id"]
    if whole and not any(one.get("error", {}).get("code") == -32700
                         for one in unread):
        return "a message that is not JSON was not answered as one"
    return None


def dap_wrong(ran, said, whole):
    if ran.returncode >= 128 or ran.returncode < 0 or b"Sanitizer" in ran.stderr:
        return "it died"
    answered = [one.get("request_seq") for one in said
                if one.get("type") == "response"]
    told = [one for one in said if one.get("event") == "output" and
            one.get("body", {}).get("category") == "important"]
    left = [one for one in requested if one not in answered]
    if len(left) > len(told):
        return "requests %s were never answered" % left
    if whole and not any("not JSON" in one["body"]["output"] for one in told):
        return "a message that is not JSON was not said to have been dropped"
    return None


wrong = []
for name, talk, judge in (("lsp", lsp, lsp_wrong), ("dap", dap, dap_wrong)):
    ran, said = talk(kest)
    found = judge(ran, said, True)
    if found:
        wrong.append("%s: %s" % (name, found))
        continue
    # How many allocations a whole session takes in the build that checks
    # itself: the least refusal after which nothing it said changes.
    _, whole = talk(checking)
    low, high = 1, 400000
    while high - low > 1:
        middle = (low + high) // 2
        if talk(checking, middle)[1] == whole:
            high = middle
        else:
            low = middle
    for step in range(1, 25):
        at = max(1, high * step // 25)
        ran, said = talk(checking, at)
        found = judge(ran, said, False)
        if found:
            wrong.append("%s with allocation %d of %d refused: %s" %
                         (name, at, high, found))
            break
# And a length one short of wrapping round: the byte after the body was asked
# for on top of it, came to none, and what followed the header was written
# past the end of nothing. Such a length is the end of what can be framed.
for name in ("lsp", "dap"):
    ran = subprocess.run([checking, name], capture_output=True, timeout=120,
                         input=b"Content-Length: %d\r\n\r\n{}" % (2**64 - 1))
    if ran.returncode != 0 or b"Sanitizer" in ran.stderr:
        wrong.append("%s: a length that does not fit came back %d" %
                     (name, ran.returncode))
print("; ".join(wrong) if wrong else "yes")
PY
)
if [ "$answered" != "yes" ]; then
    complain "lsp and dap: a request went unanswered: $answered"
fi

# And the sentence the README makes of that: `kest lsp` is this compiler, so
# what an editor is told about a file and what `kest check` says about it
# cannot differ. Held over a file with four mistakes of four kinds, code by
# code, line by line, column by column and word by word -- an editor that
# agreed about how many there were and not about where they are would pass
# everything above.
mkdir -p "$scratch"/agreeing
# And a file that imports another, whose dependency changes on disk under the
# buffer the editor is holding. An editor that kept what it read the first time
# would say a program is fine while the command line says it is not, which is
# the same sentence failing for a different reason.
#
# And the same file again with a second one open beside it, which is what an
# editor has: a server that held one file wrote a change to this one into
# whichever was opened last, so the mistakes in it were published against the
# other file's name and this one was left looking clean. The same sentence
# failing for a third reason.
cat > "$scratch"/agreeing/kit.kest <<'KEST'
module kit

fn doubled(n: i32) -> i32 {
    return n * 2
}
KEST
cat > "$scratch"/agreeing/user.kest <<'KEST'
module user

import kit

fn main() -> i32 {
    return kit.doubled(3)
}
KEST
cat > "$scratch"/agreeing/agreeing.kest <<'KEST'
module agreeing

fn adding(a: i32, b: i32) -> i32 {
    return a + b
}

fn main() -> i32 {
    let x = adding(1)
    let y: text = 4
    missing(x)
    return y
}
KEST
agreed=$(python3 - "$kest" "$scratch"/agreeing/agreeing.kest \
        "$scratch"/agreeing/user.kest "$scratch"/agreeing/kit.kest <<'SAME'
import json, os, subprocess, sys

kest = sys.argv[1]


def what_an_editor_is_told(path, change=None, beside=None, opened_as=None):
    """The diagnostics an editor is published for a file, as an editor gets
    them: the buffer on open, and once more after `change` has happened on
    disk without the buffer moving. `beside` is a second file opened after
    this one, and `opened_as` is what the buffer held before the change, so
    that the change is what the file's own mistakes arrive in."""
    uri = "file://" + path
    text = open(path).read()
    messages = [
        {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}},
        {"jsonrpc": "2.0", "method": "textDocument/didOpen",
         "params": {"textDocument": {"uri": uri, "languageId": "kest",
                                     "version": 1,
                                     "text": text if opened_as is None
                                     else opened_as}}},
    ]
    if beside is not None:
        messages.append(
            {"jsonrpc": "2.0", "method": "textDocument/didOpen",
             "params": {"textDocument": {"uri": "file://" + beside,
                                         "languageId": "kest", "version": 1,
                                         "text": open(beside).read()}}})
    if change is not None or beside is not None:
        messages.append(
            {"jsonrpc": "2.0", "method": "textDocument/didChange",
             "params": {"textDocument": {"uri": uri, "version": 2},
                        "contentChanges": [{"text": text}]}})
    body = b""
    for one in messages:
        written = json.dumps(one).encode()
        body += b"Content-Length: %d\r\n\r\n" % len(written) + written
    if change is None:
        ran = subprocess.run([kest, "lsp"], input=body, capture_output=True)
        out = ran.stdout
    else:
        # The dependency is edited between the open and the change, which is
        # why this one is written to the server rather than handed over whole.
        server = subprocess.Popen([kest, "lsp"], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE)
        half = body.index(b"Content-Length", body.index(b"didOpen"))
        server.stdin.write(body[:half])
        server.stdin.flush()
        where, was, now = change
        # Read before the write: `open(w)` inside the argument of `open(w,
        # "w")` reads a file the outer call has already emptied.
        held = open(where).read()
        open(where, "w").write(held.replace(was, now))
        server.stdin.write(body[half:])
        server.stdin.close()
        out = server.stdout.read()
        server.wait()
    told, at = [], 0
    while True:
        head = out.find(b"Content-Length: ", at)
        if head < 0:
            break
        blank = out.find(b"\r\n\r\n", head)
        if blank < 0:
            break
        many = int(out[head + 16:blank])
        said = json.loads(out[blank + 4:blank + 4 + many])
        at = blank + 4 + many
        # Only what was published about this file. With a second one open a
        # server is publishing about both, and the last message is not the
        # answer to what was asked unless it names what was asked about.
        if (said.get("method") == "textDocument/publishDiagnostics"
                and said["params"]["uri"] == uri):
            # The first line of the message and not all of it: an editor shows
            # one field, so the notes a diagnostic carries are folded into it,
            # where the form a machine reads keeps them in `notes` beside it.
            # What has to be the same is the diagnostic, not how the two carry
            # what is written under it.
            told = [(one.get("code"),
                     one["range"]["start"]["line"] + 1,
                     one["range"]["start"]["character"] + 1,
                     (one.get("message") or "").split("\n")[0])
                    for one in said["params"]["diagnostics"]]
    return told


def what_the_command_line_says(path):
    """The same thing, in the form a machine reads."""
    ran = subprocess.run([kest, "check", "--json", path], capture_output=True)
    written = json.loads(ran.stdout.decode() or "{}")
    each = written.get("diagnostics",
                       written if isinstance(written, list) else [])
    return [(one.get("code"), one.get("line"), one.get("column"),
             one.get("message")) for one in each]


alone, user, kit = (os.path.abspath(one) for one in sys.argv[2:5])
told = what_an_editor_is_told(alone)
checked = what_the_command_line_says(alone)

# And the one whose dependency moved under it. Both sides are asked after the
# edit, so what is held is that they answer the same thing about the same
# state of the disk.
if told == checked:
    told = what_an_editor_is_told(user, (kit, "fn doubled", "fn twice"))
    checked = what_the_command_line_says(user)

# And the file with four mistakes once more, opened empty with a second file
# opened after it, so that its own text arrives as a change while another file
# is the one most recently opened.
if told == checked:
    told = what_an_editor_is_told(alone, beside=kit, opened_as="")
    checked = what_the_command_line_says(alone)

# A command line that said nothing about a file with four mistakes in it
# fails this as surely as one that disagreed: what the editor was told is not
# empty, so an empty list on the other side is a difference like any other.
#
# The two lists and no words of its own. What is wrong is one sentence, and
# the shell below says it: a sentence written here as well would be a second
# thing this check can say, and every sentence a check says has to have been
# watched being said.
if told != checked:
    print("%r / %r" % (told, checked))
else:
    print("yes")
SAME
)
if [ "$agreed" != "yes" ]; then
    complain "lsp: an editor and the command line differ about a file, being \
told $agreed"
fi

# What `check --cost` says about a body, held to the two things it is for: a
# body that reaches nothing is said to reach nothing and is told which promise
# it keeps and does not make, and a body that prints reaches both. The facts
# are the same ones `--json` carries, read here both ways, because two readers
# of one walk that disagree are one of them wrong. One sentence for all of it,
# because what went wrong is written into it and a sentence per case is a
# sentence per case to be seen said.
mkdir -p "$scratch"/costing
cat > "$scratch"/costing/costing.kest <<'KEST'
import std.io

fn doubled(n: i32) -> i32 {
    return n * 2
}

fn main() -> i32 {
    io.print("{doubled(21)}")
    return 0
}
KEST
priced=$("$kest" check "$scratch"/costing/costing.kest --cost 2>&1 </dev/null)
wrong=""
case "$priced" in
*"doubled"*"no.alloc no.host deterministic"*) ;;
*) wrong="a body that reaches nothing is not told what it could promise" ;;
esac
if [ -z "$wrong" ]; then
    case "$priced" in
    *"main"*"yes"*) ;;
    *) wrong="a body that prints is not said to reach anything" ;;
    esac
fi
if [ -z "$wrong" ]; then
    # The same walk read the other way. The Python answers with a word rather
    # than with a sentence, because a sentence written in a check is a sentence
    # that has to have been seen said and this one is the same complaint as the
    # two above.
    agrees=$("$kest" check "$scratch"/costing/costing.kest --json 2>/dev/null \
        </dev/null | python3 -c '
import json, sys
held = json.load(sys.stdin)
answer = "yes"
for one in held.get("functions", []):
    proved = one.get("proved")
    if proved is None:
        answer = "no"
        break
    if one["name"] == "doubled" and (
            not proved["walked"] or proved["reachesHeap"] or proved["reachesHost"]
            or not proved["couldPromiseNoAlloc"]):
        answer = "no"
        break
    if one["name"] == "main" and not proved["reachesHost"]:
        answer = "no"
        break
print(answer)
')
    if [ "$agrees" != "yes" ]; then
        wrong="the JSON and the words are two readers of one walk"
    fi
fi
if [ -n "$wrong" ]; then
    complain "check --cost: what the compiler proved is not what it says: \
$wrong"
    printf '%s\n' "$priced" | sed 's/^/    /' | head -6
fi

# And what a block of working memory will not let out, which is proved over a
# body rather than over a tree and so is said where a body is written. Three
# ways out of one: given back, put in something older, kept in a name the block
# does not own. And the fourth, which is a call that puts what it makes itself
# in something older, called through a value and on the way out.
#  The last is a walk of two turns written out once a turn, where the
# turn that keeps it is one neither turn takes: the walk is what is written,
# and it is refused as written.
mkdir "$scratch"/keeping
for leaving in \
    "gives back what the block made|fn made() -> text {\n    scratch {\n        return \"{1 + 1}\"\n    }\n}\n" \
    "puts what the block made into something that outlives it|fn kept() -> i32 {\n    let out: [text] = array(1, \"\")\n    scratch {\n        out[0] = \"{1 + 1}\"\n    }\n    return len(out)\n}\n" \
    "keeps what the block made in a name the block does not own|fn held() -> i32 {\n    let name = \"\"\n    scratch {\n        name = \"{1 + 1}\"\n    }\n    return len(name)\n}\n" \
    "hands something that outlives the block to a call that may put what it makes in it|fn bigger(xs: [text]) {\n    push(xs, \"{len(xs)}\")\n}\n\nfn valued() -> i32 {\n    let out: [text] = array()\n    let doing: fn([text]) = bigger\n    scratch {\n        doing(out)\n    }\n    return len(out)\n}\n" \
    "hands something that outlives the block to a call that may put what it makes in it|fn bigger(xs: [text]) {\n    push(xs, \"{len(xs)}\")\n}\n\nfn deferred(out: [text]) -> i32 {\n    defer bigger(out)\n    scratch {\n        return len(out)\n    }\n}\n" \
    "keeps what the block made in a name the block does not own|fn turned() -> i32 {\n    let name = \"\"\n    scratch {\n        for i in 0..2 {\n            if i == 5 {\n                name = \"{i}\"\n            }\n        }\n    }\n    return len(name)\n}\n"; do
    wanted_out=${leaving%%|*}
    written_out=${leaving#*|}
    # shellcheck disable=SC2059
    printf "$written_out\nfn main() -> i32 {\n    return 0\n}\n" \
        > "$scratch"/keeping/keeping.kest
    left=$("$kest" check "$scratch"/keeping/keeping.kest 2>&1 </dev/null)
    case "$left" in
    *"error[K0507]"*"$wanted_out"*) ;;
    *)
        complain "check: a block that lets something out is refused without \
saying \`$wanted_out\`"
        printf '%s\n' "$left" | sed 's/^/    /' | head -4
        ;;
    esac
done
# And the other kind, which is a mistake in what was written rather than a rule
# of the language: the two are under two codes so that a tool reading them can
# tell one from the other.
cat > "$scratch"/marking/nought.kest <<'KEST'
const SHARE: i32 = 10 / 0

fn main() -> i32 {
    return SHARE
}
KEST
divided=$("$kest" emit "$scratch"/marking/nought.kest 2>&1 </dev/null)
case "$divided" in
*"error[K0504]"*"divides by nought"*) ;;
*)
    complain "check: a constant nobody can work out is refused as a rule"
    printf '%s\n' "$divided" | sed 's/^/    /' | head -4
    ;;
esac
# And the same line in a float, which is not that mistake: the machine answers
# a float divided by nought and does not stop, so the arithmetic that works a
# constant out answers it as well. A language that says a float divide has an
# answer and refuses the one written down says it in two voices, and this is
# the voice nothing was listening to.
cat > "$scratch"/marking/real.kest <<'KEST'
const SHARE: f64 = 10.0 / 0.0
const LEFT: f64 = 10.0 % 0.0

fn main() -> i32 {
    return i32(SHARE - SHARE == LEFT)
}
KEST
real=$("$kest" emit "$scratch"/marking/real.kest 2>&1 </dev/null)
case "$real" in
*"K0504"*|*"divides by nought"*)
    complain "check: a float divided by nought is refused where it is written"
    printf '%s\n' "$real" | sed 's/^/    /' | head -4
    ;;
esac
# What the build that checks itself counts, counted only by it. The machine
# reads the stack and the heap behind `KEST_CHECKED`, which `src/mem.h` answers
# by asking the compiler whether the sanitiser is on, and a `-D` on the debug
# line is a second way of turning it on. A `#define` beside it that made it true
# in every build would put the readings in the release compiler as well, a
# comparison an instruction, and nothing would say so because what they print is
# behind an environment variable nobody sets. One question, asked one way.
plain_counted=$(KEST_DEEP=1 "$kest" run "$scratch"/marking/real.kest 2>&1 \
                </dev/null | grep -c '^deep \|^run ' || true)
checked_counted=$(KEST_DEEP=1 $build_dir/kest-debug run "$scratch"/marking/real.kest \
                  2>&1 </dev/null | grep -c '^deep \|^run ' || true)
# One complaint for both ways round, because a reading in the wrong build and
# a reading in no build are the same thing to be told: the two builds are not
# doing what says which is which.
# And that the build which counts is the build which says it does. What says so
# is `kest_checked`, which a host asks instead of asking its own compiler -- the
# two are not the same question, and the compilers do not spell it the same. A
# library that says one thing and does the other is a host told to run what only
# a checked build catches by a build that catches nothing.
plain_says=$("$kest" --version 2>&1 </dev/null | grep -c checked || true)
checked_says=$($build_dir/kest-debug --version 2>&1 </dev/null | grep -c checked || true)
if [ "$plain_counted" != 0 ] || [ "$checked_counted" = 0 ] ||
   [ "$plain_says" != 0 ] || [ "$checked_says" = 0 ]; then
    complain "run: the build that checks itself counted $checked_counted \
things and says so $checked_says time(s), and the one that does not counted \
$plain_counted and says so $plain_says"
fi
# And what compiling took, stage by stage, which `KEST_SPENT` asks for in either
# build and nothing else does. Nothing ran it, so a stage that stopped being
# timed, or a line that stopped being written, was a switch that said nothing.
spent_said=$(KEST_SPENT=1 "$kest" run "$scratch"/marking/real.kest 2>&1 \
             >/dev/null </dev/null | grep '^spent reading ' || true)
quiet_said=$("$kest" run "$scratch"/marking/real.kest 2>&1 >/dev/null \
             </dev/null | grep -c '^spent ' || true)
case $spent_said in
"spent reading "[0-9]*" naming "[0-9]*" bodies "[0-9]*" promises "[0-9]*" writing "[0-9]*" verifying "[0-9]*" optimizing "[0-9]*" lowering "[0-9]*" finishing "[0-9]*" of-which-copies "[0-9]*) ;;
*) complain "run: KEST_SPENT did not say what compiling took: $spent_said" ;;
esac
if [ "$quiet_said" != 0 ]; then
    complain "run: what compiling took was said with KEST_SPENT unset"
fi
# And the two that say what was decided for each body: the IR pass, with what
# it found to rewrite, under `KEST_IRSAY`, and the C backend under `KEST_CSAY`.
# Nothing ran either, and what the IR pass counts is a walk of its own that
# runs only when it is asked for. The pass says a body only when it found
# something in it, and `squared` reads `n` twice.
cat > "$scratch"/marking/summed.kest <<'KEST'
fn squared(n: i32) -> i32 {
    return n * n
}

fn main() -> i32 {
    return squared(3) - 9
}
KEST
irsay_said=$(KEST_IRSAY=1 "$kest" run "$scratch"/marking/summed.kest 2>&1 \
             >/dev/null </dev/null | grep -c '^ir .* ops [0-9]* copies [0-9]*/[0-9]* .* reloads [0-9]*/[0-9]* ' || true)
csay_said=$(KEST_CSAY=1 "$kest" emit --c "$scratch"/marking/summed.kest 2>&1 \
            >/dev/null </dev/null | grep -c '^c .*: [0-9]* slots, [0-9]* deep, ' || true)
unasked_said=$("$kest" emit --c "$scratch"/marking/summed.kest 2>&1 >/dev/null \
               </dev/null | grep -c '^ir \|^c ' || true)
if [ "$irsay_said" = 0 ] || [ "$csay_said" = 0 ] || [ "$unasked_said" != 0 ]; then
    complain "run: KEST_IRSAY said $irsay_said bodies, KEST_CSAY said \
$csay_said, and $unasked_said were said with neither set"
fi

# C written from a program that imports `std.math` holds what others wrote, and
# says their notices. `summed` imports nothing, so its C says none.
cat > "$scratch"/marking/length.kest <<'KEST'
import std.math

fn main() -> i32 {
    return i32(math.hypot(3.0, 4.0))
}
KEST
for asked in "length 3" "summed 0"; do
    noticed=$("$kest" emit --c "$scratch"/marking/"${asked% *}".kest \
              2>/dev/null </dev/null |
              grep -c '^// Copyright (C) .* \(Sun\|Rich Felker\)' || true)
    if [ "$noticed" != "${asked#* }" ]; then
        complain "emit --c: the C of ${asked% *} carries $noticed of the \
lines that say whose fdlibm and musl are, and not ${asked#* }"
    fi
done

# And the machine the command line makes for the names it drives, which is
# sized from those names and not from the file they are in. One entry with no
# least used to throw away the answers for the ones beside it, and the machine
# fell back to bounding everything the file defines -- so a body nothing either
# entry reaches was in the number. The two programs below differ by one of
# those, so the machine has to come out the same size.
mkdir "$scratch"/driven
for spare in "" "
fn spare() -> i64 no.alloc {
    return wide(7, 8) + wide(9, 10)
}
"; do
    cat > "$scratch"/driven/ticks.kest <<KEST
fn wide(a: i64, b: i64) -> i64 no.alloc {
    return (a * 2 + (b * 3 + (a * 4 + (b * 5 + (a * 6 + (b * 7 +
           (a * 8 + (b * 9 + (a * 10 + (b * 11 + (a * 12 + b)))))))))))
}

fn onEvents(events: [i64]) -> i64 no.alloc {
    let total: i64 = 0
    for one in events {
        total += wide(one, 2)
    }
    return total
}

fn onEvent(one: i64) -> i64 no.alloc {
    if one <= 0 {
        return 0
    }
    return onEvent(one - 1) + 1
}
$spare
KEST
    driven=$("$kest" tick "$scratch"/driven/ticks.kest 4 --json 2>&1 </dev/null |
             sed -n 's/.*"machine":{"bytes":[0-9]*,"slots":\([0-9]*\).*/\1/p' |
             head -1)
    driven_first=${driven_first:-$driven}
    if [ -z "$driven" ] || [ "$driven_first" != "$driven" ]; then
        complain "tick: a machine for the names this drives is $driven_first \
slots and the same program with a body neither of them reaches is $driven"
    fi
done

# What a refusal says about the shape of a bound, which is about the call the
# host made and not about the file it was made from. A program that runs out of
# frames is told so much a frame and so much whatever the frames; the second of
# those is the bodies that do not go round, and a body nothing the host calls
# can reach is not one of them. The two programs below differ by a body nothing
# reaches, so they have to be told the same thing.
mkdir "$scratch"/beside
for aside in "" "
fn apart() -> i32 {
    return wide(3, 4) + wide(5, 6)
}
"; do
    cat > "$scratch"/beside/deep.kest <<KEST
fn down(n: i32) -> i32 {
    if n <= 0 {
        return 0
    }
    return down(n - 1) + 1
}

fn wide(a: i32, b: i32) -> i32 {
    return (a * 2 + (b * 3 + (a * 4 + (b * 5 + (a * 6 + (b * 7 +
           (a * 8 + (b * 9 + (a * 10 + (b * 11 + (a * 12 + b)))))))))))
}

fn main() -> i32 {
    return down(5000) + wide(1, 2) - wide(1, 2)
}
$aside
KEST
    ran_out=$("$kest" run "$scratch"/beside/deep.kest 2>&1 </dev/null |
              sed -n 's/.*frame(s) of \([0-9]*\) slot(s) each and \([0-9]*\) besides.*/\1 \2/p' |
              head -1)
    a_frame_shape=${a_frame_shape:-$ran_out}
    # Nothing said and something else said are one complaint, because a
    # program told nothing about what a frame of it costs and a program told
    # somebody else's arithmetic are a host with no number either way.
    if [ -z "$ran_out" ] || [ "$a_frame_shape" != "$ran_out" ]; then
        complain "run: a program that ran out said \"$a_frame_shape\" about \
what a frame of it costs and the same program with a body nothing reaches said \
\"$ran_out\""
    fi
done

# And the two ends of the whole numbers the machine answers. The least number
# over minus one has no quotient that fits, which is refused where it is
# written (a row above), but what it leaves over is nought; a shift of a count
# one below the width leaves the top bit going up and nothing but the sign
# coming down. The first could take the compiler down with a trap C is
# entitled to. Each program comes back nought only if the folder worked the
# answer out and the machine agreed with it.
cat > "$scratch"/marking/flipped.kest <<'KEST'
const SMALLEST: i64 = -9223372036854775807 - 1
const LEFT: i64 = SMALLEST % -1

fn main() -> i32 {
    return i32(LEFT)
}
KEST
"$kest" run "$scratch"/marking/flipped.kest >/dev/null 2>&1 </dev/null
flipped=$?
if [ "$flipped" != 0 ]; then
    complain "check: the least number over minus one in a constant answers \
$flipped"
fi
cat > "$scratch"/marking/past.kest <<'KEST'
const WIDE: i64 = 1 << 63
const SIGNED: i64 = -1 >> 63

fn main() -> i32 {
    return i32(WIDE >> 63) + 1 + i32(SIGNED + 1)
}
KEST
"$kest" run "$scratch"/marking/past.kest >/dev/null 2>&1 </dev/null
past=$?
if [ "$past" != 0 ]; then
    complain "check: a shift to the end of the width in a constant answers \
$past"
fi

# And the same words whichever way they are asked for, because a reader who
# typed one of the three has read the other two nowhere.
spelled=$("$kest" help 2>&1 </dev/null)
for flag in -h --help; do
    if [ "$("$kest" "$flag" 2>&1 </dev/null)" != "$spelled" ]; then
        complain "$flag: does not say what \`help\` says"
    fi
done
case "$spelled" in
*"--version"*) ;;
*)
    complain "help: does not say the command line answers \`--version\`"
    ;;
esac

# Counted again rather than counted on: `at` is set two thousand lines above
# this and anything between here and there that walks something is holding one
# of them. That is what a sweep read from the wrong place looks like, and it
# looks like nothing.
read_back=0
for file in "$@"; do
    read_back=$((read_back + 1))
    mine="$sweeps/$(printf %04d $read_back)"
    if [ ! -f "$mine" ]; then
        complain "check: the sweep of \`$file\` was written to somewhere this \
is not reading"
        continue
    fi
    if [ -s "$mine" ]; then
        cat "$mine"
        failed=1
    fi
done
# And that every one of them was read. What went wrong here once was a reading
# that started from the wrong number and found nothing, which is a check saying
# less rather than a check failing -- the worse of the two, because what it
# looks like is everything being fine.
# The four digits and not what a sweep wrote beside them: `sweep_one` keeps
# what a run said on its error stream in `$mine.err`, which is a file in the
# same place and not a sweep.
swept=$(ls "$sweeps" | grep -vc "[.]err")
if [ "$read_back" -ne "$swept" ]; then
    complain "check: $swept file(s) were swept and $read_back were read back"
fi
rm -rf "$carried_said"

# Text written a piece at a time into a buffer too small for it ends inside the
# buffer, with a nought on its last byte, however much more each piece asks for.
cat > "$scratch"/appends.c <<'EOF'
#include "diag.h"

int main(void) {
    char out[8];
    size_t at = kest_put(out, sizeof(out), 0, "%s", "abc");
    at = kest_put(out, sizeof(out), at, "%s", "defghijk");
    if (at != sizeof(out) - 1 || out[at] != '\0') {
        return 1;
    }
    at = kest_put(out, sizeof(out), at, "%s", "more");
    return at == sizeof(out) - 1 && out[at] == '\0' ? 0 : 2;
}
EOF
if ! ${CC:-cc} -std=c11 -Wall -Wextra -Werror -Iinclude -Isrc \
        -o "$scratch"/appends "$scratch"/appends.c $build_dir/libkest.a -lm \
        2>"$scratch"/appends-why ||
   ! "$scratch"/appends; then
    complain "appends: text written into a buffer too small for it did not \
end inside it"
    sed 's/^/    /' "$scratch"/appends-why | head -4
fi

# A body carried to its call can stop the program, and what it says is what
# the call would have said: the same words, the same place in the carried
# body, and the call as a place on the way in -- so a program prints the same
# thing whether its bodies were carried or called, which `KEST_PLAIN` asks by
# carrying nothing. The second program carries `plus` into `outer`, which can
# then stop two calls deep from one body, so `outer` itself is called rather
# than carried and says both. Each is held to having carried what it is here
# to carry, or it would be asking nothing.
mkdir -p "$scratch"/carrying
cat > "$scratch"/carrying/carried.kest <<'KEST'
module carried

fn plus(kind: i32) -> i32 {
    return 1000 + kind
}

fn twice(x: i32) -> i32 {
    return x * 2
}

fn main() -> i32 {
    let total = 0
    for i in 0..3 {
        total += plus(i)
    }
    total += twice(1073741824)
    return total
}
KEST
cat > "$scratch"/carrying/deeper.kest <<'KEST'
module deeper

fn plus(kind: i32) -> i32 {
    return 1000 + kind
}

fn outer(x: i32) -> i32 {
    return plus(x) + 1
}

fn main() -> i32 {
    return outer(2147483000)
}
KEST
carried_said=0
for one in carried deeper; do
    file="$scratch"/carrying/$one.kest
    "$kest" run "$file" >/dev/null 2>"$scratch"/carrying/$one.carried </dev/null
    KEST_PLAIN=1 "$kest" run "$file" >/dev/null 2>"$scratch"/carrying/$one.called \
        </dev/null
    calls=$("$kest" emit "$file" 2>/dev/null | grep -c "call .*$one\.plus" ||
        true)
    if [ "$calls" -ne 0 ]; then
        complain "run: \`$one.plus\` was called $calls time(s) where it can be \
carried, so a stop inside a carried body was not asked"
    elif ! grep -q "K0671" "$scratch"/carrying/$one.carried; then
        complain "run: a stop inside a carried body said \
\`$(head -1 "$scratch"/carrying/$one.carried)\`"
    elif ! cmp -s "$scratch"/carrying/$one.carried \
            "$scratch"/carrying/$one.called; then
        complain "run: a stop inside a carried body is said otherwise than \
the call it stands for says it"
        diff "$scratch"/carrying/$one.called "$scratch"/carrying/$one.carried |
            sed 's/^/    /' | head -8
    else
        carried_said=$((carried_said + 1))
    fi
done
if ! grep -q "was called here" "$scratch"/carrying/deeper.carried 2>/dev/null ||
   [ "$(grep -c "was called here" "$scratch"/carrying/deeper.carried)" -ne 2 ]; then
    complain "run: a stop two calls deep, one of them carried, did not name \
both calls"
fi
rm -rf "$scratch"/carrying
seen_said="$seen_said, and a stop inside a body carried to its call said as \
the call says it in $carried_said program(s)"

# Arithmetic written straight into the local it was read from is one
# instruction, `add.k.self` for `i = i + 1` and `sub.k.self` for `i -= 1`,
# and a stop in it is said where the arithmetic is, as the two apart say it:
# the fused one said the column of the `i` being written, so the same program
# stopped at two places with `KEST_PLAIN` and without. Each is held to having
# fused, or it would be asking nothing.
mkdir -p "$scratch"/fused
cat > "$scratch"/fused/up.kest <<'KEST'
module up

fn main() -> i32 {
    let i = 2147483600
    while i > 0 {
        i = i + 1
    }
    return i
}
KEST
cat > "$scratch"/fused/down.kest <<'KEST'
module down

fn main() -> i32 {
    let i = -2147483600
    while i < 0 {
        i -= 1
    }
    return i
}
KEST
fused_said=0
for one in up:add down:sub; do
    name=${one%%:*}
    file="$scratch"/fused/$name.kest
    "$kest" run "$file" >/dev/null 2>"$scratch"/fused/$name.fused </dev/null
    KEST_PLAIN=1 "$kest" run "$file" >/dev/null 2>"$scratch"/fused/$name.plain \
        </dev/null
    if ! "$kest" emit "$file" 2>/dev/null | grep -q "${one#*:}\.k\.self"; then
        complain "run: \`$name\` wrote no \`${one#*:}.k.self\`, so a stop in \
arithmetic fused into its store was not asked"
    elif ! grep -q "K0671" "$scratch"/fused/$name.fused; then
        complain "run: a stop in arithmetic fused into its store said \
\`$(head -1 "$scratch"/fused/$name.fused)\`"
    elif ! cmp -s "$scratch"/fused/$name.fused "$scratch"/fused/$name.plain; then
        complain "run: a stop in arithmetic fused into its store is said \
otherwise than the two apart say it"
        diff "$scratch"/fused/$name.plain "$scratch"/fused/$name.fused |
            sed 's/^/    /' | head -8
    else
        fused_said=$((fused_said + 1))
    fi
done
rm -rf "$scratch"/fused
seen_said="$seen_said, a stop in arithmetic fused into its store said where \
the two apart say it in $fused_said program(s)"

# What one function reaches of the host: a door two calls down and in one branch,
# two functions that call each other, a call through a value, which reaches the
# functions of its type and no other, one handed to the host, by itself and inside
# of what it is handed, and over the whole program every door that
# something calls and none that nothing does.
cat >"$scratch"/reaches.kest <<'KEST'
module reaches

struct Io {
}

struct Clock {
}

extern fn Io.write(s: text)
extern fn Io.shut()
extern fn Clock.now() -> i64
extern fn Clock.never() -> i64
extern fn Engine.each(f: fn(i32) -> i32)
extern fn Engine.all(jobs: [Job])

struct Job {
    n: i32
    run: fn(i32) -> i32
}

fn effort(n: i32) {
    if n > 3 {
        Io.write("x")
    }
}

fn puff(n: i32) {
    effort(n)
}

fn even(n: i32) -> bool {
    if n == 0 {
        return true
    }
    return odd(n - 1)
}

fn odd(n: i32) -> bool {
    if n == 0 {
        Io.shut()
        return false
    }
    return even(n - 1)
}

fn tick(n: i32) -> i32 {
    puff(n)
    return n
}

fn other(n: i32) -> i32 {
    return n
}

fn wide(a: i64) -> i64 {
    return a + Clock.now()
}

fn through(step: fn(i32) -> i32) -> i32 {
    return step(1)
}

fn quiet() -> i32 {
    return 2
}

fn hands() {
    Engine.each(tick)
}

fn hands_inside(jobs: [Job]) {
    Engine.all(jobs)
}

fn main() -> i32 {
    let far: fn(i64) -> i64 = wide
    if far(1) > 0 && even(4) {
        return through(tick) + through(other)
    }
    return 0
}
KEST
reaches() {
    "$kest" check --json --reaches "$1" "$scratch"/reaches.kest 2>/dev/null |
        python3 -c '
import json, sys
said = json.load(sys.stdin)["reaches"]
print("; ".join("%s:%d %s" % (h["name"], h["line"], ">".join(
    t.split("#")[0].split(".")[-1] for t in h["through"]))
    for h in said["hosts"]), "|", said["why"], said["where"])'
}
reached=0
while IFS='=' read -r name wanted; do
    said=$(reaches "$name")
    if [ "$said" != "$wanted" ]; then
        complain "check --reaches $name: said \`$said\` and not \`$wanted\`"
    fi
    reached=$((reached + 1))
done <<'WANTED'
puff=Io.write:23 puff>effort | worked out None
even=Io.shut:40 even>odd | worked out None
quiet= | worked out None
through=Io.write:23 through>tick>puff>effort | calls through a value reaches.through#fn(i32) -> i32
hands=Engine.each:68 hands | calls through a value reaches.hands
hands_inside=Engine.all:72 hands_inside | calls through a value reaches.hands_inside#[reaches.Job]
main=Io.write:23 main>through>tick>puff>effort; Io.shut:40 main>even>odd; Clock.now:56 main>wide | calls through a value reaches.main
WANTED
seen_said="$seen_said, what the host is asked for by $reached function(s)"

rm -f "$scratch"/cmd-err
if [ $failed -eq 0 ]; then
    echo "every command does something on $# file(s), and $seen_said$no_deep"
else
    printf '%s\n' "$seen_said" | grep -v "seen, and" | sed '/^$/d'
fi
exit $failed
