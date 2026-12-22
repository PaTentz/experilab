class_name FighterGuard
extends RefCounted
## A fighter's guard, and what your hits on it are worth (Fighter.guard): hit it without having earned it and it's a scratch, and after a
## few of those its blade goes up and meets the next one; answer an attack of its right and it lies open, and your cut into that goes deep.
## It knocks your hook away too. All of it by its FighterDef (guards_after, unearned_damage, deep_cut, parries_hook...): off unless set.

const JUST_CUT := 0.5   ## your cut counts as you attacking it for this long, seconds
const ONE_HIT := 0.15   ## hits of yours this close together (seconds) count as one: a burst of shots, a shotgun's pellets
const GOES_THROUGH: Array[String] = ["explosive", "slam", "spare", "rip", "parry"]   ## what a raised blade doesn't stop: a blast, a slam from above, what you send back

var f: Fighter
var _raised := false        # its blade is up (Fighter.guard_up..guard_down)
var _unearned := 0          # hits of yours it didn't have to take, lately
var _unearned_at := -100.0
var _by_blade := false      # the last of them was a blade or a fist, not a shot
var _sent_at := -100.0      # when it last sent something of yours back
var _deep_done := true      # your cut into this opening landed
var _calm := 0.0            # how long you haven't come at its raised blade


func _init(of: Fighter) -> void:
	f = of


## Its guard move's animation lifts its blade, and lets it down again.
func raise(up: bool) -> void:
	_raised = up


## It starts this move.
func begin(m: MoveDef) -> void:
	_raised = false
	if m.id == f.def.guard_move:   # (what it guards for is used up: one guard, then you have to cut it again)
		_unearned = 0


## Is its guard up now?
func is_up() -> bool:
	return _raised and f.situation == &"move" and f.move != null and f.move.id == f.def.guard_move


## You keep hitting it without having earned it: its guard goes up, with this move (null: no need to).
func wanted() -> MoveDef:
	if f.def.guards_after <= 0 or _unearned < f.def.guards_after or f.clock - _unearned_at > f.def.guards_within or not f.target_alive():
		return null
	var m := f.move_by_id(f.def.guard_move)
	if _by_blade and not _you_come_at_it() and f.clock - _unearned_at > JUST_CUT:   # (nobody is attacking it)
		return null
	if m == null or f.blocked.has(m.id) or f.distance() > (f.def.guards_near if _by_blade else m.max_range) or not f.has_animation(m.id):
		return null
	return m


## You stepped back from its raised blade, or you just stand there: it drops it and comes for you.
func tick(delta: float) -> void:
	if not is_up() or not _by_blade:
		_calm = 0.0
		return
	_calm = 0.0 if _you_come_at_it() else _calm + delta
	if f.distance() <= f.def.guards_near + 1.5 and _calm < f.def.guard_patience:
		return
	f.cancel_move()
	f.rest_for(0.0)
	f.back_to_it()


# Does it see you coming at it with a blade: running or dashing at it, swinging? (Seen from outside, like everything it reads.)
func _you_come_at_it() -> bool:
	if not f.target is Player:
		return true
	var reader := ThreatReader.find(f.get_tree())
	return reader == null or reader.read(f) & (ThreatReader.CLOSING | ThreatReader.DASH | ThreatReader.SWING) != 0


## Does its guard meet this? Blades, fists and shots, from in front.
func meets(hit: HitInfo) -> bool:
	if not is_up() or hit.soft or hit.kind == &"hazard" or hit.kind == &"condition" or hit.kind == &"parry":
		return false
	for t in GOES_THROUGH:
		if hit.has(t):
			return false
	var to := -hit.from_dir
	if hit.has("melee") and hit.by is Node3D:
		to = (hit.by as Node3D).global_position - f.global_position
	to.y = 0.0
	return to.length() < 0.1 or to.normalized().dot(-f.global_basis.z) > -0.1


