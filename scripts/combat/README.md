# What a hit is

One language for every hit, yours and theirs. The guide: [docs/hits.md](../../docs/hits.md).

| File | Its job |
|---|---|
| `combat.gd` | **start here**: `Combat.strike` (a weapon's hit) and `Combat.strike_bare` (a punch, a slam, a shot sent back) land every hit of yours |
| `strike.gd` | one hit of yours being dealt: with what, its tags, its shove, whether it freezes the game |
| `hit_info.gd` | one hit as it arrives, both ways: at an enemy (`Fighter.receive_hit`) and at you (`Player.receive_hit`) |
| `hit_result.gd` | what came of it: the damage, a head, a kill, blocked |
| `hit_payload.gd` | the part all hit files share: damage, tags, conditions, push, lift |
| `hit_kind.gd`, `hit_kinds.gd` | the ways a hit of yours lands (`resources/hit_kinds/`): a shot, a cut, a punch, a slam... |
| `tag_book.gd` | the list of allowed tags (`resources/tags.tres`) |
| `health_component.gd` | health, for anything that can be hurt |
| `blade_cut.gd` | the plane a blade cut along, so a body comes apart there |
| `shape_math.gd` | how far something is from a ball, a box, a capsule |
| `attack_colors.gd` | what the colour of an attack means: `resources/ui/attack_colors.tres`, the same for every enemy |
| `attack_zones.gd` | where attacks can hurt you right now, for the Lab's hitbox view |
| `threat_reader.gd` | which of your attacks point at an enemy, so it can answer |
| `time_to_kill.gd` | how fast a weapon kills, for its line in the Lab |

**Their hit on you**: `HitShape` or `Shot` finds you, makes a `HitInfo`, `Player.receive_hit` asks your moves, your punch and your guard what is left of it.

**Your hit on them**: `Strike` in, `HitResult` back. While it lands, `Combat.now` is that `Strike`, for whoever is being hit. Outside of a hit it is empty: a hit that
is late (a bomb) carries its own `Strike`.
