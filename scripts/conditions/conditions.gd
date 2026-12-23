class_name Conditions
extends Node
## The conditions on one body (docs/conditions.md): a kit enemy or a player gets one of these
## (Fighter and Player add it themselves). Hits, shots, liquids, hazards and clouds build its
## meters up; a full meter starts that condition; conditions meeting each other (or a kind of
## hit) set off reactions. It knows no condition by name: everything comes from the files
## (ConditionDef, ReactionDef) in the book. Its helpers: ConditionReactions (what a reaction does), ControlLimit
## (nothing is locked down for good), ConditionLook (how the body shows it).
##
## Sleeps (no processing) while nothing is on and no meter is filling.

signal started(def: ConditionDef)
signal ended(def: ConditionDef)
signal reacted(r: ReactionDef)
signal changed   ## what it does to the body changed (speed, can act...)

const DOT_EVERY := 0.5   ## seconds between damage ticks (one number, not a stream)

# The Lab's Status effects tab sets these (one value for every body).
static var on := true                 ## off: nothing builds, nothing starts (what's on ends as it runs out)
static var on_you := 0.6              ## how strong conditions are on players (damage and time), 1 = like on enemies
static var you_meter := 1.0           ## players' meters, times this (bigger = harder to build up on you)
static var own_reactions := 0.35      ## your own reactions (and conditions you started) hurting you: times this
## Per enemy tier (normal, strong, mini-boss, boss): how big its meters are...
static var tier_meter: Array[float] = [0.4, 0.8, 1.5, 2.5]
## ...and how strong conditions are on it (damage and time).
static var tier_strength: Array[float] = [1.0, 0.85, 0.65, 0.5]
static var speed_floor := 0.25        ## the slowest conditions can make anything (many slows at once)
static var taken_cap := 2.5           ## the most "takes more damage" can add up to
static var control_grow := 0.75       ## each control condition (frozen...) that lands makes the next one's meter this much bigger
static var control_limit := 3         ## after this many in a row, a rest where none can land
static var control_rest := 8.0        ## that rest, in seconds (after the last one ends)
static var control_window := 20.0     ## control conditions further apart than this don't count as in a row
static var chain_depth := 3           ## how many jumps a reaction can make from body to body
static var reaction_rest := 1.0       ## the same reaction can't go off on the same body again sooner than this
static var show_meters := true        ## a body shows each meter filling up as a small ring beside its health bar (ConditionLook)
## The Lab's test: every hit of yours also builds this condition by test_amount (null = off).
static var test_build: ConditionDef = null
static var test_amount := 60.0

static var _all: Array[Conditions] = []


## One condition that is on.
class Active:
	var left: float       ## seconds it has left...
	var total: float      ## ...of this many
	var stacks := 1
	var strength: float   ## 1 = as its file says
	var by: WeakRef       ## who started it, or null
	var lasted := 0.0     ## seconds it has been on


	func _init(time: float, strength_: float, by_: Node) -> void:
		left = time
		total = time
		strength = strength_
		by = weakref(by_) if by_ != null else null


var body: Node3D
var meters := {}   ## ConditionDef -> how full its meter is
var active: Dictionary[ConditionDef, Active] = {}
var control := ControlLimit.new()
var look: ConditionLook   ## its look on the body (none on your own player: you see the HUD)

var _reactions := ConditionReactions.new(self)
# What everything on it adds up to (_recalc).
var _speed := 1.0
var _taken := 1.0
var _posture := 1.0
var _acting := true
var _holds := false
var _no_heal := false
# Damage over time, waiting for its next tick.
var _dot := 0.0
var _dot_t := 0.0
var _meters_shown := false
var _glowing := false


## The Conditions on `n` (or null).
static func of(n: Object) -> Conditions:
	if n == null or not is_instance_valid(n):
		return null
	var c: Variant = n.get("conditions")
	return c as Conditions if c is Conditions else null


## Every body with conditions in reach of `at` (its centre within `radius`), alive.
static func near(at: Vector3, radius: float) -> Array[Conditions]:
	var out: Array[Conditions] = []
	for c in _all:
		if is_instance_valid(c) and is_instance_valid(c.body) and not c._dead() \
				and Combat.center(c.body).distance_to(at) <= radius:
			out.append(c)
	return out


## Every body that has conditions on now (tests, the Lab).
static func all() -> Array[Conditions]:
	return _all.filter(func(c: Conditions) -> bool: return is_instance_valid(c))


func _enter_tree() -> void:
	body = get_parent() as Node3D
	if not _all.has(self):
		_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


func _ready() -> void:
	set_physics_process(false)


# ---------------------------------------------------------------- what other code asks

func has(def: ConditionDef) -> bool:
	return def != null and active.has(def)


