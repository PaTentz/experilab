# EXPERILAB

A fast first-person action game, dark and gory, made in **Godot 4.8**. You run, dash, slide, run on walls and hook
yourself through big places and cut up what lives there. It is still a lab: things get tried here to find the game.

(`CLAUDE.md` is the working agreement with the AI assistant. Everything a person needs is here and in [docs/](docs/README.md).)

## Start

1. Open the folder in **Godot 4.8** (stable). The first time, let it import everything: a few minutes.
2. Press **F5**. The main menu opens; PLAY puts you in VERTIGO, the main place. (Without the editor: `run.bat`.)
3. Press **F1** in the game: that is **the Lab**, a menu with every number of the game, live.

| Keys | |
|---|---|
| WASD, mouse, Space | run, look, jump (again in the air: double jump) |
| V or Shift | dash |
| Ctrl or C | slide on the ground, slam in the air |
| Left / right mouse | use the weapon / guard, aim or its second use |
| 1 to 9, wheel, B | pick a weapon |
| Q / F | hook / punch and parry |
| E, R, X | use (doors, people, machines), reload, heal |
| G, T, Z | throw, the next thing to throw, the next item |
| Esc, Backspace, F1, \` | pause, restart the fight, the Lab, the console |

## The one thing to know first: the Lab wins

A number you see in the Inspector is the number the game *starts* from. What was changed and saved in the Lab (F1) is
put over it when the game runs, from `lab/active.json` on your PC (a fresh copy of the project starts from
`lab/presets/MAIN.json`). So if you change a number in a scene or a script and nothing happens in the game, look for it
in the Lab: its search box finds every setting by name.

- Trying something out: change it in the Lab, live.
- Every `@export` in a script shows up in the Lab by itself, with its `##` line as the explanation.
- To play with only the numbers in the files: start the game with `-- --lab-defaults`.

## Where things are

The three big folders use the same words, so an enemy is under `enemies` in all three.

