extends "res://tools/carving.gd"
## Makes the shapes of RITUAL LOOP's machine: the god on that game's title screen, after the clay it was photographed
## from (tools/clay/title.gdshader, tools/clay_small/ in the game's own project): the lump of meat with one eye, teeth
## for lashes, its two huge hands; the game's rune stones on their chains; you, small, in your ring of fire; the name in
## its letters. Saves them in assets/models/arcade/. Run it again after changing a number:
##   Godot --headless --path . -s tools/ritual_cabinet.gd -- --lab-defaults [only=<part>]
## All in metres, standing on the floor, facing +z. The floor of the arcade lies 2 cm over y = 0.

const MATS := "res://assets/materials/arcade/ritual_"
const SCREEN := Vector2(0.78, 0.43875)   # its glass, as on every cabinet (16:9)
const SCREEN_AT := Vector3(0, 1.42, 0.60)
const SCREEN_TILT := -0.17
const EYE_AT := Vector3(0, 2.66, 0.15)   # the middle of its eye (what the lids turn round, from side to side)
const LID := Vector3(0.72, 0.50, 0.50)   # the lids' outside: half as wide, high and deep
const GAP := 0.84                        # how far round the hole in the flesh goes, up and down (radians)
const RING := Vector2(0.98, 0.66)        # the ring of stones round the screen: half its width and height
const RING_OUT := 0.19                   # and how far in front of the glass
const ALTAR := Vector3(0, 0.02, 1.02)    # where the summoner stands
const CROWN := Vector3(0, 3.80, 0.26)    # the middle of the name, on the crown of its head
const ARC := 2.30                         # the name lies on a circle this big
const LETTER := 0.235                    # metres for one unit of the letters

const MEAT := Color(0.50, 0.135, 0.095)
const LIDS := Color(0.40, 0.095, 0.08)
const GUM := Color(0.60, 0.12, 0.14)
const BONE := Color(0.86, 0.76, 0.55)
const NAIL := Color(0.17, 0.10, 0.08)
const IRON := Color(0.40, 0.34, 0.32)
const PLATE := Color(0.86, 0.79, 0.72)
const STONE := Color(0.46, 0.42, 0.39)
const CLOTH := Color(0.085, 0.065, 0.075)
const PALE := Color(0.62, 0.47, 0.36)

