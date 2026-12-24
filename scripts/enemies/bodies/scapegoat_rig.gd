@tool
class_name ScapegoatRig
extends FleshRig
## The Scapegoat's body: a goat that stands up like a priest, its front hooves together. Its wool is panels of long locks round its hips and its
## shoulders, each swinging by itself; its head never leaves you. Coming for it puts it on all fours. What it takes for the others opens on it as
## wounds, and its wool soaks up the blood.

@export_group("Pose")
## On all fours: 1 = a goat, 0 = it stands. (In a fight how it runs says so: ScapegoatMover.)
@export_range(0.0, 1.0) var fours := 0.0
## It lies on its back.
@export_range(0.0, 1.0) var down := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0

@export_group("Its wool")
## How hard its wool falls back to where it hangs. More = stiff with blood, less = it floats behind it.
@export_range(10.0, 400.0, 5.0) var wool_stiff := 95.0
## How soon its wool hangs still again. More = at once, less = it goes on swinging.
@export_range(1.0, 40.0, 0.5) var wool_calms := 8.0
## How much its wool streams back as it runs. 0 = not at all.
@export_range(0.0, 0.3, 0.005) var wool_streams := 0.045

@export_group("What it takes")
## How much further its wounds open where each hit comes out, from 0 (none) to 1 (as open as they get, from one hit).
@export_range(0.0, 1.0, 0.05) var wound_opens := 0.45
## How far it's thrown about by a hit it takes, in radians. 0 = it stands still under it.
@export_range(0.0, 1.0, 0.01) var jerks := 0.30
## Killed, it falls on its back: this fast, in radians per second. Less = it may sink down on its knees instead.
@export_range(0.0, 10.0, 0.1) var falls_back := 2.6
## How its wool looks once the blood is in it (its own look is in its meshes).
@export var soaked: Material

const HIPS := Vector3(0, 1.42, 0)
const CHEST := Vector3(0, 1.80, 0)
const NECK := Vector3(0, 2.34, -0.02)
const HEAD := Vector3(0, 2.68, -0.12)
const JAW := Vector3(0, -0.0855, -0.1482)
const CHIN := Vector3(0, -0.1311, -0.456)
const EAR := Vector3(0.131, 0.148, -0.057)
const BELL := Vector3(0.6441, 0.4902, 0.8151)     # near the point of its right horn
const PRAYS := Vector3(0.19, 0.13, -0.56)         # its wrists as it holds its hooves together (on its chest)
const SKIRTS := [0.0, 0.72, -0.72, 1.42, -1.42, 2.12, -2.12, 2.80, -2.80]      # round its hips: 0 = in front
const SKIRT_OUT := [0.27, 0.30, 0.30, 0.33, 0.33, 0.32, 0.32, 0.31, 0.31]
const CAPES := [1.0, -1.0, 1.72, -1.72, 2.45, -2.45, PI]                        # round its shoulders
const CAPE_OUT := [0.34, 0.34, 0.38, 0.38, 0.33, 0.33, 0.30]

const STAND := {"at": Vector3(0, 1.42, 0), "hips": Vector3.ZERO, "chest": Vector3(-0.04, 0, 0), "neck": Vector3(0.04, 0, 0), "hand": Vector3(0.20, 0.225, -0.42), "leg": Vector3(0.19, 0.52, 0.20),
	"feet_in_trunk": 0.0, "toes_out": 0.12}
const FOURS := {"at": Vector3(0, 1.18, 0.42), "hips": Vector3(-1.45, 0, 0), "chest": Vector3(0.05, 0, 0), "neck": Vector3(0.72, 0, 0), "hand": Vector3(0.20, 0.225, -0.52), "leg": Vector3(0.20, 0.52, 0.66),
	"toes_out": 0.03, "over": true}
const DOWN := {"at": Vector3(0, 0.40, 0.25), "hips": Vector3(1.42, 0, 0.10), "chest": Vector3(0.10, 0, 0.06), "neck": Vector3(-0.35, 0.3, 0), "leg": Vector3(0.34, 0.62, -0.62), "feet_in_trunk": 1.0}
const STAGGER := {"chest": Vector3(0.36, 0.10, 0.10), "neck": Vector3(0.22, 0, 0.1), "at": Vector3(0, 1.38, 0.10), "over": true}

