@tool
class_name BladeRig
extends FleshRig
## The first boss's body: thin legs, a trunk the blade drags round, a left arm that hangs until it takes hold of the
## blade too, and a right forearm that is the blade. Its moves' animations turn the numbers under Pose; where the blade
## points is written down as it is (degrees round it, degrees up), so a swing is two numbers going from one side to the other.

@export_group("Pose")
## How much the blade does what the numbers below say. 0 = it drags behind as it walks.
@export_range(0.0, 1.0) var armed := 0.0
## Which way round its blade points, degrees: 0 = straight ahead, 90 = out to its right, -90 = its left, 150 = wound up behind it.
@export_range(-240.0, 240.0, 1.0) var yaw := 60.0
## How far up its blade points, degrees: 0 = level, 90 = straight up, 130 = back over its head, below 0 = down at the floor.
@export_range(-90.0, 180.0, 1.0) var pitch := -15.0
## How far from its middle its elbow is, the way the blade points (metres).
@export_range(-1.0, 1.0, 0.01) var elbow_out := 0.35
## How high its elbow is (metres).
@export_range(0.4, 3.4, 0.01) var elbow_up := 1.95
## How far in front of it its elbow is (metres), whichever way the blade points: its guard, the blade across its body.
@export_range(-0.5, 1.0, 0.01) var elbow_fwd := 0.0
## Which way the edge is turned, degrees: 0 = flat, for a swing from side to side; 90 = upright, for one that comes down.
@export_range(-180.0, 180.0, 1.0) var edge := 0.0
## Its left hand holds the blade too: only the swings you can't parry.
@export_range(0.0, 1.0) var both := 0.0
## Its trunk wound up, away from you: 1 = its back nearly to you.
@export_range(-1.0, 1.0) var coil := 0.0
## Down on its legs. Below 0 = up on its toes.
@export_range(-0.5, 1.0) var crouch := 0.0
## Leaning into it. Below 0 = leaning back.
@export_range(-1.0, 1.0) var lean := 0.0
## How far apart its feet are, one forward, one back.
@export_range(0.0, 1.0) var lunge := 0.0
## How hot the nerves in its blade burn.
@export_range(0.0, 1.0) var heat := 0.0
## Thrown back by your parry: open.
@export_range(0.0, 1.0) var stagger := 0.0
## Dragged along behind its blade, its feet trailing: cutting round the hall.
@export_range(0.0, 1.0) var towed := 0.0

@export_group("Moving")
## Seconds it takes to get from the end of one move into the start of the next. More = softer, less clear.
@export_range(0.0, 0.5, 0.01) var settle := 0.12
## How much its left arm and head swing about as the blade drags it round. 0 = stiff.
@export_range(0.0, 3.0, 0.05) var limp := 1.0
## THE BLADE IS THE BOSS, the body only what it wears: how much the body gets yanked along after it. The blade goes first, then the shoulder, the
## chest, the hips, the feet, each a moment later and a little too far. 0 = all of it turns at once (stiff). It never changes where the blade is.
@export_range(0.0, 2.0, 0.05) var dragged := 1.0
@export_group("Blade")
## How bright the nerves in its blade are when it does nothing. They glow in Nerves Colour; red only as they heat up for a swing you can only dodge.
@export_range(0.0, 2.0, 0.05) var nerves := 0.12
## The colour of the nerves in its blade at rest (his own light: nearly white, a hint of violet). Keep it away from red (only dodge).
@export var nerves_colour := Color(0.9, 0.82, 1.0)
## How bright they get, wound up for a swing you can't parry.
@export_range(0.0, 10.0, 0.1) var nerves_hot := 5.0
## How much light they throw on the floor and walls then. 0 = none.
@export_range(0.0, 10.0, 0.1) var lamp_power := 3.0
## How bright the nerves are when it does nothing, once it has drunk the light of the room (phase 3). Keep it far under Nerves Hot, or it reads
## as a swing you can only dodge.
@export_range(0.0, 2.0, 0.05) var nerves_drunk := 0.3
@export_group("Dead weight")
## Phase 3, once it has shed its hide: how much its dead body swings under the blade as the blade moves. 0 = it hangs nearly still under it,
## 2 = it swings on and on.
@export_range(0.0, 2.0, 0.05) var dead_swing := 1.0