## RITUAL LOOP in the game's forged letters (its tools/words.json): x1 y1 x2 y2, how thick at each end. A row a letter.
const WORD := [
	[[-4.929, 0.713, -4.929, -0.713, 0.031, 0.031], [-4.991, 0.527, -4.619, 0.589, 0.031, 0.1457], [-4.619, 0.589, -4.433, 0.341, 0.1457, 0.1457], [-4.433, 0.341, -4.619, 0.031, 0.1457, 0.1457], [-4.619, 0.031, -4.929, -0.031, 0.1457, 0.031], [-4.743, 0.031, -4.371, -0.713, 0.031, 0.031]],
	[[-3.875, 0.713, -3.875, -0.713, 0.031, 0.031], [-4.061, 0.527, -3.875, 0.465, 0.031, 0.1457], [-3.875, 0.465, -3.689, 0.589, 0.1457, 0.031], [-4.061, -0.527, -3.875, -0.465, 0.031, 0.1457], [-3.875, -0.465, -3.689, -0.589, 0.1457, 0.031]],
	[[-3.441, 0.217, -3.379, 0.527, 0.031, 0.1457], [-3.379, 0.527, -3.007, 0.465, 0.1457, 0.1457], [-3.007, 0.465, -2.635, 0.589, 0.1457, 0.1457], [-2.635, 0.589, -2.573, 0.279, 0.1457, 0.031], [-3.007, 0.527, -3.007, -0.775, 0.031, 0.031]],
	[[-2.263, 0.713, -2.263, -0.279, 0.031, 0.1457], [-2.263, -0.279, -2.015, -0.589, 0.1457, 0.1457], [-2.015, -0.589, -1.767, -0.279, 0.1457, 0.1457], [-1.767, -0.279, -1.767, 0.713, 0.1457, 0.031], [-1.767, -0.093, -1.581, -0.651, 0.031, 0.031]],
	[[-1.395, -0.713, -1.023, 0.713, 0.031, 0.1457], [-1.023, 0.713, -0.713, -0.713, 0.1457, 0.031], [-1.271, -0.217, -0.713, -0.093, 0.031, 0.031]],
	[[-0.279, 0.713, -0.279, -0.465, 0.031, 0.1457], [-0.279, -0.465, 0.093, -0.527, 0.1457, 0.1457], [0.093, -0.527, 0.341, -0.217, 0.1457, 0.031]],
	[[1.457, 0.713, 1.457, -0.465, 0.031, 0.1457], [1.457, -0.465, 1.829, -0.527, 0.1457, 0.1457], [1.829, -0.527, 2.077, -0.217, 0.1457, 0.031]],
	[[2.697, 0.651, 2.387, 0.341, 0.1457, 0.1457], [2.387, 0.341, 2.387, -0.279, 0.1457, 0.1457], [2.387, -0.279, 2.697, -0.589, 0.1457, 0.1457], [2.697, -0.589, 3.007, -0.279, 0.1457, 0.1457], [3.007, -0.279, 3.007, 0.341, 0.1457, 0.1457], [3.007, 0.341, 2.697, 0.651, 0.1457, 0.1457], [2.697, 0.651, 2.821, 0.837, 0.031, 0.031], [2.697, -0.589, 2.573, -0.775, 0.031, 0.031]],
	[[3.689, 0.651, 3.379, 0.341, 0.1457, 0.1457], [3.379, 0.341, 3.379, -0.279, 0.1457, 0.1457], [3.379, -0.279, 3.689, -0.589, 0.1457, 0.1457], [3.689, -0.589, 3.999, -0.279, 0.1457, 0.1457], [3.999, -0.279, 3.999, 0.341, 0.1457, 0.1457], [3.999, 0.341, 3.689, 0.651, 0.1457, 0.1457], [3.689, 0.651, 3.813, 0.837, 0.031, 0.031], [3.689, -0.589, 3.565, -0.775, 0.031, 0.031]],
	[[4.433, 0.713, 4.433, -0.837, 0.031, 0.031], [4.371, 0.527, 4.805, 0.589, 0.031, 0.1457], [4.805, 0.589, 4.991, 0.279, 0.1457, 0.1457], [4.991, 0.279, 4.805, -0.031, 0.1457, 0.1457], [4.805, -0.031, 4.433, -0.093, 0.1457, 0.031]],
]
## The signs on the stones, from the top one round (its tools/glyphs.json): Strike, Shield Stone, Ember, Double, Seed,
## Drain, Skip. [the stone's shape, its sign]
const SIGNS := [
	["blade", [[0, -0.9, 0, 0.5], [-0.5, 0.2, 0.5, 0.2], [0, 0.5, 0, 0.9]]],
	["ward", [[-0.7, -0.7, 0.7, -0.7], [0.7, -0.7, 0.7, 0], [0.7, 0, 0, 0.8], [0, 0.8, -0.7, 0], [-0.7, 0, -0.7, -0.7]]],
	["fire", [[0, -0.8, 0.4, -0.1], [0.4, -0.1, 0.3, 0.5], [0.3, 0.5, 0, 0.7], [0, 0.7, -0.3, 0.5], [-0.3, 0.5, -0.4, -0.1], [-0.4, -0.1, 0, -0.8]]],
	["echo", [[-0.5, -0.4, -0.5, 0.4], [-0.1, -0.6, -0.1, 0.6], [0.3, -0.8, 0.3, 0.8], [0.7, -0.9, 0.7, 0.9]]],
	["growth", [[0, 0.9, 0, 0], [0, 0, -0.6, -0.3], [-0.6, -0.3, -0.5, -0.8], [-0.5, -0.8, 0, -0.5], [0, -0.5, 0, 0], [0, 0, 0.6, -0.3], [0.6, -0.3, 0.5, -0.8], [0.5, -0.8, 0, -0.5]]],
	["flesh", [[0, -0.9, 0.6, 0.1], [0.6, 0.1, 0.4, 0.7], [0.4, 0.7, 0, 0.9], [0, 0.9, -0.4, 0.7], [-0.4, 0.7, -0.6, 0.1], [-0.6, 0.1, 0, -0.9], [0, 0.1, 0, 0.6]]],
	["echo", [[-0.8, 0.6, -0.4, -0.4], [-0.4, -0.4, 0.4, -0.4], [0.4, -0.4, 0.8, 0.4], [0.4, 0.2, 0.8, 0.5], [0.8, 0.5, 0.9, 0]]],
]

## Its right hand (the other is its mirror): elbow on the floor, the fingers round the edge of the screen.
const SHOULDER := Vector3(0.98, 2.52, -0.42)
const BEND := Vector3(1.80, 1.62, -0.34)   # (its other elbow)
const ELBOW := Vector3(1.60, 0.17, 0.0)
const WRIST := Vector3(1.33, 0.74, 0.20)
const FINGERS := [   # knuckle, first joint, second joint, tip
	[Vector3(1.19, 1.63, 0.35), Vector3(1.01, 1.74, 0.57), Vector3(0.75, 1.715, 0.695), Vector3(0.50, 1.645, 0.665)],
	[Vector3(1.23, 1.47, 0.40), Vector3(1.04, 1.545, 0.63), Vector3(0.75, 1.535, 0.735), Vector3(0.465, 1.485, 0.69)],
	[Vector3(1.22, 1.30, 0.43), Vector3(1.03, 1.345, 0.66), Vector3(0.74, 1.345, 0.76), Vector3(0.47, 1.32, 0.715)],
	[Vector3(1.18, 1.14, 0.43), Vector3(1.00, 1.15, 0.65), Vector3(0.75, 1.155, 0.755), Vector3(0.525, 1.16, 0.735)],
]
const THUMB := [Vector3(1.20, 0.86, 0.30), Vector3(0.99, 0.80, 0.52), Vector3(0.74, 0.90, 0.64), Vector3(0.54, 1.045, 0.665)]

