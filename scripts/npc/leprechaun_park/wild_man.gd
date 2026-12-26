@tool
class_name WildMan
extends LeprechaunLook
## A leprechaun as a wild man of the woods (Look.new_park; carved by tools/park/, their pieces are assets/models/park/). Stands in for LeprechaunLook: the same poses by
## the same names, but with knees and elbows, and his feet stay on the ground.
const S := 0.54   # (SIZE in lorcan.js)
const THIGH := 0.150 * S
const SHIN := 0.160 * S
const ARM := 0.165 * S
const FORE := 0.150 * S
const HIP := Vector3(0.074, -0.005, 0.0) * S          # from the middle of his hips
const SHOULDER := Vector3(0.165, 0.262, 0.015) * S
const NECK := Vector3(0.0, 0.305, -0.030) * S
const HEAD := Vector3(0.0, 0.095, -0.050) * S
const FAR := 35.0    # (metres) from there on, and where you don't look, he moves every fourth frame only
const NEAR := 6.0    # (...but not this near: you could see his shadow)
const ALL_OF_HIM := 2.5   # (from his feet, with his fishing rod)

# Who has which head and body, his hair's and his skin's colour (null: as it was carved), how tall he is, how his face is stretched, and if he walks with a stick.
# What each one wears comes from what the game gave him (crowns, flowers, top hats, bald heads, a stick).
const FOLK := {
	"Lorcan": ["lorcan", "lorcan", null, Color(1, 1, 1), 1.0, Vector3(1, 1, 1), true],
	"Dermot": ["dermot", "dermot", null, Color(1, 1, 1), 1.0, Vector3(1, 1, 1), false],
	"Seamus": ["mossy", "lorcan", null, Color(0.95, 0.96, 0.98), 0.95, Vector3(1.05, 0.96, 1), true],
	"Paddy": ["king", "king", null, Color(1, 1, 1), 1.04, Vector3(0.96, 1.04, 1), false],
	"Fergus": ["king", "lorcan", Color(0.80, 0.78, 0.72), Color(1.02, 0.94, 0.92), 0.96, Vector3(1.06, 0.98, 1), false],
	"Declan": ["bloom", "dermot", null, Color(1.02, 1.0, 1.0), 1.03, Vector3(0.95, 1.03, 1), false],
	"Finn": ["woad", "dermot", null, Color(1, 1, 1), 1.05, Vector3(0.96, 1.03, 1), false],
	"Colm": ["woad", "bloom", Color(0.09, 0.07, 0.06), Color(0.90, 0.86, 0.84), 0.98, Vector3(1.06, 0.97, 1), false],
	"Ronan": ["hatter", "lorcan", Color(0.60, 0.29, 0.10), Color(1.0, 0.95, 0.92), 0.97, Vector3(1.05, 0.98, 1), false],
	"Eamon": ["hatter", "king", null, Color(0.97, 0.98, 1.0), 1.02, Vector3(0.95, 1.04, 1), false],
	"Cormac": ["mossy", "king", Color(0.46, 0.33, 0.20), Color(0.92, 0.90, 0.88), 1.0, Vector3(1, 1, 1), false],
	"Niall": ["stag", "bloom", Color(0.55, 0.36, 0.17), Color(1.04, 1.02, 1.0), 1.0, Vector3(1.04, 0.98, 1), false],
	"Darragh": ["bloom", "bloom", Color(0.16, 0.11, 0.08), Color(0.88, 0.84, 0.80), 0.95, Vector3(1.06, 0.97, 1), false],
	"Ciaran": ["lorcan", "king", Color(0.50, 0.47, 0.43), Color(0.95, 0.93, 0.93), 1.0, Vector3(0.95, 1.04, 1), true],
	"Oisin": ["stag", "dermot", null, Color(1, 1, 1), 1.04, Vector3(0.97, 1.02, 1), false],
	"Padraig": ["dermot", "bloom", Color(0.72, 0.52, 0.26), Color(1.05, 1.04, 1.04), 0.98, Vector3(1.05, 0.98, 1), false],
	"Tadhg": ["hatter", "king", Color(0.20, 0.17, 0.15), Color(0.90, 0.87, 0.84), 0.94, Vector3(0.97, 1.0, 1), false],
	"Brendan": ["stag", "dermot", Color(0.62, 0.27, 0.10), Color(1.05, 1.02, 1.02), 0.97, Vector3(1.0, 1.0, 1), false],
}
# How each head's hair was carved: its colour (from afar, too) and 1 / how light it is.
const HAIR := {"lorcan": [Color(0.72, 0.69, 0.62), 2.3], "dermot": [Color(0.34, 0.16, 0.06), 23.1], "king": [Color(0.49, 0.25, 0.10), 10.7], "bloom": [Color(0.45, 0.25, 0.10), 12.0],
	"hatter": [Color(0.62, 0.57, 0.50), 3.4], "woad": [Color(0.39, 0.18, 0.07), 18.2], "stag": [Color(0.21, 0.12, 0.06), 53.8], "mossy": [Color(0.51, 0.52, 0.39), 4.6]}
