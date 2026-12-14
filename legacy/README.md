# legacy/ — the old enemies and bosses, kept for reference

On 2026-12-13 every old enemy and every old boss was taken out of the game, to be replaced by
new ones built on the Fight Kit (scripts/kit/, docs/boss_kit.md). They are kept here so they can
be looked at later, for ideas, numbers or code to reuse.

**Nothing in here runs.** The folder has a `.gdignore`: Godot doesn't import it, the editor's
FileSystem doesn't show it, nothing in the game can load it. The files are as they were, so their
`res://` paths still point at their OLD places (res://scripts/enemies/..., not legacy/...).

**To see or run the game exactly as it was:** the git tag `old-content` (commit ab52a90) is the
last state with all of it in place:

    git checkout old-content          (look around, run it; then: git checkout main)
    git show old-content:scripts/enemies/pique.gd

## What's here

| Folder | What it was |
|---|---|
| scripts/enemies/ | the bosses: BONK (boss0), SPINDL, MOLTO (+ lava_floor), GLOOP (+ blobs), PIQUE (duelist), DROMO, MURMUR (+ drones), ARGOSY (+ deck, remoras), SHRIKE (+ echo, flare); their shared base (boss_base.gd), the shockwave ring, the turret |
| scripts/enemies/foes/ | the city enemies: charger (rusher), brute (bulwark), sniper (lancer), mortar, floater (wisp), hunters (hunter pack), and their base |
| scripts/enemies/foe_def.gd, foes.gd | an enemy kind's data, and the list of kinds |
| scenes/enemies/ | the boss scenes and the turret scene |
| resources/modes/ | the bosses' ModeInfo files (ids 0, 2-5, 8-11: retired, never reused; see scripts/game/modes.gd) |
| resources/foes/ | the enemy kinds' FoeDef files |
| scripts/levels/arenas/ | the bosses' code-built arenas (ring, caldera, yard, courtyard, roost, shoals, stacks, velodrome) |
| scripts/game/encounters.gd, squad.gd | what sent enemies into VERTIGO (by district, out of your sight) and the hunter packs |
| scripts/game/run.gd | Run as it was (old boss runs: top bar, clock, end screen) |
| scripts/ui/run_ui.gd | the old run overlay: top bar, clock, end screen with the summary |
| scripts/ui/codex_data.gd | the codex as it was, with a page per old boss |
| scripts/net/net_look.gd | how the old bosses were fought together online (boss copies on friends' screens) |
| scripts/net/net_autoload_before.gd | the Net autoload as it was (enemy snapshots, foe hits and staggers, boss shots) |
| tests/smoke/bosses_a.gd, bosses_b.gd | every old boss's smoke checks |
| tests/smoke/net_boss_checks.gd | the online boss and enemy checks, and the old kill-moment check |
| tests/smoke/places_old_checks.gd | VERTIGO's enemies, set pieces, turrets, coin pay from kills; the boss arenas |
| tests/smoke/foe_movement_threat_checks.gd | chargers leaping, floaters on the rope, the hook-punch stagger, hunters and floaters reading you |
| tests/smoke/setup_old_checks.gd | ARENA's turret and SHRIKE's flare (from the smoke test's setup) |
| tests/perf/ | enemy_build, crowd, boss_stress (and perf_before.gd: their shared helpers as they were) |

## What changed in the game when they went

- VERTIGO's fight doors are sealed frames for now (Sealed1..9, plus the two Reserved ones). The
  gate code and door code are kept for new fights; tests open a sealed frame as a door to the
  test dummy.
- No enemies are sent into VERTIGO; its enemy spots stay (respawn spots, and for the kit later).
- ARENA has no turrets.
- Coins: only enemy kills paid them, so nothing pays coins right now (the wallet and HUD stay).
- Online: kit fights aren't shared yet, so the online fight-together tests went with the old
  bosses (tests/run_net.sh says so).
- The Fight Kit's test fights stay: DUMMY (12), GUNNER (13), and the weapon RANGE (14).
- The skies drift.tres, wrong_place.tres and night_port.tres were only used by old bosses; they
  stay in resources/skies/ as looks to reuse.
