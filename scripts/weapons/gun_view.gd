class_name GunView
extends Node3D
## How the gun in your hands looks and moves (the Gun's "Model" node). It holds each weapon's
## model (WeaponDef.hands_model), puts it on screen and moves it: walk bob, mouse sway, kick,
## the muzzle flash, and the poses for aiming, reloading, swapping, sprinting and ledge climbs.
## Looks only: nothing here changes a shot. The Gun tells it about shots and swaps; the rest it
## reads from the Gun and the player each frame.

@export var rest_position := Vector3(0.32, -0.28, -0.55)   ## where the gun sits on screen normally
@export var aim_position := Vector3(0.0, -0.24, -0.66)     ## where the gun sits on screen when aiming down sights

var gun: Gun
var mantle_pose := 0.0          ## 0..1: how far the gun is tucked away for a ledge climb
var _models: Array[WeaponModel] = []   ## each slot's model in your hands (null: a blade, drawn by the Sword)
var _shown: WeaponModel
var _kick := 0.0
var _sway := Vector2.ZERO
var _bob_t := 0.0
var _flash_time := 0.0
var _sprint_pose := 0.0
var _reload_pose := 0.0
var _swap_pose := 0.0

@onready var muzzle: Node3D = $Muzzle
@onready var eject_port: Node3D = $Eject
@onready var flash: MeshInstance3D = $Muzzle/Flash
@onready var flash_light: OmniLight3D = $Muzzle/FlashLight


## Called by the Gun once it's ready: builds every weapon's model and shows the one in hand.
func setup(g: Gun) -> void:
	gun = g
	position = rest_position
	flash.visible = false
	flash_light.visible = false
	var fallback: PackedScene = null   # a gun with no model of its own shows the first gun's
	for d in Weapons.LIST:
		if fallback == null and not d.is_blade():
			fallback = d.hands_model
	for d in Weapons.LIST:
		var scene: PackedScene = null if d.is_blade() else (d.hands_model if d.hands_model != null else fallback)
		var m: WeaponModel = scene.instantiate() as WeaponModel if scene != null else null
		if m != null:
			m.visible = false
			m.stats = d.stats
			add_child(m)
			WeaponModel.mark_view(m)
		_models.append(m)
	show_weapon(gun.weapon)
	set_process(gun.player != null)


## Show this slot's model and move the muzzle (flash, tracers) to its tip.
func show_weapon(slot: int) -> void:
	if Weapons.is_blade(slot):   # the whole view hides (_process); the Sword draws itself
		return
	for m in _models:
		if m != null:
			m.visible = false
	_shown = _models[slot] if slot >= 0 and slot < _models.size() else null
	if _shown != null:
		_shown.visible = true
		_shown.resume(gun.bolt_progress())   # (back mid-bolt: the bolt shows where it is)
		muzzle.position = _shown.muzzle().position


## A shot just left: kick and flash (`big`: the shotgun, the rail and the sniper kick harder and flash wider).
func shot(big: bool, kick_scale: float) -> void:
	_kick = (0.2 if big else 0.09) * kick_scale
	_flash_time = 0.07 if big else 0.045
	flash.rotation.z = randf() * TAU
	flash.scale = Vector3(randf_range(0.8, 1.3), randf_range(0.8, 1.3), randf_range(1.8, 2.8)) * (1.25 if big else 1.0)
	if _shown != null:
		_shown.fired()


## Mouse movement nudges the gun (it lags behind your turns).
func add_sway(rel: Vector2) -> void:
	_sway = (_sway + Vector2(-rel.x, rel.y) * 0.0005).limit_length(0.07)


