@tool
@icon("res://assets/editor_icons/person.svg")
class_name LeprechaunLook
extends Node3D
## One leprechaun's body, put together from random parts: its name picks them, so the same
## leprechaun looks the same every visit (and you see it in the editor). All knee-high: about
## 0.5 m to the top of the head; hats sit on top. Faces -Z. The Leprechaun says what it does
## (`pose`, `move_speed`, `head_turn`), this moves the parts.

const HATS := ["top hat", "bowler", "flat cap", "tricorn", "flower crown", "tiny crown", "bald"]
const BEARDS := ["long", "short", "braided", "moustache", "big"]
const BEARD_COLORS := [Color(0.85, 0.36, 0.12), Color(0.93, 0.92, 0.88), Color(0.12, 0.1, 0.09), Color(0.62, 0.22, 0.1), Color(0.95, 0.6, 0.2)]
const COATS := [Color(0.1, 0.5, 0.2), Color(0.18, 0.62, 0.28), Color(0.06, 0.36, 0.16), Color(0.36, 0.7, 0.3), Color(0.12, 0.44, 0.34),
	Color(0.2, 0.55, 0.12), Color(0.45, 0.2, 0.6), Color(0.6, 0.14, 0.14)]   # (the last two: the odd ones, purple and tartan red)
const OUTFITS := ["coat", "waistcoat", "overalls"]
const EXTRAS := ["pipe", "glasses", "shamrock", "earring", "stick"]
const SKINS := [Color(0.98, 0.78, 0.66), Color(0.95, 0.7, 0.58), Color(0.88, 0.62, 0.48), Color(0.99, 0.84, 0.74)]

var hat := ""
var beard := ""
var outfit := ""
var round_body := true
var extras: Array[String] = []
var coat_color := Color.GREEN

var pose := "stand"          ## stand, walk, sit, lie, dance, swing, fish, grab
var move_speed := 0.0        ## m/s, for the waddle
var head_turn := 0.0         ## radians, the head turns toward you on its own

var _t := 0.0
var _body: Node3D            ## everything above the boots (bobs, tilts)
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _rod: Node3D
var _phase := 0.0

static var _mats := {}
static var _meshes := {}


func _ready() -> void:
	if Engine.is_editor_hint():   # (only to see it: standing still; rename it and it changes)
		set_process(false)
		build(get_parent().name)
		get_parent().renamed.connect(func() -> void:
			for part: Node in get_children():
				part.free()
			extras.clear()
			build(get_parent().name))


