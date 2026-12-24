@tool
class_name BackbreakerRig
extends FleshRig
## Backbreaker's body: bent backward so far that it is a hoop when it rolls and a bow when it stands, its own tendon the string. All of it lies in one plane, feet to
## head, and every joint only says how far it bends backward: nothing at all and it's straight. BackbreakerMover says what it does, this shows it.

@export_group("Pose")
## Its hand at its next rib, to pull it out.
@export_range(0.0, 1.0) var take := 0.0
## Its string drawn back, and its back bent that much further.
@export_range(0.0, 1.0) var draw := 0.0
## Knocked over: it lies on its back.
@export_range(0.0, 1.0) var down := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0
## (Only here in the editor, to look at it) rolled up into a hoop.
@export_range(0.0, 1.0) var hoop := 0.0
@export_group("Sounds")
## Its bones on the floor, twice each time it rolls round.
@export var clack_sound: SoundDef
## Its string snaps as it dies.
@export var snap_sound: SoundDef

const HIPS_LONG := 0.30
const WAIST := 0.19
const THIGH := 1.12
const SHIN := 1.10
const HIP := Vector3(0.155, 0, 0)
const SHOULDER := Vector3(0.345, 0.50, 0.02)   # (on its chest)
const NECK := Vector3(0, 0.62, 0.04)
const NECK_LONG := 0.17
const TIE := Vector3(0, 0.60, 0.16)            # where its tendon is wound round its neck...
const ANKLE_TIE := Vector3(0, -0.98, 0.08)     # ...and round its ankles (on its shins)
const HINGE := Vector3(0, 0.211, 0)            # its jaw, on its head
const STRING_LONG := 0.36
const LOCK_LONG := 0.17
const RIBS: Array[Vector3] = [Vector3(0.245, 0.15, -0.085), Vector3(0.305, 0.29, -0.095), Vector3(0.285, 0.43, -0.085)]   # where they're hinged (the right ones)
const PIN := Vector3(0, 0.30, 0.0)             # where the bone goes through its chest
const BACK := 0.20                             # how thick its chest is behind that

# how far each joint is bent backward, degrees: hips (right, left), knees, ankles, its broken back, its neck, and how far its jaw hangs open
const BOW: Array[float] = [40.0, 35.0, 46.0, 50.0, 0.0, 68.0, 0.0, 12.0]
const DRAWN: Array[float] = [54.0, 58.0, 92.0, 88.0, 0.0, 74.0, 0.0, 42.0]
const HOOP: Array[float] = [50.0, 50.0, 62.0, 62.0, 112.0, 100.0, 44.0, 5.0]
const HANGS: Array[float] = [-36.0, -30.0, 52.0, 46.0, 45.0, -16.0, -36.0, 34.0]
const FLOWN: Array[float] = [-78.0, -66.0, 14.0, 22.0, 60.0, -58.0, -46.0, 46.0]
const LIES: Array[float] = [-54.0, -30.0, 78.0, 40.0, 30.0, -6.0, 26.0, 36.0]
# the hoop, seen from the side, standing up straight at its hips (up, back): its middle, and what of it touches the floor as it rolls (with how thick it is there)
const MIDDLE := Vector2(-0.05, 0.914)
const ROUND := 0.98                            # how far it gets with each radian it turns, metres

var side := 1.0            ## which side its head is on as it stands: 1 = its right
var _b := PackedFloat32Array()      # how far each joint is bent now
var _hb := PackedFloat32Array()     # ...and nailed, hanging after what holds it
var _wheel := 0.0
var _held := 0.0
var _held_as := Basis.IDENTITY
var _drawn := 0.0
var _drawn_v := 0.0
var _draw_was := 0.0
var _phi := 0.0            # how far round it has rolled
var _yaw := 0.0            # which way it rolls (this rig's space)
var _yaw_was := 0.0
var _lean := 0.0
var _wobble := 0.0
var _wobble_t := 0.0
var _mid := Vector3(0, 0.2, 0.2)    # the middle of its string
var _mid_v := Vector3.ZERO
var _ribs_were := 0        # how many it had: one more, and it jerks
var _rib_out := -1         # which of its ribs it has in its hand (-1: none)
var _dead := false
var _touch: Array[Vector3] = []     # (up, back, how thick)
var _strings: Array[Node3D] = []
var _ribs: Array[Node3D] = []       # in the order it uses them up, the last one first
var _waists: Array[Node3D] = []
var _necks: Array[Node3D] = []
var _hair: Array = []               # [string, its pieces, where on its head]
var _rope := LooseString.new(9, 3.0)   # its string while it's nailed: off its ankles, hanging from its neck