func has_id(id: StringName) -> bool:
	for d: ConditionDef in active:
		if d.id == id:
			return true
	return false


func speed_mult() -> float:
	return _speed


func damage_taken_mult() -> float:
	return _taken


func posture_taken_mult() -> float:
	return _posture


## False while something stops it acting (frozen).
func acting() -> bool:
	return _acting


func holds_posture() -> bool:
	return _holds


func heal_blocked() -> bool:
	return _no_heal


## Seconds left of `def` (0 = not on).
func left(def: ConditionDef) -> float:
	return active[def].left if active.has(def) else 0.0


## How much of `def`'s time is left, 1 (just started) .. 0.
func left_frac(def: ConditionDef) -> float:
	return clampf(active[def].left / maxf(active[def].total, 0.01), 0.0, 1.0) if active.has(def) else 0.0


## Who started `def` here (null: nobody, or it's not on).
func started_by(def: ConditionDef) -> Node:
	var by: WeakRef = active[def].by if def != null and active.has(def) else null
	return by.get_ref() as Node if by != null else null


## How full `def`'s meter is, 0..1.
func filled(def: ConditionDef) -> float:
	var need := meter_for(def)
	return clampf(float(meters.get(def, 0.0)) / need, 0.0, 1.0) if need > 0.0 else 0.0


## What's on, strongest-looking first (priority, then time left): the icons, the HUD.
func shown() -> Array[ConditionDef]:
	var out: Array[ConditionDef] = []
	for d: ConditionDef in active:
		out.append(d)
	out.sort_custom(func(a: ConditionDef, b: ConditionDef) -> bool:
		return a.priority > b.priority if a.priority != b.priority else left(a) > left(b))
	return out


## Online: the conditions friends should see on you, as bits (ConditionDef.net_slot).
func net_bits() -> int:
	var bits := 0
	for d: ConditionDef in active:
		if d.net_slot >= 0:
			bits |= 1 << d.net_slot
	return bits


# ---------------------------------------------------------------- building, starting, ending

## Add `amount` to `def`'s meter (by: who caused it). Full: it starts (or, already on, it
## starts again / turns into what it becomes).
func build(def: ConditionDef, amount: float, by: Node = null, depth := 0) -> void:
	if not on or def == null or amount <= 0.0 or _dead():
		return
	var res := resist(def)
	if res <= 0.0:
		return
	var need := meter_for(def)
	if need <= 0.0:
		_fill(def, by, depth)
		return
	meters[def] = float(meters.get(def, 0.0)) + amount * res
	set_physics_process(true)
	if float(meters[def]) >= need:
		meters.erase(def)
		_fill(def, by, depth)
	_show_meters()


## A hit's build-up (its conditions, and the Lab's test on your hits).
func build_from(hit: HitInfo) -> void:
	if hit == null:
		return
	for d: Variant in hit.build:
		if d is ConditionDef:
			build(d, float(hit.build[d]), hit.by)


func _fill(def: ConditionDef, by: Node, depth: int) -> void:
	if active.has(def) and def.becomes != null:
		remove(def, true)
		apply(def.becomes, by, 1.0, depth)
	else:
		apply(def, by, 1.0, depth)


## Start `def` now (no meter): reactions, a cloud, the Lab. strength_mult: stronger or weaker
## than usual.
func apply(def: ConditionDef, by: Node = null, strength_mult := 1.0, depth := 0) -> void:
	if not on or def == null or _dead() or resist(def) <= 0.0:
		return
	if def.control and control.resting():
		return
	var more := strength_mult * (own_reactions if body is Player and by is Player else 1.0)
	var s := strength() * more
	var time := def.duration * maxf((1.0 if def.full_time_on_all and body is Fighter else strength()) * more, 0.1)   # (only how long: how strong it is stays the body's own)
	if active.has(def):
		_again(def, time, s, by)
		return
	if def.control:
		control.landed(time)
	active[def] = Active.new(time, s, by)
	set_physics_process(true)
	_recalc()
	_on_start(def, s)
	started.emit(def)
	var at := Combat.center(body)
	if def.word != "":
		Fx.word(at + Vector3.UP * 0.6, def.word, def.color)
	if def.start_sound != "":
		Sfx.play(def.start_sound, at)
	for r in ConditionBook.main().meeting(def):
		if not active.has(def):   # (a reaction already took it away)
			break
		if active.has(r.has) and active.has(r.meets):
			_react(r, null, depth)


## It starts while it's already on (ConditionDef.stacking).
func _again(def: ConditionDef, time: float, s: float, by: Node) -> void:
	var a := active[def]
	match def.stacking:
		ConditionDef.Stack.KEEP:
			return
		ConditionDef.Stack.ADD:
			a.stacks = mini(a.stacks + 1, def.max_stacks)
	a.left = maxf(a.left, time)
	a.total = maxf(a.total, a.left)
	a.strength = maxf(a.strength, s)
	if by != null:
		a.by = weakref(by)
	_recalc()