## Put it together: its name picks the parts.
func build(its_name: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(its_name)
	_phase = rng.randf() * TAU
	hat = HATS[rng.randi() % HATS.size()]
	beard = BEARDS[rng.randi() % BEARDS.size()]
	outfit = OUTFITS[rng.randi() % OUTFITS.size()]
	round_body = rng.randf() < 0.55
	coat_color = COATS[rng.randi() % COATS.size()] if rng.randf() < 0.85 else COATS[6 + rng.randi() % 2]
	var beard_c: Color = BEARD_COLORS[rng.randi() % BEARD_COLORS.size()]
	var skin: Color = SKINS[rng.randi() % SKINS.size()]
	for e: String in EXTRAS:
		if rng.randf() < 0.22:
			extras.append(e)
	var w := 0.135 if round_body else 0.095    # body half-width
	var torso_h := 1.0 if round_body else 1.2

	var dark := Color(0.08, 0.06, 0.05)
	var gold := Color(1.0, 0.8, 0.25)
	var trousers := coat_color.darkened(0.45) if outfit != "overalls" else coat_color
	# Boots and legs (legs pivot at the hip so they can sit and kick).
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.05, 0.12, 0)
		add_child(leg)
		_part(leg, "cyl", Vector3(0.034, 0.09, 0.034), Vector3(0, -0.045, 0), trousers)
		_part(leg, "box", Vector3(0.07, 0.05, 0.12), Vector3(0, -0.095, -0.02), dark)
		_part(leg, "box", Vector3(0.03, 0.025, 0.01), Vector3(0, -0.085, -0.081), gold, 0.3)
		if side < 0.0:
			_leg_l = leg
		else:
			_leg_r = leg
	_body = Node3D.new()
	_body.position = Vector3(0, 0.12, 0)
	add_child(_body)
	# Torso: round or skinny. A waistcoat shows a white shirt and a coloured front;
	# overalls get straps; a coat is plain with a belt.
	_part(_body, "sphere", Vector3(w, 0.12 * torso_h, w * 0.9), Vector3(0, 0.1, 0), coat_color)
	match outfit:
		"waistcoat":
			_part(_body, "sphere", Vector3(w * 0.55, 0.1 * torso_h, w * 0.3), Vector3(0, 0.12, -w * 0.72), Color(0.96, 0.95, 0.9))
			for side: float in [-1.0, 1.0]:
				_part(_body, "sphere", Vector3(0.012, 0.012, 0.012), Vector3(0, 0.07 + side * 0.03, -w * 0.88), gold, 0.3)
		"overalls":
			for side: float in [-1.0, 1.0]:
				_part(_body, "box", Vector3(0.025, 0.14, 0.02), Vector3(side * w * 0.45, 0.15, -w * 0.78), Color(0.95, 0.85, 0.4))
		_:
			pass
	_part(_body, "cyl", Vector3(w * 1.02, 0.025, w * 0.92), Vector3(0, 0.05, 0), dark)   # belt
	_part(_body, "box", Vector3(0.045, 0.035, 0.01), Vector3(0, 0.05, -w * 0.92), gold, 0.3)
	# Arms pivot at the shoulder; a little hand at the end.
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * (w + 0.015), 0.17, 0)
		_body.add_child(arm)
		_part(arm, "cyl", Vector3(0.026, 0.11, 0.026), Vector3(0, -0.055, 0), coat_color)
		_part(arm, "sphere", Vector3(0.026, 0.026, 0.026), Vector3(0, -0.115, 0), skin)
		if side < 0.0:
			_arm_l = arm
		else:
			_arm_r = arm
	# Head: skin, big nose, rosy cheeks, tiny eyes, ears; then the beard and the hat.
	_head = Node3D.new()
	_head.position = Vector3(0, 0.29, 0)
	_body.add_child(_head)
	var r := 0.085
	_part(_head, "sphere", Vector3(r, r * 1.05, r), Vector3.ZERO, skin)
	_part(_head, "sphere", Vector3(0.024, 0.022, 0.026), Vector3(0, -0.005, -r * 0.98), Color(0.95, 0.45, 0.42))   # nose
	for side: float in [-1.0, 1.0]:
		_part(_head, "sphere", Vector3(0.011, 0.013, 0.008), Vector3(side * 0.03, 0.022, -r * 0.9), dark, 0.2)   # eyes
		_part(_head, "sphere", Vector3(0.018, 0.012, 0.008), Vector3(side * 0.05, -0.01, -r * 0.78), Color(1.0, 0.55, 0.55))   # cheeks
		_part(_head, "sphere", Vector3(0.016, 0.026, 0.014), Vector3(side * r * 1.0, 0.0, 0.0), skin)   # ears
		_part(_head, "box", Vector3(0.034, 0.01, 0.012), Vector3(side * 0.03, 0.045, -r * 0.88), beard_c)   # eyebrows
	match beard:
		"long":
			var b := _part(_head, "cone", Vector3(0.075, 0.17, 0.05), Vector3(0, -0.12, -0.04), beard_c)
			b.rotation.x = 0.2
		"short":
			_part(_head, "sphere", Vector3(0.07, 0.05, 0.05), Vector3(0, -0.06, -0.045), beard_c)
		"braided":
			for side: float in [-1.0, 1.0]:
				_part(_head, "cyl", Vector3(0.016, 0.13, 0.016), Vector3(side * 0.025, -0.11, -0.06), beard_c)
				_part(_head, "sphere", Vector3(0.016, 0.016, 0.016), Vector3(side * 0.025, -0.18, -0.06), gold, 0.3)
			_part(_head, "sphere", Vector3(0.06, 0.035, 0.04), Vector3(0, -0.05, -0.05), beard_c)
		"big":
			_part(_head, "sphere", Vector3(0.095, 0.1, 0.07), Vector3(0, -0.08, -0.03), beard_c)
		_:
			pass
	_part(_head, "box", Vector3(0.07, 0.016, 0.02), Vector3(0, -0.028, -r * 0.92), beard_c)   # moustache (every one has one)
	_hat(gold)
	# Extras
	if extras.has("glasses"):
		for side: float in [-1.0, 1.0]:
			var g := _part(_head, "torus", Vector3(0.024, 0.024, 0.024), Vector3(side * 0.03, 0.022, -r * 0.95), dark, 0.3)
			g.rotation.x = PI * 0.5
	if extras.has("pipe"):
		_part(_head, "cyl", Vector3(0.007, 0.06, 0.007), Vector3(0.025, -0.04, -0.12), Color(0.35, 0.2, 0.1)).rotation.x = PI * 0.5
		_part(_head, "cyl", Vector3(0.018, 0.03, 0.018), Vector3(0.025, -0.03, -0.15), Color(0.4, 0.22, 0.1))
	if extras.has("earring"):
		_part(_head, "torus", Vector3(0.012, 0.012, 0.012), Vector3(r * 1.02, -0.03, 0), gold, 0.3)
	if extras.has("shamrock"):
		for i in 3:
			var a := TAU * i / 3.0
			_part(_body, "sphere", Vector3(0.014, 0.014, 0.006), Vector3(-w * 0.45 + cos(a) * 0.012, 0.16 + sin(a) * 0.012, -w * 0.86), Color(0.2, 0.85, 0.25))
	if extras.has("stick"):
		_part(_arm_r, "cyl", Vector3(0.008, 0.3, 0.008), Vector3(0, -0.1, -0.02), Color(0.4, 0.25, 0.12))
	# A fishing rod, only out while fishing.
	_rod = Node3D.new()
	_rod.position = Vector3(0, -0.11, 0)
	_arm_r.add_child(_rod)
	var pole := _part(_rod, "cyl", Vector3(0.007, 0.7, 0.007), Vector3(0, 0, -0.33), Color(0.5, 0.32, 0.15))
	pole.rotation.x = -PI * 0.5 + 0.5
	_rod.visible = false


