# Always there (autoloads)

These start before anything else, in the order of Project > Project Settings > Globals, and stay while places come and go. Any script can use them by their name.

| Name | File | What it does |
|---|---|---|
| `Fx` | `fx.gd` | every effect, hit freezes, slow motion. The work is in [scripts/fx](../fx/README.md) |
| `Lab` | `lab.gd` | the tuning menu (F1), and what puts the saved numbers on the game: [docs/lab.md](../../docs/lab.md) |
| `Telemetry` | `telemetry.gd` | records what happens while you play into `lab/runs/`, a line at a time |
| `Sfx` | `sfx.gd` | every sound but the music |
| `Skies` | `skies.gd` | the sky and light of the place you are in |
| `Look` | `look.gd` | looks laid over the whole game: outlines, banded light, fog, lava |
| `Settings` | `settings.gd` | the player's own settings: [docs/settings.md](../../docs/settings.md) |
| `Pause` | `pause_menu.gd` | the pause menu (Esc) |
| `Pad` | `pad.gd` | playing with a controller |
| `Codex` | `codex.gd` | the book of enemies, moves and rules in the pause menu |
| `Transition` | `transition.gd` | from one scene to the next, behind black |
| `Music` | `music.gd` | the music of the place you are in |
| `Wallet` | `wallet.gd` | your coins |
| `Talk` | `talk.gd` | a talk with an NPC, while the game goes on |
| `Net` | `net.gd` | playing online; parked: [scripts/net](../net/README.md) |

`LimboConsole`, `DialogueManager` and `_mcp_game_helper` come from add-ons.

**The order counts.** `Fx` comes first and `Lab` second, so everything after them finds its effects and its saved numbers. `Lab` is before `Settings`,
because a player's setting goes on top of the Lab's number.

**A sound of your own**: a `BankSound` file in `resources/sounds/`, added to `resources/sounds/bank.tres`. Then `Sfx.play("its_id")` plays it. A sound that belongs to one
enemy or one move is a `SoundDef` set on that enemy or move, no list needed.

**Before you add an autoload**: a class with static functions (`Players`, `Fighters`, `Modes`) is enough when nothing has to live on.