func _process(delta: float) -> void:
	var player := gun.player
	var stats := gun.stats
	var aim := gun.aim_amount
	var steady := 1.0 - aim * 0.85
	_reload_pose = lerpf(_reload_pose, 1.0 if gun.reloading else 0.0, 1.0 - exp(-14.0 * delta))
	# Mantle: the gun drops and rolls away (your hand is on the ledge), back up as you come over.
	var climbing: bool = player.mantle.active() and player.mantle.mantle_feel and player.mantle.phase_t() < 0.7
	mantle_pose = lerpf(mantle_pose, 1.0 if climbing else 0.0, 1.0 - exp(-22.0 * delta))
	# Swap: the gun drops out of view and the other comes up (0 -> 1 at the half-way swap -> 0).
	_swap_pose = 1.0 - absf(2.0 * gun.swap_progress() - 1.0) if gun.swapping else move_toward(_swap_pose, 0.0, delta * 8.0)
	if _shown != null and _shown.visible:
		_shown.show_state(delta, gun.charge, false)
	# Scoped guns: fully aimed, the gun gets out of the way and the HUD draws the scope.
	visible = not (stats != null and stats.ads_scope and aim >= 0.95) and not gun.holding_blade()
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-18.0 * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	_flash_time -= delta
	flash.visible = _flash_time > 0.0
	flash_light.visible = flash.visible

	var on_floor := player.is_on_floor()
	var hspeed := player.get_horizontal_speed()
	var grounded := on_floor and not player.sliding

	# Walk bob
	if grounded:
		_bob_t += delta * hspeed * 1.1
	var bob_amt := clampf(hspeed / player.run_speed, 0.0, 1.5) if grounded else 0.0
	var bob := Vector3(sin(_bob_t) * 0.012, -absf(cos(_bob_t)) * 0.012, 0.0) * bob_amt

	# Airborne float, landing dip, dash pull-back
	var air_off := 0.0 if on_floor else clampf(-player.velocity.y * 0.004, -0.05, 0.06)
	var land := player.camera.land_dip * 0.3
	var dash_back := player.dash.flash * 0.1
	var slide_off := Vector3(-0.06, -0.03, 0.0) if player.sliding else Vector3.ZERO
	var sprint_off := Vector3(-0.08, -0.1, 0.05) if player.sprinting else Vector3.ZERO
	var target := rest_position.lerp(aim_position, aim) + (bob + slide_off + sprint_off + Vector3(_sway.x, _sway.y + air_off - land, 0.0)) * steady + Vector3(0.0, 0.0, _kick * (1.0 - aim * 0.5) + dash_back) + Vector3(0.0, -0.12, 0.05) * _reload_pose + Vector3(0.0, -0.32, 0.08) * _swap_pose + Vector3(0.05 * player.mantle.mantle_side, -0.22, 0.1) * mantle_pose
	var hold: Array = _shown.hold_pose() if _shown != null else [Vector3.ZERO, Vector3.ZERO]   # (the sniper rolls over to work its bolt)
	target += hold[0]
	position = position.lerp(target, 1.0 - exp(-20.0 * delta))

	# Kick pitches up, lags behind turns, tilts into strafes / slides / wall-runs
	var roll := -Input.get_axis("move_left", "move_right") * 0.06
	if player.sliding:
		roll += 0.25
	if player.sprinting:
		roll += 0.35
	roll += _reload_pose * (0.5 + sin(gun.reload_progress * TAU * 2.0) * 0.1)
	if player.wallrun.active():
		roll += -player.wallrun.wall_normal.dot(player.global_basis.x) * 0.2
	roll += mantle_pose * 0.45 * player.mantle.mantle_side
	_sprint_pose = lerpf(_sprint_pose, 1.0 if player.sprinting else 0.0, 1.0 - exp(-12.0 * delta))
	rotation.x = _kick * 2.5 + air_off * 1.5 - _sprint_pose * 0.35 - _reload_pose * 0.6 - _swap_pose * 0.9 - mantle_pose * 0.5 + hold[1].x
	rotation.y = lerpf(rotation.y, -_sway.x * 2.0 + hold[1].y, 1.0 - exp(-15.0 * delta))
	rotation.z = lerpf(rotation.z, roll + hold[1].z, 1.0 - exp(-10.0 * delta))
