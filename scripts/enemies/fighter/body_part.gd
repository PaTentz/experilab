@tool
class_name BodyPart
extends Area3D
## A part of a fighter's body your hits can land on (docs/boss_kit.md, 4): a head, a weak
## spot, an armoured plate, a limb that breaks. Put one under the fighter (on the bone or
## node it belongs to, so it follows the animation), give it a CollisionShape3D child that
## covers that part of the body. Where one of your hits lands decides the part; no part
## there = a plain hit. It never blocks or detects anything by itself.
##
## A part answers what your hit IS (its tags: "precise", "explosive", "melee"...), never
## which weapon it was, so new weapons work on every part from day one.

signal broken(part: BodyPart)

enum Kind { NORMAL, WEAK, ARMOUR }

## Normal, a weak spot (shown as one: the critical marker) or armour (the armour marker).
@export var kind := Kind.NORMAL
## Damage taken here, times this (2 = double, 0.3 = most of it bounces off).
@export var damage_mult := 1.0
## Per tag: more or less on top (a tag on the hit that's in here multiplies again).
## "precise": 1.5 = a sniper or rail does 50% more here; "explosive": 3 = armour that cracks
## from explosions; "melee": 0.5 = blades glance off.
@export var tag_mults: Dictionary[String, float] = {}
## Your weapon's head bonus applies here (a critical): a head, an eye.
@export var crit := false
## How much a hit here pushes its posture, times this (a weak spot can stagger faster).
@export var posture_mult := 1.0
## Your shots can hit it even where it sticks out of the body (an arm, a tail). Off: only hits
## on the body itself count for it.
@export var shootable := true

## This much damage here (after its multipliers, all your hits added up) during one move that can be
## knocked (MoveDef knock_down) drops it. Less = easy to drop; 0 = never.
@export var knock_at := 0.0

@export_group("Breaking")
## It can be broken off: past break_health it's gone and takes moves with it.
@export var breakable := false
## How much damage breaks it (what's dealt here, after its multipliers).
@export var break_health := 5.0
## Only hits with one of these tags wear it down ("explosive": only explosions crack it).
## Empty = any hit.
@export var break_tags := PackedStringArray()
## The moves it can't do any more once this is broken (an arm gone: no more swipes).
@export var removes_moves: Array[StringName] = []
## What disappears when it breaks (the arm's model); empty = nothing.
@export var hides: Array[NodePath] = []
## Below this much of its break health left, cracks show on it (and on what it hides): it's
## about to go. 0 = never.
@export_range(0.0, 1.0) var cracks_at := 0.4
## Breaking it drops it: it falls from where it is and lies open for this many seconds. 0 = it doesn't.
@export var drops_it := 0.0
## Seconds until it's whole again after it broke. 0 = never.
@export var grows_back := 0.0

var part_health := 0.0
var is_broken := false
var _box: PartBox
var _crack: ShaderMaterial


## Its box for your shots (invalid when it isn't shootable).
func box_rid() -> RID:
	return _box.get_rid() if is_instance_valid(_box) else RID()


func _ready() -> void:
	if Engine.is_editor_hint():   # (a @tool only so the Inspector can offer the known tags)
		return
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0
	part_health = break_health
	if shootable:
		_box = PartBox.new()
		_box.name = "PartBox"
		_box.collision_layer = Layers.PARTS
		_box.collision_mask = 0
		var f := get_parent()
		while f != null and not f.has_method("part_at"):
			f = f.get_parent()
		_box.fighter = f
		for c in get_children():
			if c is CollisionShape3D:
				var cs := CollisionShape3D.new()
				cs.shape = (c as CollisionShape3D).shape
				cs.transform = (c as CollisionShape3D).transform
				_box.add_child(cs)
		add_child(_box)


## Shots stop (or start) finding it (it broke, the fighter died).
func set_shootable(on: bool) -> void:
	if _box != null:
		_box.collision_layer = Layers.PARTS if on else 0


## The shapes your shots find, in the order of its own (a part that changes its shape keeps both the same).
func box_shapes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	if _box != null:
		for c in _box.get_children():
			out.append(c as CollisionShape3D)
	return out


## How much a hit with these tags is multiplied by here.
func mult_for(tags: PackedStringArray) -> float:
	var m := damage_mult
	for t: String in tags:
		if tag_mults.has(t):
			m *= tag_mults[t]
	return m


