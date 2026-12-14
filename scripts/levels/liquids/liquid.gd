@tool
class_name Liquid
extends Node3D
## A body of liquid in a level (docs/liquids.md): water you swim in, lava that burns you...
## What it IS comes from its kind (LiquidKind, res://resources/liquids/): swim or stand on it,
## how it hurts, how it looks. Where it is comes from here: x/z rectangles (from its position),
## its surface `top`, and how deep it goes. Drop scenes/liquids/water.tscn or lava.tscn into a
## level and size it in the Inspector; you see it in the editor.
## Water doesn't bring a basin: build the pool round it with pieces (its floor and walls).
## Lava brings its own floor at its surface, outside the level's geometry, so the hook still
## catches it and enemies' paths leave it out. Deep water is left out of their paths too
## (walkers_go_round). Things falling in splash (you hear it); hurting kinds hurt you and
## enemies alike, and the HUD says the kind's warning while you're in it.
## Lab > Liquids: hurting on/off, damage, whether enemies get hurt, splashes.

const GROUP := "liquids"
const WATER := preload("res://resources/liquids/water.tres")
const LAVA := preload("res://resources/liquids/lava.tres")

signal player_burned   ## a hurting liquid just hurt you

@export var on := true   ## liquids that hurt (lava) hurt (off: they still hold you up and look the same)
@export_range(0.0, 4.0, 0.05) var damage_scale := 1.0   ## every liquid's damage times this (0.5 = half)
@export var hurts_enemies := true   ## hurting liquids hurt enemies too (lure them in)
@export var splashes := true        ## falling in throws up a splash and makes a sound

@export_group("Placed")
## What it is (water, lava, or a kind of your own: res://resources/liquids/).
@export var kind: LiquidKind = WATER:
	set(v):
		kind = v
		_preview()
## Its area, as x/z rectangles from its position (an L-shaped pool = two rectangles). Turn
## the node round the vertical to turn it all (only that: no tilting, no scale).
@export var rects: Array[Rect2] = [Rect2(-4, -4, 8, 8)]:
	set(v):
		rects = v
		_preview()
## Its surface height (from its position).
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var top := 0.0:
	set(v):
		top = v
		_preview()
## How deep it goes under the surface (for swimming kinds: at least down to the pool's
## floor; deeper does no harm).
@export_custom(PROPERTY_HINT_RANGE, "0.1,100,0.1,or_greater,suffix:m") var depth := 2.0:
	set(v):
		depth = v
		_preview()
## Enemies' paths go round it (off: they wade straight through, like a puddle). Only for
## swimming kinds deeper than a walker's waist; lava is always left out.
@export var walkers_go_round := true
@export_group("")

static var _all: Array[Liquid] = []

var floor_body: StaticBody3D   ## (kinds you stand on) its floor at the surface
var surfaces: Array[MeshInstance3D] = []
var embers: Array[GPUParticles3D] = []
var hurts_dealt := 0
var splashes_made := 0
var _cd := {}          # instance id -> seconds until it can hurt that one again
var _inside := {}      # enemy instance id -> true while in it (for their splashes)


func _enter_tree() -> void:
	if not Engine.is_editor_hint() and not _all.has(self):
		_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)
	if Engine.is_editor_hint():
		return
	if Look.lava_look_changed.is_connected(_restyle):
		Look.lava_look_changed.disconnect(_restyle)


