@icon("res://assets/editor_icons/piece.svg")
class_name PitRoom
extends Node3D
## Where the floor of a boss's hall came down (docs/bosses.md, "The hole under the hall"): cut out in one piece (LooseFloor), it fell down a shaft with you and the boss on
## it, and now it lies at the bottom, from wall to wall. Nothing falls any more: it all stands still. Put it at the middle of one of an arena's
## places: it makes the floor, the shaft over it (PitShaft), the cuts in its wall and the bodies sunk into it (SunkBody). No bodies hang there:
## it's a hole, only blackness above. FightArena gives it the scars of the floor that fell, Shed drinks its light.

const CUTS_EVERY := 9.0        ## a lit cut in its wall for every this many metres of height
const CUT_LONG := Vector2(9.0, 22.0)
const CUT_BRIGHT := 5.0        ## light_of_cuts at which a cut itself is as bright as it was made
const TOP_LIGHT_AT := 46.0     ## how high up the light from above is, metres
const BOSS_LIGHT_FAR := 120.0  ## how far the light on the boss reaches, metres
const SCAR_LAMPS := 8          ## the scars of light in its wall light it with this many lamps, all the way round
const DARK_MOOD := "drunk_light"
const CUT_SHADER := preload("res://assets/shaders/wall_cut.gdshader")

## How far it is from the middle to the walls, metres: the floor goes all the way to them. It counts from the next time you get in there.
@export_range(20.0, 60.0, 0.5) var shaft := 30.0
## How high it is, from the floor to the black top, metres: you can't go past it. 30 = as high as the hall before it. It counts from the next time you get in there.
@export_range(15.0, 95.0, 0.5) var height := 30.0
## How bright it is in there between the cuts in the wall.
@export_range(0.0, 10.0, 0.05) var light := 6.0:
	set(v):
		light = v
		if _top != null:
			_top.light_energy = v * (1.0 - _drunk)
## How bright the cuts in the wall are, and the light they throw on everything. 0 = none.
@export_range(0.0, 20.0, 0.1) var light_of_cuts := 5.0:
	set(v):
		light_of_cuts = v
		_light_cuts()
## A light that falls only on the boss, from your side, so it stays the palest thing in there. 0 = it's as dark as the rest.
@export_range(0.0, 20.0, 0.1) var light_on_the_boss := 11.0

@export_group("Phase 3: in the dark")
## How much of the room's own dim light is left once the boss has drunk its light (phase 3). 0 = black.
@export_range(0.0, 1.0, 0.01) var light_left := 0.08:
	set(v):
		light_left = v
		if _drunk > 0.0:
			_dark(0.01)
@export_group("His cuts in the wall")
## His flying cuts that miss you leave a scar of pale light in the wall (phases 2 and 3, as in the hall): the longer you live, the brighter it gets.
## At the start of phase 3 their light runs into him with the rest; from then on they light it again. Off = they leave nothing.
@export var scars_of_light := true:
	set(v):
		scars_of_light = v
		_scar_settings()
## How many scars stay at most: then the oldest closes. They're gone when you try again.
@export_range(1, 80) var scars_kept := 40:
	set(v):
		scars_kept = v
		_scar_settings()
## How bright the scars themselves are. 0 = only dark lines.
@export_range(0.0, 3.0, 0.05) var scar_brightness := 0.5:
	set(v):
		scar_brightness = v
		_scar_settings()
## How much light they throw on everything: with scars all the way round it's about this bright.
@export_range(0.0, 20.0, 0.1) var light_from_scars := 3.5:
	set(v):
		light_from_scars = v
		_scar_settings()

@export_group("Bodies in the wall")
## Bodies sunk into the wall of the shaft, part of it: of one only a back shows, of another a face, a body lying sideways, one head down.
## Only how it looks; at the start of phase 3 the light he drinks runs out of them too.
@export var bodies_in_wall := true:
	set(v):
		bodies_in_wall = v
		for b in _in_wall:
			b.visible = v
## What is sunk into the wall.
@export_storage var body: Mesh

## What the floor is made of.
@export_storage var floor_look: Surface
## What the shaft is made of.
@export_storage var wall_look: Surface