## How far `at` is from this part's surface (negative = inside), metres. INF if it has no shape.
## Where it is, roughly, as [centre, radius] (its first shape): for aiming at it (the threat
## reader's "aiming at its weak spot", the debug view). Empty when it has no shape.
func spot() -> Array:
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var s := cs.shape
		var r := 0.3
		if s is SphereShape3D:
			r = (s as SphereShape3D).radius
		elif s is BoxShape3D:
			var b := (s as BoxShape3D).size * 0.5
			r = maxf(b.x, maxf(b.y, b.z))
		elif s is CapsuleShape3D:
			r = maxf((s as CapsuleShape3D).radius, (s as CapsuleShape3D).height * 0.5)
		elif s is CylinderShape3D:
			r = maxf((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5)
		return [cs.global_position, r]
	return []


func distance_to(at: Vector3) -> float:
	var best := INF
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var local := cs.global_transform.affine_inverse() * at
		var s := cs.shape
		var d := INF
		if s is SphereShape3D:
			d = local.length() - (s as SphereShape3D).radius
		elif s is BoxShape3D:
			var q := local.abs() - (s as BoxShape3D).size * 0.5
			d = Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
		elif s is CapsuleShape3D:
			var cap := s as CapsuleShape3D
			var half := maxf(cap.height * 0.5 - cap.radius, 0.0)
			d = Vector3(local.x, local.y - clampf(local.y, -half, half), local.z).length() - cap.radius
		elif s is CylinderShape3D:
			var cyl := s as CylinderShape3D
			var r := Vector2(local.x, local.z).length() - cyl.radius
			var h := absf(local.y) - cyl.height * 0.5
			d = Vector2(maxf(r, 0.0), maxf(h, 0.0)).length() + minf(maxf(r, h), 0.0)
		best = minf(best, d)
	return best


var _knock := 0.0   # (the damage dealt here since its move began: knock_at)


## A new move: what you dealt here before doesn't count any more.
func forget_knocks() -> void:
	_knock = 0.0


## A hit dealt `amount` here during a move that can be knocked: enough by now (knock_at)?
func knocks(amount: float) -> bool:
	if knock_at <= 0.0 or is_broken:
		return false
	_knock += amount
	return _knock >= knock_at


## A hit dealt `amount` here: wears it down if it's breakable and the hit's tags count.
## True if this hit broke it.
func wear(amount: float, tags: PackedStringArray) -> bool:
	if not breakable or is_broken:
		return false
	if not break_tags.is_empty() and not Array(break_tags).any(func(t: String) -> bool: return tags.has(t)):
		return false
	part_health -= amount
	if part_health > 0.0:
		_show_cracks()
		return false
	is_broken = true
	_set_crack_overlay(null)
	for p in hides:
		var n := get_node_or_null(p) as Node3D
		if n != null:
			n.visible = false
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = true   # (hits there land on the body now)
	set_shootable(false)
	if grows_back > 0.0:
		get_tree().create_timer(grows_back, false).timeout.connect(mend)
	broken.emit(self)
	return true


## Whole again (grows_back).
func mend() -> void:
	if not is_broken:
		return
	is_broken = false
	part_health = break_health
	for p in hides:
		var n := get_node_or_null(p) as Node3D
		if n != null:
			n.visible = true
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = false
	set_shootable(true)


## How cracked it looks now (0 = whole, 1 = about to break).
func crack_amount() -> float:
	if not breakable or is_broken or cracks_at <= 0.0:
		return 0.0
	var left := part_health / maxf(break_health, 0.001)
	return clampf((cracks_at - left) / cracks_at, 0.0, 1.0) if left < cracks_at else 0.0


func _show_cracks() -> void:
	var a := crack_amount()
	if a <= 0.0:
		return
	if _crack == null:
		_crack = ShaderMaterial.new()
		_crack.shader = preload("res://assets/shaders/crack.gdshader")
		_set_crack_overlay(_crack)
	_crack.set_shader_parameter("amount", 0.35 + 0.65 * a)


## The meshes that crack: its own and those it hides.
func _crack_meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var roots: Array[Node] = [self]
	for p in hides:
		var n := get_node_or_null(p)
		if n != null:
			roots.append(n)
	for r in roots:
		if r is MeshInstance3D:
			out.append(r as MeshInstance3D)
		for m in r.find_children("*", "MeshInstance3D", true, false):
			out.append(m as MeshInstance3D)
	return out


func _set_crack_overlay(mat: Material) -> void:
	if mat == null and _crack == null:
		return
	for m in _crack_meshes():
		m.set_meta("kit_overlay", mat)   # (what a Feel flash goes back to)
		m.material_overlay = mat


func _validate_property(property: Dictionary) -> void:
	if Engine.is_editor_hint() and property["name"] in ["tag_mults", "break_tags"]:
		TagBook.suggest_hit_tags(property)