## What's under its hide (Shed shows it piece by piece).
@export_storage var under: Material

var hangs := 0.0     ## 0 = the body holds the blade; 1 = it hangs dead off it (Shed). The blade goes where it goes either way.
var drunk := 0.0     ## 0 = its blade glows as ever (Nerves); 1 = full of the light it drank (Nerves Drunk)
var _shed := {}      # (the pieces that have shed their hide)

const HIPS := Vector3(0, 1.52, 0)
const BELLY := Vector3(0, 1.62, 0.01)
const CHEST := Vector3(0, 2.02, 0.02)
const HEAD := Vector3(0, 2.60, 0.0)
const SHOULDER := Vector3(0.30, 2.50, 0.03)
const ARM := 0.70
const FOREARM := 0.70
const KEYS: Array[StringName] = [&"armed", &"yaw", &"pitch", &"elbow_out", &"elbow_up", &"elbow_fwd", &"edge", &"both", &"coil", &"crouch", &"lean", &"lunge", &"heat", &"stagger", &"towed"]
const PULL := 26.0        ## how soon the body comes after an arm that's pulled straight
const DEAD_FALL := 16.0   ## how fast its dead body falls (metres a second, each second): a little heavier than it is, so it hangs, it doesn't float

var _shown := {}      # (the pose numbers as they are now, on their way from the last move into this one)
var _from := {}
var _since := 10.0
var _doing := &""
var _left: Limb
var _dangle := Vector3.ZERO     # (where its left hand swings, and how fast)
var _dangle_v := Vector3.ZERO
var _nod := Vector2.ZERO
var _nod_v := Vector2.ZERO
var _chest_was := 0.0
var _pull := Vector3.ZERO       # (how far the body has come after its arm, this rig's space)
var _pull_v := Vector3.ZERO
var _hand_at := Vector3.ZERO    # (where its left hand is)
var _arm_way := Vector3.ZERO
var _arm_z := Vector3.BACK      # (which way round it's twisted)
var _elbow_at := Vector3.ZERO   # (where the blade begins, this rig's space)
var _feet := {}                 # limb -> where its foot is (this rig's space)
var _trails := {}               # what -> Vector2(where it is, how fast it goes): what comes a moment later
var _swat_at := Vector3.INF     # (where your hook came in, world, and when)
var _swat_from := -10.0
var _dead := {}                 # what hangs dead (phase 3) -> [where it is (world), how fast it goes]
var _moves: AnimationPlayer

@onready var hips: Node3D = $Hips
@onready var belly: Node3D = $Hips/Belly
@onready var chest: Node3D = $Hips/Belly/Chest
@onready var head: Node3D = $Hips/Belly/Chest/Head
@onready var arm: Node3D = $ArmR
@onready var blade: Node3D = $Blade
@onready var steel: MeshInstance3D = $Blade/Steel
@onready var lamp: OmniLight3D = $Blade/Lamp


func _ready() -> void:
	super()
	_moves = owner.get_parent().get_node_or_null("Moves") as AnimationPlayer if owner != null and owner.get_parent() != null else null
	if _f != null:
		_f.hook_parried.connect(_on_hook_parried)


func _build() -> void:
	limbs.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var l := Limb.new()
		l.upper = get_node("Thigh" + r)
		l.lower = get_node("Shin" + r)
		l.foot = get_node("Foot" + r)
		l.root = hips
		l.joint = Vector3(0.12 * s, 1.48, 0.0) - HIPS
		l.upper_length = 0.70
		l.lower_length = 0.68
		l.rest = Vector3(0.17, 0.12, 0.0)
		l.pole = Vector3(0.18, 0.0, -1.0)
		l.pose = &"right" if s > 0.0 else &"left"
		l.side = s
		l.run = 0.0 if s > 0.0 else 0.5
		l.walk = l.run
		limbs.append(l)
	_left = Limb.new()
	_left.upper = $ArmL
	_left.lower = $ForearmL
	_left.foot = $HandL
	_left.root = chest
	_left.joint = Vector3(-SHOULDER.x, SHOULDER.y, SHOULDER.z) - CHEST
	_left.upper_length = ARM
	_left.lower_length = FOREARM
	_left.pole = Vector3(0.6, -0.4, 0.8)
	_left.side = -1.0