var _bumps := FastNoiseLite.new()
var _tilt := Transform3D(Basis(Vector3.RIGHT, SCREEN_TILT), SCREEN_AT)
var _untilt := _tilt.affine_inverse()


func _initialize() -> void:
	_bumps.frequency = 1.0
	_bumps.fractal_type = FastNoiseLite.FRACTAL_FBM
	_bumps.fractal_octaves = 3
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	for part: String in ["body", "hands", "lids", "ring", "stones", "name", "altar"]:
		_rng.seed = 666
		if only == "" or only == part:
			call("_" + part)
	quit()


func _mat(n: String) -> String:
	return MATS + n + ".tres"


## A round stick that gets thinner.
static func _limb(p: Vector3, a: Vector3, b: Vector3, ra: float, rb: float) -> float:
	var ba := b - a
	var h := clampf((p - a).dot(ba) / ba.length_squared(), 0.0, 1.0)
	return (p - a - ba * h).length() - lerpf(ra, rb, h)


static func _mirror(p: Vector3) -> Vector3:
	return Vector3(absf(p.x), p.y, p.z)


# ---------------------------------------------------------------- the lump

const STRANDS := [   # what hangs down from it: from, to, how thick at the top
	[Vector3(-0.66, 2.0, 0.16), Vector3(-0.70, 1.46, 0.12), 0.13], [Vector3(0.60, 2.0, 0.18), Vector3(0.62, 1.40, 0.12), 0.12],
	[Vector3(-0.95, 2.15, 0.05), Vector3(-1.02, 1.72, 0.04), 0.12], [Vector3(0.90, 2.15, 0.05), Vector3(0.94, 1.66, 0.04), 0.12],
	[Vector3(-0.36, 1.95, 0.25), Vector3(-0.38, 0.25, 0.22), 0.11], [Vector3(0.33, 1.95, 0.25), Vector3(0.30, 0.15, 0.24), 0.11],
	[Vector3(0.0, 1.9, 0.28), Vector3(0.03, 0.05, 0.36), 0.10], [Vector3(-0.30, 0.7, 0.10), Vector3(-0.72, -0.02, 0.32), 0.15],
	[Vector3(0.30, 0.7, 0.10), Vector3(0.70, -0.02, 0.28), 0.15], [Vector3(0.0, 0.6, 0.10), Vector3(0.16, -0.02, 0.60), 0.13],
]


func _rough(p: Vector3, big: float, small: float) -> float:
	return _bumps.get_noise_3dv(p * 1.5) * big + _bumps.get_noise_3dv(p * 6.0 + Vector3(9, 4, 2)) * small


func _lump(p: Vector3) -> float:
	var d := _ball(p - Vector3(0, 2.66, -0.14), Vector3(1.30, 0.98, 0.64))
	var trunk := minf(_limb(p, Vector3(0, 2.2, -0.26), Vector3(0, 0.9, -0.16), 0.62, 0.36), _limb(p, Vector3(0, 0.9, -0.16), Vector3(0, -0.15, -0.10), 0.36, 0.62))
	d = _smin(d, trunk, 0.28)
	var q := _mirror(p)
	for s: Array in STRANDS:
		d = _smin(d, _limb(p, s[0], s[1], s[2], 0.018), 0.13)
	var arm := _smin(_limb(q, SHOULDER, BEND, 0.30, 0.185), _limb(q, BEND, ELBOW, 0.175, 0.165), 0.06)
	arm = _smin(arm, _ball(q - BEND - Vector3(0.03, 0.02, 0), Vector3(0.20, 0.23, 0.20)), 0.06)
	arm = _smin(arm, _ball(q - BEND.lerp(ELBOW, 0.36), Vector3(0.20, 0.36, 0.20)), 0.10)   # (its muscle)
	d = _smin(d, arm, 0.16)
	return d


## How far into the hole the eye sits in (the lids turn in it): under 0 = in the hole.
func _socket(p: Vector3) -> float:
	var e := p - EYE_AT
	var across := clampf(1.0 - pow(e.x / (LID.x + 0.015), 2.0), 0.0, 1.0)
	var r := (LID.y + 0.02) * sqrt(across)
	var slit := maxf(absf(e.y) - r * sin(GAP), absf(e.x) - LID.x - 0.015)   # seen from in front: the eye's shape
	return minf(_ball(e, LID + Vector3.ONE * 0.025), maxf(slit * 0.8, -e.z))


## The thick rim round the hole.
func _rim(p: Vector3) -> float:
	var e := p - EYE_AT
	var k := Vector2(e.x / (LID.x + 0.06), e.y / (LID.y * sin(GAP) + 0.055)).length()
	var d2 := (k - 1.0) * lerpf(LID.x, LID.y * sin(GAP), absf(e.y) / maxf(Vector2(e.x, e.y).length(), 0.01))
	var out := 0.405 - 0.36 * pow(e.x / (LID.x + 0.1), 2.0)
	return Vector2(d2, (e.z - out) * 0.75).length() - 0.085