const OLD := ["lorcan", "king", "hatter", "mossy"]

static var _sides: Array[Plane] = []   # the edges of what you see
static var _sides_at := -1             # (in this frame)

var who: Array = FOLK["Lorcan"]
var on_swing := false        # (he holds its chains)
var bent := 0.13             # how far he stoops
var models: ModelPack
var skin := ParkLook.skin(0.9, 0.0, true).duplicate() as ShaderMaterial   # (his own: his hair and his skin have their colours in it)
var _high := 0.53            # to the top of his head, or of what he wears on it
var _hips: Node3D
var _neck: Node3D
var _thigh: Array[Node3D] = []
var _shin: Array[Node3D] = []
var _foot: Array[Node3D] = []
var _upper: Array[Node3D] = []
var _fore: Array[Node3D] = []
var _stick: Node3D
var _waited := 0.0          # (how long he hasn't moved)
var _posed := false         # where everything is, going to where the pose wants it:
var _o := 0.0
var _tilt := Vector3.ZERO
var _shift := Vector3.ZERO
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _pitch: Array[float] = [0.0, 0.0]
var _hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _nod := 0.0
var _knees := Vector3.ZERO
var _lean := Vector3.ZERO
var _turn := 0.0


## In the place of the round little man who stands there.
static func instead_of(was: LeprechaunLook, pack: ModelPack) -> WildMan:
	var w := WildMan.new()
	w.models = pack
	w.transform = was.transform
	var his := was.get_parent()
	his.remove_child(was)
	was.queue_free()
	w.name = "Look"
	his.add_child(w)
	return w


func build(its_name: String) -> void:
	who = FOLK.get(its_name, FOLK.values()[hash(its_name) % FOLK.size()])   # (somebody new in the park: like one of them)
	var old: bool = OLD.has(who[0])
	bent = 0.13 if old else 0.03
	scale = Vector3.ONE * who[4]
	_phase = randf() * TAU
	var hair: Array = HAIR[who[0]]
	var c: Color = (hair[0] if who[2] == null else who[2]).srgb_to_linear()
	skin.set_shader_parameter(&"hair", Vector3(c.r, c.g, c.b))
	skin.set_shader_parameter(&"dye", Vector4(c.r, c.g, c.b, 0.0 if who[2] == null else hair[1]))
	skin.set_shader_parameter(&"tan_of", Vector3(who[3].r, who[3].g, who[3].b))
	var limbs := "lorcan_" if old else "dermot_"
	_hips = _piece(self, who[1] + "_body")
	_neck = Node3D.new()
	_neck.position = NECK
	_hips.add_child(_neck)
	var head := _piece(_neck, who[0] + "_head")
	head.position = HEAD
	head.scale = who[5]
	var has_stick: bool = who[6]
	for side: float in [-1.0, 1.0]:   # (his left, his right)
		_thigh.append(_piece(self, limbs + "thigh", side))
		_shin.append(_piece(self, limbs + "shin", side))
		_foot.append(_piece(self, limbs + "foot", side))
		_upper.append(_piece(_hips, limbs + "arm", side))
		_fore.append(_piece(_hips, limbs + ("grip" if has_stick and side > 0.0 else "forearm"), side))
	if has_stick:
		_stick = _piece(_hips, "lorcan_stick")
	_rod = _piece(_hips, "rod_rod")
	_rod.visible = false
	_process(0.0)
	var tall := (head.get_child(0) as MeshInstance3D).mesh.get_aabb().end.y * head.scale.y
	_high = maxf(_high, (0.34 * S + NECK.y + HEAD.y + tall) * scale.y)


func _piece(on: Node3D, what: String, side := 1.0) -> Node3D:
	var n := Node3D.new()
	on.add_child(n)
	var m := MeshInstance3D.new()
	m.name = what
	m.mesh = models.of(what)
	m.material_override = skin
	if side < 0.0:
		m.scale.x = -1.0
	n.add_child(m)
	return n


func top() -> float:
	return _high


