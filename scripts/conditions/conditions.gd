class_name Conditions
extends Node
## The conditions on one body (docs/conditions.md): a kit enemy or a player gets one of these
## (Fighter and Player add it themselves). Hits, shots, liquids, hazards and clouds build its
## meters up; a full meter starts that condition; conditions meeting each other (or a kind of
## hit) set off reactions. It knows no condition by name: everything comes from the files
## (ConditionDef, ReactionDef) in the book.
##
## Sleeps (no processing) while nothing is on and no meter is filling.

signal started(def: ConditionDef)
signal ended(def: ConditionDef)
signal reacted(r: ReactionDef)
signal changed   ## what it does to the body changed (speed, can act...)

const DOT_EVERY := 0.5   ## seconds between damage ticks (one number, not a stream)

# The Lab's Conditions tab sets these (one value for every body).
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

var body: Node3D
var meters := {}   ## ConditionDef -> how full its meter is
## ConditionDef -> {"left": seconds, "stacks": n, "strength": 0..1+, "by": WeakRef or null, "t": seconds on}
var active := {}
var look: ConditionLook   ## its look on the body (none on your own player: you see the HUD)

var _speed := 1.0
var _taken := 1.0
var _posture := 1.0
var _acting := true
var _holds := false
var _no_heal := false
var _control_count := 0
var _control_last := -100.0
var _control_rest_until := -100.0
var _react_at := {}   ## ReactionDef -> when it last went off here
var _dot := 0.0
var _dot_t := 0.0
var _dot_by: WeakRef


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


## How much more a hit hurts it now. With the hit: less what its own weapon put on
## (ConditionDef.other_weapons_only).
func damage_taken_mult(hit: HitInfo = null) -> float:
	if hit == null or hit.weapon == &"":
		return _taken
	var tk := 1.0
	for d: ConditionDef in active:
		var e: Dictionary = active[d]
		if not (d.other_weapons_only and StringName(e.get("weapon", &"")) == hit.weapon):
			tk *= pow(d.damage_taken_mult, float(e["stacks"]))
	return minf(tk, taken_cap)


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
	return float((active[def] as Dictionary)["left"]) if active.has(def) else 0.0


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
	_from = hit.weapon
	for d: Variant in hit.build:
		if d is ConditionDef:
			build(d, float(hit.build[d]), hit.by)
	_from = &""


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
	var now := _now()
	if def.control and now < _control_rest_until:
		return
	var s := (1.0 if def.full_time_on_all and body is Fighter else strength()) * strength_mult * (own_reactions if body is Player and by is Player else 1.0)
	var time := def.duration * maxf(s, 0.1)
	if active.has(def):
		var e: Dictionary = active[def]
		match def.stacking:
			ConditionDef.Stack.KEEP:
				return
			ConditionDef.Stack.ADD:
				e["stacks"] = mini(int(e["stacks"]) + 1, def.max_stacks)
		e["left"] = maxf(float(e["left"]), time)
		e["total"] = maxf(float(e.get("total", time)), float(e["left"]))
		e["strength"] = maxf(float(e["strength"]), s)
		e["weapon"] = _from
		if by != null:
			e["by"] = weakref(by)
		_recalc()
		return
	if def.control:
		if now - _control_last > control_window:
			_control_count = 0
		_control_count += 1
		_control_last = now
		if _control_count >= control_limit:
			_control_rest_until = now + time + control_rest
			_control_count = 0
	active[def] = {"left": time, "total": time, "stacks": 1, "strength": s, "by": weakref(by) if by != null else null, "t": 0.0, "weapon": _from}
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
		m *= 1.0 + control_grow * float(_control_count)
	return m


## 0 = immune, 0.5 = resistant, 1 = normal, 2 = weak (the enemy's file). One too heavy to be moved
## (Lab > All enemies > enemy_too_heavy) is never thrown up.
func resist(def: ConditionDef) -> float:
	if body is Fighter:
		var fd := (body as Fighter).def
		if def.launch > 0.0 and (body as Fighter).heaviness() >= Fighter.too_heavy:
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
		var floor_now := _on_floor()
		var dashing := body is Player and (body as Player).is_dashing()
		var dps := 0.0
		for d: ConditionDef in active.keys():
			var e: Dictionary = active[d]
			e["t"] = float(e["t"]) + delta
			e["left"] = float(e["left"]) - delta
			if d.ends_on_landing and float(e["t"]) > 0.2 and floor_now:
				e["left"] = 0.0
			if d.dash_clears and dashing:
				e["left"] = 0.0
			if float(e["left"]) <= 0.0:
				remove(d)
				continue
			if d.damage_per_s > 0.0:
				dps += d.damage_per_s * float(e["strength"]) * float(e["stacks"])
				if e["by"] != null:
					_dot_by = e["by"]
		if dps > 0.0:
			_dot += dps * delta
			_dot_t += delta
			if _dot_t >= DOT_EVERY:
				_dot_t = 0.0
				var amount := _dot
				_dot = 0.0
				_hurt(amount, _dot_name(), false, _dot_by.get_ref() as Node if _dot_by != null else null)
		else:
			_dot = 0.0
			_dot_t = 0.0
	if meters.is_empty() and active.is_empty():
		set_physics_process(false)