func _flesh(p: Vector3) -> float:
	var d := _lump(p)
	if d > 0.30:
		return d
	d += _rough(p, 0.13, 0.022) * smoothstep(0.0, 0.25, p.y + 0.12)
	# folds: long creases that run down from the eye
	var a := atan2(p.x, p.y - EYE_AT.y + 0.5)
	d += 0.045 * pow(absf(sin(a * 9.0 + _bumps.get_noise_3dv(p * 1.6) * 6.0)), 0.6) * smoothstep(0.55, 1.0, Vector2(p.x, (p.y - EYE_AT.y) * 1.4).length())
	if p.y > 1.9 and p.z > -0.5 and absf(p.x) < 1.0:
		d = _smin(d, _rim(p), 0.16)
		d = _smax(d, -_socket(p), 0.035)
	return d * 0.85


func _flesh_dirt(p: Vector3) -> float:
	if p.y > 1.9 and _socket(p) < 0.03 and p.z < EYE_AT.z + 0.30:
		return 0.95   # (dark inside)
	return clampf(0.5 - _rough(p, 0.0, 3.0) * 0.5 + smoothstep(0.5, 0.0, p.y) * 0.4, 0.0, 0.85)


func _body() -> void:
	var m := ArrayMesh.new()
	_begin()
	_carve(_flesh, MEAT, Vector3(-1.95, 0.0, -0.95), Vector3(1.95, 3.85, 0.85), 0.030, _flesh_dirt, func(p: Vector3) -> bool: return p.z < -0.66)
	_into(m, _mat("meat"))
	_save(m, "ritual_body")


# ---------------------------------------------------------------- its hands

func _hand(p3: Vector3) -> float:
	var p := _mirror(p3)
	var d := _limb(p, ELBOW, WRIST, 0.185, 0.135)
	var mid := Vector3(1.28, 1.14, 0.30)
	d = _smin(d, _limb(p, WRIST, mid, 0.14, 0.17), 0.10)                       # its palm
	d = _smin(d, _limb(p, FINGERS[0][0], FINGERS[3][0], 0.085, 0.085), 0.16)   # across its knuckles
	for i in 4:
		var f: Array = FINGERS[i]
		d = _smin(d, _limb(p, mid.lerp(WRIST, 0.3), f[0], 0.07, 0.075), 0.06)   # the bone in the back of its hand
		var g := _limb(p, f[0], f[1], 0.078, 0.064)
		g = _smin(g, _limb(p, f[1], f[2], 0.066, 0.056), 0.02)
		g = _smin(g, _limb(p, f[2], f[3], 0.057, 0.036), 0.02)
		g = _smin(g, (p - (f[0] as Vector3) - Vector3(0.01, 0, 0.03)).length() - 0.080, 0.05)
		g = _smin(g, (p - (f[1] as Vector3)).length() - 0.074, 0.03)
		g = _smin(g, (p - (f[2] as Vector3)).length() - 0.066, 0.03)
		d = _smin(d, g, 0.035)
	var t := _limb(p, THUMB[0], THUMB[1], 0.11, 0.080)
	t = _smin(t, _limb(p, THUMB[1], THUMB[2], 0.080, 0.064), 0.02)
	t = _smin(t, _limb(p, THUMB[2], THUMB[3], 0.066, 0.042), 0.02)
	t = _smin(t, (p - (THUMB[1] as Vector3)).length() - 0.092, 0.03)
	d = _smin(d, t, 0.08)
	if d < 0.1:
		d += _rough(p3 * 1.7, 0.016, 0.012)
		for i in 4:   # the skin folds at its joints
			for j: int in [1, 2]:
				var at: Vector3 = FINGERS[i][j]
				if (p - at).length() < 0.10:
					var k := (p - at).dot(((FINGERS[i][j + 1] as Vector3) - (FINGERS[i][j - 1] as Vector3)).normalized())
					d += 0.0035 * cos(k * 210.0) * smoothstep(0.035, 0.0, absf(k))
	return d * 0.9


func _hands() -> void:
	var m := ArrayMesh.new()
	_begin()
	var inside := func(p: Vector3) -> bool: return _flesh(p) < -0.03
	var dirt := func(p: Vector3) -> float: return clampf(0.35 - _rough(p, 0.0, 3.0) * 0.5 + 0.5 * smoothstep(0.6, 0.0, p.y), 0.0, 0.85)
	_carve(_hand, MEAT, Vector3(0.40, 0.0, -0.35), Vector3(1.95, 1.95, 0.95), 0.0185, dirt, inside)
	_carve(_hand, MEAT, Vector3(-1.95, 0.0, -0.35), Vector3(-0.40, 1.95, 0.95), 0.0185, dirt, inside)
	_into(m, _mat("meat"))
	_begin()
	for s: float in [1.0, -1.0]:
		var flip := Vector3(s, 1, 1)
		for f: Array in FINGERS + [THUMB]:   # a black claw on every one
			var tip: Vector3 = f[3]
			var along := (tip - (f[2] as Vector3)).normalized()
			var base := tip - along * 0.016 + Vector3(0, 0, 0.008)
			var mid := tip + along * 0.034 + Vector3(0, 0, 0.012)
			var end := tip + along * 0.078 - Vector3(0, 0, 0.012)
			var far := func(p3: Vector3) -> float:
				var p := p3 * flip
				return _smin(_limb(p, base, mid, 0.031, 0.021), _limb(p, mid, end, 0.021, 0.002), 0.008)
			var at := tip * flip
			_carve(far, NAIL, at - Vector3.ONE * 0.12, at + Vector3.ONE * 0.12, 0.0065)
	_into(m, _mat("bone"))
	_save(m, "ritual_hands")


