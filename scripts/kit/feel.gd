class_name FighterFeel
extends Node
## How a fighter's fight FEELS (docs/boss_kit.md, 4): a child named "Feel". Hit-stop both ways
## (its big hits on you, your big hits on it), a flash when you hit it, how it reacts to your
## blows (by its poise: light hits make it twitch, heavy ones make it flinch), its entrance
## when it first sees you, and its death. No Feel node = none of it (hits still count).

@export_group("Hit-stop")
## Seconds the game freezes when one of its hits lands on you (a 20-damage hit; bigger hits
## freeze longer, up to double). 0 = none. More = its hits feel heavier.
@export var hitstop_on_you := 0.05
## Seconds the game freezes when you hit it for at least big_hit. 0 = none.
@export var hitstop_on_it := 0.045
## A hit of yours this big (damage) or more freezes the game a moment.
@export var big_hit := 40.0

@export_group("Flash")
## The colour it flashes when you hit it (its alpha = how strong).
@export var flash_color := Color(1.0, 1.0, 1.0, 0.55)
## How long the flash lasts, seconds.
@export var flash_time := 0.09

@export_group("Reactions")
## How much one hit has to push its posture to make it flinch (stop what it's doing). Less =
## it flinches easily (a light enemy); more = only heavy blows stagger it (a heavy one); 0 =
## never. A move with hyper armour (MoveDef) never flinches, nor does its swing once it's live.
@export var poise := 25.0
## Seconds a flinch holds it (its "flinch" animation, if it has one, plays instead).
@export var flinch_time := 0.4
## How far it tilts away from a hit that doesn't make it flinch (radians; 0 = it doesn't react).
@export var twitch := 0.08

@export_group("Entrance and death")
## The move it plays when it first sees you (a roar, a stance); empty = none.
@export var entrance_move := &""
## The animation in its Moves player it plays when it dies (then it's gone); empty or missing =
## it bursts at once.
@export var death_animation := &"death"
## A boss's kill: the slow-motion moment (the view turns to it, the HUD fades).
@export var kill_moment := false

var _flash_mat: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _tween: Tween
var _twitch: Tween


func _ready() -> void:
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(flash_color, 0.0)
	var body := get_parent().get_node_or_null("Body")
	if body != null:
		for m in body.find_children("*", "MeshInstance3D", true, false):
			_meshes.append(m as MeshInstance3D)


## One of its hits landed on you for `damage`.
func hit_you(damage: float) -> void:
	if hitstop_on_you > 0.0 and damage > 0.0:
		Fx.hitstop(hitstop_on_you * clampf(damage / 20.0, 0.5, 2.0))


## You hit it: flash, maybe freeze; `from` = the way the hit travelled.
func hit_it(damage: float, from: Vector3) -> void:
	if hitstop_on_it > 0.0 and damage >= big_hit:
		Fx.hitstop(hitstop_on_it)
	if flash_time > 0.0 and not _meshes.is_empty():
		for m in _meshes:
			if is_instance_valid(m):
				m.material_overlay = _flash_mat
		if _tween != null:
			_tween.kill()
		_flash_mat.albedo_color = flash_color
		_tween = create_tween()
		_tween.tween_property(_flash_mat, "albedo_color:a", 0.0, flash_time)
		_tween.tween_callback(_clear_flash)
	_do_twitch(from)


## Does a hit pushing posture this much make it flinch?
func flinches(push: float) -> bool:
	return poise > 0.0 and push >= poise


func _do_twitch(from: Vector3) -> void:
	var body := get_parent().get_node_or_null("Body") as Node3D
	if twitch <= 0.0 or body == null:
		return
	var local := body.global_basis.inverse() * Vector3(from.x, 0.0, from.z).normalized()
	var tilt := Vector3(-local.z, 0.0, local.x) * twitch   # (leans the way the hit pushes)
	if _twitch != null:
		_twitch.kill()
	_twitch = create_tween()
	_twitch.tween_property(body, "rotation", tilt, 0.05)
	_twitch.tween_property(body, "rotation", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _clear_flash() -> void:
	for m in _meshes:
		if is_instance_valid(m):
			m.material_overlay = null