## The name of what's hurting it over time (the burning one with the most damage).
func _dot_name() -> String:
	var best: ConditionDef = null
	for d: ConditionDef in active:
		if d.damage_per_s > 0.0 and (best == null or d.damage_per_s > best.damage_per_s):
			best = d
	return best.label().to_lower() if best != null else "condition"


func _react(r: ReactionDef, hit: HitInfo, depth: int) -> float:
	var now := _now()
	if now - float(_react_at.get(r, -100.0)) < reaction_rest:
		return 1.0
	_react_at[r] = now
	var by: Node = hit.by if hit != null else _by(r.meets if r.meets != null else r.has)
	if by == null:
		by = _by(r.has)
	if hit != null and r.crit:   # (the hit that set it off shows as a critical)
		hit.crit = true
	if r.removes_has:
		remove(r.has)
	if r.removes_meets and r.meets != null:
		remove(r.meets)
	var at := Combat.center(body)
	var s := strength() * (own_reactions if body is Player and by is Player else 1.0)
	if r.damage > 0.0:
		_hurt(r.damage * s, r.label().to_lower(), r.crit, by)
	if r.posture > 0.0 and body is Fighter and (body as Fighter).posture != null:
		(body as Fighter).posture.push(r.posture, PackedStringArray(["condition"]))
	if r.adds != null and not _dead():
		apply(r.adds, by, 1.0, depth)
	if r.radius > 0.0 and depth < chain_depth:
		for o in near(at, r.radius):
			if o == self or (r.reaches_with != null and not o.has(r.reaches_with)):
				continue
			if r.reaches_give != null:
				o.apply(r.reaches_give, by, 1.0, depth + 1)
			if r.reach_damage > 0.0:
				var os := o.strength() * (own_reactions if o.body is Player and by is Player else 1.0)
				o._hurt(r.reach_damage * os, r.label().to_lower(), false, by)
			if r.radius > 0.0:
				Fx.tracer(at, Combat.center(o.body), r.color, 2.0, 0.12)
	if r.leave != "" and ResourceLoader.exists(r.leave):
		var ps := load(r.leave) as PackedScene
		var n := ps.instantiate() if ps != null else null
		if n is Node3D:
			var w: Node = body.get_parent() if body.get_parent() is Node3D else Fx.world()   # (in the level: it pauses with it)
			if w != null:
				w.add_child(n)
				(n as Node3D).global_position = _ground(at)
				if n is ConditionCloud:
					(n as ConditionCloud).by = by
	if r.word != "":
		Fx.word(at + Vector3.UP * 0.9, r.word, r.color)
	if r.burst:
		Fx.shockwave(at, r.radius if r.radius > 0.0 else 1.5, r.color)
	if r.sound != "":
		Sfx.play(r.sound, at)
	reacted.emit(r)
	return r.hit_mult


## Hurt the body by a condition or reaction (not a hit you can dodge or block).
func _hurt(amount: float, what: String, crit: bool, by: Node) -> void:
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
			f.lift(def.launch * clampf(s, 0.3, 1.0))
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
		var stacks := float((active[d] as Dictionary)["stacks"])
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


func _by(def: ConditionDef) -> Node:
	if def == null or not active.has(def):
		return null
	var w: Variant = (active[def] as Dictionary)["by"]
	return (w as WeakRef).get_ref() as Node if w is WeakRef else null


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


## The floor under `at` (clouds sit on it), or `at` if there's none close.
func _ground(at: Vector3) -> Vector3:
	var space := body.get_world_3d().direct_space_state if is_instance_valid(body) and body.is_inside_tree() else null
	if space == null:
		return at
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 6.0, 1)
	q.exclude = [body.get_rid()] if body is CollisionObject3D else []
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else at


func _now() -> float:
	return Fx.now()   # (real seconds in the game, frame time in tests)


## How much of `def`'s time is left, 1 (just started) .. 0.
func left_frac(def: ConditionDef) -> float:
	if not active.has(def):
		return 0.0
	var e: Dictionary = active[def]
	return clampf(float(e["left"]) / maxf(float(e.get("total", 1.0)), 0.01), 0.0, 1.0)


var _meters_shown := false
var _glowing := false
var _from := &""   ## the weapon of the hit building now ("" = none)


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