# ---------------------------------------------------------------- its lids, and the teeth on them

## How far out from the line it turns round a lid reaches at x.
static func _lid_out(x: float) -> float:
	return LID.y * sqrt(maxf(0.0, 1.0 - x * x / (LID.x * LID.x)))


## Shut, at rest (its edge forward, at the height of the eye's middle). `up`: 1 the upper lid, -1 the lower one.
func _lids() -> void:
	for up: float in [1.0, -1.0]:
		var m := ArrayMesh.new()
		_begin()
		var shell := func(p: Vector3) -> float:
			var s := _ball(p, LID)
			s += _bumps.get_noise_3dv(p * 7.0 + Vector3(up * 5.0, 0, 0)) * 0.010 + 0.006 * sin(atan2(p.y * up, p.z) * 26.0 + _bumps.get_noise_3dv(p * 3.0) * 4.0)
			return _smax(_smax(absf(s + 0.022) - 0.020, -p.y * up, 0.02), -p.z - 0.12, 0.02)
		_carve(shell, LIDS, Vector3(-0.78, minf(up, 0.0) * 0.58, -0.20), Vector3(0.78, maxf(up, 0.0) * 0.58, 0.56), 0.023,
			func(p: Vector3) -> float: return 0.95 if _ball(p, LID) < -0.026 else clampf(0.45 - _bumps.get_noise_3dv(p * 7.0) * 0.8, 0.0, 0.8))   # (its inside is dark)
		var edge: Array[Vector3] = []
		for i in 21:
			var x := lerpf(-0.69, 0.69, i / 20.0)
			edge.append(Vector3(x, up * 0.006, _lid_out(x) - 0.012))
		_carve(func(p: Vector3) -> float: return _tube(p, edge, 0.034) + _bumps.get_noise_3dv(p * 11.0) * 0.008, GUM, Vector3(-0.76, -0.07, -0.02), Vector3(0.76, 0.07, 0.58), 0.017,
			func(p: Vector3) -> float: return clampf(_bumps.get_noise_3dv(p * 9.0), 0.0, 0.6))
		_into(m, _mat("meat"))
		_begin()
		var many := 13 if up > 0.0 else 12   # (the lower ones go between the upper ones)
		for i in many:
			var k := ((i + 0.5) / many if up > 0.0 else (i + 1.0) / 13.0) * 2.0 - 1.0
			var x := k * 0.645
			var r := _lid_out(x)
			var long := lerpf(0.080, 0.185, sqrt(1.0 - k * k)) * _rng.randf_range(0.82, 1.15) * (1.0 if up > 0.0 else 0.82)
			var base := Vector3(x, up * 0.012, r + 0.004)
			var tip := Vector3(x * 1.035 + _rng.randf_range(-0.012, 0.012), -up * long, r + 0.050)
			var mid := base.lerp(tip, 0.5) + Vector3(0, 0, 0.020)
			var thick := lerpf(0.018, 0.029, sqrt(1.0 - k * k))
			_carve(func(p: Vector3) -> float: return _smin(_limb(p, base, mid, thick, thick * 0.80), _limb(p, mid, tip, thick * 0.80, 0.003), 0.01), BONE,
				Vector3(x - 0.07, minf(base.y, tip.y) - 0.04, r - 0.04), Vector3(x + 0.07, maxf(base.y, tip.y) + 0.04, r + 0.12), 0.0080,
				func(p: Vector3) -> float: return 0.75 * smoothstep(long * 0.55, 0.0, p.y * -up))
		_into(m, _mat("bone"))
		_save(m, "ritual_lid_up" if up > 0.0 else "ritual_lid_low")


# ---------------------------------------------------------------- the frame round the screen, the ring and its chains

## Where the middle of stone i is (0 the top one, then to the right).
func _stone_at(i: float) -> Vector3:
	var a := i * TAU / 7.0
	return _tilt * Vector3(sin(a) * RING.x, cos(a) * RING.y, RING_OUT)


func _link(at: Vector3, along: Vector3, turned: bool, long := 0.034) -> void:
	var side := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.UP).normalized()
	if turned:
		side = along.cross(side)
	var n := along.cross(side)
	const ROUND := 12
	const THICK := 6
	var pt := func(i: int, j: int) -> Array:
		var a := i * TAU / ROUND
		var b := j * TAU / THICK
		var out := (side * cos(a) * 0.62 + along * sin(a)).normalized()
		var nrm := out * cos(b) + n * sin(b)
		return [at + side * cos(a) * long * 0.62 + along * sin(a) * long + nrm * 0.0095, nrm]
	var col := IRON.srgb_to_linear()
	for i in ROUND:
		for j in THICK:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				_st.set_normal(q[k][1])
				_st.set_color(Color(col.r, col.g, col.b, 0.2))
				_st.add_vertex(q[k][0])


