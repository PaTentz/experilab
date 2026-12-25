class_name Bleeding
extends Node
## Who you hurt bleeds (WoundLook: its FighterDef's), and it stays till the try ends: on them, on your sword, on you, where it lands (Blood).
## Here is what counts, the same in every look: how deep a hit goes, what flies out, how bloody you get. How it looks is each look's own:
## Wounds (the pixel look) and ComicWounds (the drawn comic) say so in _gash, _hole and _show_yours.

const HALF := Vector2(0.28, 0.44)   ## metres: half a cut as long as a normal hit makes it, from the shortest to the longest

var sword := 0.0                      ## how bloody your sword is, 0..1
var hands := {"l": 0.0, "r": 0.0}     ## ... and each of your hands
var you := 0.0                        ## ... and the rest of you
var colors := {}                       ## the colour of it on each ("sword", "l", "r", "you"), as light: of whoever it came out of, mixed
var _on := false
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	name = "Wounds"
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	set_process(false)


## Does blood stay, in the look you see now?
static func stays() -> bool:
	return PixelLook.bleeds() or ComicLook.bleeds()


## Somebody new: what hits it is heard here.
func meet(f: Fighter) -> void:
	if not f.hit_taken.is_connected(_hit):
		f.hit_taken.connect(_hit.bind(f))


func _meet_all() -> void:
	for f: Node in get_tree().root.find_children("*", "Fighter", true, false):
		meet(f as Fighter)


## None of it left on you: a new try.
func _wash() -> void:
	sword = 0.0
	hands = {"l": 0.0, "r": 0.0}
	you = 0.0
	colors.clear()
	_show_yours()


func _hit(h: HitInfo, r: HitResult, f: Fighter) -> void:
	if not _on or f.def.wounds == null or r.damage <= 0.0 or h.kind == &"condition" or h.kind == &"hazard":
		return
	var look := f.def.wounds
	var cam := get_viewport().get_camera_3d()
	var way := h.from_dir.normalized() if h.from_dir != Vector3.ZERO else -cam.global_basis.z
	var at := h.at if h.at != Vector3.ZERO else f.global_position + Vector3.UP * 1.3
	var strong := clampf(r.damage / look.normal_hit, 0.35, 2.0)
	var scratch := r.scratch or r.armored                # (it wasn't open: it hardly hurt)
	if h.cut != null and not h.cut.by_bullet:
		_gash(f, at, h.cut, way, strong, scratch)
		# the blade throws it out along its own swing, in one flat fan
		var n := h.cut.plane.normal
		for i in 7 if scratch else 8 + roundi(18.0 * strong):
			_throw(look, at, (h.cut.travel.rotated(n, _dice.randfn(0.0, 0.32)) + way * 0.35 + n * _dice.randfn(0.0, 0.05)).normalized() * 13.0 + Vector3.UP * _dice.randf_range(0.0, 2.5), 1, 0.0)
		_throw(look, at, Vector3.UP * 2.0, 1 if scratch else 2 + roundi(5.0 * strong), 0.7)   # (and some just falls out of it)
		if look.blood > 0.0 and _how_much() > 0.0:
			_spray(Combat.looked_at(f, cam.global_transform.looking_at(at)) if not cam.global_position.is_equal_approx(at) else at, h.cut.travel, (0.2 if scratch else strong) * (1.6 if r.killed else 1.0), look.color)
		_on_yours(look, "sword", 0.012 if scratch else 0.045 * strong)
		_on_yours(look, "r", 0.006 if scratch else 0.02 * strong)
		_on_yours(look, "you", 0.006 if scratch else 0.022 * strong)
	else:
		if h.kind != &"slam" and Combat.now.travel == Vector3.ZERO:
			way = (at - cam.global_position).normalized()     # (a shot that lands at once and a fist come from your eyes, not from your feet)
		var fist := h.kind == &"punch" or h.has("melee")
		if fist:
			at = Combat.looked_at(f, cam.global_transform.translated_local(Vector3(_dice.randfn(0.0, 0.06), _dice.randfn(0.0, 0.06), 0.0)))   # (never twice the very same spot)
		_hole(f, at, way, (1.0 if scratch else 1.6) if fist else (0.6 if scratch else 1.4 + strong * 0.6), scratch, fist)
		if fist:
			_punched(look, at, way, 0.35 if scratch else strong * (1.5 if h.kind == &"hook" else 1.0))
			_on_yours(look, "l", 0.05 if scratch else 0.14)
			_on_yours(look, "you", 0.01 if scratch else 0.03)
		else:
			_throw(look, at, (way + Vector3.UP * 0.05) * 15.0, 3 if scratch else 3 + roundi(14.0 * strong), 0.16)   # (a shot takes it out through its back)
	if r.killed:   # (the last one: it bursts out both ways along the cut)
		var out := h.cut.travel if h.cut != null else way
		_throw(look, at, (out + Vector3.UP * 0.25) * 14.0, 130, 0.35)
		_throw(look, at, (Vector3.UP * 0.25 - out) * 14.0, 70, 0.35)
	_show_yours()


