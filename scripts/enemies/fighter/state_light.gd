class_name StateLight
extends Node
## A light in a fighter's body that says what it's doing, on its own (no animation needed): put it
## under the fighter and point it at the mesh that glows (and a light, if it has one). Dim while it
## moves around, bright from an attack's wind-up until it lands, flickering while it's open. Only
## attacks light it: a step aside doesn't.

enum Mood { CALM, WARN, OPEN, OFF }

## The mesh that glows (it gets a glowing material of its own).
@export var glow: NodePath
## A light beside it that follows (empty = none).
@export var lamp: NodePath
## Its colour while it moves around.
@export var calm := Color(0.55, 0.95, 0.15)
## How bright that is. Less = you lose it in the dark; more = the warning stands out less.
@export var calm_power := 0.7
## Its colour from the wind-up until it lands, for what you can parry: never red, red means only dodge (AttackColors, and then
## it turns that colour by itself).
@export var warn := Color(1.0, 1.0, 0.85)
## How bright the warning is. More = you catch it in the corner of your eye.
@export var warn_power := 7.0
## Its colour while it's open (after an attack, knocked down).
@export var open := Color(0.65, 1.0, 0.2)
## How bright that is at its brightest.
@export var open_power := 3.0
## How fast it flickers while it's open (times a second).
@export var flicker := 9.0

var mood := Mood.CALM
var _f: Fighter
var _mat: StandardMaterial3D
var _lamp: OmniLight3D
var _power := 0.0
var _t := 0.0
var _shown := Color(-1.0, 0.0, 0.0)   # what it shines like now
var _shown_power := -1.0


func _ready() -> void:
	_f = get_parent() as Fighter
	_lamp = get_node_or_null(lamp) as OmniLight3D
	var m := get_node_or_null(glow) as MeshInstance3D
	_mat = StandardMaterial3D.new()
	_mat.emission_enabled = true
	if m != null:
		m.material_override = _mat
	_show(calm, calm_power)
	_power = calm_power


## What its fighter's doing, as a mood.
static func mood_of(f: Fighter) -> Mood:
	if f.health == null or f.health.is_dead:
		return Mood.OFF
	if f.is_down() or f.situation == &"broken" or f.situation == &"flinch":
		return Mood.OPEN
	if f.situation == &"move" and f.move != null and f.move.is_attack() and not f.legs.waits:
		return Mood.OPEN if f.stage == Fighter.Stage.RECOVER else Mood.WARN
	return Mood.CALM


func _process(delta: float) -> void:
	if _f == null:
		return
	if _f.situation == &"fight" and mood == Mood.CALM and _power == calm_power and not _f.is_down() and not _f.health.is_dead:   # (as it was: most of the time)
		_t += delta
		if _shown != calm or _shown_power != _power:   # (the Lab changed it)
			_show(calm, _power)
		return
	mood = mood_of(_f)
	_t += delta
	var c := calm
	var p := calm_power
	match mood:
		Mood.WARN:
			c = AttackColors.LOOK.only_dodge if AttackColors.is_only_dodge(_f.move_flags()) else warn
			p = warn_power
		Mood.OPEN:
			c = open
			p = open_power if sin(_t * TAU * flicker) > -0.2 else open_power * 0.1
		Mood.OFF:
			p = 0.0
	_power = p if mood == Mood.OPEN else move_toward(_power, p, delta * 60.0)
	_show(c, _power)


func _show(c: Color, p: float) -> void:
	if c == _shown and p == _shown_power:
		return
	_shown = c
	_shown_power = p
	_mat.albedo_color = c * clampf(0.15 + p, 0.1, 1.0)
	_mat.emission = c
	_mat.emission_energy_multiplier = p
	if _lamp != null:
		_lamp.light_color = c
		_lamp.light_energy = p * 0.35
