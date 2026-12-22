# The games in the arcade machines

Three finished little games you can play on the machines in VERTIGO. The folder's name is old: this is not throwaway work.

**They are copies.** Each has its own project, where it is changed; here it gets replaced. So never fix, tidy or rename
anything in these folders: the next copy would undo it. Their scripts name their own files as `res://prototypes/...`,
which is why the folder can't move either.

| Folder | Its machine | How it gets here |
|---|---|---|
| `three_lemons/` | `scenes/arcade/lemons_cabinet.tscn` | `tools/sync_three_lemons.sh` |
| `ritual_loop/` | `scenes/arcade/ritual_cabinet.tscn` | `to_experilab.py` in its own project (its README says more) |
| `tower/` (A Totally Safe Tower) | `scenes/arcade/tower_cabinet.tscn` | copied by hand (`COPIED_FROM_THE_TOWER.txt`) |

A machine runs its game from its `Game Path` in the Inspector (`scripts/arcade/arcade_cabinet.gd`).

The tower brings plain global class names with it (`Groups`, `CameraFX`, `EdgeFrame`...): look there before you name a new class.