@onready var hips: Node3D = $Hips
@onready var chest: Node3D = $Hips/Waist1/Waist2/Waist3/Chest
@onready var head: Node3D = $Hips/Waist1/Waist2/Waist3/Chest/Head
@onready var jaw: Node3D = $Hips/Waist1/Waist2/Waist3/Chest/Head/Jaw
@onready var nail: Node3D = $Hips/Waist1/Waist2/Waist3/Chest/Nail
@onready var nock: Node3D = $Nock
@onready var muzzle: Node3D = $Muzzle


func _ready() -> void:
	super()
	if _f != null:
		_f.died.connect(_dies)


func _build() -> void:
	limbs.clear()
	_b.resize(BOW.size())
	_hb.resize(BOW.size())
	for i in BOW.size():
		_b[i] = BOW[i]
		_hb[i] = FLOWN[i]
	_waists.assign([$Hips/Waist1, $Hips/Waist1/Waist2, $Hips/Waist1/Waist2/Waist3])
	_necks.assign([chest.get_node("Neck1"), chest.get_node("Neck2")])
	for i in 3:
		_ribs.append(chest.get_node("RibR%d" % (i + 1)))
		_ribs.append(chest.get_node("RibL%d" % (i + 1)))
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		for which: String in ["Thigh/Shin/Foot", "Arm/Forearm/Hand"]:
			var n := which.split("/")
			var l := Limb.new()
			l.upper = get_node(n[0] + r)
			l.lower = get_node(n[1] + r)
			l.foot = get_node(n[2] + r)
			l.root = hips if n[0] == "Thigh" else chest
			l.joint = (HIP if n[0] == "Thigh" else SHOULDER) * Vector3(s, 1, 1)
			l.upper_length = THIGH if n[0] == "Thigh" else 0.74
			l.lower_length = SHIN if n[0] == "Thigh" else 0.72
			l.side = s
			limbs.append(l)
		var bits: Array[Node3D] = []
		for i in 3:
			bits.append(head.get_node("Lock%s%d" % [r, i + 1]))
		var string := LooseString.new(4, LOCK_LONG * 3.0)
		string.slows = 5.0
		_hair.append([string, bits, Vector3(0.055 * s, 0.55, 0.16)])
	for i in 8:
		_strings.append(get_node("String%d" % (i + 1)))
	_find_what_touches()


func _walks() -> bool:
	return false


# What of the hoop touches the floor as it rolls: up and back from its hips, standing up straight there.
func _find_what_touches() -> void:
	_touch.clear()
	var at := Vector2(0, 0)
	var a := deg_to_rad(HOOP[0])
	_touch.append(Vector3(0.0, -0.02, 0.14))
	at -= Vector2(cos(a), -sin(a)) * THIGH
	_touch.append(Vector3(at.x, at.y, 0.15))
	var thigh := at * 0.5
	_touch.append(Vector3(thigh.x, thigh.y, 0.17))
	a += deg_to_rad(HOOP[2])
	var ankle := at - Vector2(cos(a), -sin(a)) * SHIN
	_touch.append(Vector3((at.x + ankle.x) * 0.5, (at.y + ankle.y) * 0.5, 0.16))
	_touch.append(Vector3(ankle.x, ankle.y, 0.16))
	a = 0.0
	at = Vector2(HIPS_LONG, 0.03)
	for i in 3:
		a += deg_to_rad(HOOP[5] / 4.0)
		at += Vector2(cos(a), sin(a)) * WAIST
		_touch.append(Vector3(at.x, at.y, 0.14))
	a += deg_to_rad(HOOP[5] / 4.0)
	var front := Vector2(sin(a), -cos(a))
	for up: float in [0.12, 0.45]:   # (its ribs, shut)
		var p := at + Vector2(cos(a), sin(a)) * up + front * 0.34
		_touch.append(Vector3(p.x, p.y, 0.05))
	at += Vector2(cos(a), sin(a)) * 0.62
	a += deg_to_rad(HOOP[6])
	var face := at + Vector2(cos(a), sin(a)) * 0.55 + Vector2(sin(a), -cos(a)) * 0.12
	_touch.append(Vector3(face.x, face.y, 0.12))