func _hips() -> Node3D:
	return hips


func _hips_rest() -> Vector3:
	return HIPS


func _eyes() -> Vector3:
	return Vector3(0.0, 2.75, -0.1)


func _stand() -> Dictionary:
	return {"right": Vector3(0.17, 0.12, 0.0), "left": Vector3(0.17, 0.12, 0.0), "right_tip": 0.0, "left_tip": 0.0, "toes_out": 0.15}


func _poses() -> Array:
	_settle()
	var wide := {"right": Vector3(0.34, 0.12, 0.52), "left": Vector3(0.26, 0.12, -0.62), "right_tip": -0.5, "left_tip": 0.0}
	var back := {"right": Vector3(0.30, 0.12, 0.62), "left": Vector3(0.34, 0.12, -0.20), "right_tip": -0.35, "left_tip": 0.35}
	var behind := {"right": Vector3(0.15, 0.10, 1.45), "left": Vector3(0.10, 0.16, 1.15), "right_tip": -1.35, "left_tip": -1.2}
	return [[clampf((_trails["lunge"] as Vector2).x if dragged > 0.0 and _trails.has("lunge") else _shown["lunge"], 0.0, 1.0), wide], [_shown["stagger"], back], [_shown["towed"], behind]]


# The pose's numbers, carried over softly from whatever it was doing: a string goes on from where the last swing ended.
func _settle() -> void:
	var dt := get_physics_process_delta_time()
	var doing := StringName(_moves.current_animation) if _moves != null else &""
	if _shown.is_empty():
		for k in KEYS:
			_shown[k] = float(get(k))
		_from = _shown.duplicate()
	if doing != _doing:
		_doing = doing
		_from = _shown.duplicate()
		_since = 0.0
	_since += dt
	var w := smoothstep(0.0, 1.0, clampf(_since / maxf(settle, 0.001), 0.0, 1.0))
	for k in KEYS:
		_shown[k] = lerpf(_from[k], float(get(k)), w)


func _place_trunk(gait: float, delta: float) -> void:
	if dragged > 0.0 and not Engine.is_editor_hint():   # (the sway of its run comes on softly: from standing straight into a sidestep it was there in one tick, a jerk)
		gait = clampf(_trail("gait", gait, 14.0, 1.0, delta), 0.0, 1.0)
	var up := clampf(_shown["armed"], 0.0, 1.0)
	var stag: float = _shown["stagger"]
	# Its trunk goes round with the blade, and the drag of it when it only carries it.
	var turned := -deg_to_rad(clampf(_shown["yaw"], -150.0, 150.0)) * 0.42 * up - float(_shown["coil"]) * 0.75
	# Where the blade is: worked out on a body that keeps up with it, so what follows never moves it.
	_set_trunk(gait, up, stag, turned, turned, turned, _shown["crouch"], _shown["lean"], _shown["lunge"])
	_place_blade(up, gait, stag)
	if dragged > 0.0 and not Engine.is_editor_hint():   # (then the body comes after it)
		var chest_at := _trail("chest", turned, 23.0, 0.50, delta)
		var belly_at := _trail("belly", chest_at, 18.0, 0.50, delta)
		var hips_at := _trail("hips", belly_at, 14.0, 0.48, delta)
		_set_trunk(gait, up, stag, hips_at, belly_at, chest_at, _trail("crouch", _shown["crouch"], 15.0, 0.55, delta), _trail("lean", _shown["lean"], 17.0, 0.50, delta),
			_trail("lunge", _shown["lunge"], 14.0, 0.60, delta))
		# The arm is only so long: what it can't reach, the blade pulls the whole body after it.
		# (It comes on like a pull, never in one tick: the sewn arm gives a little till it's there.)
		var far := _elbow_at - _shoulder()
		# (and never with its elbow in its own shoulder: the arm would flip round)
		var long := far.length()
		var want := far.normalized() * (clampf(long - ARM, 0.0, 0.6) if long > ARM else minf(long - ARM * 0.75, 0.0))
		var left := minf(delta, 0.1)
		while left > 0.0:
			var dt := minf(left, 1.0 / 120.0)
			_pull_v += ((want - _pull) * PULL * PULL - _pull_v * 2.0 * PULL) * dt
			_pull += _pull_v * dt
			left -= dt
		hips.position += _pull * dragged
	if hangs > 0.0 and not Engine.is_editor_hint():   # (phase 3: the blade is where it is, as ever; only then the dead body is hung off it)
		_hang_dead(delta)
	elif not _dead.is_empty():
		_dead.clear()
	var from := _shoulder()
	var arm_to := _elbow_at - from
	if dragged > 0.0 and arm_to.length() > 0.01:   # (short, its way round means little: it comes round softly)
		var k := clampf(arm_to.length() / (ARM * 0.75), 0.15, 1.0)
		var to := arm_to.normalized()
		_arm_way = to if _arm_way == Vector3.ZERO or _arm_way.dot(to) < -0.99 else _arm_way.slerp(to, k * k)
		arm_to = _arm_way * arm_to.length()
	if hangs > 0.0:   # (hanging, the arm goes straight to the blade)
		arm_to = arm_to.lerp(_elbow_at - from, hangs)
	_hang_arm(arm, from, from + arm_to)
	_place_head(delta)
	_place_left(delta)
	_burn()