# Some of its blood gets on this of yours. (What has none leaves nothing.)
func _on_yours(look: WoundLook, what: String, much: float) -> void:
	if look.blood <= 0.0:
		return
	var had: float = sword if what == "sword" else you if what == "you" else hands[what]
	var is_ := look.color.srgb_to_linear()
	colors[what] = (colors[what] as Color).lerp(is_, much / (had + much)) if colors.has(what) else is_
	had = minf(had + much, 1.0)
	match what:
		"sword": sword = had
		"you": you = had
		_: hands[what] = had


func _throw(look: WoundLook, at: Vector3, speed: Vector3, count: int, wide: float, big := 1.0) -> void:
	var n := count * look.blood * _how_much()
	Fx.bleed(at, speed, floori(n) + int(_dice.randf() < n - floorf(n)), speed.length(), look.color, wide, big)


## Your fist goes in (`hard`: 1 = a normal hit): it squirts out all round it, back at you a little, and out of the other side.
func _punched(look: WoundLook, at: Vector3, way: Vector3, hard: float) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var jets := 5 + roundi(5.0 * hard)
	for i in jets:
		var out := side.rotated(way, (i + _dice.randf_range(-0.35, 0.35)) / jets * TAU)
		_throw(look, at - way * 0.1, (out - way * _dice.randf_range(0.05, 0.45)) * _dice.randf_range(6.0, 11.0), 4, 0.10, 1.5)
	_throw(look, at, (way + Vector3.UP * 0.15) * 14.0, 4 + roundi(16.0 * hard), 0.30, 1.7)
	_throw(look, at, Vector3.UP * 2.0, 2 + roundi(5.0 * hard), 0.7, 1.3)
	if look.blood > 0.0 and _how_much() > 0.0:
		_burst(at, hard, look.color)


## Where a cut lies: [its middle, half of it (from there to its end), the way the blade came], roughly where it hit: no two on the same spot.
func _lies(at: Vector3, cut: BladeCut, way: Vector3, strong: float, scratch: bool) -> Array[Vector3]:
	var n := cut.plane.normal
	var into := (way - n * way.dot(n)).normalized()
	if into.length_squared() < 0.5:
		into = -cut.travel
	var along := n.cross(into).normalized()
	var half := _dice.randf_range(HALF.x, HALF.y) * (0.65 if scratch else sqrt(maxf(strong, 0.55)))
	return [at + n * _dice.randfn(0.0, 0.10) + along * _dice.randfn(0.0, 0.08), along * half, into]


# ---------------------------------------------------------------- each look's own

## How much blood flies, as this look's setting has it.
func _how_much() -> float:
	return 1.0


## A blade opens it there. `strong`: 1 = a normal hit; `scratch`: it hardly hurt.
func _gash(_f: Fighter, _at: Vector3, _cut: BladeCut, _way: Vector3, _strong: float, _scratch: bool) -> void:
	pass


## A shot makes a hole there, `big` pixels of the pixel look wide (64 in a metre); or your fist hit it.
func _hole(_f: Fighter, _at: Vector3, _way: Vector3, _big: float, _scratch: bool, _fist: bool) -> void:
	pass


## Blood bursts out round your fist there. `hard`: 1 = a normal hit.
func _burst(_at: Vector3, _hard: float, _color: Color) -> void:
	pass


## Blood is flung out along a cut, the way the blade went. `hard`: 1 = a normal hit.
func _spray(_at: Vector3, _along: Vector3, _hard: float, _color: Color) -> void:
	pass


## Your sword, your hands, you: as bloody as they are now.
func _show_yours() -> void:
	pass