func _pose_body(delta: float) -> void:
	if _dead:
		return
	_t += delta
	var m := _f.mover as BackbreakerMover if _f != null else null
	var state := m.state if m != null else BackbreakerMover.Is.STANDS
	_what_it_does(m, state, delta)
	var ww := smoothstep(0.0, 1.0, _wheel)
	var pull := _drawn
	var shake := sin(_t * 71.0) * 0.016 * smoothstep(0.55, 1.0, draw) + sin(_t * 1.9) * 0.02 * (1.0 - draw)
	for i in _b.size():
		_b[i] = lerpf(lerpf(BOW[i], DRAWN[i], pull + shake), HOOP[i], ww)
	_b[5] += stagger * 34.0 + (sin(_t * 43.0) * 1.6 if state == BackbreakerMover.Is.GROWS else 0.0)
	_b[7] = maxf(_b[7], 0.0)
	var h := _bow_hips(pull).interpolate_with(_hoop_hips(m, delta), ww)
	if _held > 0.0:
		_hang_limp(m, state, delta)
		for i in _b.size():
			_b[i] = lerpf(_b[i], _hb[i], _held)
		h = h.interpolate_with(_held_hips(m, state), _held)
	_place_all(h, delta, ww, pull, m, state)


# From what its mover does to how far it is each of its shapes.
func _what_it_does(m: BackbreakerMover, state: int, delta: float) -> void:
	var rolled := state == BackbreakerMover.Is.GATHERS or state == BackbreakerMover.Is.ROLLS
	if m == null or Engine.is_editor_hint():
		_wheel = hoop
	elif rolled:
		_wheel = move_toward(_wheel, 1.0, delta / maxf(m.gathers * 0.9, 0.01))
	elif _wheel > 0.0:
		if _wheel >= 1.0:   # (it falls open: it wobbles, and its back swings past where it stops)
			_wobble = 0.30
			_wobble_t = 0.0
			_drawn = 0.7
			_drawn_v = 0.0
			side = 1.0 if sin(_yaw) < 0.0 else -1.0
		_wheel = move_toward(_wheel, 0.0, delta / maxf(m.settles * 0.55, 0.01))
	var pinned := state == BackbreakerMover.Is.FLIES or state == BackbreakerMover.Is.NAILED
	var falls := pinned or down > 0.0
	if falls and _held <= 0.0:
		_held_as = _held_chest(m, state)
	_held = 1.0 if m == null and falls else move_toward(_held, 1.0 if falls else 0.0, delta * (14.0 if falls else 3.4))
	if m != null:
		if m.ribs > _ribs_were and state == BackbreakerMover.Is.GROWS:
			_drawn_v += 9.0
		_ribs_were = m.ribs
	# its back: drawn, it goes with its hand; let go, it swings
	var k := 1100.0 if draw >= _draw_was and draw > 0.0 else 620.0
	var slows := 60.0 if draw >= _draw_was and draw > 0.0 else 9.0
	_draw_was = draw
	if delta > 0.0:
		var step := minf(delta, 0.034) * 0.5
		for i in 2:
			_drawn_v += ((draw - _drawn) * k - _drawn_v * slows) * step
			_drawn = clampf(_drawn + _drawn_v * step, -0.5, 1.3)
	else:
		_drawn = draw


# ---------------------------------------------------------------- where its hips are, in each of its shapes

# Standing: its plane is across your view, its feet on one side of it, its shoulders on the other, its belly up and a little toward you.
func _bow_hips(pull: float) -> Transform3D:
	var h := deg_to_rad((_b[0] + _b[1]) * 0.5)
	var k := h + deg_to_rad((_b[2] + _b[3]) * 0.5)
	var ankle := Vector2(-cos(h), -sin(h)) * THIGH + Vector2(-cos(k), -sin(k)) * SHIN
	var w := deg_to_rad(_b[5] * 0.25)
	var neck := Vector2(HIPS_LONG, -0.03)
	for i in range(1, 4):
		neck += Vector2(cos(w * i), -sin(w * i)) * WAIST
	neck += Vector2(cos(w * 4.0), -sin(w * 4.0)) * NECK.y + Vector2(-sin(w * 4.0), -cos(w * 4.0)) * NECK.z
	var d := neck - ankle
	var turn := asin(clampf(0.05 / maxf(d.length(), 0.1), -1.0, 1.0)) - atan2(d.y, d.x)
	ankle = ankle.rotated(turn)
	neck = neck.rotated(turn)
	var leans := deg_to_rad(lerpf(8.0, 18.0, pull) - stagger * 26.0)
	var up := 0.13 - minf(ankle.y, neck.y)
	var b := Basis(Vector3.RIGHT, -leans) * Basis(Vector3.BACK, turn * side) * Basis(Vector3(0, 0, -side), Vector3(side, 0, 0), Vector3(0, -1, 0))
	return Transform3D(b, Vector3(-(ankle.x + neck.x) * 0.5 * side, up * cos(leans), -up * sin(leans)))


