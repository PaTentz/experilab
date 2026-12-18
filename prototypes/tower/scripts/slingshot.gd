class_name Slingshot
extends RefCounted

# Tuned drag->launch math moved out of player.gd — ONE source of truth, headless-testable.
# Full detail: notes/full/slingshot_power_curve.md, slingshot_hysteresis.md,
# slingshot_horizontal_taming.md, slingshot_poke.md.

# Max-power latch: it releases below this fraction of the cap. OWNER'S DECISION
# (2026-09, confirmed): 1.0 = the hysteresis is OFF — the latch drops as soon as you fall
# below the cap, because the anti-flicker was not wanted. This is a DECISION, not a tuning
# number: test_power_latch_holds_at_the_cap_only asserts it, so re-enabling hysteresis is
# a deliberate, visible change.
const MAX_POWER_RELEASE := 1.0

# Jump height = drag ^ POWER_EXPONENT; at or below POWER_FLOOR there is no fling at all
# (that is a poke instead).
#
# THESE VALUES ARE THE OWNER'S LIVE TUNING SURFACE — changed by hand while playtesting,
# often, via the in-game FEEL LAB (debug_ghost F6-F12). The numbers right here are the
# truth. Do NOT write "the chosen value is X" into prose anywhere else: it rots the moment
# the next playtest lands (a stale comment claiming 1.5 nearly got "restored" over a
# hand-tuned 1.0 — see notes/ai/slingshot.md). The tests pin the SHAPE — monotonic, the
# floor, the poke cap, the override round-trip — never these values.
#
# Launch speed = sqrt(height) * max_drag * sling_power / mass. The MAXIMUM speed (390 at a
# full pull, with the shipped sling_power / mass / max_drag) is what the tower's
# climbability guarantee is built on: do NOT move the max without updating ChunkReach's
# REACH_* constants and the journey model that depends on them.
const POWER_EXPONENT := 1.0
const POWER_FLOOR := 0.05

# FEEL LAB (editor-only; set by debug_ghost's F6-F12): when >= 0.0 it replaces
# POWER_EXPONENT inside height_fraction, so the drag->height curve can be tuned
# LIVE during a playtest. Never set in builds (debug_ghost is feature-gated);
# the default -1.0 keeps the shipped, test-pinned curve.
static var power_exponent_override := -1.0

# Grounded sub-floor drag pokes sideways (0..NUDGE_SPEED, sqrt falloff). The value is a
# tuning surface; the test pins only that the poke reaches it at the floor and never above.
const NUDGE_SPEED := 10.0

# Weak flings decay horizontally in flight; full-power flings fly free.
# 5.0 (feel retune 2026-09, was 10.5): halving the taming stops mid-power
# arcs from visibly stalling short of where the aim pointed (the tester
# "couldn't calculate where the fling goes" complaint). SHAPE kept —
# quadratic, zero at full power, hardest at the weak end — so weak flings
# still fall short horizontally (anti-cheese survives; the 208px shaft
# walls bound gliding anyway).
const FLIGHT_DRAG_MAX := 5.0

# Run-scoped relic movement helpers: fling power scales real launches, while
# world-wall bounce energy is clamped and reflection math stays testable.
# RelicRunner rewrites player-side values for each run.
static var launch_power_mul := 1.0

static func wall_bounce_energy(base_energy: float, multiplier: float) -> float:
	return clampf(base_energy * multiplier, 0.0, 100.0)


static func world_wall_bounce_velocity(incoming: Vector2, normal: Vector2, energy_percent: float) -> Vector2:
	var keep: float = clampf(energy_percent, 0.0, 100.0) / 100.0
	var into_wall: float = incoming.dot(normal)
	return incoming - (1.0 + keep) * into_wall * normal


static func update_latch(dist: float, max_drag: float, was_latched: bool) -> bool:
	if dist >= max_drag:
		return true
	if dist < MAX_POWER_RELEASE * max_drag:
		return false
	return was_latched

static func power(dist: float, max_drag: float, latched: bool) -> float:
	return 1.0 if latched else clampf(dist / max_drag, 0.0, 1.0)

static func height_fraction(drag: float) -> float:
	if drag <= POWER_FLOOR:
		return 0.0
	var exponent: float = POWER_EXPONENT
	if power_exponent_override >= 0.0:
		exponent = power_exponent_override
	return pow(drag, exponent)

static func launch_velocity(pull: Vector2, height_frac: float, max_drag: float, sling_power: float, mass: float) -> Vector2:
	var dir: Vector2 = -pull.normalized()
	var speed: float = sqrt(height_frac) * max_drag * sling_power / mass * launch_power_mul
	return dir * speed

static func flight_drag(height_frac: float) -> float:
	return FLIGHT_DRAG_MAX * pow(1.0 - height_frac, 2.0)

static func poke_speed(pull_len: float, max_drag: float) -> float:
	var t: float = clampf(pull_len / (POWER_FLOOR * max_drag), 0.0, 1.0)
	return NUDGE_SPEED * sqrt(t)

static func taper() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	return c