# A limb of two bones from a to b (or as far as it reaches), its joint out toward `bend`.
func _two(first: Node3D, second: Node3D, a: Vector3, b: Vector3, l1: float, l2: float, bend: Vector3, turned := Vector3.ZERO) -> Vector3:
	var to := b - a
	var far := clampf(to.length(), absf(l1 - l2) + 0.002, l1 + l2 - 0.001)
	var way := to.normalized()
	var c := clampf((l1 * l1 + far * far - l2 * l2) / (2.0 * l1 * far), -1.0, 1.0)
	var out := (bend - way * bend.dot(way)).normalized()
	var joint := a + way * l1 * c + out * l1 * sqrt(1.0 - c * c)
	var end := a + way * far
	first.transform = Transform3D(_down((joint - a).normalized(), out if turned == Vector3.ZERO else -out), a)
	second.transform = Transform3D(_down((end - joint).normalized(), out if turned == Vector3.ZERO else turned), joint)
	return end


# Its -Y along `way`, its front (-Z) toward `front`.
func _down(way: Vector3, front: Vector3) -> Basis:
	var y := -way
	var z := -(front - way * front.dot(way)).normalized()
	return Basis(y.cross(z), y, z)


# So far off, or where you don't look, that nobody can tell he moves in steps.
func _is_unseen() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return false
	var d := cam.global_position.distance_to(global_position)
	if d <= NEAR or d > FAR:
		return d > FAR
	if _sides_at != Engine.get_process_frames():
		_sides_at = Engine.get_process_frames()
		_sides = cam.get_frustum()
	for side in _sides:
		if side.distance_to(global_position) > ALL_OF_HIM:
			return true
	return false