# Running, its feet are where the gait says; in a pose they glide there. Dead (phase 3) they hang from the hips and drag on the floor.
func _ease_foot(l: Limb, foot: Vector3, posed: float, delta: float) -> Vector3:
	if dragged <= 0.0 or not _feet.has(l):
		_feet[l] = foot
	else:
		var soon := lerpf(160.0, 20.0, smoothstep(0.02, 0.25, posed))
		_feet[l] = (_feet[l] as Vector3).lerp(foot, 1.0 - exp(-soon * delta))
	var at: Vector3 = _feet[l]
	if hangs <= 0.0 or Engine.is_editor_hint():
		return at
	var sc := global_basis.get_scale().y
	var hip := to_global(_in_rig(l.root) * l.joint)
	var p := _dangle_from("foot %d" % int(l.side), hip, (l.upper_length + l.lower_length) * 0.97 * sc, _floor_y() + 0.1 * sc, to_global(at), delta)
	return at.lerp(to_local(p), smoothstep(0.0, 1.0, hangs))


# ---------------------------------------------------------------- dead weight (phase 3, Shed)

## Its pieces that wear the hide (all of the body; not the blade, nor the strips tied round it).
func hide_pieces() -> Array:
	var out := []
	for m: Node in find_children("*", "MeshInstance3D", true, false):
		if not blade.is_ancestor_of(m):
			out.append(m)
	return out


## One piece sheds its hide: what's under it shows.
func shed_piece(m: MeshInstance3D) -> void:
	if _shed.has(m) or under == null:
		return
	_shed[m] = true
	m.material_override = under


func shed_all() -> void:
	for m: MeshInstance3D in hide_pieces():
		shed_piece(m)


## The middle of its blade (world): where the light it drinks goes.
func blade_middle() -> Vector3:
	return blade.to_global(Vector3(0.0, 0.0, -1.5))


func _floor_y() -> float:
	return global_position.y if _f == null or not _f.in_air() else -INF


# The body hangs off the blade: its shoulder on its arm from where the blade begins, its hips under the shoulder, each a weight on a cord that
# swings and drags on the floor. Its trunk goes between the two, slumped; its head hangs.
func _hang_dead(delta: float) -> void:
	var sc := global_basis.get_scale().y
	var grip := to_global(_elbow_at)
	var low := _floor_y()
	var s := _dangle_from("shoulder", grip, ARM * sc, low + 0.35 * sc, to_global(_shoulder()), delta)
	var h := _dangle_from("hips", s, (SHOULDER - HIPS).length() * sc, low + 0.25 * sc, hips.global_position, delta)
	var r0 := (SHOULDER - HIPS).normalized()
	var r1 := to_local(s) - to_local(h)
	r1 = r1.normalized() if r1.length() > 0.01 else r0
	var w := smoothstep(0.0, 1.0, hangs)
	hips.transform = hips.transform.interpolate_with(Transform3D(Basis(Quaternion(r0, r1)), to_local(h)), w)
	belly.rotation = belly.rotation.lerp(Vector3(-0.22, 0.0, 0.0), w)
	chest.rotation = chest.rotation.lerp(Vector3(-0.32, 0.0, 0.06), w)


