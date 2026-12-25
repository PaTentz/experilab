# People

| Here | Who |
|---|---|
| `consultant/` | the Real Estate Consultant in VERTIGO. `consultant.gd` is him, `consultant_mind.gd` what he knows and remembers, `consultant_idle.gd` what he does when nobody talks to him, `threat_sense.gd` his flinch |
| `leprechaun_park/` | the park. `leprechaun_park.gd` runs the crowd, `leprechaun.gd` is one of them, `leprechaun_mind.gd` what one remembers, `wild_man.gd` its body, made from its name (`leprechaun_look.gd`: the old simple one, with Look's New Park off) |
| `speech_bubble.gd` | where someone's words come out: a point over their head, with their colours |

**What they say** is in `dialogue/`, one `.dialogue` file each (the Dialogue Manager add-on). Change words there, no code needed. A line can read and change the NPC's mind.

**A talk**: `Talk.start(...)` (`scripts/autoload/talk.gd`). The game goes on while you talk, and you can run about: it ends when you're too far for too long.

**How words show**: every line, in a talk or as you pass, is in a bubble on the screen whose tail points at who says it (`scripts/ui/speech/`). `passing_lines.gd` keeps
them off each other, off the talk, your answers, the E and faces. Drawn as in a comic (`ink.gd`), all from one file: `resources/ui/bubble_look.tres`. Words you write
in CAPITALS come out heavy, and a line that is mostly capitals gets the spiky bubble of a yell.

**What they remember** is kept in `Progress.npcs` (`scripts/game/progress.gd`).

**A new one**: a scene in `scenes/npc/` with `scenes/npc/speech_bubble.tscn` over its head (the colour of their paper and how far down their chin is are set there), and a script that joins the group `interactables`
(`interact_point()`, `interact_prompt()`, `interact()`: see `scripts/player/interactor.gd`) and starts its talk with that bubble. As you pass: `bubble.say("...")`. Design of the park: [docs/design/leprechaun_park.md](../../docs/design/leprechaun_park.md).
