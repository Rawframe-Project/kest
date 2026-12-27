<h1 align="center">Kest</h1>

<p align="center"><b>The language for the rules of your game.</b><br>
Change a rule while the game runs. Typed, small, and the same on every machine.<br>
One C11 library to embed. No dependencies. MIT.</p>

<p align="center">
<a href="https://github.com/Rawframe-Project/kest/actions/workflows/ci.yml"><img src="https://github.com/Rawframe-Project/kest/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://github.com/Rawframe-Project/kest/releases"><img src="https://img.shields.io/github/v/release/Rawframe-Project/kest?color=ff7a1a" alt="Release"></a>
<a href="LICENSE"><img src="https://img.shields.io/github/license/Rawframe-Project/kest?color=565d65" alt="License: MIT"></a>
<a href="https://scorecard.dev/viewer/?uri=github.com/Rawframe-Project/kest"><img src="https://api.scorecard.dev/projects/github.com/Rawframe-Project/kest/badge" alt="OpenSSF Scorecard"></a>
</p>

<p align="center"><img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/reload.webp" width="100%" alt="Kest code on the left, a truck driving through a night yard among 30 drones on the right. A distance in the code changes from 5 to 50, and all the drones turn orange and gather over the truck. The word Follow becomes Circle, and they form a ring around it. Circle becomes Flee, and they scatter. The truck never stops."></p>

<p align="center"><a href="https://rawframe-project.github.io/kest/">Try it in the browser</a> · <a href="docs/user/getting-started.md">Get started</a> · <a href="docs/README.md">Documentation</a></p>

One word changes in the code, and 30 drones change their minds. The game does not restart: the new rules take over the running world, with every drone at the same place and speed as before.

Kest writes the part of a game that changes every day: the rules, the AI, the quests, the simulation. Your engine stays in C or C++, and draws. Here Kest moves the truck and the drones, and Blender renders them.

## See it move

<table>
<tr>
<td width="50%"><img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/tetromino.webp" width="100%" alt="A game of falling blocks plays itself. When a row fills up and disappears, the function that found it lights up in the code beside the board."><br><b>A whole game.</b> <a href="examples/tetromino.kest">The rules</a> are one file, brought over from a game in Lua. The player is Kest too.</td>
<td width="50%"><img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/mistake.webp" width="100%" alt="A ship shoots at a swarm. In the code beside it, fire is misspelled as fier. An error asks: did you mean fire? The game plays on. The word is corrected, and the ship fires five shots at once."><br><b>A mistake does not stop it.</b> The error says what to fix, and the old rules keep running until you do.</td>
</tr>
<tr>
<td width="50%"><img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/reference.webp" width="100%" alt="Two missiles follow a ship that is then shot down, and a friendly transport takes its slot. The missile that kept an index turns and hits the transport. The missile that kept a reference is told none and flies straight on."><br><b>No wrong target.</b> A reference to something that is gone says so. It never points at whatever took its place.</td>
<td width="50%"><img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/mod.webp" width="100%" alt="A mod with an endless loop is loaded into a running game. It is stopped after 50,000 steps on every frame, and the game plays on with nearly all of its frame time left."><br><b>A mod cannot freeze it.</b> You give a script a number of steps and a size of memory. An endless loop just runs out.</td>
</tr>
</table>

## Promises the compiler proves

<img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/show.webp" width="100%" alt="798 drones with lamps rise from a yard at night and spell KEST in the sky, then form a turning ball with an orange belt, then three strands that wind around each other. Below them: no.alloc, 798 drones, 0.3 milliseconds a tick, 0 bytes from the heap.">

Write `no.alloc` on a function, and nothing it reaches may take memory, so no garbage collector can stop your frame. This is not a wish: a program that breaks it does not compile. Put a small array into the step of this show, and Kest answers:

```text
error[K0401]: this allocates, and `show.step` promises `no.alloc`
  --> show.kest:98:21
   |
98 |         let trail = [one.at, goal]
   |                     ^^^^^^^^^^^^^^ a run that can grow is one on the heap
```