# A weight on a cord from `anchor`, `long` metres at most: it falls, swings, and drags on the floor no lower than `low` (world). Where it is now.
func _dangle_from(what: String, anchor: Vector3, long: float, low: float, start: Vector3, delta: float) -> Vector3:
	var s: Array = _dead.get(what, [start, Vector3.ZERO])
	var p: Vector3 = s[0]
	var v: Vector3 = s[1]
	if p.distance_to(anchor) > long * 3.0 + 4.0:   # (put somewhere else)
		p = start
		v = Vector3.ZERO
	var calm := lerpf(14.0, 0.6, clampf(dead_swing / 2.0, 0.0, 1.0))
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		var was := p
		v += Vector3.DOWN * DEAD_FALL * dt
		v *= exp(-calm * dt)
		p += v * dt
		if p.y < low:
			p.y = low
			v.y = maxf(v.y, 0.0)
			v.x *= exp(-10.0 * dt)
			v.z *= exp(-10.0 * dt)
		var d := p - anchor
		if d.length() > long:
			p = anchor + d.normalized() * long
		v = (p - was) / dt
		left -= dt
	_dead[what] = [p, v]
	return p


func _walks() -> bool:
	return hangs < 0.5


func _shoulder() -> Vector3:
	return _in_rig(chest) * (SHOULDER - CHEST)


func _set_trunk(gait: float, up: float, stag: float, hips_round: float, belly_round: float, chest_round: float, down: float, lean_: float, lunge_: float) -> void:
	var a := phase * TAU
	var breath := sin(_t * 1.1) * 0.5 + sin(_t * 2.9) * 0.2
	var drag := (1.0 - up) * (0.10 + 0.10 * gait)
	var fwd := -0.10 - 0.34 * lean_ - 0.20 * maxf(down, 0.0) - 0.28 * gait * (1.0 - up * 0.6) + stag * 0.62 - float(_shown["towed"]) * 0.95
	hips.position = HIPS + Vector3(0.0, -0.42, 0.30) * float(_shown["towed"]) + Vector3(sin(a) * 0.05 * gait, -0.06 - down * 0.52 - absf(cos(a)) * 0.07 * gait - 0.10 * lunge_ - stag * 0.10 + breath * 0.006, stag * 0.18)
	hips.rotation = Vector3(fwd * 0.35, hips_round * 0.30 + sin(a) * 0.20 * gait, sin(a) * 0.07 * gait - drag * 0.5)
	belly.position = BELLY - HIPS
	belly.rotation = Vector3(fwd * 0.35, belly_round * 0.32, -sin(a) * 0.05 * gait - drag * 0.4)
	chest.position = CHEST - BELLY
	chest.rotation = Vector3(fwd * 0.55 + breath * 0.02, chest_round * 0.38 - sin(a) * 0.28 * gait, -drag * 0.9 - sin(a) * 0.04 * gait)


# `want`, followed a moment later and a little too far: a weight on a spring (`quick` = how soon, `damp` = how little it overshoots).
func _trail(what: String, want: float, quick: float, damp: float, delta: float) -> float:
	var s: Vector2 = _trails.get(what, Vector2(want, 0.0))
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		s.y += ((want - s.x) * quick * quick - s.y * 2.0 * damp * quick) * dt
		s.x += s.y * dt
		left -= dt
	_trails[what] = s
	return lerpf(want, s.x, dragged)


# It parries your hook: its blade flicks across there, whatever it's doing, and is back in a third of a second.
func _on_hook_parried(at: Vector3) -> void:
	if _f.stage != Fighter.Stage.STRIKE:   # (in the middle of a swing, the swing does it)
		_swat_at = at
		_swat_from = _t


