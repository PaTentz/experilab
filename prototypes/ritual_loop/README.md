# RITUAL LOOP

The complete game (rebuilt 2026-12-19; the first prototype is in git under the tag `ritual-loop-v1`).
Full design: `docs/design/games/ritual_loop.md`.

**Start it:** `Godot --path . res://prototypes/ritual_loop/ritual_loop.tscn`, or from the games menu.

## Where things are
| Folder | What |
|---|---|
| `data/` | Every rune, creature, charm, ring, omen, depth, event and price: one line each. Change a number here and the whole game follows, texts included. |
| `rules/fight.gd` | One fight. Pure rules, no drawing. `step()` returns what happened as a list; `ahead(n)` is the honest preview. |
| `rules/run.gd` | One night: map, rewards, stops, events, score, saving. Four separate streams of chance. |
| `main.gd` | The window, the 640x360 picture, the arcade screen, mouse and keys, saving, unlocks, cheats. |
| `view/` | `screen.gd` (what every screen is made of), `table.gd` (the ring and the bar), `pic.gd` (pictures, letters, signs), `fx.gd` (blood, numbers, burning words), `fire.gd`, `sound.gd`, `teacher.gd`, `arcade.gdshader` (the curved arcade screen: always on, no switch; owner, 2026-12-19). |
| `screens/` | One file per screen. |
| `art/`, `sound/` | Finished pictures and sounds. Made by `tools/`, never by hand. |
| `tools/` | The sculpting and photographing scripts, the composer, the effects. |
| `tests/` | See below. |

## How the pictures are made
The way they were made in the nineties: sculpt, photograph, reduce to 256 colours. No AI, no drawing.
1. `tools/clay/<name>.gdshader` is a clay model (solid shapes melted together). `tools/clay/<name>.json` says its size and poses.
2. `tools/shoot.gd` (windowed) photographs every pose, 4x too big. `tools/shoot_small.gd` does the runes, charms and big words.
3. `tools/develop.py <photos> [names]` shrinks them, reduces them to the one 256-colour palette with a speckle pattern, adds the dark outline, packs the sheets into `art/`.

## How the sounds are made
`tools/music.py` writes the tunes as MIDI and plays them with FluidSynth and the free GeneralUser bank. Every rune family is an instrument and every rune a note in D minor, so your ring plays along with the music. There are two soundtracks (SETTINGS > SOUNDTRACK): FAST, and SLOW (how the game starts), the very same songs at 62-75% of the speed (`m_*_slow.ogg`; a tune without one, like the map's, is shared).
`tools/effects.py` makes the effects from the owner's sound packs, at 11 kHz and 8 bits. **Those files (`sound/s_*.ogg`, except the rites) stay out of git**: the packs may be used in a game but not handed on. On a fresh checkout, run it again on the owner's PC; without it the game runs, only quieter.

## Checks (run after any change)
| Command (after `Godot --headless --path . -s`) | What it does |
|---|---|
| **`uv run --quiet python -I prototypes/ritual_loop/tests/all.py`** | **All the headless tests below at once (about 3 minutes). Any script error fails its test, whatever the test says. Start here.** |
| `res://prototypes/ritual_loop/tests/parse.gd` | Every script loads |
| `.../tests/everything_test.gd -- mode=fights part=0 parts=8` (or `mode=rest`) | Every creature on every ring; every answer, charm, rune, unlock, page, ending and cheat |
| `.../tests/run_tests.gd` | The rules: every rune, rite, charm, ring, creature move; 3,000 random fights; the preview is always right |
| `.../tests/text_test.gd` | Every text fits its place, and the numbers it promises are true |
| `.../tests/play_test.gd -- mode=play nights=2 ring=0` | Whole nights through the real screens with real clicks |
| `.../tests/play_test.gd -- mode=quit nights=2` | The same, but the game is closed and opened again all the time |
| `.../tests/play_test.gd -- mode=random nights=4` | A monkey clicking everywhere |
| `.../tests/extra_test.gd -- mode=keys` (or `reach`, `rites`, `sound`; `window out=C:/folder` windowed) | A night with only the keyboard; every button reachable; every rite gets its show; every sound exists; all window sizes and full screen |
| `.../tests/look_shots.gd -- out=C:/folder` (windowed) | A few moments, and whether the pointer sits where it should |
| `.../tests/guest_test.gd` | The game on an arcade machine's screen |
| `uv run --quiet python -I prototypes/ritual_loop/tests/balance.py 12 how=careful runs=160` | Bots play nights: win rate, where they die, what they build |
| `.../tests/shots.gd -- out=C:/folder` (windowed, `--resolution 1280x720`) | A photo of every screen. Look at them all. |

## On an arcade machine (EXPERILAB)
The game can run on another game's screen. The host sets `wallet` before adding the scene (any object; `read_only = true` means nobody is playing) and connects `closed`. Then the game never touches the window, QUIT becomes WALK AWAY, idle it plays by itself and saves nothing, and it costs nothing while switched off. It takes no money.
1. `uv run --quiet python -I prototypes/ritual_loop/tools/to_experilab.py` copies it into `../hostless/prototypes/ritual_loop` (or into any project folder you name). Nothing else there is touched.
2. Open EXPERILAB once, so Godot reads the new files.
3. Place a copy of `scenes/parts/arcade_cabinet.tscn` and set `game_path = res://prototypes/ritual_loop/ritual_loop.tscn` and `title = ritual loop`.

Tried 2026-12-19 in a throwaway copy of EXPERILAB (Godot 4.8) on its real cabinet. `tests/guest_test.gd` checks the same rules here with a pretend one.
**Names:** EXPERILAB has its own `Fx` and `Run`. A constant here with a name EXPERILAB uses for an autoload or class can stop a script from loading there: that's why ours are `Gore` and `NightRun`.

## Cheats
Typed during play: `ritbone` (nothing hurts), `ritblood` (full jar), `ritskip` (the fight is over), `ritrune` (carved runes to take), `bighead`. All but the last mark the night as cheated.
