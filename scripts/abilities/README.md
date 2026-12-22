# Your moves

Each move is an `Ability`: a node under Abilities in `scenes/player/player.tscn`. Start with `abilities.gd`: it says at its top how they take turns, which goes first,
and how to add one.

| File | The move |
|---|---|
| `slam.gd` | the slide key in the air: straight down |
| `dash.gd` | the dash, and the perfect dodge |
| `mantle.gd` | pulling yourself up a ledge |
| `slide.gd` | slide, and crouch when you are slow |
| `wallrun.gd` | running on walls, and jumping off them |
| `air_jump.gd` | walked off an edge: that jump is still yours |
| `double_jump.gd` | one more in the air |
| `swim.gd` | deep water |
| `fist.gd` | the punch (F), and its parry |
| `grapple/` | the hook (Q): `grapple.gd` throws it and lets go, `grapple_aim.gd` finds what it catches, `rope_pull.gd` moves you, `hook_gear.gd` and `hook_rope.gd` are what you see |

**How they are called.** The Player asks `Abilities` at fixed points of its step (a jump pressed, the speed along the ground, falling, landed...), and `Abilities` asks every
move, from the top node to the bottom one. A move overrides only the questions it answers. The list of questions is `ability.gd`.

**The order of the nodes is a rule of the game.** When two moves answer the same moment, the upper one goes first.

A move's settings are its own `@export`s, in the Lab under Movement (the punch under Weapons). The test section `movetrace` compares how you move with a recording, to
the last digit: after a change you meant, record it anew (`tests/run_smoke.sh` says how).
