# EXPERILAB

A fast first-person action game, dark and gory, made in **Godot 4.8**. You run, dash, slide, run on walls and hook
yourself through big places and cut up what lives there. It is still a lab: things get tried here to find the game.

(`CLAUDE.md` is the working agreement with the AI assistant. Everything a person needs is here and in [docs/](docs/README.md).)

## Start

1. Open the folder in **Godot 4.8** (stable). The first time, let it import everything: a few minutes.
2. Press **F5**. The main menu opens; PLAY puts you in VERTIGO, the main place. Its doors lead to the bosses. (Without the editor:
   `run.bat`.)
3. Press **F1** in the game: that is **the Lab**, a menu with every number of the game, live. Its PLAY list takes you to any place or fight.
4. **F6** on a level, an arena or an enemy you have open in the editor starts the game right there, with you in it.

| Keys | |
|---|---|
| WASD, mouse, Space | run, look, jump (again in the air: double jump) |
| V or Shift | dash |
| Ctrl or C | slide on the ground, slam in the air |
| Left / right mouse | use the weapon / guard, aim or its second use |
| 1 to 9, mouse wheel, B | pick a weapon (B: the weapon wheel). For now only the sword (1) and the pistol (2) are switched on: [weapons](docs/weapons.md#the-weapons-there-are) |
| Q / F | hook / punch and parry |
| E, R, X | use (doors, people, machines), reload, heal |
| G, T, Z | throw, the next thing to throw, the next item |
| Esc, Backspace, F1, \` | pause, restart the fight, the Lab, the console (type `help` in it) |

## The one thing to know first: the Lab wins

A number you see in the Inspector is the number the game *starts* from. What was changed and saved in the Lab (F1) is
put over it when the game runs, from `lab/active.json` on your PC (a fresh copy of the project starts from
`lab/presets/MAIN.json`). So if you change a number in a scene or a script and nothing happens in the game, look for it
in the Lab: its search box finds every setting by name.

- Trying something out: change it in the Lab, live.
- Hold the mouse on a setting's name in the Lab: it says which file and line the number comes from, and what lies over it.
- Every `@export` in a script that is in the Lab shows up there by itself, with its `##` line as the explanation.
- To play with only the numbers in the files: start the game with `-- --lab-defaults`.

More: [docs/lab.md](docs/lab.md).

## Where things are

The three big folders use the same words, so an enemy is under `enemies` in all three.

| Folder | What is in it |
|---|---|
| `scenes/` | What you open and look at: the player, enemies, levels, parts to drag into a level, menus |
| `resources/` | The numbers and choices, one file per thing, edited in the Inspector: a weapon, an attack, a condition, a sky |
| `scripts/` | The code, a README in each folder: [start here](scripts/README.md). Each file starts with what it is for |
| `assets/` | Raw looks: meshes, textures, materials, shaders, fonts, music |
| `dialogue/` | What the people in the game say |
| `lab/` | What was tuned in the Lab, and recordings of fights |
| `docs/` | The guides, one subject each: [start here](docs/README.md) |
| `tests/` | The checks (below) |
| `tools/` | Scripts that make models and pictures, and check the guides: [what each does](tools/README.md) |
| `prototypes/` | The games in the arcade machines. Copies: [don't change them here](prototypes/README.md) |
| `addons/` | Add-ons from others (and `build_stamp`, ours) |
| `legacy/` | Old enemies and bosses, switched off. Only to look something up |

Inside `scenes/`, `resources/` and `scripts/`:

| Word | Holds |
|---|---|
| `player`, `abilities` | You: the body and camera; and each move (dash, slide, wall run, slam, hook, punch...) |
| `weapons` | Guns, the sword, swung weapons, and their models |
| `enemies` | Every enemy and boss: what they are, their attacks, bodies and arenas |
| `projectiles` | What flies: shots and patterns of shots |
| `combat`, `conditions`, `rip`, `style` | What a hit does; burning, frozen...; tearing health out; the style rank |
| `levels`, `level_kit` | Levels; and in `scenes/level_kit` everything you can drag into one |
| `game`, `modes` | Starting, retrying, winning, saving; the list of places and fights |
| `ui`, `settings`, `lab` | Menus and HUD; the pause menu's settings; the Lab |
| `fx`, `skies`, `audio`, `sounds` | Effects, skies, sounds |
| `npc`, `arcade`, `net` | People, the arcade machines, playing online (parked) |
| `autoload` | The parts that are always there, whatever is loaded (below) |

## I want to...

| ...do this | Open this |
|---|---|
| change how fast you run, dash, jump | the Lab (F1) > Movement. How it works: [player](docs/player.md) |
| change what a weapon does | `resources/weapons/NAME/`: `NAME_weapon.tres` is what it is, `NAME_stats.tres` its numbers: [weapons](docs/weapons.md) |
| change an enemy, or one of its attacks | `resources/enemies/NAME/`: `NAME.tres` is the enemy, the other files its attacks. How an attack moves: the `Moves` node in `scenes/enemies/NAME.tscn` |
| **make a new enemy** | [enemies, "Make a new enemy"](docs/boss_kit.md#make-a-new-enemy): one command makes a small one that works |
| give an enemy a new attack | [enemies, step 6](docs/boss_kit.md#make-a-new-enemy), [moves](docs/boss_kit.md#moves), [what it fires](docs/projectiles.md) |
| make a boss | the same as an enemy, plus [phases](docs/boss_kit.md#phases), [an arena](docs/boss_kit.md#arenas), and what [the two bosses](docs/bosses.md) have |
| **make a new weapon** | [weapons, "A new gun"](docs/weapons.md#a-new-gun) |
| give yourself a new move | [player, "Adding something"](docs/player.md#adding-something) |
| **build a level** | [build a level](docs/build_a_level.md), step by step from `scenes/levels/_template/` |
| change a level | `scenes/levels/`; drag parts in from `scenes/level_kit/`: [pieces](docs/level_pieces.md), [parts](docs/level_parts.md) |
| put enemies in a level | drag the enemy's scene in, or use a group: [level parts](docs/level_parts.md#in-enemies) |
| **add a place or a fight to the list** | a file in `resources/modes/`, added to `resources/modes/mode_list.tres`: [build a level](docs/build_a_level.md), step 5 |
| **add a setting to the Lab** | an `@export` with a `##` line: [the Lab, "How to"](docs/lab.md#how-to). To the pause menu: [settings](docs/settings.md) |
| **add a sound** | a `BankSound` file in `resources/sounds/`, added to `resources/sounds/bank.tres`; then `Sfx.play("its_id")`. One enemy's own: a `SoundDef` on that enemy or attack |
| add a condition, a liquid, a hazard | [conditions](docs/conditions.md), [liquids](docs/liquids.md), [hazards](docs/hazards.md) |
| change an effect | `resources/fx/`. See them all: `scenes/fx/fx_preview.tscn`, F6 |
| change how a place looks | its sky in `resources/skies/`, its materials in `assets/materials/` |
| change a model | [tools](tools/README.md) |
| change what a person says | `dialogue/` |
| change the HUD or a menu | `scenes/ui/`, `resources/ui/` |

## What happens when the game starts

1. The **autoloads** come first (Project > Project Settings > Globals). They stay all the time, and any script can use them by name. In which
   order, and why it counts: [scripts/autoload](scripts/autoload/README.md).

   | Name | What it does |
   |---|---|
   | `Fx` | effects, hit freezes, screen shake |
   | `Lab` | the tuning menu; puts the saved numbers over the game's |
   | `Telemetry` | records your fights into `lab/runs/` |
   | `Sfx`, `Music` | sounds, music |
   | `Skies`, `Look` | the sky and light of the place you are in; outlines and shading |
   | `Settings`, `Pause`, `Pad`, `Codex` | the player's settings, the pause menu, the controller, the in-game book |
   | `Transition` | goes from one scene to the next behind a black screen |
   | `Wallet`, `Talk` | your coins; talking to people |
   | `Net` | playing online (parked) |
   | `LimboConsole`, `DialogueManager`, `_mcp_game_helper` | from add-ons: the console (\`), dialogue, the AI assistant's bridge into the editor |

2. The **main menu** (`scenes/ui/main_menu.tscn`) opens.
3. PLAY loads **`scenes/main.tscn`**: the player, the HUD and the **Run** (`scripts/game/run.gd`). Run reads which place you chose (a file in
   `resources/modes/`) and builds it: a level (`scenes/levels/`) or a fight (`scenes/enemies/arenas/`).
4. In a **level** you roam. A door starts the fight behind it, the same way.
5. In a **fight** the arena (`FightArena`) brings its enemies in. A boss has a 3-2-1 or his own way in. The enemy notices you, and its moves
   begin. You die: the death screen, and again. It dies: the win line, and the door back.

How the code of this hangs together: [scripts/README.md](scripts/README.md).

## Testing

```
bash tests/run_smoke.sh                      everything, about 3 minutes
bash tests/run_smoke.sh --only=sword,kit     only these sections (all of them, what each checks: --list)
bash tests/run_perf.sh                       how fast it runs, in a window
bash tests/see_through.sh                    third person: are enemies you see through still drawn as always (a window)
node tools/check_docs.js                     do the guides still say what is there
```

(On Windows, `bash` is Git Bash.) The tests play the real game without a window: they swing, dash and fight, and check what came of it. They
never touch your saved tuning.

**Which Godot.** The scripts in `tests/` and `tools/` need to know where your Godot 4.8 is. Say it once in Git Bash, with your own path (on Windows
take the one that ends in `_console.exe`: it shows what the game prints):

```
export GODOT="/c/path/to/Godot_v4.8-stable_win64_console.exe"
```

That holds until you close the window. Put `godot` in your `PATH` and you never have to. Where a guide writes a command that starts with `"$GODOT"`, type it in
that same window.

## Rules that keep it working

- Start a scripted run of the game with `-- --lab-defaults`. Without it, it saves over your tuning in `lab/active.json`.
- Don't rename an `@export` without a line in `scripts/lab/tuning_migrations.gd`: what was tuned goes by that name.
- Don't move `assets/materials/`, `resources/surfaces/` or `prototypes/`: other files name what is in them by path.
- Move and rename files inside Godot's FileSystem dock, so everything that points at them follows.
- Ids of places (`resources/modes/`) and of weapons are saved: never reuse one.

The rest is in [scripts/README.md](scripts/README.md#rules).

## Making a build

`bash tools/export_game.sh <folder>` makes the .exe and a zip of it, from a copy of the project (your open editor doesn't get in the way), in about 25
minutes. Godot needs its export templates for it: Editor > Manage Export Templates. What goes in is in `export_presets.cfg`. A build starts from the tuning in `lab/presets/MAIN.json` and knows which commit it was made from.
Some things work in the project and not in an exe, so the new one first reads all its scripts: does one not work there, you hear which, and your last build stays.

## Words you will meet

| Word | Means |
|---|---|
| Lab | the tuning menu (F1) |
| MAIN | the tuning the game is meant to have (`lab/presets/MAIN.json`) |
| fighter | any enemy or boss (`Fighter`) |
| move | one attack of an enemy, or one ability of yours |
| shot, volley | one thing that flies; a pattern of them |
| mode | one place or fight you can start (`ModeInfo`) |
| kit | "fight kit": the parts every enemy is built from; "level kit": the parts you drag into a level |
| rip | tearing health out of an enemy with a close, violent move |
| condition | burning, wet, frozen... on you or an enemy |
| whole | level pieces melted into one smooth surface |
| hasp, winch, knock, hide, choir... | names of enemies; the Codex in the pause menu shows them all |