The times shown in the clips on this page are those of the interpreter of Kest 0.24.0 on a Ryzen 9 9950X under Windows. Here it is the middle one of 660 ticks.

There are three such [promises](docs/user/promises.md): `no.alloc`, `no.host` (it never calls into your engine), and `deterministic`, which is next.

## The same on every machine

<img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/same-bits.webp" width="100%" alt="The same game of 200 bouncing balls in Kest and in Lua 5.4. White dots are the run on Windows, orange dots the run on Linux. In Kest only white is seen: all 200 balls lie on top of each other to the end. In Lua orange dots appear after two seconds, and soon no ball is in the same place.">

One small game, written line for line in both languages, and run on Windows and on Linux. In Lua the two systems' own `sin`, `cos` and `atan2` differ in a last digit now and then. A few bounces later it is another game.

Kest brings its own mathematics, so both runs end with the same bits. That is what lockstep multiplayer, rollback and replays stand on. CI holds every example to it on Linux, macOS and Windows.

## What it looks like

```kest
module quest

import std.io

enum Task {
    Idle
    Fetch(i32)
    Wait(i32)
}

struct Actor {
    name: text
    hp: i32
    task: Task
}

fn next(one: Actor) -> Task no.alloc deterministic {
    return match one.task {
        Idle -> if one.hp < 50 -> Task.Wait(3) else -> Task.Fetch(1)
        Fetch(item) -> Task.Wait(item + 1)
        Wait(left) -> if left <= 1 -> Task.Idle else -> Task.Wait(left - 1)
    }
}

fn main() -> i32 {
    let world: store<Actor> = store(16)
    let hero = add(world, Actor("Ada", 80, Task.Idle))
    for turn in 0..5 {
        if let one = get(world, hero) {
            one.task = next(one)
            let _ = set(world, hero, one)
            io.print("turn {turn}: {one.name} is {one.task}")
        }
    }
    return 0
}
```

```text
turn 0: Ada is Task.Fetch(1)
turn 1: Ada is Task.Wait(2)
turn 2: Ada is Task.Wait(1)
turn 3: Ada is Task.Idle
turn 4: Ada is Task.Fetch(1)
```

And from your engine, with one header and one static library:

```c
#include <kest.h>

KestBuild *build = kest_build("rules.kest", KEST_BUILD_OPTIONS(.errors = stderr));
KestRuntime *vm = build ? kest_start(build, NULL, NULL) : NULL;
int32_t damage;
KestValue frame[4] = {{.integer = 80}, {.integer = 25}, {.integer = 5}};
if (kest_entry(vm, "damage", &damage) && kest_call(vm, damage, frame, 4)) {
    // frame[0] holds the answer
}
```