func _ready() -> void:
	if Engine.is_editor_hint():
		_preview()
		return
	add_to_group(GROUP)
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	if kind == null:
		kind = WATER
	if kind.hurts():
		add_to_group("lava")   # (the HUD's warning reads danger_under_player)
	if not kind.swim:
		floor_body = StaticBody3D.new()
		floor_body.name = "Floor"
		add_child(floor_body)
	for r in rects:
		var c := r.get_center()
		if floor_body != null:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(r.size.x, 1.0, r.size.y)
			cs.shape = box
			cs.position = Vector3(c.x, top - 0.5, c.y)
			floor_body.add_child(cs)
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = r.size
		mi.mesh = plane
		mi.position = Vector3(c.x, top + (0.02 if floor_body != null else 0.0), c.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		surfaces.append(mi)
		if kind.sparks:
			embers.append(_make_embers(r))
	if kind.material == null:
		Look.lava_look_changed.connect(_restyle)
	_restyle()


# ---------------------------------------------------------------- where it is

## Every liquid in the game right now.
static func all() -> Array[Liquid]:
	return _all


## The liquid whose surface is over `p` with `p` under it (or at most `above` metres over
## it), or null. (Feet in the water: this pool.)
static func under(p: Vector3, above := 0.0) -> Liquid:
	for l in _all:
		if l.is_inside_tree() and l.contains(p):
			var y := l.surface_y()
			if p.y <= y + above and p.y >= y - l.depth - 0.5:
				return l
	return null


## How fast something standing at `p` walks here: 1 on dry land, down to the kind's
## wade_speed at chest height (1.3 m) in a swimming kind. (Players and enemies alike;
## `who` given: 1 when that liquid doesn't affect it.)
static func wade_mult(p: Vector3, who: Node = null) -> float:
	var l := under(p)
	if l == null or not l.kind.swim or (who != null and not affects(who, l)):
		return 1.0
	var deep := l.surface_y() - p.y
	return lerpf(1.0, l.kind.wade_speed, clampf((deep - 0.3) / 1.0, 0.0, 1.0))


## Does liquid `l` do anything to `n` (hurt it, slow it, float it)? Everything it is in,
## except an enemy whose data lists the kind under unaffected_by (FighterDef).
static func affects(n: Node, l: Liquid) -> bool:
	return not unaffected(n, l.kind)


## Is `n` an enemy whose data lists this kind under unaffected_by?
static func unaffected(n: Node, k: LiquidKind) -> bool:
	var d: Variant = n.get("def") if n != null else null
	if not (d is FighterDef):
		return false
	for u: LiquidKind in (d as FighterDef).unaffected_by:
		if k.is_kind(u):
			return true
	return false


## Is this point over its area (x/z only; turned round the vertical with the node, like its
## surfaces).
func contains(p: Vector3) -> bool:
	var q := _flat_inv() * p
	for r in rects:
		if r.has_point(Vector2(q.x, q.z)):
			return true
	return false


## Its surface height in the world.
## Its turn (flat) and place, inverted: worked out once a physics tick (asked for every
## enemy and player around it).
func _flat_inv() -> Transform3D:
	var f := Engine.get_physics_frames()
	if f != _inv_frame or Engine.is_editor_hint() or not is_inside_tree():
		var xf := global_transform if is_inside_tree() else transform
		_inv = Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), xf.origin).affine_inverse()
		_inv_frame = f if is_inside_tree() and not Engine.is_editor_hint() else -1
	return _inv


var _inv := Transform3D.IDENTITY
var _inv_frame := -1


func surface_y() -> float:
	return (global_position.y if is_inside_tree() else position.y) + top


## Lava and other kinds you stand on: the HUD's warning while you stand in it or hang just
## above it (nothing in between): 2, else 0. Swimming kinds that hurt: 2 while you're in.
func danger_under_player() -> int:
	var p := Players.local()   # the HUD warning: yours
	if p == null or not kind.hurts() or not contains(p.global_position):
		return 0
	if kind.swim:
		return 2 if p.global_position.y < surface_y() else 0
	if p.global_position.y > surface_y() + 1.5:
		return 0
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.1, p.global_position + Vector3.DOWN * 1.6)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 2 if not hit.is_empty() and hit["collider"] == floor_body else 0


## The HUD's words for that warning.
func warning_text() -> String:
	return kind.warning


## The navmesh leaves it out (Greybox carves these): a deep swimming kind.
func keeps_walkers_out() -> bool:
	return walkers_go_round and kind.swim and depth > 0.9