## A wind-up just started on the body: the first condition on it that waits to cut one
## (ConditionDef.waits_for_windup) is used up and returned (null: none waiting).
func take_waiting_cut() -> ConditionDef:
	for d: ConditionDef in active:
		if d.cuts_windup and d.waits_for_windup:
			remove(d)
			return d
	return null


## End `def` now (quietly: no "ended" look, it's turning into something else).
func remove(def: ConditionDef, quietly := false) -> void:
	if not active.has(def):
		return
	active.erase(def)
	_recalc()
	if not quietly:
		ended.emit(def)


## Whatever holds it up in the air lets go (launched): it was caught, or crashed.
func end_throws() -> void:
	for d: ConditionDef in active.keys():
		if d.launch > 0.0:
			remove(d, true)


## Everything off at once (death, a respawn, the end of a fight).
func clear() -> void:
	meters.clear()
	_show_meters()
	var was := active.keys()
	active.clear()
	_dot = 0.0
	_recalc()
	for d: ConditionDef in was:
		ended.emit(d)
	set_physics_process(false)


# ---------------------------------------------------------------- hits

## A hit is about to land: reactions it sets off by its tags (frozen + a slam...). Returns
## how much more the hit does (1 = the same). Call before the damage; build_from after.
func before_hit(hit: HitInfo) -> float:
	if hit == null or hit.kind == &"condition" or active.is_empty():
		return 1.0
	var m := 1.0
	for d: ConditionDef in active.keys():
		if not active.has(d):
			continue
		for r in ConditionBook.main().by_hit(d):
			for t in r.hit_tags:
				if hit.tags.has(t):
					m *= _react(r, hit, 0)
					break
	return m


## `r` goes off here (ConditionReactions). Returns how much more the hit that set it off does (1 = the same).
func _react(r: ReactionDef, hit: HitInfo, depth: int) -> float:
	if not _reactions.set_off(r, hit, depth):
		return 1.0
	reacted.emit(r)
	return r.hit_mult


# ---------------------------------------------------------------- numbers for this body

## How big `def`'s meter is on this body: its file's size, times the body's tier and
## resistance, and bigger after each control condition in a row.
func meter_for(def: ConditionDef) -> float:
	var m := def.meter
	if body is Fighter:
		var fd := (body as Fighter).def
		m *= tier_meter[clampi(fd.tier, 0, tier_meter.size() - 1)] * fd.condition_meter
	elif body is Player:
		m *= you_meter
	if def.control:
		m *= control.meter_mult()
	return m


## 0 = immune, 0.5 = resistant, 1 = normal, 2 = weak (the enemy's file). One too heavy to be moved
## (Lab > Enemies > All enemies > enemy_too_heavy) is never thrown up.
func resist(def: ConditionDef) -> float:
	if body is Fighter:
		var fd := (body as Fighter).def
		if def.launch > 0.0 and (body as Fighter).push.heaviness() >= Fighter.too_heavy:
			return 0.0
		return float(fd.condition_resist.get(def, 1.0)) if fd != null else 1.0
	return 1.0


## How strong conditions are on this body (damage, time).
func strength() -> float:
	if body is Fighter:
		var fd := (body as Fighter).def
		return tier_strength[clampi(fd.tier, 0, tier_strength.size() - 1)] * fd.condition_strength
	if body is Player:
		return on_you
	return 1.0


# ---------------------------------------------------------------- inside

func _physics_process(delta: float) -> void:
	for d: ConditionDef in meters.keys():
		meters[d] = float(meters[d]) - d.drain * delta
		if float(meters[d]) <= 0.0:
			meters.erase(d)
	if not meters.is_empty() or _meters_shown:
		_show_meters()
	if _glowing:
		_show_glow()
	if not active.is_empty():
		_run_down(delta)
	if meters.is_empty() and active.is_empty():
		set_physics_process(false)


## What's on runs out, and hurts.
func _run_down(delta: float) -> void:
	var floor_now := _on_floor()
	var dashing := body is Player and (body as Player).is_dashing()
	var dps := 0.0
	var by: WeakRef = null   # (whose damage it is: of what hurts it now, the last one somebody started)
	for d: ConditionDef in active.keys():
		if not active.has(d):   # (another one ending took it along)
			continue
		var a := active[d]
		a.lasted += delta
		a.left -= delta
		if (d.ends_on_landing and a.lasted > 0.2 and floor_now) or (d.dash_clears and dashing) or a.left <= 0.0:
			remove(d)
			continue
		if d.damage_per_s > 0.0:
			dps += d.damage_per_s * a.strength * float(a.stacks)
			if a.by != null:
				by = a.by
	if dps <= 0.0:
		_dot = 0.0
		_dot_t = 0.0
		return
	_dot += dps * delta
	_dot_t += delta
	if _dot_t >= DOT_EVERY:
		var amount := _dot
		_dot = 0.0
		_dot_t = 0.0
		hurt(amount, _dot_name(), false, by.get_ref() as Node if by != null else null)