var scars: Array[MeshInstance3D] = []   ## the scars in the floor, from the hall (LooseFloor.take_scars)

var _arena: FightArena
var _noise := FastNoiseLite.new()      # (how rough its wall is)
var _cuts: Array[MeshInstance3D] = []  # (the lit cuts in its wall...)
var _lamps: Array[OmniLight3D] = []    # (...the light of each...)
var _cut_at: Array[Vector3] = []       # (...the middle of each, its local...)
var _drunk_cut: Array[float] = []      # (...and how much of its light the boss has drunk, 0..1)
var _in_wall: Array[SunkBody] = []
var _top: OmniLight3D                  # (what still comes down from where you fell)
var _on_it: BossLight
var _scars_of_light: WallCuts          # (his missed cuts, in the dark)
var _drunk := 0.0                      # (how much of the rest he has drunk: the light from above, the light on him)
var _drink_t := -1.0                   # (seconds since he began to; below 0: not yet)
var _drink_over := 1.0


## The one in `root` (an arena, or a part of one that isn't in it now), or null.
static func of(root: Node) -> PitRoom:
	if root is PitRoom:
		return root
	for n in root.find_children("*", "PitRoom", true, false):
		return n as PitRoom
	return null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.frequency = 0.23
	_arena = FightArena.of(self)
	var floor_ := LooseFloor.solid(self, 0.0, shaft + 1.8, floor_look)   # (into the walls: they're rough)
	for m in scars:
		floor_.add_child(m)
		m.global_transform = Transform3D.IDENTITY
	add_child(PitShaft.wall(shaft, height, wall_look, _noise))
	add_child(PitShaft.top(shaft, height, wall_look))
	_light_from_above()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23   # (the same wall every time)
	_cut_the_wall(rng)
	_sink_bodies(rng)
	_light_boss.call_deferred()
	_wake_scars.call_deferred()


# ---------------------------------------------------------------- what's on its wall, and its light

func _light_from_above() -> void:
	_top = OmniLight3D.new()
	_top.position.y = TOP_LIGHT_AT
	_top.light_color = Color(0.72, 0.8, 0.95)
	_top.light_energy = light
	_top.light_specular = 0.3
	_top.omni_range = 130.0
	_top.omni_attenuation = 0.6
	_top.shadow_enabled = true
	add_child(_top)


# Its cuts, each with a light.
func _cut_the_wall(rng: RandomNumberGenerator) -> void:
	var look := ShaderMaterial.new()
	look.shader = CUT_SHADER
	look.set_shader_parameter(&"gap", 0.16)
	look.set_shader_parameter(&"colour", WallCuts.LIGHT)
	look.set_shader_parameter(&"bright", 1.4)
	var many := maxi(roundi(height / CUTS_EVERY), 1)
	for i in many:
		var a := i * 2.4 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(sin(a), 0, cos(a))
		var m := MeshInstance3D.new()
		m.mesh = PitShaft.cut_mesh(shaft, a, rng.randf_range(CUT_LONG.x, CUT_LONG.y), rng.randf_range(0.1, 1.45) * (1.0 if i % 2 == 0 else -1.0), look)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position.y = lerpf(0.12, 0.6, (i + rng.randf_range(0.1, 0.9)) / many) * height
		add_child(m)
		var l := _cut_lamp(40.0)
		l.position = out * (shaft - 3.0)
		m.add_child(l)
		_cuts.append(m)
		_lamps.append(l)
		_cut_at.append(out * (shaft - 0.5) + Vector3.UP * m.position.y)
		_drunk_cut.append(0.0)
	_light_cuts()


