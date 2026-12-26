# The tests

They play the real game without a window: they swing, dash and fight, and check what came of it. They never touch your
tuning or your saves.

## Running them

```
bash tests/run_smoke.sh                      everything
bash tests/run_smoke.sh --only=sword,kit     only these sections
bash tests/run_smoke.sh --list               every section, how long it takes and what it checks
```

The top of `run_smoke.sh` has the other options. It ends with `ALL OK` or `FAILED`; each check is a line:

```
PASS  crawl: out from under it you stand up again
FAIL  held jump is full height  1.2                          <- what must be true, then the numbers behind it
      in the section jump (res://tests/smoke/movement.gd): Holding jump goes higher than a tap...
```

- **An error fails the section it happens in**, also when every check passed: a script error stops the function, and the
  checks after it never run. Known harmless ones are in `HARMLESS` (`helpers/error_catcher.gd`), by their exact text.
- After a failed run, everything the processes said is kept; the last lines say where.
- `SLOW` isn't a failure: the PC was busy, or a section grew (`--times`).

`bash tests/run_perf.sh` measures how fast the game runs, in a window. `bash tests/run_net.sh` plays online with itself.
`bash tests/same_fight.sh` fights a crowd with the scripts as they are now and as they were at the last commit, and says whether the enemies did
exactly the same (after making their code cheaper: they must); with `time` or `costs`, what they cost.
`bash tests/perf/apart.sh` plays a place like mad (every button, weapon, restart and window size), hidden, and says what drawing on a core of its own breaks; for a new enemy or effect.
`bash tests/run_smoke.sh --new-shots` runs everything with the Lab's New Enemy Shots on; `smoke/shots.gd` compares them with the old ones, `perf/shot_glide.gd` every drawn frame, and `perf/shot_storm.gd`
measures both (how to run them is at their top). `perf/dead_bodies.gd` measures the dead bodies that stay; `perf/boom_storm.gd` measures many explosions and hits at once, and what each part of one takes.

## What is where

| | |
|---|---|
| `smoke/` | the **suites**: a file about one part of the game, with its **sections** at the top |
| `helpers/` | what every suite builds on (`suite.gd`; `fight_suite.gd`, `look_suite.gd` and `move_suite.gd` add to it), and the runner's parts |
| `smoke_test.gd` | the runner: starts the game, puts everything back between sections, keeps the score |
| `section_times.txt` | how long each section takes, and the order they run in |
| `golden/` | recordings of every move and cut, step by step |
| `levels/`, `data/` | small levels and files only the tests use |
| `editor_check.tscn` | the levels side by side: a full run opens it in the editor and looks for errors |
| `closing.gd` | closes the game at two bad moments (a file still being read, work still queued): a full run checks that it ends |
| `perf/`, `net/` | what `run_perf.sh`, `same_fight.sh` and `run_net.sh` run |

## Adding a check

Find the section (`--list`), then in its function:

```gdscript
_put(player, at)                       # stand him there
await _frames(10)                      # let the game run
_check("jump: you leave the floor", not player.is_on_floor(), player.global_position.y)
```

- **Prove it happened.** "Nothing hurt you" also passes when nobody attacked: check that somebody did.
- Say what must be true for the player, and give the numbers. With many parts, use `_check_all`: it names the wrong one.
- Wait for a thing (`_until`) or for frames, never for real time.
- Going through a folder: `_files_in(folder, ending, at_least)` fails when the files have moved away.
- An error made on purpose is named first, by a piece of its text: `_expect_errors(["its scene is missing"])`, and `_expect_no_errors()` after it.
- Then break the game on purpose once and see your check fail.

## Adding a section

A row in the suite's `sections()`, on a line of its own:

```gdscript
section("crawl", "Stuck low under something you can still move", func() -> void: await _crawl_checks(_p())),
```

A section starts with the game put back (`helpers/between_sections.gd`) and passes by itself, or after any other. After
the row: `.on_main()` if it is about playing (it runs on MAIN, the numbers every build starts from), `.after("run")` if it
needs what that one leaves, `.alone()` if it measures time.
An enemy or another scene you bring in the middle of a check: `BackgroundReader.here(path)`, not `load(path)` (`_spawn_fighter` does). The game may be reading an arcade game in the background, and the two together can freeze Godot.

## Adding a suite

A new file in `smoke/` that begins with `extends "res://tests/helpers/suite.gd"` and has a `sections()`. The runner finds it.
A mistake in it fails only its own sections.

## When you change a move on purpose

`movetrace` or `swordtrace` fails. If the change is what you want: `bash tests/run_smoke.sh --only=movetrace --record-traces`.