## One panel of its wool: it hangs from its root and swings after it.
class Wool:
	var node: MeshInstance3D
	var on: Node3D            ## the piece of the trunk it hangs on
	var root := Vector3.ZERO  ## where on it
	var out := Vector3.ZERO   ## which way is out from there (that piece's space)
	var side := 0.0           ## which leg lifts it: 1 right, -1 left, 0 both
	var hem := 0.0            ## how far it stands off
	var way := Vector3.DOWN   ## which way it hangs now (this rig's space)
	var goes := Vector3.ZERO
	var is_soaked := false

var bleats := 0.0            ## its mouth is open: 1 = wide, and it closes by itself
var rings := 0.0             ## how hard its bell swings, dying down
var _wool: Array[Wool] = []
var _legs: Array[Limb] = []
var _arms: Array[Limb] = []
var _lies := 0.0
var _to_fours := 0.0         # 0..1 in even steps (fours eases it)
var _yaw := 0.0              # where its face is turned, round from straight ahead (any number of turns)
var _pitch := 0.0
var _back := 0.0             # how far it looks back over its own back as it runs: its neck stretches
var _beard := Vector3.DOWN
var _beard_goes := Vector3.ZERO
var _bell := Vector3.DOWN
var _bell_goes := Vector3.ZERO
var _jerk := Vector3.ZERO    # how it's thrown about now (turns round x and z), and how fast
var _jerk_goes := Vector3.ZERO
var _open := {}              # piece -> how open its wounds are
var _soak := 0.0             # the share of its wool that is soaked
var _last_v := Vector3.ZERO
var _dead := false

@onready var hips: Node3D = $Hips
@onready var chest: Node3D = $Hips/Chest
@onready var neck: Node3D = $Hips/Chest/Neck
@onready var head: Node3D = $Head
@onready var jaw: Node3D = $Head/Jaw
@onready var beard: Node3D = $Beard
@onready var bell: Node3D = $Bell


func _ready() -> void:
	super()
	if _f != null:
		_f.died.connect(_dies)


func _build() -> void:
	limbs.clear()
	_legs.clear()
	_arms.clear()
	_wool.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var g := Limb.new()
		g.upper = get_node("Thigh" + r)
		g.lower = get_node("Shin" + r)
		g.foot = get_node("Foot" + r)
		g.root = hips
		g.joint = Vector3(0.17 * s, -0.02, 0.04)
		g.upper_length = 0.62
		g.lower_length = 0.60
		g.pole = Vector3(0.18, 0.0, -1.0)
		g.pose = &"leg"
		g.side = s
		g.walk = 0.0 if s > 0.0 else 0.5
		g.run = 0.0 if s > 0.0 else 0.09
		_legs.append(g)
		limbs.append(g)
		var a := Limb.new()
		a.upper = get_node("Arm" + r)
		a.lower = get_node("Forearm" + r)
		a.foot = get_node("Hand" + r)
		a.root = chest
		a.joint = Vector3(0.33 * s, 0.42, -0.04)
		a.upper_length = 0.50
		a.lower_length = 0.50
		a.pole = Vector3(0.75, -1.0, 0.0)
		a.pose = &"hand"
		a.side = s
		a.walk = 0.25 if s < 0.0 else 0.75
		a.run = 0.46 if s > 0.0 else 0.56
		_arms.append(a)
		limbs.append(a)
	for i in SKIRTS.size():
		_add_wool("Skirt%d" % (i + 1), hips, SKIRTS[i], 0.20, SKIRT_OUT[i], 0.17)
	for i in CAPES.size():
		_add_wool("Cape%d" % (i + 1), chest, CAPES[i], 0.44, CAPE_OUT[i], 0.12)


func _add_wool(called: String, on: Node3D, turn: float, up: float, off: float, hem: float) -> void:
	var w := Wool.new()
	w.node = get_node(called)
	w.on = on
	w.out = Vector3(sin(turn), 0.0, -cos(turn))
	w.root = w.out * off + Vector3.UP * up
	w.side = 0.0 if absf(w.out.x) < 0.1 else signf(w.out.x)
	w.hem = hem
	_wool.append(w)


func _hips() -> Node3D:
	return hips


func _hips_rest() -> Vector3:
	return HIPS


func _eyes() -> Vector3:
	return head.position


func _walks() -> bool:
	return _lies < 0.5


func _stand() -> Dictionary:
	return STAND.duplicate()


func _poses() -> Array:
	return [[fours, FOURS], [stagger, STAGGER], [_lies, DOWN]]