## The name of what's hurting it over time (the burning one with the most damage).
func _dot_name() -> String:
	var best: ConditionDef = null
	for d: ConditionDef in active:
		if d.damage_per_s > 0.0 and (best == null or d.damage_per_s > best.damage_per_s):
			best = d
	return best.label().to_lower() if best != null else "condition"


## Hurt the body by a condition or reaction (not a hit you can dodge or block).
func hurt(amount: float, what: String, crit: bool, by: Node) -> void:
	if amount <= 0.0 or _dead() or not is_instance_valid(body):
		return
	var h := HitInfo.make(amount, Vector3.ZERO, what, HitInfo.UNDODGEABLE | HitInfo.UNBLOCKABLE, PackedStringArray(["condition"]))
	h.kind = &"condition"
	h.posture = 0.0
	h.at = Combat.center(body)
	h.soft = true
	h.by = by
	h.crit = crit
	if body.has_method("receive_hit"):
		body.call("receive_hit", h)


## Starting `def` on the body: a throw, a cut wind-up, a stop.
func _on_start(def: ConditionDef, s: float) -> void:
	if body is Fighter:
		var f := body as Fighter
		if def.launch > 0.0:
			f.push.lift(def.launch * clampf(s, 0.3, 1.0))
		if def.stops_acting or def.launch > 0.0 and def.ends_on_landing:
			f.condition_hold()
		elif def.cuts_windup:
			if f.condition_interrupt() and def.waits_for_windup:
				remove.call_deferred(def)   # (it did its cut: nothing left to wait for)
	elif body is Player:
		var p := body as Player
		if def.launch > 0.0:
			p.launch(Vector3(p.velocity.x, def.launch * clampf(s, 0.3, 1.0), p.velocity.z))


func _recalc() -> void:
	var sp := 1.0
	var tk := 1.0
	var po := 1.0
	var acting_now := true
	var holds := false
	var no_heal := false
	for d: ConditionDef in active:
		var stacks := float(active[d].stacks)
		sp *= pow(d.speed_mult, stacks)
		tk *= pow(d.damage_taken_mult, stacks)
		po *= pow(d.posture_taken_mult, stacks)
		if d.stops_acting or d.launch > 0.0 and d.ends_on_landing:
			acting_now = false
		holds = holds or d.holds_posture
		no_heal = no_heal or d.blocks_heal
	_speed = 0.0 if not acting_now and body is Player else maxf(sp, speed_floor)
	_taken = minf(tk, taken_cap)
	_posture = minf(po, taken_cap)
	_acting = acting_now
	_holds = holds
	_no_heal = no_heal
	if look != null and is_instance_valid(look):
		look.show_list(shown())
	_show_glow()
	_show_meters()
	changed.emit()


func _dead() -> bool:
	if not is_instance_valid(body):
		return true
	if body is Fighter:
		var f := body as Fighter
		return f.health == null or f.health.is_dead
	var hp: Variant = body.get("health")
	return hp is float and float(hp) <= 0.0


func _on_floor() -> bool:
	if body is Fighter:   # (its mover says: a flyer flying counts as down, landed)
		return not (body as Fighter).in_air()
	return body is CharacterBody3D and (body as CharacterBody3D).is_on_floor()


## The body glows its strongest glowing condition's colour, fading as its time runs out (ConditionDef.glow).
func _show_glow() -> void:
	var f := body as Fighter
	if f == null or f.feel == null:
		return
	var best: ConditionDef = null
	for d: ConditionDef in active:
		if d.glow > 0.0 and (best == null or d.priority > best.priority):
			best = d
	if best == null and not _glowing:
		return
	_glowing = best != null
	f.feel.mark_glow(Color(best.color, best.glow * lerpf(0.3, 1.0, left_frac(best))) if best != null else Color(0, 0, 0, 0))


## The look shows each meter filling (show_meters): what's building up on it, how far.
func _show_meters() -> void:
	if look == null or not is_instance_valid(look):
		return
	var fills := {}
	if show_meters:
		for d: ConditionDef in meters:
			if not active.has(d):
				fills[d] = filled(d)
	for d: ConditionDef in active:
		if d.glow > 0.0:   # (its time running out)
			fills[d] = left_frac(d)
	look.show_meters(fills)
	_meters_shown = not fills.is_empty()