# ---------------------------------------------------------------- what it does

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for id: int in _cd.keys():   # (done ones go: the list doesn't grow with every enemy that ever touched it)
		_cd[id] = float(_cd[id]) - delta
		if _cd[id] <= 0.0:
			_cd.erase(id)
	if Combat.zones_on and kind.hurts():
		for r in rects:
			var c := r.get_center()
			Combat.zone_box(global_position + Vector3(c.x, top + 0.15, c.y), Vector3(r.size.x, 0.3, r.size.y))
	if kind.hurts():
		for p: Player in Players.all():   # everyone in it
			if p.health > 0.0 and _in_it(p, p.is_on_floor()):
				_hurt(p)
	if kind.gives != null and on:   # (water makes you wet, lava sets you burning: docs/conditions.md)
		for p: Player in Players.all():
			if p.health > 0.0 and p.conditions != null and _in_it(p, p.is_on_floor()):
				p.conditions.build(kind.gives, kind.gives_per_s * delta)
	# Enemies: a quick "near enough?" first (inside the box round all its parts, 1 m spare), so a
	# big level full of enemies costs little.
	var box := Rect2()
	for i in rects.size():
		box = rects[i] if i == 0 else box.merge(rects[i])
	box = box.grow(1.0)
	var inv := _flat_inv()
	var sy := surface_y()
	for e: Node in Combat.enemies(get_tree()):
		if not (e is Node3D):
			continue
		var at := (e as Node3D).global_position
		var id := e.get_instance_id()
		var l := inv * at
		if at.y > sy + 2.0 or not box.has_point(Vector2(l.x, l.z)):
			_inside.erase(id)
			continue
		var inside := contains(at) and at.y < sy and at.y > sy - depth - 1.0
		if inside and not _inside.has(id):
			var vy: float = e.get("velocity").y if e is CharacterBody3D else 0.0
			splash(Vector3(at.x, surface_y(), at.z), clampf(-vy / 10.0, 0.3, 1.0))
		if inside:
			_inside[id] = true
		else:
			_inside.erase(id)
		if kind.gives != null and on and (hurts_enemies or not kind.hurts()):   # (a liquid that hurts only gives to enemies it may hurt)
			var c := Conditions.of(e)
			if c != null and _in_it(e as Node3D, e is CharacterBody3D and (e as CharacterBody3D).is_on_floor()) and affects(e, self):
				c.build(kind.gives, kind.gives_per_s * delta)
		if kind.hurts() and hurts_enemies:   # (in it first: the cheap check)
			var floor_ok: bool = e is CharacterBody3D and (e as CharacterBody3D).is_on_floor()
			if _in_it(e as Node3D, floor_ok) and Combat.can_hurt(e) and affects(e, self):
				_hurt(e)


## Is it in the liquid enough to be hurt: in a swimming kind, feet under the surface; on a
## kind you stand on, standing on it (or just over it).
func _in_it(n: Node3D, on_floor: bool) -> bool:
	var at := n.global_position
	if not contains(at):
		return false
	if kind.swim:
		return at.y < surface_y() and at.y > surface_y() - depth - 1.0
	return on_floor and at.y <= surface_y() + 0.3 and at.y > surface_y() - 1.0


func _hurt(n: Node) -> void:
	var id := n.get_instance_id()
	if float(_cd.get(id, 0.0)) > 0.0:
		return
	_cd[id] = kind.hit_every
	if not on or kind.damage * damage_scale <= 0.0:
		return
	var dmg := kind.damage * damage_scale
	var what := kind.what if kind.what != "" else kind.title.to_lower()
	hurts_dealt += 1
	var at := (n as Node3D).global_position
	var hit := HitInfo.from_source(dmg, Vector3.ZERO, what)   # (from_source: "lava" can't be dodged or blocked)
	hit.kind = &"hazard"   # (not you hitting it: Fighter.receive_hit)
	hit.at = at
	if n is Player:
		var p := n as Player
		p.receive_hit(hit)
		if kind.bounce > 0.0:
			p.launch(Vector3(p.velocity.x, kind.bounce, p.velocity.z))
		Fx.kill_burst(at + Vector3.UP * 0.2, kind.splash_color)
		player_burned.emit()
	else:
		if n.has_method("receive_hit"):
			n.call("receive_hit", hit)
		elif n.has_method("take_hit"):
			n.call("take_hit", dmg, at)
		if kind.bounce > 0.0 and n is CharacterBody3D and is_instance_valid(n):
			(n as CharacterBody3D).velocity.y = kind.bounce


## Drops thrown up where something fell in (strength 0..1: how hard), with its sound.
func splash(at: Vector3, strength := 1.0) -> void:
	if not splashes or not is_inside_tree():
		return
	splashes_made += 1
	Liquid.splash_fx(self, at, strength, kind.splash_color)