# Rolling: its plane goes the way it goes. It leans into its curves, bumps along on its knees and its head, and wobbles as it stops.
func _hoop_hips(m: BackbreakerMover, delta: float) -> Transform3D:
	if m != null and delta > 0.0:
		var fast := Vector2(_f.velocity.x, _f.velocity.z).length()
		var before := _phi
		if m.state == BackbreakerMover.Is.ROLLS:
			var turns := fast * delta / (ROUND * _f.size)
			var goes_on := m.left / (ROUND * _f.size)
			if goes_on < 9.0 and goes_on > 0.2:   # (it stops belly up: it turns a little more, or less, on its last metres)
				turns *= clampf((ceilf((_phi + goes_on * 0.7) / TAU) * TAU - _phi) / goes_on, 0.5, 1.6)
			_phi += turns
		else:
			_phi = lerpf(_phi, roundf(_phi / TAU) * TAU, 1.0 - exp(-16.0 * delta))
		if floorf(_phi / PI) != floorf(before / PI) and fast > 3.0:
			Sfx.play_def(clack_sound, global_position)
		var yaw := angle_difference(_f.global_rotation.y, m.heading)
		if _wheel < 0.05:
			_yaw = yaw
			_yaw_was = m.heading
		_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-24.0 * delta))
		var bends := angle_difference(_yaw_was, m.heading) / delta
		_yaw_was = m.heading
		_lean = lerpf(_lean, clampf(atan(fast * bends / 24.0), -0.65, 0.65), 1.0 - exp(-10.0 * delta))
		_wobble_t += delta
	var wobbles := _wobble * exp(-4.5 * _wobble_t) * sin(_wobble_t * 21.0)
	var turned := Vector2(cos(_phi), sin(_phi))
	var low := 0.0
	for p in _touch:   # (belly up at 0: "up" from its hips goes forward, "back" goes down)
		var ahead := p.x - MIDDLE.x
		var under := MIDDLE.y - p.y
		low = minf(low, under * turned.x - ahead * turned.y - p.z)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.BACK, _lean + wobbles)
	var rolled := Basis(Vector3.RIGHT, -_phi) * Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))
	return Transform3D(b * rolled, b * (Vector3(0, -low, 0) + rolled * Vector3(0, -MIDDLE.x, -MIDDLE.y)))


# Nailed, or flying there with the bone in it, or knocked over: how its chest lies.
func _held_chest(m: BackbreakerMover, state: int) -> Basis:
	var way := Vector3.BACK
	if m != null and state != BackbreakerMover.Is.STANDS:
		way = global_basis.orthonormalized().inverse() * m.pin_way
		way.y = 0.0
		way = way.normalized() if way.length() > 0.01 else Vector3.BACK
	if state == BackbreakerMover.Is.FLIES or (state == BackbreakerMover.Is.NAILED and m.on_wall):
		return Basis.looking_at(-way, Vector3.UP) * Basis(Vector3.RIGHT, -0.16) * Basis(Vector3.BACK, sin(_t * 2.3) * 0.05)
	return Basis(way.cross(Vector3.DOWN), way, Vector3.DOWN)


func _held_hips(m: BackbreakerMover, state: int) -> Transform3D:
	var b := _held_as * Basis(Vector3.RIGHT, deg_to_rad(-_b[5]))
	var t := Transform3D(b, Vector3.ZERO)
	var chest_at := t * _trunk(3)
	var at := Vector3(0, 0.06, 0.55)
	if state != BackbreakerMover.Is.STANDS and m != null:
		at = global_transform.affine_inverse() * m.pin
	t.origin = at - chest_at * (PIN + Vector3(0, 0, BACK))
	return t


# What isn't held swings after what is; its legs kick, and at the end it takes the bone in both hands and pulls.
func _hang_limp(m: BackbreakerMover, state: int, delta: float) -> void:
	var to := LIES
	var stiff := 9.0
	if state == BackbreakerMover.Is.FLIES:
		to = FLOWN
		stiff = 26.0
	elif state == BackbreakerMover.Is.NAILED and m.on_wall:
		to = HANGS
		stiff = 13.0
	var tears := _tears()
	var kicks := (sin(_t * 1.7) * 0.3 + 0.8) * (1.0 + tears * 0.5) if state != BackbreakerMover.Is.FLIES else 0.0
	var a := _t * (10.0 + tears * 7.0)
	var own: Array[float] = [sin(a) * 38.0 * kicks, -sin(a) * 38.0 * kicks, cos(a) * 27.0 * kicks, -cos(a) * 27.0 * kicks, 0.0, tears * (26.0 if to == HANGS else -22.0) * (0.6 + 0.4 * sin(_t * 37.0)), sin(_t * 3.1) * 9.0 - tears * 14.0, sin(_t * 5.3) * 8.0]
	for i in _hb.size():
		_hb[i] = lerpf(_hb[i], to[i] + own[i], 1.0 - exp(-stiff * delta)) if delta > 0.0 else to[i]
	if to == LIES:   # (its legs kick up, never into the floor)
		for i in 2:
			_hb[i] = minf(_hb[i], -6.0)
			_hb[2 + i] = clampf(_hb[2 + i], 0.0, -1.9 * _hb[i])
	elif to == HANGS:
		_keep_off_the_floor(hips.position.y - 0.17)
	_held_as = _held_as.orthonormalized().slerp(_held_chest(m, state).orthonormalized(), 1.0 - exp(-20.0 * delta)) if delta > 0.0 else _held_chest(m, state)