static func _cut_lamp(reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = WallCuts.LIGHT
	l.light_specular = 0.3
	l.omni_range = reach
	l.light_energy = 0.0
	return l


func _sink_bodies(rng: RandomNumberGenerator) -> void:
	if body == null:
		return
	for i in SunkBody.MANY:
		var b := SunkBody.make(i, body, shaft, height, _noise, rng)
		b.visible = bodies_in_wall
		add_child(b)
		_in_wall.append(b)


# How bright each cut is: less the nearer it is to the dark at the top.
func _light_cuts() -> void:
	for i in _cuts.size():
		var k := 1.0 - smoothstep(0.45, 0.9, _cuts[i].position.y / height)
		k *= 1.0 - _drunk_cut[i]
		_cuts[i].set_instance_shader_parameter(&"shown", k * clampf(light_of_cuts / CUT_BRIGHT, 0.0, 4.0))
		_lamps[i].light_energy = light_of_cuts * k


func _light_boss() -> void:
	var f := _arena.main_fighter() if _arena != null else null
	if f != null:
		_on_it = BossLight.made_for(f, BOSS_LIGHT_FAR)
		add_child(_on_it)


func _process(delta: float) -> void:
	if _drink_t >= 0.0 and _drunk < 1.0:
		_drink_t += delta
		_drunk = smoothstep(0.0, _drink_over, _drink_t)
		_top.light_energy = light * (1.0 - _drunk)
		if _scars_of_light != null:
			_scars_of_light.drink(_drunk)
	if _on_it != null and _on_it.follow():
		_on_it.light_energy = light_on_the_boss * (1.0 - _drunk)


# ---------------------------------------------------------------- phase 3: its boss drinks the light (Shed)

## Where its lit cuts are (world), in order.
func cut_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in _cut_at:
		out.append(to_global(p))
	return out


## Where the bodies in its wall are (world): the light he drinks runs out of them too.
func body_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if bodies_in_wall:
		for b in _in_wall:
			out.append(to_global(b.middle))
	return out


## This much of cut `i`'s light is gone into the boss, 0..1 (never back).
func drink_cut(i: int, k: float) -> void:
	if i < 0 or i >= _drunk_cut.size() or k <= _drunk_cut[i]:
		return
	_drunk_cut[i] = clampf(k, 0.0, 1.0)
	_light_cuts()


## The rest of its light goes out over `over` seconds: the light from above, the light on the boss, the room's own dim light. Then his
## missed cuts light it again.
func drink_rest(over: float) -> void:
	if _drink_t >= 0.0:
		return
	_drink_t = 0.0
	_drink_over = maxf(over, 0.01)
	_dark(_drink_over)
	_wake_scars()
	_scars_of_light.drink(0.0)


## All of it, at once.
func drink_all() -> void:
	for i in _drunk_cut.size():
		_drunk_cut[i] = 1.0
	_light_cuts()
	if _drink_t < 0.0:
		_drink_t = 0.0
		_dark(0.01)
	_drink_over = 0.01
	_drunk = 1.0
	if _top != null:
		_top.light_energy = 0.0
	_wake_scars()
	_scars_of_light.drink(1.0)


## Has its boss drunk its light?
func drunk() -> bool:
	return _drink_t >= 0.0


func _dark(over: float) -> void:
	Skies.mood(DARK_MOOD, {}, {"ambient_energy": light_left}, 1.0e9, over, 0.3)


func _exit_tree() -> void:
	if _drink_t >= 0.0:
		Skies.end_mood(DARK_MOOD)


# The scars of light his cuts leave in the wall (WallCuts, as in the hall, but its own and not kept from try to try): from phase 2 on.
func _wake_scars() -> void:
	if _scars_of_light != null or not is_inside_tree():
		return
	var w := WallCuts.new()
	w.name = "ScarsOfLight"
	w.keeps = false
	w.radius = shaft
	w.highest = height - 1.0
	w.light_when_closed = 0.0
	for i in SCAR_LAMPS:   # (they light up where the scars are)
		var a := i * TAU / SCAR_LAMPS
		var l := _cut_lamp(30.0)
		l.position = Vector3(sin(a), 0, cos(a)) * (shaft - 5.0) + Vector3.UP * 7.0
		w.add_child(l)
	_scars_of_light = w
	_scar_settings()
	add_child(w)


func _scar_settings() -> void:
	if _scars_of_light == null:
		return
	_scars_of_light.on = scars_of_light
	_scars_of_light.cuts_kept = scars_kept
	_scars_of_light.cut_brightness = scar_brightness
	_scars_of_light.light_from_cuts = light_from_scars


## The settings that only mean something with a switch on (the Lab shows them only then).
func lab_needs() -> Dictionary:
	return {"scars_kept": {"scars_of_light": [true]}, "scar_brightness": {"scars_of_light": [true]}, "light_from_scars": {"scars_of_light": [true]}}