func _process(delta: float) -> void:
	_waited += delta
	if _posed and (Engine.get_process_frames() + get_instance_id()) % 4 != 0 and _is_unseen():
		return
	delta = _waited
	_waited = 0.0
	_t += delta
	var t := _t + _phase
	var o := (0.335 if bent > 0.1 else 0.343) * S          # how high his hips are
	var tilt := Vector3(-bent, 0, 0)   # (forward is minus)
	var shift := Vector3(0.006 * sin(t * 0.7), 0.0, 0.0) * S
	var feet: Array[Vector3] = [Vector3(-0.088, 0.045, 0.012) * S, Vector3(0.092, 0.045, -0.010) * S]
	var pitch: Array[float] = [0.0, 0.0]
	var hands: Array[Vector3] = [Vector3(-0.215, 0.040 + 0.006 * sin(t * 1.3), -0.075) * S, Vector3(0.225, 0.085, -0.170) * S]   # (seen from his hips)
	var nod := bent
	var knees := Vector3(0, 0, -1)
	var stick_on := _stick != null
	_rod.visible = pose == "fish"
	var lean := Vector3(0.04, 1.0, 0.03)
	match pose:
		"walk":
			var f := clampf(move_speed / 3.0, 0.4, 2.0) * 9.0
			for i in 2:
				var p := t * f + PI * i
				feet[i] = Vector3([-0.070, 0.070][i], 0.045 + 0.060 * maxf(sin(p), 0.0), -cos(p) * -0.115) * S
				pitch[i] = -0.55 * maxf(sin(p - 0.9), 0.0)
			o += (0.014 * absf(sin(t * f + 0.6)) - 0.008) * S
			tilt = Vector3(-bent - 0.12, 0.16 * sin(t * f), 0.10 * sin(t * f))
			hands[0] = Vector3(-0.205, 0.050, -0.080 + 0.090 * sin(t * f)) * S
			hands[1] = Vector3(0.215, 0.095 + 0.020 * sin(t * f), -0.150 - 0.060 * sin(t * f)) * S
			lean = Vector3(0.05, 1.0, 0.10 - 0.25 * sin(t * f))
			nod = bent + 0.10
		"sit", "swing":
			o = 0.095 * S
			for i in 2:
				feet[i] = Vector3([-0.085, 0.085][i], 0.055 + 0.030 * sin(t * 2.0 + PI * i), -0.245) * S
				pitch[i] = 0.9
			tilt.x = -0.05
			knees = Vector3(0, 1, -0.3)
			hands = [Vector3(-0.150, 0.060, -0.150) * S, Vector3(0.140, 0.080, -0.160) * S]
			var bite := smoothstep(0.2, 0.9, sin(t * 0.8))
			hands[1] = hands[1].lerp(Vector3(0.040, 0.360, -0.190) * S, bite)
			if on_swing:
				hands = [Vector3(-0.246, 0.330 * S, -0.010), Vector3(0.246, 0.350 * S, -0.010)]
			stick_on = false
		"lie":
			o = 0.115 * S
			tilt = Vector3(PI * 0.5, 0, 0)
			feet = [Vector3(-0.080, 0.050, -0.300) * S, Vector3(0.085, 0.050, -0.300) * S]
			pitch = [1.45, 1.45]
			knees = Vector3(0, 1, 0)
			hands = [Vector3(-0.060, 0.120, -0.170 - 0.008 * sin(t * 1.4)) * S, Vector3(0.060, 0.120, -0.170 - 0.008 * sin(t * 1.4)) * S]
			nod = 0.0
			stick_on = false
		"dance":
			var b := t * 7.0
			o += 0.050 * absf(sin(b)) * S
			tilt = Vector3(-0.05, 0.9 * sin(t * 1.7), 0.12 * sin(b))
			for i in 2:
				var up := maxf(sin(b + PI * i), 0.0)
				feet[i] = Vector3([-0.080, 0.080][i], 0.045 + 0.110 * up, -0.090 * up) * S
			hands = [Vector3(-0.250, 0.430 + 0.03 * sin(b), -0.060) * S, Vector3(0.250, 0.430 - 0.03 * sin(b), -0.060) * S]
			nod = 0.05
			stick_on = false
		"fish":
			var up := 0.36 + bent + 0.012 * sin(t * 1.3)   # (his rod: from under his arm out over the water)
			_rod.transform = Transform3D(Basis(Vector3.RIGHT, up), Vector3(0.050, 0.120, -0.150) * S)
			var out := _rod.basis * Vector3.FORWARD
			hands = [_rod.position + out * 0.105 + Vector3(-0.030, 0.030, 0.010), _rod.position + out * 0.005 + Vector3(0.034, 0.024, 0.014)]
			stick_on = false
		"grab":
			o = (0.300 + 0.02 * sin(t * 18.0)) * S
			tilt.x = -0.30
			hands = [Vector3(-0.090, 0.330 + 0.02 * sin(t * 18.0), -0.260) * S, Vector3(0.090, 0.310 - 0.02 * sin(t * 18.0), -0.260) * S]
			nod = 0.45
			stick_on = false
		_:
			o += 0.003 * sin(t * 1.9) * S   # breathing
			if _stick == null:
				hands[1] = Vector3(0.215, 0.040 + 0.006 * sin(t * 1.3 + 1.0), -0.075) * S
	var k := 1.0 - exp(-14.0 * delta) if _posed else 1.0
	_o = lerpf(_o, o, k)
	_tilt = _tilt.lerp(tilt, k)
	_shift = _shift.lerp(shift, k)
	for i in 2:
		_feet[i] = _feet[i].lerp(feet[i], k)
		_pitch[i] = lerpf(_pitch[i], pitch[i], k)
		_hands[i] = _hands[i].lerp(hands[i], k)
	_nod = lerpf(_nod, nod, k)
	_knees = _knees.lerp(knees, k)
	_lean = _lean.lerp(lean, k)
	_turn = lerpf(_turn, head_turn if pose != "lie" else 0.0, 1.0 - exp(-6.0 * delta) if _posed else 1.0)
	_posed = true
	_hips.position = Vector3(0, _o, 0) + _shift
	_hips.basis = Basis.from_euler(_tilt)
	_neck.rotation = Vector3(_nod + (0.28 if pose in ["stand", "walk", "grab"] else 0.0) + 0.02 * sin(t * 1.1), _turn + 0.05 * sin(t * 0.43), 0.05 * sin(t * 0.57))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hip: Vector3 = _hips.transform * (HIP * Vector3(side, 1, 1))
		var ankle := _two(_thigh[i], _shin[i], hip, _feet[i], THIGH, SHIN, _knees + Vector3(side * 0.45, 0, 0))
		_foot[i].transform = Transform3D(Basis(Vector3.UP, -side * 0.28) * Basis(Vector3.RIGHT, _pitch[i]), ankle)
		var to := _hands[i]
		var from := SHOULDER * Vector3(side, 1, 1)
		var way := (to - from).normalized()
		var hint: Vector3 = Basis(Vector3.RIGHT, PI * 0.5) * way
		if i == 1 and stick_on:
			hint = _hips.basis.inverse() * _lean
		var wrist := _two(_upper[i], _fore[i], from, to, ARM, FORE, Vector3(side * 0.7, -0.25, 0.75), hint)
		if i == 1 and _stick != null:
			_stick.visible = stick_on
			var b := _fore[1].basis
			var up := hint.normalized()   # (it stands as he leans on it, not square to his arm)
			_stick.transform = Transform3D(_down(-up, -b.y.cross(up).cross(up)), wrist + b * (Vector3(-0.0160, -0.0640, 0.0) * S))