# Hanging that high over the floor, not high enough for its legs: they scrabble along it instead.
func _keep_off_the_floor(high: float) -> void:
	for i in 2:
		var hip := maxf(deg_to_rad(-_hb[i]), acos(clampf(high / THIGH, 0.0, 1.0)))
		var shin := hip - deg_to_rad(_hb[2 + i])
		shin = maxf(shin, acos(clampf((high - THIGH * cos(hip)) / SHIN, 0.0, 1.0)))
		if shin > hip:   # (its knee doesn't bend that way: its whole leg goes up)
			hip = maxf(hip, acos(clampf(high / (THIGH + SHIN), 0.0, 1.0)))
			shin = hip
		if high < THIGH + SHIN:
			_hb[i] = -rad_to_deg(hip)
			_hb[2 + i] = rad_to_deg(hip - shin)


# How hard it pulls itself off (the last of the time it's held).
func _tears() -> float:
	if _f == null or not _f.is_down():
		return 0.0
	return smoothstep(0.85, 0.55, _f.open_left())


# ---------------------------------------------------------------- all its pieces

# Its waist and its chest, from its hips: how each lies on the one before it.
func _joint(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(_b[5] * 0.25)), Vector3(0, HIPS_LONG, 0.03) if i == 0 else Vector3(0, WAIST, 0))


func _trunk(last: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	for i in last + 1:
		t *= _joint(i)
	return t


func _place_all(h: Transform3D, delta: float, ww: float, pull: float, m: BackbreakerMover, state: int) -> void:
	hips.transform = h
	for i in 3:
		_waists[i].transform = _joint(i)
	chest.transform = _joint(3)
	var c := h * _trunk(3)
	var stands := (1.0 - ww) * (1.0 - _held)
	_place_legs(h, stands)
	_place_head(c, stands, pull)
	_place_ribs(m, ww)
	_place_string(c, delta, ww, pull)
	_place_arms(c, ww, state)
	_place_bones(state)
	_place_hair(delta)


func _place_legs(h: Transform3D, stands: float) -> void:
	for l in limbs:
		if l.root != hips:
			continue
		var i := 0 if l.side > 0.0 else 1
		var thigh := h * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-_b[i])), l.joint)
		var shin := thigh * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-_b[2 + i])), Vector3(0, -THIGH, 0))
		var foot := shin * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-_b[4])), Vector3(0, -SHIN, 0))
		if stands > 0.0:   # (flat on the floor, its toes out; the one nearer you turned to you)
			var out := side * (PI * 0.5 - (0.45 if l.side * side > 0.0 else 0.1))
			var flat := Transform3D(Basis(Vector3.UP, out), Vector3(foot.origin.x, maxf(foot.origin.y, 0.10), foot.origin.z))
			foot = foot.interpolate_with(flat, stands)
		l.upper.transform = thigh
		l.lower.transform = shin
		l.foot.transform = foot


# Standing, its neck is broken round so that it looks through itself, cocked, along its bone; else its head goes on with the hoop, or lolls.
func _place_head(c: Transform3D, stands: float, pull: float) -> void:
	var a := deg_to_rad(_b[6])
	var on := c * Transform3D(Basis(Vector3.RIGHT, a), NECK + Vector3(0, cos(a * 0.5), sin(a * 0.5)) * NECK_LONG * 2.0)
	var from := c * NECK
	if stands > 0.0:
		var cocked := lerpf(-24.0, -14.0, pull) + sin(_t * 1.1) * 5.0 * (1.0 - draw)
		var looks := Vector3(-side * lerpf(0.34, 0.16, pull), lerpf(0.20, 0.33, pull) + sin(_t * 1.9) * 0.012, lerpf(-0.20, -0.24, pull))
		var up := 0.0
		if _f != null and is_instance_valid(_f.target):
			var d := global_basis.orthonormalized().inverse() * (_f.target.global_position + Vector3.UP * 1.3 - to_global(from + looks))
			up = clampf(atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.1)), -0.5, 0.9)
		var b := Basis(Vector3.RIGHT, up) * Basis(Vector3.BACK, -deg_to_rad(cocked) * side + stagger * 0.6)
		on = on.interpolate_with(Transform3D(b, from + looks), stands)
	_set_in_rig(head, on)
	jaw.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(_b[7])), HINGE)
	var into := on * Vector3(0, 0.05, 0.05)
	var bend := into.distance_to(from) * 0.35
	var way := curve(from, c.basis.y * bend, -on.basis.y * bend, into, 3)
	for i in 2:
		var y := way[i + 1] - way[i]
		var l := maxf(y.length(), 0.01)
		y /= l
		var z := c.basis.z - y * y.dot(c.basis.z)
		z = z.normalized() if z.length() > 0.05 else c.basis.x.cross(y).normalized()
		_set_in_rig(_necks[i], Transform3D(Basis(y.cross(z), y * (l / NECK_LONG), z), way[i]))