# ---------------------------------------------------------------- what happens to it

## A hit it takes comes out at `at` on `piece` (what a hit of yours lands on: Hips, Chest, Head), `much` of its whole health, the way it came.
func takes(piece: StringName, much: float, from: Vector3) -> void:
	_open[piece] = minf(float(_open.get(piece, 0.0)) + wound_opens, 1.0)
	_soak = minf(_soak + much, 1.0)
	_show_wounds()
	bleats = 1.0
	ring(1.0)
	var way := global_basis.orthonormalized().inverse() * Vector3(from.x, 0.0, from.z).normalized()
	_jerk_goes += Vector3(way.z, 0.0, -way.x) * jerks * 22.0 * clampf(0.5 + much * 4.0, 0.5, 1.6)


## Its wounds as they are now: how much of its wool is soaked, how open those on its hips, its chest and its head are.
func wounds() -> Array:
	return [_soak, _open.get(&"Hips", 0.0), _open.get(&"Chest", 0.0), _open.get(&"Head", 0.0)]


## The same wounds as those: it bleats if it has more than before.
func has_wounds(soak: float, on_hips: float, on_chest: float, on_head: float) -> void:
	if soak > _soak + 0.01:
		bleats = 1.0
		ring(1.0)
	_soak = clampf(soak, 0.0, 1.0)
	_open = {&"Hips": clampf(on_hips, 0.0, 1.0), &"Chest": clampf(on_chest, 0.0, 1.0), &"Head": clampf(on_head, 0.0, 1.0)}
	_show_wounds()


## Its bell swings, this hard (1 = it was hit).
func ring(hard: float) -> void:
	rings = maxf(rings, hard)
	_bell_goes += Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * 9.0 * hard


# Every wound it has shows on the piece it opened on and on the wool that hangs there; the wool nearest the blood soaks first, from below.
func _show_wounds() -> void:
	var all := _soak * 0.35
	for n: StringName in [&"Hips", &"Chest", &"Head"]:
		var open := clampf(float(_open.get(n, 0.0)) + all, 0.0, 1.0)
		var on: Array = {&"Hips": [hips], &"Chest": [chest, neck], &"Head": [head, jaw]}[n]
		for m: MeshInstance3D in on:
			m.set_instance_shader_parameter(&"cuts", open)
	for i in _wool.size():
		var w := _wool[i]
		w.node.set_instance_shader_parameter(&"cuts", clampf(float(_open.get(StringName(w.on.name), 0.0)) + all, 0.0, 1.0))
		if not w.is_soaked and soaked != null and _soak > (float(i * 7 % _wool.size()) + 1.0) / (_wool.size() + 1.0):
			w.is_soaked = true
			w.node.material_override = soaked


# Dead: all of its wool is dark, and it falls on its back (its body is made on the next frame: FighterDeath).
func _dies() -> void:
	_dead = true
	_place_wool(0.0)
	if soaked != null:
		for m in find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = soaked
	var me := _f.get_instance_id()
	var tree := get_tree()
	var feet := global_position
	var over := global_basis.orthonormalized().x * falls_back * (1.0 - _lies)
	for i in 60:   # (cut through, it stands there a moment first)
		await tree.process_frame
		var it := DeadBodies.all.find_custom(func(b: DeadBody) -> bool: return b.was_alive == me)
		if it >= 0:
			for p in DeadBodies.all[it].pieces:
				DeadBodies.all[it].push(p, over.cross(p.middle() - feet), over)
			return


# ---------------------------------------------------------------- how it moves

# On all fours it turns the way it runs; standing it faces you, wherever it walks.
func _turn(_posed: float, delta: float) -> void:
	var want := atan2(-_vel.x, -_vel.z) if fours > 0.15 and speed > 2.0 else 0.0
	_heading = lerp_angle(_heading, want, 1.0 - exp(-(4.0 + 9.0 * fours) * delta))
	rotation.y = _heading


func _pose_body(delta: float) -> void:
	_lies = down if down > _lies or Engine.is_editor_hint() else move_toward(_lies, down, delta * 1.6)
	var m := _f.mover as ScapegoatMover if _f != null else null
	if m != null:
		_to_fours = move_toward(_to_fours, 1.0 if m.on_all_fours and _lies < 0.3 else 0.0, delta / maxf(m.drops_in if m.on_all_fours else m.gets_up_in, 0.05))
		fours = smoothstep(0.0, 1.0, _to_fours)
	bleats = move_toward(bleats, 0.0, delta * 1.7)
	rings = move_toward(rings, 0.0, delta * 0.9)
	_spring_jerk(delta)
	super(delta)
	_place_wool(delta)
	_place_head(delta)
	_last_v = _vel