| Folder | What is in it |
|---|---|
| `scenes/` | What you open and look at: the player, enemies, levels, parts to drag into a level, menus |
| `resources/` | The numbers and choices, one file per thing, edited in the Inspector: a weapon, an attack, a condition, a sky |
| `scripts/` | The code. Each file starts with what it is for |
| `assets/` | Raw looks: meshes, textures, materials, shaders, fonts, music |
| `dialogue/` | What the people in the game say |
| `lab/` | What was tuned in the Lab, and recordings of fights |
| `docs/` | The guides, one subject each: [start here](docs/README.md) |
| `tests/` | The checks: `bash tests/run_smoke.sh` |
| `tools/` | Scripts that make models and pictures: [what each makes](tools/README.md) |
| `prototypes/` | The games in the arcade machines. Copies: [don't change them here](prototypes/README.md) |
| `addons/` | Add-ons from others (and `build_stamp`, ours) |
| `legacy/` | Old enemies and bosses, switched off. Only to look something up |

Inside them:

| Word | Holds |
|---|---|
| `player`, `abilities` | You: the body and camera; and each move (dash, slide, wall run, slam, hook, punch...) |
| `weapons` | `gun`, `sword`, `swung` (hammer, whip, chainsaw), `models` |
| `enemies` | `fighter` (what every enemy is), `moves` (attacks), `movers` (how it gets around), `reactions`, `bodies`, `bosses`, `arena`, `special` |
| `projectiles` | What flies: shots and patterns of shots |
| `combat`, `conditions`, `rip`, `style` | What a hit does; burning, frozen...; tearing health out; the style rank |
| `levels`, `level_kit` | Levels; and in `scenes/level_kit` everything you can drag into one |
| `game` | Starting, retrying, winning; the list of places; saving |
| `ui`, `settings`, `lab` | Menus and HUD; the pause menu's settings; the Lab |
| `fx`, `skies`, `audio` | Effects, skies, sounds |
| `npc`, `arcade`, `net` | People, the arcade machines, playing with friends |
| `autoload` | The parts that are always there, whatever is loaded (below) |

## I want to...

| ...do this | Open this |
|---|---|
| change how fast you run, dash, jump | the Lab (F1) > Movement |
| change what a weapon does | `resources/weapons/NAME_def.tres` (what it is) and `NAME_stats.tres` (its numbers): [weapons](docs/weapons.md) |
| change an enemy's attack | `resources/enemies/NAME/`: one file per attack, `NAME.tres` is the enemy itself: [enemies](docs/boss_kit.md) |
| make a new enemy | [enemies](docs/boss_kit.md) |
| make a new weapon | [weapons, "A new gun"](docs/weapons.md) |
| build or change a level | `scenes/levels/`; drag parts in from `scenes/level_kit/`: [pieces](docs/level_pieces.md), [parts](docs/level_parts.md) |
| put enemies in a level | [level parts](docs/level_parts.md) |
| add a condition, a liquid, a hazard, a pause setting | [conditions](docs/conditions.md), [liquids](docs/liquids.md), [hazards](docs/hazards.md), [settings](docs/settings.md) |
| change how a place looks | its sky in `resources/skies/`, its materials in `assets/materials/` |
| change a model | [tools](tools/README.md) |
| change the HUD | `scenes/ui/hud.tscn`, `resources/ui/` |

## What happens when the game starts

1. The **autoloads** come first, in this order (Project > Project Settings > Globals). They stay all the time, and any
   script can use them by name.

   | Name | What it does |
   |---|---|
   | `Fx` | effects, hit freezes, screen shake |
   | `Lab` | the tuning menu; puts the saved numbers over the game's |
   | `Telemetry` | records your fights into `lab/runs/` |
   | `Sfx`, `Music` | sounds, music |
   | `Skies`, `Look` | the sky and light of the place you are in; outlines and shading |
   | `Settings`, `Pause`, `Pad`, `Codex` | the pause menu, its settings, the controller, the in-game book |
   | `Transition` | goes from one scene to the next behind a black screen |
   | `Wallet`, `Talk` | your coins; talking to people |
   | `Net` | playing with friends |
   | `LimboConsole`, `DialogueManager`, `_mcp_game_helper` | from add-ons: the console (\`), dialogue, the AI assistant's bridge into the editor |

2. The **main menu** (`scenes/ui/main_menu.tscn`) opens.
3. PLAY loads **`scenes/main.tscn`**: the player, the HUD and the **Run** (`scripts/game/run.gd`). Run puts the place you
   chose in it: a level (`scenes/levels/`) or a fight (`scenes/enemies/arenas/`). The list of places is
   `scripts/game/modes.gd`; each is a file in `resources/modes/`.

## Testing

```
bash tests/run_smoke.sh                      everything, about 3 minutes
bash tests/run_smoke.sh --only=sword,kit     only these sections (their names: tests/smoke_test.gd)
bash tests/run_perf.sh                       how fast it runs, in a window
```

The tests play the real game without a window: they swing, dash and fight, and check what came of it. They never touch
your saved tuning. Which Godot they use: the `GODOT` variable if you set one (`tools/godot_path.sh`).

## Making a build

Project > Export > EXPERILAB. The settings are in `export_presets.cfg`; a build starts from the tuning in
`lab/presets/MAIN.json` and knows which commit it was made from.

## Words you will meet

| Word | Means |
|---|---|
| Lab | the tuning menu (F1) |
| MAIN | the tuning the game is meant to have (`lab/presets/MAIN.json`) |
| fighter | any enemy or boss (`Fighter`) |
| move | one attack of an enemy, or one ability of yours |
| shot, volley | one thing that flies; a pattern of them |
| mode | one way to play: a level, a fight, the practice box (`ModeInfo`) |
| rip | tearing health out of an enemy with a close, violent move |
| condition | burning, wet, frozen... on you or an enemy |
| whole | level pieces melted into one smooth surface |
| hasp, winch, knock, hide, choir... | names of enemies; the Codex in the pause menu shows them all |
