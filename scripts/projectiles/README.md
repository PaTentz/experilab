# What flies

Enemies' shots and yours are the same `Shot`. The guide: [docs/projectiles.md](../../docs/projectiles.md).

| File | Its job |
|---|---|
| `shot_def.gd` | the file of one kind of shot: how it looks, flies, hits and ends |
| `volley_def.gd` | the file of a pattern: how many, in what shape, aimed how, how often |
| `volley.gd`, `volley_rain.gd` | fire a pattern; the one that rains from above |
| `shot.gd` | **start here**: one shot flying. Its parts below |
| `shot_shape.gd`, `shot_look.gd`, `shot_body.gd` | which part of it can hit; what it looks like |
| `shot_on_you.gd` | an enemy's shot reaching you: hit, dodged, sent back |
| `shot_of_yours.gd` | a shot of yours (or one you sent back) reaching an enemy |
| `shot_ending.gd` | its end: a blast, what it splits into, what it leaves |
| `projectile.gd` | what every shot has in common, a friend's online too |
| `stab_def.gd`, `floor_stab.gd` | blades that come up out of the floor |
| `slit_def.gd`, `cut_slit.gd` | the burning line a flying cut opens |
| `toss_def.gd`, `bullet_chain.gd` | a bullet you toss up and hit in the air |
| `brood.gd` | what hatches where a shot lands |

**The way of an enemy's shot**: the move's animation calls `Fighter.shoot(0)`. A `Volley` reads the move's `VolleyDef` and makes a `Shot` for each. The shot flies by its
`ShotDef` until `ShotOnYou` finds you or a wall ends it.

**Yours**: `Shot.fire_yours`, from a weapon that throws (`GunThrows`). To try any shot file without a weapon: Lab > Testing > Fire any shot file.