func _hat(gold: Color) -> void:
	var top_y := 0.085
	var band := Color(0.08, 0.06, 0.05)
	var hat_c := coat_color.darkened(0.25)
	match hat:
		"top hat":
			_part(_head, "cyl", Vector3(0.12, 0.012, 0.12), Vector3(0, top_y - 0.01, 0), hat_c)
			_part(_head, "cyl", Vector3(0.075, 0.16, 0.075), Vector3(0, top_y + 0.07, 0), hat_c)
			_part(_head, "cyl", Vector3(0.077, 0.03, 0.077), Vector3(0, top_y + 0.01, 0), band)
			_part(_head, "box", Vector3(0.04, 0.03, 0.01), Vector3(0, top_y + 0.01, -0.078), gold, 0.3)
		"bowler":
			_part(_head, "cyl", Vector3(0.11, 0.01, 0.11), Vector3(0, top_y - 0.015, 0), band)
			_part(_head, "sphere", Vector3(0.08, 0.07, 0.08), Vector3(0, top_y + 0.0, 0), band)
		"flat cap":
			var cap := _part(_head, "sphere", Vector3(0.092, 0.04, 0.1), Vector3(0, top_y - 0.01, 0.005), Color(0.42, 0.36, 0.28))
			cap.rotation.x = -0.12
			_part(_head, "box", Vector3(0.1, 0.01, 0.05), Vector3(0, top_y - 0.025, -0.095), Color(0.38, 0.32, 0.25))
		"tricorn":
			var tri := _part(_head, "tri", Vector3(0.13, 0.05, 0.13), Vector3(0, top_y + 0.005, 0), hat_c.darkened(0.3))
			tri.rotation.y = PI / 6.0
			_part(_head, "box", Vector3(0.03, 0.03, 0.01), Vector3(0, top_y + 0.01, -0.07), gold, 0.3)
		"flower crown":
			for i in 9:
				var a := TAU * i / 9.0
				var c: Color = [Color(1.0, 0.45, 0.6), Color(1.0, 0.9, 0.3), Color(0.7, 0.5, 1.0), Color(1, 1, 1)][i % 4]
				_part(_head, "sphere", Vector3(0.02, 0.02, 0.02), Vector3(cos(a) * 0.075, top_y - 0.02, sin(a) * 0.075), c)
		"tiny crown":
			_part(_head, "cyl", Vector3(0.055, 0.035, 0.055), Vector3(0, top_y + 0.005, 0), gold, 0.25)
			for i in 5:
				var a := TAU * i / 5.0
				_part(_head, "cone", Vector3(0.015, 0.035, 0.015), Vector3(cos(a) * 0.05, top_y + 0.04, sin(a) * 0.05), gold, 0.25)
		_:   # bald
			pass