# The way a blade points, from its two numbers.
static func way_of(yaw_: float, pitch_: float) -> Vector3:
	var y := deg_to_rad(yaw_)
	var p := deg_to_rad(pitch_)
	return Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))


func _place_blade(up: float, gait: float, stag: float) -> void:
	var a := phase * TAU
	var shoulder := _in_rig(chest) * (SHOULDER - CHEST)
	# carried: behind it, its point just over the floor, jerking a little with each step
	var elbow := shoulder + Vector3(0.10, -0.64, 0.16 + 0.10 * gait)
	var way := Vector3(0.10 + sin(a) * 0.05 * gait, -0.42 + 0.05 * absf(cos(a)) * gait, 0.90).normalized()
	var turned := deg_to_rad(90.0)
	if up > 0.0:
		var flat := way_of(_shown["yaw"], 0.0)
		var to := flat * float(_shown["elbow_out"]) + Vector3.UP * float(_shown["elbow_up"]) + Vector3.FORWARD * float(_shown["elbow_fwd"])
		to += Vector3(hips.position.x, (hips.position.y - HIPS.y) * 0.6, hips.position.z)
		elbow = elbow.lerp(to, up)
		var there := way_of(_shown["yaw"], _shown["pitch"])
		way = way.slerp(there, up) if way.dot(there) > -0.995 else there
		turned = lerpf(turned, deg_to_rad(_shown["edge"]), up)
	if stag > 0.0:
		elbow = elbow.lerp(shoulder + Vector3(0.42, 0.34, 0.30), stag)
		way = way.slerp(Vector3(0.55, 0.62, 0.56).normalized(), stag)
	var since := _t - _swat_from
	if since < 0.34 and _swat_at != Vector3.INF:
		var k := smoothstep(-0.02, 0.03, since) * (1.0 - smoothstep(0.17, 0.34, since))
		var high := clampf((global_transform.affine_inverse() * _swat_at).y, 1.5, 2.5)   # (across the front of it, through where the hook came in)
		elbow = elbow.lerp(Vector3(0.30, high, -0.42), k)
		way = way.slerp(way_of(lerpf(65.0, -100.0, clampf(since / 0.15, 0.0, 1.0)), 14.0), k)
		turned = lerp_angle(turned, 0.0, k)
	var d := elbow - shoulder
	elbow = shoulder + d.limit_length(ARM * 1.04)
	_elbow_at = elbow
	# its edge (-Y of the blade) goes first: level = turned on its side
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.08 else Vector3.RIGHT
	var top := side.cross(way).normalized()
	blade.transform = Transform3D(Basis(side, top, -way) * Basis(Vector3.BACK, turned - PI * 0.5), elbow)


# The upper arm, from the shoulder to wherever the blade has pulled the elbow.
func _hang_arm(n: Node3D, from: Vector3, to: Vector3) -> void:
	var d := from - to
	var far := maxf(d.length(), 0.05)
	var y := d / far
	var z := Vector3.BACK - y * y.z
	var sure := z.length()
	z = z.normalized() if sure > 0.05 else Vector3.RIGHT
	if dragged > 0.0:   # (pointing at you it has no right way up: it keeps the twist it had and comes round softly)
		var kept := _arm_z - y * _arm_z.dot(y)
		if kept.length() > 0.05:
			kept = kept.normalized()
			z = kept.slerp(z, 0.25 * sure * sure) if kept.dot(z) > -0.98 else kept.rotated(y, 0.3)
		_arm_z = z
	n.transform = Transform3D(Basis(y.cross(z), y * clampf(far / ARM, 0.4, 1.4), z), from)