# Its ribs: shut over its chest as it rolls, open like a quiver as it stands. Count them: that's how many it has left to shoot.
func _place_ribs(m: BackbreakerMover, ww: float) -> void:
	var has := m.ribs if m != null else _ribs.size()
	var coming := m.next_rib() if m != null else 0.0
	if _rib_out < 0 and take > 0.96:
		_rib_out = has - 1
	elif has <= _rib_out or (take <= 0.0 and draw <= 0.0):   # (it's gone; or it was knocked out of its hand)
		_rib_out = -1
	for i in _ribs.size():
		var s := 1.0 if i % 2 == 0 else -1.0
		var row := i >> 1
		var grows := 1.0 if i < has else (coming if i == has else 0.0)
		_ribs[i].visible = grows > 0.0 and i != _rib_out
		var open := clampf(1.0 - ww - _held * 0.25 + _drawn_v * 0.012, 0.0, 1.15)
		var b := Basis(Vector3.UP, -s * deg_to_rad(62.0 + [8.0, 0.0, -6.0][row]) * open) * Basis(Vector3.RIGHT, [-0.22, 0.0, 0.22][row] * open)
		_ribs[i].transform = Transform3D(b.scaled(Vector3.ONE * maxf(grows, 0.05)), RIBS[row] * Vector3(s, 1, 1))


# Its string: from its neck to its ankles. Its hand holds the middle, or it swings there by itself.
func _place_string(c: Transform3D, delta: float, ww: float, pull: float) -> void:
	var tied := (limbs[0].lower.transform * ANKLE_TIE + limbs[2].lower.transform * ANKLE_TIE) * 0.5
	var neck := c * TIE
	var half := (tied + neck) * 0.5
	var hand := Vector3(lerpf(0.0, -0.40, pull) * side, lerpf(0.42, 0.74, pull), lerpf(0.35, 0.80, pull))
	var want := half.lerp(hand, clampf(draw, 0.0, 1.0))
	if ww > 0.0:   # (rolled up it's too long: it hangs in, over the middle)
		want = want.lerp(half + (hips.transform * Vector3(0, MIDDLE.x, MIDDLE.y) - half) * 1.25, ww)
	if draw > 0.02 or delta <= 0.0 or _mid.distance_to(want) > 3.0:
		_mid = want
		_mid_v = Vector3.ZERO
	else:
		var step := minf(delta, 0.034) * 0.25
		for i in 4:
			_mid_v += ((want - _mid) * 2600.0 - _mid_v * 11.0) * step
			_mid += _mid_v * step
	var line := PackedVector3Array([tied, _mid, neck])
	var into := global_transform.affine_inverse()
	if _held > 0.0:
		_rope.floor_y = _f.global_position.y + 0.05 if _f != null else -INF
		_rope.step(global_transform * (c * Vector3(-0.22, 0.60, -0.12)), delta)
	else:
		_rope.points[0] = Vector3.INF
	var a := tied.distance_to(_mid)
	var b := neck.distance_to(_mid)
	var n := _strings.size()
	var first := clampi(roundi(n * a / maxf(a + b, 0.01)), 1, n - 1)
	for i in n:   # (a whole number of pieces to its middle: it bends there and nowhere else)
		var from := line[0].lerp(line[1], float(i) / first) if i < first else line[1].lerp(line[2], float(i - first) / (n - first))
		var to := line[0].lerp(line[1], float(i + 1) / first) if i < first else line[1].lerp(line[2], float(i + 1 - first) / (n - first))
		if _held > 0.0:
			from = from.lerp(into * _rope.points[n - i], _held)
			to = to.lerp(into * _rope.points[n - 1 - i], _held)
		_hang(_strings[i], from, to, Vector3.FORWARD)
		_strings[i].basis = _strings[i].basis * Basis.from_scale(Vector3(1.0, maxf(from.distance_to(to), 0.01) / STRING_LONG, 1.0))