## A body part: a shared mesh scaled to `size`, in a shared material. size: radius x/y/z for
## spheres, (radius, height, radius) for cylinders and cones, full size for boxes.
func _part(parent: Node3D, kind: String, size: Vector3, at: Vector3, color: Color, rough := 0.8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.material_override = _mat(color, rough)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if size.length() < 0.05 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.scale = size
	mi.position = at
	parent.add_child(mi)
	return mi


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"sphere":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 12
			s.rings = 6
			m = s
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = 1.0
			c.bottom_radius = 1.0
			c.height = 1.0
			c.radial_segments = 10
			c.rings = 1
			m = c
		"cone":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 1.0
			c.height = 1.0
			c.radial_segments = 10
			c.rings = 1
			m = c
		"tri":   # a three-cornered hat: a squat three-sided cone
			var c := CylinderMesh.new()
			c.top_radius = 0.35
			c.bottom_radius = 1.0
			c.height = 1.0
			c.radial_segments = 3
			c.rings = 1
			m = c
		"torus":
			var t := TorusMesh.new()
			t.inner_radius = 0.75
			t.outer_radius = 1.0
			t.rings = 12
			t.ring_segments = 6
			m = t
		_:
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
	_meshes[kind] = m
	return m


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if rough < 0.4:
		m.metallic = 0.6
	_mats[key] = m
	return m


# ---------------------------------------------------------------- animation

func _process(delta: float) -> void:
	_t += delta
	var t := _t + _phase
	var k := 1.0 - exp(-14.0 * delta)
	var body_y := 0.12
	var tilt_z := 0.0
	var tilt_x := 0.0
	var arm_l := Vector3.ZERO
	var arm_r := Vector3.ZERO
	var leg_l := 0.0
	var leg_r := 0.0
	var spin := 0.0
	_rod.visible = pose == "fish"
	match pose:
		"walk":
			var f := clampf(move_speed / 3.0, 0.4, 2.0) * 9.0
			body_y += absf(sin(t * f)) * 0.03
			tilt_z = sin(t * f) * 0.14
			leg_l = sin(t * f) * 0.6
			leg_r = -leg_l
			arm_l = Vector3(-sin(t * f) * 0.7, 0, 0)
			arm_r = Vector3(sin(t * f) * 0.7, 0, 0)
		"sit":
			body_y = 0.05
			leg_l = 1.4 + sin(t * 2.0) * 0.15   # little legs kicking
			leg_r = 1.4 - sin(t * 2.0) * 0.15
			arm_r = Vector3(0.9 + maxf(sin(t * 0.8), 0.0) * 0.8, 0, 0)   # now and then a bite
		"lie":
			tilt_x = -PI * 0.5
			body_y = 0.06
			leg_l = -PI * 0.5
			leg_r = -PI * 0.5
			arm_l = Vector3(0, 0, -0.3)
			arm_r = Vector3(0, 0, 0.3)
		"dance":
			body_y += absf(sin(t * 7.0)) * 0.07
			spin = sin(t * 1.7) * 0.9
			leg_l = maxf(sin(t * 7.0), 0.0) * 1.0
			leg_r = maxf(-sin(t * 7.0), 0.0) * 1.0
			arm_l = Vector3(0, 0, -2.6 - sin(t * 7.0) * 0.3)
			arm_r = Vector3(0, 0, 2.6 + sin(t * 7.0) * 0.3)
		"swing":
			body_y = 0.05
			leg_l = 1.3 + sin(t * 2.2) * 0.5
			leg_r = leg_l
			arm_l = Vector3(0, 0, -2.9)
			arm_r = Vector3(0, 0, 2.9)
		"fish":
			arm_r = Vector3(0.9 + sin(t * 1.3) * 0.08, 0, 0)
			arm_l = Vector3(0.6, 0, 0.3)
		"grab":
			body_y += sin(t * 18.0) * 0.012
			arm_l = Vector3(1.4, 0, 0.5)
			arm_r = Vector3(1.4, 0, -0.5)
			tilt_x = 0.35
		_:
			body_y += sin(t * 2.0) * 0.004   # breathing
			arm_l = Vector3(0, 0, -0.15)
			arm_r = Vector3(0, 0, 0.15)
	_body.position.y = lerpf(_body.position.y, body_y, k)
	_body.rotation = _body.rotation.lerp(Vector3(tilt_x, spin, tilt_z), k)
	_arm_l.rotation = _arm_l.rotation.lerp(arm_l, k)
	_arm_r.rotation = _arm_r.rotation.lerp(arm_r, k)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, leg_l, k)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, leg_r, k)
	_head.rotation.y = lerp_angle(_head.rotation.y, head_turn if pose != "lie" else 0.0, 1.0 - exp(-6.0 * delta))
	_head.rotation.x = lerpf(_head.rotation.x, 0.25 if pose in ["stand", "walk", "grab"] else 0.0, k)   # small: they look up at you


## Height of the top of the head (for the speech bubble).
func top() -> float:
	return 0.58 if hat in ["top hat", "tiny crown"] else 0.5