func _chain(from: Vector3, to: Vector3) -> void:
	var many := maxi(roundi(from.distance_to(to) / 0.050), 1)
	for i in many:
		_link(from.lerp(to, (i + 0.5) / many), (to - from).normalized(), i % 2 == 1)


func _ring() -> void:
	var m := ArrayMesh.new()
	_begin()
	var frame := func(p3: Vector3) -> float:
		var p := _untilt * p3
		var d := _rounded(p, Vector3(0, 0, -0.07), Vector3(0.465, 0.295, 0.115), 0.03)
		d = _smax(d, -_rounded(p, Vector3.ZERO, Vector3(SCREEN.x * 0.5 - 0.003, SCREEN.y * 0.5 - 0.003, 0.3), 0.008), 0.012)
		var q := Vector2(absf(p.x), absf(p.y))
		for s: Vector2 in [Vector2(0.428, 0.258), Vector2(0.0, 0.258), Vector2(0.428, 0.0)]:   # nails
			d = _smin(d, _ball(Vector3(q.x - s.x, q.y - s.y, p.z - 0.048), Vector3(0.027, 0.027, 0.022)), 0.006)
		return d + _bumps.get_noise_3dv(p * 9.0) * 0.006
	_carve(frame, IRON, Vector3(-0.52, 1.02, 0.30), Vector3(0.52, 1.80, 0.80), 0.0140, func(p: Vector3) -> float: return clampf(_bumps.get_noise_3dv(p * 8.0) + 0.2, 0.0, 0.8))
	for i in 7:
		var a := _stone_at(i)
		var b := _stone_at(i + 1)
		var cut := (b - a).normalized() * 0.105
		var mid := (a + b) * 0.5 + ((a + b) * 0.5 - _tilt * Vector3(0, 0, RING_OUT)).normalized() * 0.05
		_chain(a + cut, mid)
		_chain(mid, b - cut)
	# the three upper stones hang from nails in its flesh
	for q: Array in [[0.0, Vector3(0.0, 2.27, 0.56)], [1.0, Vector3(0.95, 2.23, 0.30)], [6.0, Vector3(-0.95, 2.23, 0.30)]]:
		var s := _stone_at(q[0])
		var nail: Vector3 = q[1]
		_chain(s + (nail - s).normalized() * 0.10, nail)
		_carve(func(p: Vector3) -> float: return minf(_limb(p, nail + Vector3(0, -0.02, 0.035), nail + Vector3(0, 0.06, -0.16), 0.016, 0.012), _ball(p - nail - Vector3(0, -0.02, 0.04), Vector3(0.036, 0.036, 0.016))),
			IRON, nail - Vector3(0.06, 0.08, 0.2), nail + Vector3(0.06, 0.10, 0.09), 0.009)
	_into(m, _mat("iron"))
	_save(m, "ritual_ring")
	for i in 7:
		print("stone ", i, " at ", _stone_at(i))


# ---------------------------------------------------------------- the rune stones (the game's own, tools/clay_small/rune.gdshader)

static func _poly(p: Vector2, n: float, r: float, turn: float) -> float:
	var a := atan2(p.x, p.y) + turn
	var s := TAU / n
	return p.length() * cos(a - floorf(a / s + 0.5) * s) - r


static func _outline(p: Vector2, shape: String) -> float:
	match shape:
		"blade": return maxf(_poly(p * Vector2(1.0, 0.92), 4.0, 0.72, PI / 4.0), _poly(p, 4.0, 0.80, 0.0))
		"ward": return maxf(maxf(absf(p.x) - 0.74, absf(p.y) - 0.76), Vector2(absf(p.x), -p.y).dot(Vector2(0.6, 0.8)) - 0.80)
		"fire": return _poly((p + Vector2(0.0, 0.20)) * Vector2(0.94, 1.0), 3.0, 0.34, PI) - 0.20
		"echo": return p.length() - 0.80
		"growth": return _poly(p, 6.0, 0.74, 0.0)
	return _smin((p + Vector2(0.0, 0.12)).length() - 0.68, maxf(absf(p.x) * 1.15 + p.y - 0.86, -p.y), 0.15)


## Each one by itself, its middle at 0; the sign is cut into its face (dirt over 0.9: what burns in it).
func _stones() -> void:
	_unit = 0.142
	for i in 7:
		var shape: String = SIGNS[i][0]
		var down := 0.14 if shape == "fire" else (0.10 if shape == "flesh" else 0.0)
		var big := 0.40 if shape == "fire" else 0.50
		var off := Vector3(i * 3.0, 0, 0)
		var sign_ := func(p: Vector3) -> float:
			var q := (Vector2(p.x, p.y) + Vector2(0, down)) / big
			var d := 9.0
			for s: Array in SIGNS[i][1]:
				var a := Vector2(s[0], -s[1])
				var b := Vector2(s[2], -s[3]) - a
				d = minf(d, (q - a - b * clampf((q - a).dot(b) / b.length_squared(), 0.0, 1.0)).length())
			return d * big - 0.062
		var far := func(p: Vector3) -> float:
			var o := _outline(Vector2(p.x, p.y), shape) + 0.045 * _bumps.get_noise_3dv(p * 2.5 + off)
			var d := _smax(o, absf(p.z) - 0.22, 0.12) + 0.030 * _bumps.get_noise_3dv(p * 4.0 + off)
			return _smax(d, -maxf(sign_.call(p), 0.10 - p.z), 0.02) * 0.9
		var m := ArrayMesh.new()
		_begin()
		_carve(far, STONE, Vector3(-1, -1, -0.35), Vector3(1, 1, 0.35), 0.046, func(p: Vector3) -> float: return 1.0 if sign_.call(p) < 0.012 and p.z > 0.05 and p.z < 0.185 else clampf(_bumps.get_noise_3dv(p * 5.0 + off) * 0.8, 0.0, 0.7))
		_into(m, _mat("rune"))
		_save(m, "ritual_stone_%d" % i)
	_unit = 1.0