## The splash itself (also what a friend's splash shows: Swim.show_remote).
static func splash_fx(where: Node, at: Vector3, strength: float, color: Color) -> void:
	var host := Fx.world() if Fx.world() != null else where
	var s := clampf(strength, 0.2, 1.0)
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.amount = int(10 + 30 * s)
	drops.lifetime = 0.9
	drops.direction = Vector3.UP
	drops.spread = 20.0
	drops.initial_velocity_min = 2.0 + 2.0 * s
	drops.initial_velocity_max = 4.0 + 4.5 * s
	drops.gravity = Vector3(0, -16.0, 0)
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING   # (round whoever fell in, flying outward: not through their eyes)
	drops.emission_ring_axis = Vector3.UP
	drops.emission_ring_radius = 0.6 + 0.3 * s
	drops.emission_ring_inner_radius = 0.5
	drops.emission_ring_height = 0.0
	drops.radial_accel_min = 4.0
	drops.radial_accel_max = 9.0
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.0
	drops.mesh = _drop_mesh()
	drops.color = color
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(drops)
	drops.global_position = at
	drops.emitting = true
	var ring := MeshInstance3D.new()   # a ring spreading out on the surface
	var torus := TorusMesh.new()
	torus.inner_radius = 0.46
	torus.outer_radius = 0.5
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	ring.scale = Vector3(1, 0.05, 1)
	ring.material_override = Fx.fading(Color(color, 0.3))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(ring)
	ring.global_position = at + Vector3.UP * 0.03
	var tw := ring.create_tween().set_parallel()
	var grow := 2.0 + 3.0 * s
	tw.tween_property(ring, "scale", Vector3(grow, 0.05, grow), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ring.material_override, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(ring.queue_free)
	drops.get_tree().create_timer(1.2, false).timeout.connect(drops.queue_free)
	Sfx.play("splash" if s > 0.5 else "splash_small", at, 0.6 + 0.4 * s)


static func _drop_mesh() -> Mesh:
	return Shapes.shared("liquid_drop", func() -> Resource:
		var q := SphereMesh.new()
		q.radius = 0.035
		q.height = 0.07
		q.radial_segments = 6
		q.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		q.material = m
		return q)


# ---------------------------------------------------------------- looks

## The kind's look on its surfaces (lava from the Lab: the shader or the old flat orange,
## embers on or off).
func _restyle() -> void:
	var mat: Material = kind.material if kind.material != null else Look.lava_material()
	for mi in surfaces:
		mi.material_override = mat
	var sparks_on := kind.material != null or Look.lava_embers
	for e in embers:
		e.emitting = sparks_on
		e.visible = sparks_on


## In the editor: its surfaces in the kind's look, and a thin box down to its depth.
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	for c in get_children(true):
		if c.has_meta("preview"):
			c.queue_free()
	var k: LiquidKind = kind if kind != null else WATER
	var mat: Material = k.material
	if mat == null:
		var flat := StandardMaterial3D.new()
		flat.albedo_color = Color(1.0, 0.4, 0.08)
		flat.emission_enabled = true
		flat.emission = Color(1.0, 0.35, 0.05)
		mat = flat
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for r in rects:
		var mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = r.size
		mi.mesh = plane
		mi.material_override = mat
		mi.position = Vector3(r.get_center().x, top + 0.02, r.get_center().y)
		mi.set_meta("preview", true)
		add_child(mi, false, Node.INTERNAL_MODE_BACK)
		if k.swim:
			var y0 := top - depth
			var cs := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
			for i in 4:
				var a: Vector2 = cs[i]
				var b: Vector2 = cs[(i + 1) % 4]
				for y: float in [y0, top]:
					lines.surface_add_vertex(Vector3(a.x, y, a.y))
					lines.surface_add_vertex(Vector3(b.x, y, b.y))
				lines.surface_add_vertex(Vector3(a.x, y0, a.y))
				lines.surface_add_vertex(Vector3(a.x, top, a.y))
	if not k.swim or rects.is_empty():
		lines.surface_add_vertex(Vector3.ZERO)
		lines.surface_add_vertex(Vector3.ZERO)
	lines.surface_end()
	var wire := MeshInstance3D.new()
	wire.mesh = lines
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.5, 0.85, 1.0, 0.6)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wire.material_override = lm
	wire.set_meta("preview", true)
	add_child(wire, false, Node.INTERNAL_MODE_BACK)


## Sparks rising off one rectangle: a few per 25 m², drifting up and fading.
func _make_embers(r: Rect2) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.amount = clampi(int(r.get_area() / 25.0), 6, 160)
	e.lifetime = 2.6
	e.preprocess = 2.6
	e.randomness = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(r.size.x * 0.5, 0.05, r.size.y * 0.5)
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 0.4, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.3, 1.0))
	fade.set_color(1, Color(1.0, 0.25, 0.05, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	e.process_material = pm
	e.draw_pass_1 = _ember_mesh()
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := r.get_center()
	e.position = Vector3(c.x, top + 0.1, c.y)
	e.visibility_aabb = AABB(Vector3(-r.size.x * 0.5, -0.5, -r.size.y * 0.5), Vector3(r.size.x, 8.0, r.size.y))
	add_child(e)
	return e


## One small glowing billboard square, shared by every ember.
static func _ember_mesh() -> Mesh:
	return Shapes.shared("lava_ember", func() -> Resource:
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		q.material = m
		return q)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Liquids"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