# Its head: nothing holds it up but the cord. It turns to you late, and nods over as the body is dragged.
func _place_head(delta: float) -> void:
	var now_at := chest.global_rotation.y if chest.is_inside_tree() else 0.0
	if delta > 0.0 and not Engine.is_editor_hint():
		var jerk := clampf(angle_difference(_chest_was, now_at) / delta, -12.0, 12.0)
		_nod_v += (-_nod * 60.0 - _nod_v * 5.5 + Vector2(jerk * 5.0, speed * 0.25) * limp) * delta
		_nod = (_nod + _nod_v * delta).limit_length(0.75)
	_chest_was = now_at
	var back := -(hips.rotation.y + belly.rotation.y + chest.rotation.y)   # (it keeps looking at you as the trunk winds up)
	head.position = HEAD - CHEST
	head.rotation = Vector3(look.y * 0.5 - (hips.rotation.x + belly.rotation.x + chest.rotation.x) * 0.5 - _nod.y * 0.3 + float(_shown["stagger"]) * 0.5,
		clampf(look.x + back * 0.85, -1.5, 1.5), _nod.x * 0.6 + 0.16)
	if hangs > 0.0:   # (dead: it hangs on its chest and swings)
		var swing: Vector3 = (_dead.get("hips", [Vector3.ZERO, Vector3.ZERO]) as Array)[1]
		swing = global_basis.orthonormalized().inverse() * swing
		head.rotation = head.rotation.lerp(Vector3(-1.0 + clampf(swing.z * 0.05, -0.3, 0.3), 0.0, 0.22 + clampf(-swing.x * 0.05, -0.4, 0.4)), smoothstep(0.0, 1.0, hangs))


# Its left arm hangs and swings; for what you can't parry it takes hold of the blade.
func _place_left(delta: float) -> void:
	var shoulder := _in_rig(chest) * _left.joint
	var rest := shoulder + Vector3(-0.16, -1.30, -0.04) + Vector3(0.0, 0.0, -sin(phase * TAU) * 0.28 * clampf(speed / maxf(run_at, 0.1), 0.0, 1.0) * (1.0 - hangs))
	if _dangle == Vector3.ZERO or delta <= 0.0:
		_dangle = rest
	else:
		_dangle_v += ((rest - _dangle) * 70.0 - _dangle_v * 7.0) * delta
		_dangle += _dangle_v * delta
		_dangle = rest + (_dangle - rest).limit_length(0.8 * limp + 0.01)
	var hold := blade.transform * Vector3(0.0, 0.04, -0.62)
	var grip := smoothstep(0.0, 1.0, float(_shown["both"])) * (1.0 - hangs)   # (dead, it holds nothing)
	if dragged > 0.0:   # (the blade doesn't wait for it: too far to reach, and it loses its grip)
		grip *= 1.0 - smoothstep(0.96, 1.22, (hold - shoulder).length() / (ARM + FOREARM))
	var hand := _dangle.lerp(hold, grip)
	if dragged > 0.0 and delta > 0.0:
		_hand_at = hand if _hand_at == Vector3.ZERO else _hand_at.lerp(hand, 1.0 - exp(-32.0 * delta))
		hand = _hand_at
	_left.pole = Vector3(0.6, -0.4, 0.8).lerp(Vector3(0.9, -0.6, -0.2), _shown["both"])
	_reach(_left, hand, 0.0)
	var l := _left
	if l.foot != null:   # (the hand goes on from the forearm)
		l.foot.transform = Transform3D(l.lower.transform.basis, l.foot.position)


func _burn() -> void:
	var h: float = _shown["heat"]
	var flick := 1.0 + 0.12 * sin(_t * 31.0) + 0.10 * sin(_t * 17.3)
	var beat := 0.75 + 0.25 * sin(_t * 4.4)
	steel.set_instance_shader_parameter(&"inner_light", lerpf(lerpf(nerves, nerves_drunk, drunk) * beat, nerves_hot * flick, h))
	if not Engine.is_editor_hint():   # (at rest they glow in his colour; hot, in the colour of what you can only dodge)
		steel.set_instance_shader_parameter(&"inner_now", nerves_colour.lerp(AttackColors.LOOK.only_dodge, smoothstep(0.0, 0.35, h)))
	lamp.light_energy = lamp_power * h * flick
	if not Engine.is_editor_hint():   # (they burn in the colour of what you can only dodge)
		lamp.light_color = AttackColors.LOOK.only_dodge
	lamp.visible = h > 0.02 and lamp_power > 0.0