[Embedding](docs/user/embedding.md) goes through it, and [Host memory](docs/user/host-memory.md#saving-and-reloading) shows how a running game takes new rules.

## Quick start

The [playground](https://rawframe-project.github.io/kest/) needs no install. Each [release](https://github.com/Rawframe-Project/kest/releases) has a ready archive for Linux, macOS and Windows: unpack it and put its `bin` on your path. Or build it, with a C compiler, CMake and Ninja:

```sh
git clone https://github.com/Rawframe-Project/kest.git
cd kest
cmake --preset dev && cmake --build --preset dev
out/dev/kest run examples/math.kest
out/dev/kest new game && cd game && ../out/dev/kest run
```

On Windows, with Visual Studio, use the `windows-msvc` preset and `out\windows-msvc\kest.exe`.

**Platforms:** Linux on x86-64 and arm64, macOS on arm64, Windows on x86-64, and WebAssembly.

## Speed

<img src="https://raw.githubusercontent.com/Rawframe-Project/kest/main/docs/media/benchmark.svg" width="100%" alt="Kest against Luau 0.747, our five tests, interpreted: words 5.89 to 13.4 ms, kernel 20.5 to 34.2 ms, control 29.8 to 49.3 ms, graph 4.65 to 6.02 ms, rules 146 to 155 ms. Kest against Luau 0.747, luau&#x27;s own tests, interpreted: mandel 5.75 to 24.5 ms, pcmmix 3.88 to 4.59 ms, trig 9.79 to 11 ms, n-body 15.1 to 15.6 ms, life 35.7 to 36.2 ms, matrixmult 10.4 to 9.55 ms, spectral-norm 6.97 to 5.73 ms, qsort 53.3 to 41.4 ms, fannkuch-redux 7.96 to 5.81 ms, binary-trees 20.2 to 12.4 ms.">

Each heading is one match. The bar runs to the side of the winner, orange for Kest and grey for the rival, and the two times stand on the right. The bars are on a logarithmic scale: read the factors, not the lengths.

- **Ahead:** all five of our own programs, and four of the ten that Luau is tested with. `mandel` wins partly by the language: a complex number is a plain value in Kest, where Luau's program makes a table for each.
- **Behind:** programs that make many small arrays, sorting, and walks over plain arrays of numbers.

The figures are of Kest 0.12.0, from one sitting while the PC was busy with other work, so take a small factor as even. `life` is even. For a release, Kest can also write your program as C and have it compiled: our five then take 2.4 to 25 ms. [Performance](docs/internals/performance.md) has every engine measured, and what Kest does not win.

## Kest or Luau?

[Luau](https://luau.org) is the typed Lua that Roblox made, and many games run on it.

| Choose Kest if you need | Choose Luau if you need |
|---|---|
| Types that are always checked, down to `i32` and `f32` | Types you add where you like, in a language that reads as Lua |
| The same results on every platform | A language that millions of scripts have tried |
| Proof that a frame takes no memory | Closures, coroutines and metatables |
| New rules in a running world, built in | A language that has settled |

## What is inside

- **Data**: structs, enums with values and `match`, optionals instead of null, vectors with operators, arrays, and stores for things that come and go.
- **Code that waits**: `wait` ends a function for this frame and goes on from there in the next, and a save keeps the place.
- **Text**: UTF-8, with values written straight into it: `"{name} has {gold}"`.
- **A standard library** written in Kest: mathematics, random numbers, sorting, tables, text, bytes for saves.
- **Tools** in the one program: run, test, format, debug, make documentation, and a language server for your editor.
- **Errors** with a code, the place and often the fix, as text or as `--json` for editors and agents.
- **Two engines** for one language: a bytecode machine while you work, and C code for a release.
- **Limits** on steps, memory, stack and call depth, and only the doors to your engine that you open.

## Learn more

[Language basics](docs/user/language-basics.md) · [Coming from Lua or Rust](docs/user/coming-from-lua-or-rust.md) · [Embedding](docs/user/embedding.md) · [Running untrusted code](docs/user/untrusted-code.md) · [Standard library](docs/user/standard-library.md) · [Examples](docs/user/examples.md) · [How it works](docs/internals/overview.md) · [Developing it](docs/operations/development.md) · [Changelog](CHANGELOG.md) · for a model: [llms.txt](https://rawframe-project.github.io/kest/llms.txt)

## Before 1.0

Kest is young. A release can still change the language, and the [changelog](CHANGELOG.md) says what to do about it. The sandbox for scripts from strangers is being hardened: [Running untrusted code](docs/user/untrusted-code.md) says how far each promise is kept today, and how to report a hole.

## Contributing

Issues are welcome. Pull requests are taken for issues a maintainer has approved; [CONTRIBUTING.md](https://github.com/Rawframe-Project/.github/blob/main/CONTRIBUTING.md) says how. The project is developed with AI coding agents, directed and reviewed by its maintainers, and outside contributions follow the [AI policy](https://github.com/Rawframe-Project/.github/blob/main/AI_POLICY.md).

## License

MIT, see [LICENSE](LICENSE). Parts of the mathematics follow Sun's fdlibm and musl, whose notices are in [LICENSES/](LICENSES). `bench/luau` is Luau's benchmarks written again in Kest, under [their licenses](bench/luau/LICENSES), and `bench/hosts/tetromino.lua` is a copy of a third party's game under its author's MIT license, which the file carries.