func _spring_jerk(delta: float) -> void:
	_jerk_goes += (-_jerk * 260.0 - _jerk_goes * 15.0) * delta
	_jerk = (_jerk + _jerk_goes * delta).limit_length(0.7)


func _place_trunk(_gait: float, _delta: float) -> void:
	var a := phase * TAU
	var up := 1.0 - _lies
	var run := _run_share() * fours
	var walks := smoothstep(0.2, 1.6, speed) * (1.0 - fours) * up
	var breath := sin(_t * 1.5)
	var h: Vector3 = now["hips"]
	var c: Vector3 = now["chest"]
	var n: Vector3 = now["neck"]
	var sway := sin(_t * 0.75) * (1.0 - walks) + sin(a) * walks * 1.4   # (from one leg to the other: a slow priest)
	sway *= (1.0 - fours) * up
	hips.position = (now["at"] as Vector3) + Vector3(sway * 0.055, -absf(sin(a)) * 0.035 * walks + breath * 0.008 * up + cos(a) * 0.17 * run, 0.0)
	hips.basis = Basis.from_euler(Vector3(h.x + sin(a + 0.5) * 0.24 * run + _jerk.x * 0.45, h.y + sin(a) * 0.10 * walks, h.z + sway * 0.045 + _jerk.z * 0.45))
	chest.transform = Transform3D(Basis.from_euler(Vector3(c.x + breath * 0.012 * up - sin(a + 1.4) * 0.26 * run + _jerk.x * 0.55, c.y - sin(a) * 0.16 * walks, c.z - sway * 0.075 + _jerk.z * 0.55)), CHEST - HIPS)
	_back = smoothstep(1.2, 2.4, absf(wrapf(_yaw, -PI, PI))) * fours * up
	neck.transform = Transform3D(Basis.from_euler(Vector3(n.x + _back * 0.55 + sin(a + 1.0) * 0.16 * run + bleats * 0.10 - _jerk.x * 0.3, n.y + wrapf(_yaw, -PI, PI) * 0.35 * (1.0 - fours), n.z - sway * 0.05)), NECK - CHEST)
	for l in _legs:
		l.rest = (STAND["leg"] as Vector3).lerp(FOURS["leg"], fours)
	for l in _arms:
		l.rest = FOURS["hand"]
		l.pole = Vector3(0.75, -1.0, 0.0).lerp(Vector3(0.10, -1.0, 0.10), fours)


# Standing it holds its front hooves together before its chest, wherever that is.
func _ease_foot(l: Limb, foot: Vector3, _posed: float, _delta: float) -> Vector3:
	if not _arms.has(l):
		return foot
	var part := stagger * 0.16 + _jerk.length() * 0.25
	return (_in_rig(chest) * Vector3((PRAYS.x + part) * l.side, PRAYS.y + sin(_t * 1.5) * 0.006, PRAYS.z)).lerp(foot, fours * (1.0 - _lies))


func _move_limb(l: Limb, posed: float, delta: float) -> void:
	super(l, posed, delta)
	var on_floor := fours * (1.0 - _lies)
	if not _arms.has(l):
		if fours < 0.99:   # (its hocks lean a little back over its hooves)
			l.foot.basis = l.foot.basis * Basis(Vector3.RIGHT, 0.14 * (1.0 - fours) * (1.0 - _lies))
		return
	if on_floor > 0.99:
		return
	var t := _in_rig(chest).basis.orthonormalized()   # (sole to sole, the points up)
	var y := (t * Vector3(l.side, -0.42, 0.10)).normalized()
	var z := t * Vector3(0.0, -1.0, 0.35)
	z = (z - y * z.dot(y)).normalized()
	var prays := Basis(y.cross(z), y, z)
	l.foot.basis = prays.slerp(l.foot.basis.orthonormalized(), on_floor)


# ---------------------------------------------------------------- its head: always at you, right round if it has to

