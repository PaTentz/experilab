class_name TenpinRolls
extends Node
## What makes a dead Tenpin a pin: it goes on turning over as it flies, clacks on everything it hits, chips fly off it, and at last it rolls out. Cut in two, each half
## rolls as well, and what still stands there falls over. How it sounds is set on its rig ("Dead, it rolls"); how far it's thrown and how much of its speed it keeps
## (Bounce) is its Punch kill and its Dead body.

const FINDS := 1.5       ## its dead body is there within this (seconds), or there is none
const TURNS_ON := 0.35   ## how fast its turning dies away (a dead body's is 2.5: it would hang there stiff)
const SLOW := 1.6        ## slower than this it comes to rest (metres per second)
const HARD := 2.5        ## a hit that takes this much of its speed is one you hear (metres per second)
const ONCE := 0.07       ## seconds before the next one
const UPRIGHT := 0.8     ## a dead piece this upright still stands (1 = dead straight)
const STANDS := 0.08     ## ...for this long at the most (seconds), then it falls over
const KEELS := 6.0       ## that fast (radians per second)
const FLAT := 0.5        ## less than this share as high as it's wide, a piece may lie on its foot: nobody takes that for a pin that stands

var _id := 0
var _dead: DeadBody
var _t := 0.0
var _quiet := 0.0
var _clack: SoundDef
var _chips := 0
var _colors: Array = []
var _was := {}           # DeadPiece -> how fast it went a step ago
var _rooms := {}         # DeadPiece -> the room it took when it was looked at last: a cut makes it another one
var _stood := {}         # DeadPiece -> how long it has stood there (seconds)
var _way := Vector3.FORWARD  # the way the hit that killed it went (flat)
var _kind := ""
var _snaps := Vector3.ZERO   # a shot did it: its neck breaks, and the head goes this way


func _init(rig: TenpinRig, of: Fighter) -> void:
	_id = of.get_instance_id()
	_kind = of.title
	_clack = rig.clack
	_chips = rig.chips
	_colors = of.feel.death_bits if of.feel != null else []
	var hit := of.death.last
	if hit != null and Vector2(hit.from_dir.x, hit.from_dir.z).length() > 0.01:
		_way = Vector3(hit.from_dir.x, 0.0, hit.from_dir.z).normalized()
	if hit != null and hit.cut == null and hit.throws == Vector3.ZERO and not hit.has("explosive"):
		_snaps = (hit.from_dir + Vector3.UP * 0.9) * rig.snaps_off
	process_physics_priority = 3   # (after its dead body's own step)


func _physics_process(delta: float) -> void:
	if _dead == null:
		_t += delta
		var it := DeadBodies.all.find_custom(func(b: DeadBody) -> bool: return b.was_alive == _id)
		if it >= 0:
			_dead = DeadBodies.all[it]
			reparent.call_deferred(_dead)
			if _snaps != Vector3.ZERO:
				_dead.loses("Head", _snaps, Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 18.0)
		elif _t > FINDS:
			queue_free()
		return
	_quiet -= delta
	for p in _dead.pieces:
		if not _was.has(p):
			_was[p] = p.linear_velocity
			_walks_over(p)
		if _rooms.get(p) != p.box:
			_rooms[p] = p.box
			_makes_round(p)
		_falls_over(p, delta)
		if p.freeze or p.sleeping:
			_was[p] = Vector3.ZERO
			continue
		var v := p.linear_velocity
		p.angular_damp = TURNS_ON if v.length() > SLOW else 2.5
		var was: Vector3 = _was[p]
		_was[p] = v
		var lost := (was - v).length()
		if lost > HARD and p.get_contact_count() > 0 and _quiet <= 0.0:
			_quiet = ONCE
			var loud := clampf(lost / 16.0, 0.15, 1.0)
			TenpinRig.clacks(_clack, p.middle(), loud, randf_range(0.85, 1.3))
			if lost > HARD * 2.5 and _chips > 0:
				Fx.throw_bits(p.middle(), (v - was).normalized(), roundi(_chips * loud), 5.0, _colors)


# Half a pin gets a box round it (DeadPiece.fit), and that would stand there like a crate: something round instead.
func _makes_round(p: DeadPiece) -> void:
	var size := p.box.size
	var wide := minf(size.x, size.z)
	if size.y < maxf(size.x, size.z) * FLAT or not p.get_children().any(func(c: Node) -> bool: return c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D):
		return
	var round_it := CapsuleShape3D.new()
	round_it.radius = wide * 0.5
	round_it.height = maxf(size.y, wide)
	p.fit(p.box, round_it, Transform3D(Basis.IDENTITY, p.box.get_center()))


# Dead, and it still stands among the living: over it goes, to the side it leans to.
func _falls_over(p: DeadPiece, delta: float) -> void:
	var up := p.global_basis.y
	if p.freeze or up.y < UPRIGHT or p.box.size.y < maxf(p.box.size.x, p.box.size.z) * FLAT or not (p.sleeping or p.get_contact_count() > 0):
		_stood.erase(p)
		return
	_stood[p] = _stood.get(p, 0.0) + delta
	if _stood[p] > STANDS:
		var lean := Vector3(up.x, 0.0, up.z)
		p.sleeping = false
		p.angular_velocity = Vector3.UP.cross(lean.normalized() if lean.length() > 0.05 else _way) * KEELS


# The living ones march over it: they don't kick it along (that would send it flying into the others).
func _walks_over(p: DeadPiece) -> void:
	for f in Fighters.all():
		if f.title == _kind:
			p.add_collision_exception_with(f)