# ---------------------------------------------------------------- its name, stuck in the crown of its head, burning

func _on_arc(x: float) -> Transform3D:
	var a := x * LETTER / ARC
	return Transform3D(Basis(Vector3.BACK, -a), CROWN + Vector3(sin(a), cos(a) - 1.0, 0.0) * ARC)


func _name() -> void:
	var m := ArrayMesh.new()
	_begin()
	const FUEL := Vector2i(280, 72)      # the heat behind the letters: how near over one a spot is
	const WIDE := Vector2(5.6, 3.1)      # what it covers, in letter units: half its width, its height (from -1.0 up)
	var all: Array = []
	for letter: Array in WORD:
		all.append_array(letter)
		var lo := 9.0
		var hi := -9.0
		for s: Array in letter:
			lo = minf(lo, minf(s[0], s[2]))
			hi = maxf(hi, maxf(s[0], s[2]))
		var mid := (lo + hi) * 0.5
		var put := _on_arc(mid)
		var back := put.affine_inverse()
		var far := func(p3: Vector3) -> float:
			var p := back * p3 / LETTER
			p.x += mid
			var d := _strokes(letter, Vector2(p.x, p.y)) + 0.016 * _bumps.get_noise_3dv(p * 4.0)
			var ridge := p.z - minf(0.34, -d * 2.1)
			return maxf(maxf(d, ridge * 0.45), -p.z - 0.20) * LETTER * 0.8
		var r := Vector3((hi - lo) * 0.5 * LETTER + 0.12, 0.28, 0.10)
		_carve(far, PLATE, put.origin - r, put.origin + r, 0.0105, func(p3: Vector3) -> float:   # (dark round their edges: they read against the fire)
			var p := back * p3 / LETTER
			return maxf(clampf(_bumps.get_noise_3dv(p3 * 14.0), 0.0, 0.5), 0.85 * smoothstep(-0.032, -0.008, _strokes(letter, Vector2(p.x + mid, p.y)))))
	_into(m, _mat("plate"))
	_save(m, "ritual_name")
	var heat := Image.create(FUEL.x, FUEL.y, false, Image.FORMAT_L8)
	for x in FUEL.x:
		var hot := 0.0
		for y in FUEL.y:
			var p := Vector2((float(x) + 0.5) / FUEL.x * 2.0 * WIDE.x - WIDE.x, (float(y) + 0.5) / FUEL.y * WIDE.y - 1.0)
			hot = 1.0 if _strokes(all, p) < 0.02 else maxf(0.0, hot - WIDE.y / FUEL.y / 1.75)
			heat.set_pixel(x, FUEL.y - 1 - y, Color(hot, hot, hot))
	ResourceSaver.save(ImageTexture.create_from_image(heat), OUT + "ritual_fuel.res", ResourceSaver.FLAG_COMPRESS)
	var fire := ArrayMesh.new()
	_begin()
	const STEPS := 28
	for i in STEPS:
		var q: Array = []
		for c: Vector2 in [Vector2(i, 0), Vector2(i, 1), Vector2(i + 1, 1), Vector2(i + 1, 0)]:
			var u := c.x / STEPS
			q.append([_on_arc((u * 2.0 - 1.0) * WIDE.x) * Vector3(0, (c.y * WIDE.y - 1.0) * LETTER, -0.045), Vector2(u, 1.0 - c.y)])
		_quad(q)
	_into(fire, _mat("fire_name"))
	_save(fire, "ritual_name_fire")


func _quad(q: Array) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		_st.set_normal(Vector3.BACK)
		_st.set_uv(q[k][1])
		_st.add_vertex(q[k][0])


## How far p is from the strokes of a letter.
static func _strokes(of: Array, p: Vector2) -> float:
	var d := 9.0
	for s: Array in of:
		var a := Vector2(s[0], s[1])
		var ba := Vector2(s[2], s[3]) - a
		var k := clampf((p - a).dot(ba) / ba.length_squared(), 0.0, 1.0)
		d = minf(d, (p - a - ba * k).length() - lerpf(s[4], s[5], k))
	return d


# ---------------------------------------------------------------- you, small, in your ring of fire

const SMALL := 0.45      # how big the summoner is, next to the clay one
const FIRE_R := 0.36