func _place_head(delta: float) -> void:
	var top := _in_rig(chest) * (neck.transform * (HEAD - NECK + Vector3.UP * 0.20 * _back))
	var yaw := 0.0
	var pitch := -0.10
	if _f != null and _f.target != null and is_instance_valid(_f.target):
		var d := global_basis.orthonormalized().inverse() * (_f.target.global_position + Vector3.UP * 1.3 - to_global(top))
		yaw = atan2(-d.x, -d.z)
		pitch = clampf(atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.1)), -0.7, 0.9)
	var quick := 1.0 - exp(-9.0 * delta)
	_yaw = lerp_angle(_yaw, yaw * (1.0 - _lies * 0.8), quick) if delta > 0.0 else yaw
	_pitch = lerpf(_pitch, pitch * (1.0 - _lies) + _lies * 1.2, quick) if delta > 0.0 else pitch
	var tilt := sin(_t * 0.6) * 0.05 + _jerk.z * 0.5
	head.transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis.from_euler(Vector3(_pitch + _back * 0.22 + bleats * 0.20 + _jerk.x * 0.4, 0.0, tilt)), top)
	var voice := bleats * (0.72 + 0.28 * sin(_t * 62.0))   # (a bleat shakes)
	jaw.transform = Transform3D(Basis(Vector3.RIGHT, -0.42 * voice), JAW)
	for s: float in [1.0, -1.0]:
		var ear: Node3D = head.get_node("EarR" if s > 0.0 else "EarL")
		var flick := maxf(sin(_t * 0.9 + s * 1.3) - 0.93, 0.0) * 6.0 * sin(_t * 34.0)
		ear.transform = Transform3D(Basis(Vector3.UP, -0.25 * s) * Basis(Vector3.BACK, (-0.12 - 0.35 * bleats - 0.4 * _run_share() * fours + flick * 0.4) * s), Vector3(EAR.x * s, EAR.y, EAR.z))
	if delta > 0.0:
		var gone := (_vel - _last_v) / delta
		_beard_goes += ((Vector3.DOWN - _beard) * 120.0 - _beard_goes * 6.0 - gone * 0.25 - _vel * 0.9) * delta
		_beard = (_beard + _beard_goes * delta).normalized()
		_bell_goes += ((Vector3.DOWN - _bell) * 110.0 - _bell_goes * (1.6 if rings > 0.1 else 3.5) - gone * 0.3 - _vel * 0.6) * delta
		_bell_goes = _bell_goes.limit_length(26.0)
		_bell = (_bell + _bell_goes * delta).normalized()
	var chin := head.transform * (jaw.transform * (CHIN - JAW))
	var back := head.basis * Vector3(0, 0, 0.10)
	_hang(beard, chin, chin + _beard + back, head.basis * Vector3.FORWARD)
	var horn := head.transform * BELL
	_hang(bell, horn, horn + _bell, head.basis * Vector3.FORWARD)


# ---------------------------------------------------------------- its wool

func _place_wool(delta: float) -> void:
	var lift := {}
	for l in _legs:
		lift[l.side] = -l.upper.basis.y
	var wind := -_vel * wool_streams
	var last: Node3D = null
	var t := Transform3D.IDENTITY
	for w in _wool:
		if w.on != last:
			last = w.on
			t = _in_rig(last)
		var out := t.basis * w.out
		if _dead:   # (it goes down with its wool round it, like a dropped coat)
			_hang(w.node, t * w.root, t * w.root - t.basis.y + t.basis.x * w.out.x * 0.30 + out * 0.04, out)
			continue
		var over := maxf(out.y, 0.0)   # (on its back when it runs: it lies along it, and streams off behind)
		var want := (-t.basis.y * (0.30 + 0.70 * over) + Vector3.DOWN * (0.70 - 0.25 * over) + wind).normalized()
		if delta > 0.0:
			w.goes += ((want - w.way) * wool_stiff - w.goes * wool_calms) * delta
			w.way += w.goes * delta
		else:
			w.way = want
		var off := w.hem
		if last == hips:   # (a thigh pushes the wool before it; over its rump it hangs down behind)
			off = lerpf(off, -0.30, minf(over * 1.5, 1.0))
			for s: float in ([1.0, -1.0] if w.side == 0.0 else [w.side]):
				off = maxf(off, (lift[s] as Vector3).dot(out) * 0.85 + 0.06 - over)
		var stands := w.way.dot(out)
		if stands < off:
			w.way += out * (off - stands)
			w.goes -= out * minf(w.goes.dot(out), 0.0)
		w.way = w.way.normalized()
		var root := t * w.root
		_hang(w.node, root, root + w.way, out)