func _place_arms(c: Transform3D, ww: float, state: int) -> void:
	var tears := _tears()
	for l in limbs:
		if l.root != chest:
			continue
		var s := l.side
		var shoulder := c * l.joint
		var to: Vector3
		var pole: Vector3
		var front := Vector3.FORWARD
		var points: Vector3
		if s * side > 0.0:   # (the one nearer you holds it up)
			to = Vector3(shoulder.x + side * 0.16, 0.19, shoulder.z - 0.66 + stagger * 0.3)
			pole = Vector3(side * 0.5, 1.0, -0.3)
			points = Vector3(side * 0.05, -0.6, -1.0)
		else:   # (the other one has the string, or the next rib)
			var holds := _mid
			if take > 0.0:
				var next := _next_rib()
				holds = holds.lerp(c * (RIBS[next >> 1] * Vector3(1.0 if next % 2 == 0 else -1.0, 1, 1) + Vector3(0, 0, -0.12)), smoothstep(0.0, 1.0, take))
			to = holds + (shoulder - holds).normalized() * 0.18
			pole = Vector3(side * 0.4, 1.0, 0.5)
			points = holds - to
		if ww > 0.0:   # (rolled up, it holds its own ankles)
			var ankle := (limbs[0] if s > 0.0 else limbs[2]).lower.transform * Vector3(0, -0.90, 0.06)
			var grip := ankle + (shoulder - ankle).normalized() * 0.17
			var out := ((shoulder + ankle) * 0.5 - hips.transform * Vector3(0, MIDDLE.x, MIDDLE.y)).normalized()
			to = to.lerp(grip, ww)
			pole = pole.lerp(out, ww)
			front = front.lerp(out, ww)
			points = points.lerp(ankle - shoulder, ww)
		if _held > 0.0:
			var face := -c.basis.z
			var bone := c * (PIN + Vector3(0.05 * s, 0.0, -0.42))
			var out := c.basis.x * s
			var flails := shoulder + (out * 0.45 + c.basis.y * (-0.9 + sin(_t * 6.1 + s) * 0.35) + face * (0.45 + cos(_t * 6.1 + s) * 0.3)) if state != BackbreakerMover.Is.FLIES \
				else shoulder + face * 1.3 + out * 0.15 + c.basis.y * 0.1
			var grabs := tears if s < 0.0 else (0.0 if state == BackbreakerMover.Is.FLIES or not nail.visible else 1.0)
			to = to.lerp(flails.lerp(bone, grabs), _held)
			pole = pole.lerp(out * 1.0 - c.basis.y * 0.6, _held)
			front = front.lerp(face, _held)
			points = points.lerp((to - shoulder).lerp(-out * 0.8 + face * 0.4, grabs), _held)
		l.pole = c.basis.inverse() * pole
		l.pole.x *= s   # (_reach mirrors it)
		_reach(l, to, 0.0)
		var wrist := l.foot.position
		_hang(l.foot, wrist, wrist + (points if points.length() > 0.01 else Vector3.DOWN), front.lerp(Vector3.DOWN, (1.0 - ww) * (1.0 - _held)))


func _next_rib() -> int:
	var m := _f.mover as BackbreakerMover if _f != null else null
	return clampi((m.ribs if m != null else _ribs.size()) - 1, 0, _ribs.size() - 1)


# The rib on its string, and where it flies off from; the one it's nailed with.
func _place_bones(state: int) -> void:
	var at := _mid
	if draw < 0.15:
		for l in limbs:
			if l.root == chest and l.side * side < 0.0:
				at = l.foot.transform * Vector3(0, -0.18, -0.05)
	var way := Vector3(0, 0.04, -1)
	if _f != null and is_instance_valid(_f.target):
		way = (global_transform.affine_inverse() * (_f.target.global_position + Vector3.UP * 0.9) - at).normalized()
	if draw < 0.15:
		way = Vector3(-side * 0.5, 0.9, -0.6).normalized().slerp(way, clampf(draw / 0.15, 0.0, 1.0))
	nock.visible = _rib_out >= 0 and _held <= 0.0
	_hang(nock, at - way * 0.04, at + way, Vector3.UP)
	muzzle.position = at + way * 0.75
	nail.visible = state == BackbreakerMover.Is.FLIES or state == BackbreakerMover.Is.NAILED
	if nail.visible:
		nail.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), PIN + Vector3(0, 0, -0.62 + sin(_t * 41.0) * 0.03 * _tears()))