func _altar() -> void:
	var m := ArrayMesh.new()
	_begin()
	# seven stones on a slab with a groove the fire burns in
	var slab := func(p3: Vector3) -> float:
		var p := p3 - ALTAR
		var r := Vector2(p.x, p.z).length()
		var d := _smax(r - 0.46 - _bumps.get_noise_3dv(p * 5.0) * 0.03, absf(p.y) - 0.045, 0.02)
		d = _smax(d, -maxf(absf(r - FIRE_R) - 0.028, 0.012 - p.y), 0.01)
		var a := atan2(p.x, p.z)
		d = _smax(d, -maxf(absf(sin(a * 4.5 + 0.4)) * r * 0.22 - 0.004, 0.030 - p.y), 0.006)   # (its cracks)
		return d + _bumps.get_noise_3dv(p * 12.0) * 0.004
	_carve(slab, STONE, ALTAR - Vector3(0.52, 0.02, 0.52), ALTAR + Vector3(0.52, 0.07, 0.52), 0.0145, func(p: Vector3) -> float: return 0.6 if p.y < ALTAR.y + 0.035 else 0.15)
	for i in 7:
		var a := (i + 0.5) * TAU / 7.0
		var put := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, _rng.randf_range(-0.08, 0.08)), ALTAR + Vector3(sin(a) * FIRE_R, 0.095, cos(a) * FIRE_R))
		var back := put.affine_inverse()
		_carve(func(p: Vector3) -> float: return _rounded(back * p, Vector3.ZERO, Vector3(0.038, 0.075, 0.018), 0.008) + _bumps.get_noise_3dv(p * 16.0) * 0.006, STONE,
			put.origin - Vector3(0.07, 0.10, 0.07), put.origin + Vector3(0.07, 0.10, 0.07), 0.0085, func(p: Vector3) -> float: return clampf(_bumps.get_noise_3dv(p * 20.0), 0.0, 0.7))
	_into(m, _mat("stone"))
	_begin()
	var foot := ALTAR + Vector3(0, 0.035, 0)
	var robe := func(p3: Vector3) -> float:
		var p := (p3 - foot) / SMALL
		var q := _mirror(p)
		var an := atan2(p.x, p.z)
		var r := lerpf(0.12, 0.33, smoothstep(0.95, 0.0, p.y)) + 0.022 * sin(an * 8.0) * smoothstep(0.9, 0.1, p.y)
		var d := maxf(Vector2(p.x, p.z).length() - r, p.y - 0.95) * 0.7
		d = _smin(d, _ball(p - Vector3(0, 1.10, 0), Vector3(0.135, 0.175, 0.15)), 0.07)
		d = _smin(d, _limb(p, Vector3(0, 1.22, 0.04), Vector3(0.02, 1.38, 0.12), 0.06, 0.01), 0.05)   # the tip of his hood
		d = _smin(d, minf(_limb(q, Vector3(0.12, 0.88, 0), Vector3(0.42, 0.98, -0.05), 0.085, 0.085), _limb(q, Vector3(0.42, 0.98, -0.05), Vector3(0.62, 1.32, -0.10), 0.095, 0.075)), 0.06)
		return maxf(d, -p.y) * SMALL
	_carve(robe, CLOTH, foot + Vector3(-0.36, -0.01, -0.18), foot + Vector3(0.36, 0.66, 0.18), 0.0095, func(_p: Vector3) -> float: return 0.4)
	for s: float in [-1.0, 1.0]:
		var flip := Vector3(s, 1, 1)
		var hand := func(p3: Vector3) -> float:
			var p := (p3 - foot) * flip / SMALL - Vector3(0.645, 1.41, -0.11)
			var d := _ball(p, Vector3(0.080, 0.095, 0.045))
			for i in 4:
				var x := (i - 1.5) * 0.046
				var t := (i - 1.5) * 0.24
				var l := 0.10 if i == 0 or i == 3 else 0.13
				d = _smin(d, _limb(p, Vector3(x, 0.07, 0), Vector3(x + sin(t) * l * 1.8, 0.07 + cos(t) * l * 1.8, -0.02), 0.024, 0.013), 0.02)
			return _smin(d, _limb(p, Vector3(-0.05, 0, 0), Vector3(-0.16, 0.08, -0.02), 0.026, 0.014), 0.03) * SMALL
		var at := foot + Vector3(s * 0.645, 1.46, -0.11) * SMALL
		_carve(hand, PALE, at - Vector3(0.10, 0.08, 0.05), at + Vector3(0.10, 0.14, 0.05), 0.0058)
	_into(m, _mat("cloth"))
	_save(m, "ritual_altar")
	var fire := ArrayMesh.new()
	_begin()
	const STEPS := 28
	for i in STEPS:
		var q: Array = []
		for c: Vector2 in [Vector2(i, 0), Vector2(i, 1), Vector2(i + 1, 1), Vector2(i + 1, 0)]:
			var a := c.x * TAU / STEPS
			var r := FIRE_R - c.y * 0.02
			q.append([ALTAR + Vector3(sin(a) * r, 0.01 + c.y * 0.22, cos(a) * r), Vector2(c.x / STEPS, 1.0 - c.y)])
		_quad(q)
	_into(fire, _mat("fire_ring"))
	_save(fire, "ritual_altar_fire")
