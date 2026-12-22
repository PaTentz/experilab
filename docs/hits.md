# Hits: one description for everyone

What a hit does when it lands is ONE file shape, `HitPayload` (scripts/combat/hit_payload.gd),
used by everything that hits (weapons_plan 14f A):

| Who | Uses it as |
|---|---|
| A kit enemy's swing | `HitDef` (a HitPayload + which hit shape deals it) |
| A projectile, an enemy's or yours | `ShotDef` (a HitPayload + how it looks, flies and ends) |
| Next (weapons_plan 14g): your weapons' actions, items, your moves | a HitPayload in each action |

## What's in it

| Field | What it does |
|---|---|
| damage | health it takes (an enemy's: times the Lab's enemy_damage) |
| tags | what the hit IS ("melee", "fire", "explosive", "shot"...): everything that reacts reads these |
| flags | can't dodge / can't block / can't parry |
| builds | conditions it builds up (docs/conditions.md) |
| push | shoves what it hurts away from where it came from (m/s) |
| lift | throws it up (m/s) |
| pull | drags it toward where it came from (m/s); never past whoever pulled: it stops 1.5 m in front (FighterPush.PULL_STOP), however light it is |

`payload.info(amount, from, source)` makes the `HitInfo` that lands (the one object that
travels both ways: enemies hitting you, you hitting enemies).

## Hits that move

The body that's hit applies push / lift / pull itself, and only when the hit hurt it (a
condition ticking never moves anything):

- **You** (Player.receive_hit): added to your speed, on top of the usual flinch.
- **A kit enemy** (FighterPush.by_hit): a shove that rides on top of its own movement and fades by
  itself, so its moves can't wipe it out and it never walks back from it; a wall stops the
  part going into it. A lift throws it up as it next moves.
- **Weight:** each enemy's file has `weight` (1 = a normal body). Moved = the hit's numbers /
  (weight x size). At the Lab's `enemy_too_heavy` or more it isn't moved at all, and the hit's
  result says `too_heavy` (a whip can then pull you instead).
- **Your projectiles** push along their flight (direct hits; a blast doesn't shove).

Lab > Enemies > All enemies (next to enemy_damage): `enemy_moved_by_hits` (how far, all at once; 0 = never), `enemy_shove_fade` (how
fast a shove stops), `enemy_too_heavy`.

Tests: `--only=hits`.