func _place_hair(delta: float) -> void:
	var g := global_transform
	var back := g.affine_inverse()
	var on := _in_rig(head)
	var into := on.affine_inverse()
	for r: Array in _hair:
		var string: LooseString = r[0]
		string.floor_y = _f.global_position.y + 0.04 if _f != null else -INF
		string.step(g * (on * (r[2] as Vector3)), delta)
		var bits: Array[Node3D] = r[1]
		for i in bits.size():
			_hang(bits[i], back * string.points[i], back * string.points[i + 1], on.basis.x)
			bits[i].transform = into * bits[i].transform


func _set_in_rig(n: Node3D, t: Transform3D) -> void:
	n.transform = _in_rig(n.get_parent() as Node3D).affine_inverse() * t


# ---------------------------------------------------------------- its end

# Its string snaps, and it springs out straight, up off the floor; then it falls as a body falls (DeadBody). Hanging on a wall it's straight already.
func _dies() -> void:
	var m := _f.mover as BackbreakerMover
	Sfx.play_def(snap_sound, global_position + Vector3.UP)
	nock.visible = false
	if _f.death.cut != null:   # (cut through: its halves fly apart as they are)
		_spring_up()
	elif _held < 0.5:
		var way := global_basis.orthonormalized() * (hips.basis.y * Vector3(1, 0, 1))
		way = way.normalized() if way.length() > 0.05 else global_basis.orthonormalized().x
		var at := hips.global_position
		at.y = maxf(at.y, _f.global_position.y + 0.9 * _f.size)
		var space := get_world_3d().direct_space_state
		var ahead := _free(space, at, way, 1.75 * _f.size)
		var behind := _free(space, at, -way, 2.75 * _f.size)
		if ahead + behind > 3.2 * _f.size:   # (no room to lie straight: it stays bent)
			at += way * ((ahead - 1.75 * _f.size) - (behind - 2.75 * _f.size))
			_b.fill(4.0)
			var into := global_transform.affine_inverse()
			var flat := (into.basis * way).normalized()
			_held = 1.0   # (nothing of it holds itself up)
			_place_all(Transform3D(Basis(flat.cross(Vector3.DOWN), flat, Vector3.DOWN), into * at), 0.0, 0.0, 0.0, m, BackbreakerMover.Is.STANDS)
			_held = 0.0
			_lay_arms()
			_spring_up()
	_snap_string()
	_dead = true


# How far it is to a wall that way, `most` at the most.
func _free(space: PhysicsDirectSpaceState3D, at: Vector3, way: Vector3, most: float) -> float:
	var hit := LevelRay.hit(_f, space, at, at + way * most)
	return most if hit.is_empty() else maxf(at.distance_to(hit["position"]) - 0.15, 0.0)


# Both its arms thrown out over its head.
func _lay_arms() -> void:
	var c := _in_rig(chest)
	for l in limbs:
		if l.root != chest:
			continue
		var shoulder := c * l.joint
		var to := shoulder + c.basis.x * l.side * 0.75 + c.basis.y * 1.1
		l.pole = Vector3(1, 0, 0)
		_reach(l, to, 0.0)
		_hang(l.foot, l.foot.position, l.foot.position + (to - shoulder), -c.basis.z)


# The two halves of its string hang on it, curled up: one on its neck, one on an ankle.
func _snap_string() -> void:
	for i in _strings.size():
		if _held > 0.5:   # (nailed: it hangs from its neck already)
			_strings[i].reparent(chest)
			continue
		var on: Node3D = limbs[0].lower if i < 4 else chest
		var root := ANKLE_TIE if i < 4 else TIE
		var n := i % 4
		_strings[i].reparent(on, false)
		var from := root + Vector3(sin(n * 1.5) * 0.10, (0.16 if i < 4 else -0.16) * n, 0.05 + 0.10 * n)
		var to := root + Vector3(sin((n + 1) * 1.5) * 0.10, (0.16 if i < 4 else -0.16) * (n + 1), 0.05 + 0.10 * (n + 1))
		_hang(_strings[i], from, to, Vector3.FORWARD)
		_strings[i].basis = _strings[i].basis * Basis.from_scale(Vector3(1.0, from.distance_to(to) / STRING_LONG, 1.0))


# Its body is made on the next frame (FighterDeath): then what sprang throws it up.
func _spring_up() -> void:
	var me := _f.get_instance_id()
	var tree := get_tree()
	for i in 60:   # (cut through, it stands there a moment first)
		await tree.process_frame
		var it := DeadBodies.all.find_custom(func(b: DeadBody) -> bool: return b.was_alive == me)
		if it >= 0:
			var b := DeadBodies.all[it]
			for p in b.pieces:
				b.push(p, Vector3.UP * 3.4, Vector3.ZERO)
			return
