# The Lab (F1)

The tuning menu. Every number, switch, choice and colour of the game is in it, live: change one and the game has it at once. It
is also what puts the saved numbers on the game as it starts, in an exported game too.

A setting is an `@export` of some script. It shows up by itself; the `##` line beside it is what the Lab says about it.

## "I changed a number in the Inspector and nothing happened"

The Lab has a saved number for it, and that one wins. The strongest last:

| | Where the number is | |
|---|---|---|
| 1 | the script, the scene or the `.tres` | what the Inspector shows |
| 2 | MAIN, inside an exported game | what that starts from |
| 3 | your numbers, `lab/active.json` | saved as you tune. No such file yet (a fresh download): it starts as MAIN |
| 4 | the host's numbers | only online, in someone else's game |
| 5 | the player's pause-menu setting | on top of the Lab's number ([settings.md](settings.md)) |

To find out about one setting:

- **F1, then hold the mouse on its name:** the script and line that make it, the scene or `.tres` that sets it, and what lies
  over it.
- **The console** (the `` ` `` key): `where run_speed` says the same, by the code's name or the one the Lab shows. `tweaks` lists
  everything you changed since MAIN.
- As the game starts, the Output says how many saved settings there are.

To run the game once without any saved number: `-- --lab-defaults` on the command line. Every test does.

## MAIN, and what you changed since

MAIN (`lab/presets/MAIN.json`) is how the game is meant to be. Everything is measured from it:

- **Changed**, the button beside the search, counts the settings that aren't as MAIN has them. Press it for the list: your number,
  MAIN's, and **R** to go back. A setting of something that isn't in this place (another enemy's) is there too.
- A yellow name is a setting that isn't as MAIN has it.
- **R**, **Reset tab** and **Reset ALL** go back to MAIN. A setting MAIN has no number for goes back to the one in its file.
- To make what you have now the new MAIN: Presets, save over MAIN.
- A fight's best time only counts while no fight setting is changed (`Lab.tweaked()`).

`active.json` holds every number that isn't the files' own, and those of MAIN. So a new MAIN.json (someone else's, from git) never
changes what you play with: what differs shows up under Changed.

A number you change in a script or `.tres` for a setting MAIN has: the game doesn't show it, and Reset doesn't bring it. Set it in the
Lab too, and save it over MAIN.

## The files

In the project they are in `lab/`; an exported game keeps its own in `user://lab`. They read `{"Section": {"setting": value}}`
and hold what isn't the files' own number, and every number MAIN has (in an exported game: only what isn't MAIN's).

| File | What it is |
|---|---|
| `presets/MAIN.json` | how the game is meant to be. In git, and packed into every export |
| `presets/*.json` | other presets you saved |
| `active.json` | what you play with now. Change it by hand while the game runs and the game follows |
| `backups/*.json` | copies the Lab makes by itself, the newest 40: your tuning before a reset or a preset you load, a preset before you save over it, the A/B side you leave. They're in the preset list, under your presets |
| `ab.json`, `folds.json` | the two sides of an A/B compare; which groups you folded |

A typo in `active.json` loses nothing: a copy of the file is kept beside it, and the game starts on MAIN.

**Took a wrong step?** The Undo button takes back the last thing you did in the Lab, step after step: a setting you changed, a reset,
a preset you loaded or saved over (`undo` in the console). It forgets when the game closes; the backups stay.

**Searching.** The best match comes first. Plain words work too (`hp`, `gore`, `enemy health`). How enemies die comes last, unless you ask
for that (`death`, `spark`...). If nothing goes by that name, the Lab looks in the explanations. A word people use that the Lab calls
otherwise: a line in `CALLED` in `scripts/lab/lab_search.gd`.

## How to

**Add a setting.** An `@export` (a float, int, bool or Color) in a script that is in the Lab, with a `##` line beside it. In an
export group called `Placed` it is set per piece in the editor and stays out of the Lab.

**Put a new system in the Lab.** The node calls `LabKnobs.join(self)` and says `var lab_section := "My thing"`. A line in
`LabLayout.TABS` says where it shows. Settings that only work with a switch on, a play button, things that aren't nodes: all it
can say is listed at the top of `scripts/lab/lab_knobs.gd`.

**Cut a system into several scripts.** Give every part the same `lab_section`. The section stays one, with everything saved in
it, and each setting goes to the parts that have it. Two scripts can't both make a setting with the same name: the Output says so
in red.

**Rename or move a setting.** Saved numbers go by the section and the `@export`'s name. So add a line to `MOVED` in
`scripts/lab/tuning_migrations.gd` ("Old section/old_name": "New section/new_name"), or what was saved for it is lost. The test
section `stale` fails when a saved number of yours no longer reaches a setting.

**Only show it under another name or in another place.** `scripts/lab/lab_names.gd`, `scripts/lab/lab_layout.gd`. Nothing saved
goes by those.

**Add a new enemy or move.** Nothing to do: its sections are made from its files (`scripts/lab/lab_enemy_tabs.gd`).

## Which script does what

| In `scripts/lab/` | |
|---|---|
| `lab.gd` (in `scripts/autoload/`) | the Lab itself: which sections are here, who wins over a number, your changes, presets, A/B, does a best time count |
| `lab_knobs.gd` | how anything joins the Lab |
| `lab_section.gd` | one section: its things and their settings |
| `lab_enemy_tabs.gd` | the sections of the enemies and arenas that are here, as they come and go |
| `lab_layout.gd`, `lab_names.gd`, `lab_docs.gd` | where a setting shows, what it's called, what it does |
| `lab_origin.gd` | which file a setting's number comes from (`where`) |
| `lab_panel.gd`, `lab_row.gd`, `lab_fold.gd`, `lab_search.gd` | the window (`scenes/ui/lab_panel.tscn`), one setting's row, a title that folds, the search |
| `lab_undo.gd` | what you did, for the Undo button |
| `tuning_files.gd`, `tuning_migrations.gd` | reading and writing the files; old names to today's |
| `console_commands.gd`, `fight_commands.gd` | what you can type in the console |
| `engine_settings.gd`, `debug_viz.gd`, `test_launcher.gd` | things of the Lab's own: the engine, debug lines, firing any shot file |

What goes for every enemy or every level at once is in `scripts/enemies/enemy_tuning.gd` and `scripts/levels/level_tuning.gd`.
