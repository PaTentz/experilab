# Your state

What you're doing right now, in one place, for weapons and effects to read. Built 2026-12-12 as
phase 3 of docs/history/weapons_plan.md (section 5). Phase 4's weapon effects ("while sliding: spread
x0.6", "the first hit after switching: +20%") are built on it.

## The part: `PlayerState` (`player.state`)

`scripts/player/player_state.gd`. The player calls `begin(delta)` before its step and
`update(delta)` after it, every physics frame, however the step went (staggered, climbing, a
normal run). Your guns and sword are the player's children, so they read the step you just took.
Enemies and anything else running later in the frame do too.

### Flags: what's true now

| Flag | True when |
|---|---|
| `GROUND` / `AIR` | on the floor / not |
| `RISING` / `FALLING` | in the air, going up / down |
| `FALLING_FAST` | coming down at least `fast_fall` m/s (9, the landing-dust speed) |
| `STILL` | on the ground, not sliding, under `still_speed` (0.6 m/s) |
| `MOVING` | at least `still_speed` along the ground |
| `SPRINTING` | sprinting (sprint mode) |
| `FAST` | over your running speed + `fast_margin` (falling counts) |
| `CROUCHED` | low and slow (not sliding) |
| `SLIDING`, `WALLRUN`, `DASHING`, `SLAMMING`, `CLIMBING`, `SWIMMING` | that move is going on |
| `ON_ROPE` | the grapple holds |
| `WADING` | walking in water (it holds your legs) |
| `AIMING` | a gun fully aimed down its sights |
| `RELOADING` | a gun reloading in your hands |
| `GUARDING` | the sword's guard up |
| `USING_ITEM` | drinking, throwing... |
| `STAGGERED` | knocked reeling |
| `DOWN` | out of health / crawling |
| `LOW_HEALTH` | at or under `low_health_at` (30%, the red edge) |
| `UNTOUCHABLE` | a dash's untouchable start |

`is_on(bits)` (all), `any(bits)`, `names(bits)` (plain words). The bits are stable: new ones go at
the end of the list, and of `TITLES` and `FLAG_LIST` in StateCheck (weapon files load that one, so
it can't load the player; a test checks they all match). 30 fit.

### Numbers

`speed`, `flat_speed`, `fall_speed`, `air_time`, `ground_time`, `still_time`, `health` (0..1),
`land_speed` (how hard the last landing was), `weapon` and `last_weapon` (slots),
`hits_since_switch` (hits on things that fight; a crate doesn't count).

### Moments: what just happened

- **Every flag's edges** are timed: `since_on(SLIDING)` (how long you've been sliding, or since
  the last slide started), `since_off(AIR)`.
- **Other moments**, marked where they happen: `since(&"perfect_dodge")`,
  `within(&"switched", 0.5)`. Today: jumped, air_jump, landed, dashed (a rope dash too), dodged,
  perfect_dodge, slam_landed, hook_fired, hooked, slingshot, blast_jump, kickback, ignited, bullet_chain, airburst,
  shots_cleared, switched (when the new weapon comes up), reloaded, perfect_reload, fired, swung, cut, riposte, punched,
  punch_parry, parry_rip, blocked, perfect_guard, hit, killed, hurt, healed.
- **A new moment** is one line where it happens: `player.did.emit(&"name")` (the style meter, the HUD and the
  view hear it too), or `player.state.mark(&"name")` if only your state should know. Add it to
  `StateCheck.MOMENTS` for its plain words and to `MOMENT_LIST` for the file editor's list.
- "landed" comes one step after the ground flag turns on (the player handles a landing at the
  start of its next step).
- Never happened since the last respawn: `PlayerState.NEVER`.

## When-files: `StateCheck`

`scripts/player/state_check.gd`, a Resource. "When does this apply?" as data:

| Field | Means |
|---|---|
| `all_of` / `any_of` / `none_of` | flags (tick boxes) |
| `min_speed`, `max_speed` | m/s, falling counts (0 = no limit) |
| `min_fall_speed`, `min_air_time` | |
| `health_below` | 0..1 (1 = any) |
| `moment` + `within` | something that just happened |
| `first_hits` | only the first N hits after switching (the swap combo) |
| `has_condition` | a condition on you (burning...) |

`test(state)` says yes or no. `describe()` says it in plain words ("while sliding or
wall-running, not while dashing, going at least 12 m/s"). An empty one is "always".

`test()` also takes a **frozen copy**: `player.state.frozen()` is all of you at one moment
(flags, numbers, moments, conditions) that never changes. A projectile keeps one from when you
fired it, so its effects read you back then, not when it lands.

## Your hits carry it

`HitInfo.moves` holds the flags from the moment the hit left you; `Combat.hit_info` fills it.
Something that lands later sets `Combat.moves` around its strike: your projectiles (an arrow,
a bomb) keep the flags from when you fired them.

## What reads it today

- The guns' stance spread: crouched, in the air, moving, standing still (`still_speed` is the
  state's now; it used to be written in the gun).
- **Not on it, on purpose:**
  - The sword's dash slash keeps the dash's own clock (`Dash.since_start()`): a rope dash says
    "dashed" too but isn't a ground dash.
  - The sword's speed damage keeps its own top-speed memory until phase 4.
  - Enemies reading your attacks (`ThreatReader`) is about what you do *to them*.

## Lab

**Testing > Limits for fast, falling and low health.**

| Knob | Does |
|---|---|
| `still_speed` | when you count as standing still |
| `fast_margin` | when you count as faster than you run |
| `fast_fall` | when you count as falling fast |
| `low_health_at` | when you count as low on health |
| `show_state` | a box on screen that lists the flags and the moments of the last 2 seconds (for designing effects) |

## Rules

- Game time: slow-mo stretches it.
- A respawn forgets everything.
- One pass a frame, no rays.
- Local only: friends already see your moves, so nothing new goes online.

Tests: `tests/smoke/your_state.gd` (`--only=state`).
