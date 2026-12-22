# People

| Here | Who |
|---|---|
| `consultant/` | the Real Estate Consultant in VERTIGO. `consultant.gd` is him, `consultant_mind.gd` what he knows and remembers, `consultant_idle.gd` what he does when nobody talks to him, `threat_sense.gd` his flinch |
| `leprechaun_park/` | the park. `leprechaun_park.gd` runs the crowd, `leprechaun.gd` is one of them, `leprechaun_mind.gd` what one remembers, `leprechaun_look.gd` its body, made from its name |
| `speech_bubble.gd` | the line over a head |

**What they say** is in `dialogue/`, one `.dialogue` file each (the Dialogue Manager add-on). Change words there, no code needed. A line can read and change the NPC's mind.

**A talk**: `Talk.start(...)` (`scripts/autoload/talk.gd`). The game goes on while you talk.

**What they remember** is kept in `Progress.npcs` (`scripts/game/progress.gd`).

**A new one**: a scene in `scenes/npc/` with a script that joins the group `interactables` (`interact_point()`, `interact_prompt()`, `interact()`: see
`scripts/player/interactor.gd`) and starts its talk. Design of the park: [docs/design/leprechaun_park.md](../../docs/design/leprechaun_park.md).