## Caught on its blade: nothing lands. A blade gets a swing back (FighterDef.guard_answer), a shot comes back (guard_sends).
func catches(hit: HitInfo) -> HitResult:
	var r := HitResult.new()
	r.armored = true
	r.warded = true
	_unearned = 0
	var way := _clash(hit.at, f.target is Node3D, 1.8, 22)
	if hit.has("melee"):
		_raised = false
		var m := f.move_by_id(f.def.guard_answer)
		if m != null:
			f.start_move.call_deferred(m)
	elif f.def.guard_sends != null and f.clock - _sent_at > 0.1 and f.target != null and is_instance_valid(f.target):
		_sent_at = f.clock
		Volley.start(f.def.guard_sends, f, null, f.target, f.arena, hit.at + way * 0.4, way, f.get_parent())
	f.guarded.emit(hit)
	return r


# Steel on steel at `at`, sparks toward you. Which way that is.
func _clash(at: Vector3, you_are_there: bool, size: float, sparks: int) -> Vector3:
	var way := (f.target.global_position + Vector3.UP * 1.2 - at).normalized() if you_are_there else -f.global_basis.z
	Fx.impact(at, Color(1.0, 0.95, 0.85), size)
	Fx.spray(Fx.parry_sparks, at, way, [Color.WHITE, Color(1.0, 0.8, 0.45)], 1.0, sparks)
	Sfx.play("sword_clang", at)
	return way


# ---------------------------------------------------------------- your hook

## Would it knock your hook away now?
func would_parry_hook() -> bool:
	return f.def.parries_hook and not earned() and not f.health.is_dead


## Your hook is there: it knocks it away (true), or the hook catches (false).
func parry_hook(at: Vector3) -> bool:
	if not would_parry_hook():
		return false
	if f.situation == &"idle" or f.situation == &"home":
		f.notice()
	_clash(at, f.target != null and is_instance_valid(f.target), 1.6, 18)
	f.hook_parried.emit(at)
	return true


# ---------------------------------------------------------------- what your hits are worth

## You gave its attack the right answer and it lies open: a parry, or a shot of its own sent back on time (a dodge only saves you).
func earned() -> bool:
	return f.is_down() or f.situation == &"broken" or f.situation == &"held"


## What a hit of yours is worth now: deep into an opening you earned, else a scratch.
func weigh(hit: HitInfo, r: HitResult) -> void:
	if hit.soft or hit.has("spare") or hit.kind == &"parry" or hit.has("parry"):
		return
	if earned() and not (f.is_down() and _deep_done):
		if f.is_down() and f.def.deep_cut > 0.0 and (hit.has("melee") or hit.has("rip")):
			_deep_done = true
			r.damage = maxf(r.damage, f.def.deep_cut)
			r.crit = true
			r.heals = f.def.deep_cut_heals
			f.open_no_longer_than(0.35)   # (it's on its feet again)
			f.cut_deep.emit(hit)
		return
	if f.def.unearned_damage < 1.0:
		r.damage *= f.def.unearned_damage
		r.scratch = f.def.scratches_dont_heal
		r.armored = true
		r.crit = false
	if f.clock - _unearned_at > f.def.guards_within:
		_unearned = 0
	if f.clock - _unearned_at > ONE_HIT:
		if f.pair != null:
			f.pair.scratched(f)
		_unearned += 1
		_unearned_at = f.clock
		_by_blade = hit.has("melee")


## You opened it (FighterDef.opens_for): what it has in the air and in the floor is gone, so this moment is yours.
func opened() -> void:
	_deep_done = false
	_unearned = 0
	for s: Shot in f.get_tree().get_nodes_in_group("shots"):
		if s.shooter == f and not s.is_parried:
			s.absorb()
	for s: FloorStab in f.get_tree().get_nodes_in_group("floor_stabs"):
		if s.shooter == f:
			s.queue_free()
	for s: CutSlit in f.get_tree().get_nodes_in_group("cut_slits"):
		if s.shooter == f:
			s.put_out()
	f.opened.emit()
