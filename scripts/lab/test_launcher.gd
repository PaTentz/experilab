class_name TestLauncher
extends WeaponHandler
## The Lab's test launcher (Lab > Testing > "Fire any shot file"): while it's on, right mouse fires a
## projectile file as YOURS from your view (Shot.fire_yours), whatever you hold. It proves
## your projectiles before any weapon fires them (heads and weak spots, your state when fired,
## effects, conditions, friends seeing them online), and lets you try any shot file on enemies.
## Not a weapon you carry: no slot, no ammo, no model. Its hits count as its own weapon file
## (resources/weapons/test_launcher/test_launcher_weapon.tres: its words, credit, and effects to try).

## The shot files it can fire (the enemies' files in resources/enemies/shots/), in `shot` order.
const SHOTS: Array[String] = [
	"res://resources/enemies/shots/bolt.tres", "res://resources/enemies/shots/bouncer.tres", "res://resources/enemies/shots/burst.tres",
	"res://resources/enemies/shots/curver.tres", "res://resources/enemies/shots/drop.tres", "res://resources/enemies/shots/fire_bolt.tres",
	"res://resources/enemies/shots/fire_flask.tres", "res://resources/enemies/shots/frost_orb.tres", "res://resources/enemies/shots/heavy.tres",
	"res://resources/enemies/shots/oil_glob.tres", "res://resources/enemies/shots/orb.tres", "res://resources/enemies/shots/pellet.tres",
	"res://resources/enemies/shots/rock.tres", "res://resources/enemies/shots/rocket_orb.tres", "res://resources/enemies/shots/shock_orb.tres",
	"res://resources/enemies/shots/stop_go.tres", "res://resources/enemies/shots/water_orb.tres", "res://resources/enemies/shots/weaver.tres",
	"res://resources/enemies/shots/wisp.tres",
]
## Its own weapon file: what its hits are and who gets the credit.
const DEF := preload("res://resources/weapons/test_launcher/test_launcher_weapon.tres")

## On: right mouse fires the test shot instead of aiming or guarding. Off: right mouse is your weapon's again. Every start has it off (it isn't saved).
@export var on := false
## Which projectile file it fires (the same files enemies fire, now yours).
@export_enum("bolt", "bouncer", "burst", "curver", "drop", "fire bolt", "fire flask", "frost orb", "heavy", "oil glob", "orb", "pellet", "rock", "rocket orb", "shock orb", "stop and go", "water orb", "weaver", "wisp") var shot := 0
## Shots a second while you hold right mouse. More = a stream.
@export_range(0.5, 20.0, 0.5) var fire_rate := 4.0
## The file's speed times this. Enemy shots are slow so you can dodge them; yours want to be faster.
@export_range(0.2, 5.0, 0.05) var speed_mult := 2.0
## The file's damage times this.
@export_range(0.0, 10.0, 0.1) var damage_mult := 1.0
## Damage on a head or weak spot, times this (like a gun's head bonus). A shot that only grazes a body never gets it.
@export_range(1.0, 4.0, 0.05) var head_mult := 1.5
## A homing or re-aiming file goes for the enemy nearest your crosshair. Off: it goes for nothing and flies its own way.
@export var home_on_aim := true

var fired_count := 0   ## shots it fired (tests)
var _cool := 0.0


func _ready() -> void:
	set_physics_process(player != null)


func _physics_process(delta: float) -> void:
	_cool -= delta
	if not on or player.buttons == null or not player.buttons.live():
		return
	if player.health <= 0.0 or not player.can_fire() or player.is_using_item():
		return
	if player.buttons.held(self, &"fire") and _cool <= 0.0:
		_cool = 1.0 / maxf(fire_rate, 0.1)
		fire()


## Fire one now, from just in front of your eyes toward what's under the crosshair. Returns it (or null).
func fire() -> Shot:
	var sd := load(SHOTS[clampi(shot, 0, SHOTS.size() - 1)]) as ShotDef
	if sd == null or player == null:
		return null
	var cam := player.camera
	var eye := cam.global_position
	var look := -cam.global_basis.z
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, eye + look * 300.0, Layers.SHOT_HITS)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var aim: Vector3 = hit["position"] if not hit.is_empty() else eye + look * 300.0
	var from := eye + look * 0.5
	var near := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, Layers.SOLID, [player.get_rid()]))
	if not near.is_empty():   # (right up against a wall: it starts at the wall)
		from = (near["position"] as Vector3) - look * 0.05
	var dir := (aim - from).normalized() if aim.distance_to(from) > 0.3 else look
	var k := Shot.fire_yours(sd, player, DEF, from, dir, self, _target_near(eye, look) if home_on_aim else null, speed_mult, Combat.on_enemy(damage_mult), head_mult)   # (the enemies' files count in your health: on an enemy, like any shared hit)
	if k != null:
		fired_count += 1
		tell_used(DEF, &"fire")
	return k


## The enemy nearest your crosshair (within about 12 degrees, in sight), or null.
func _target_near(eye: Vector3, look: Vector3) -> Node3D:
	var best: Node3D = null
	var best_dot := 0.978
	var space := player.get_world_3d().direct_space_state
	for e: Node in Combat.enemies(get_tree()):
		if not (e is Node3D) or not Combat.is_alive(e):
			continue
		var c := Combat.center(e)
		var d := look.dot((c - eye).normalized())
		if d > best_dot and not Combat.level_between(space, eye, c, e):
			best_dot = d
			best = e as Node3D
	return best


## (Lab) knobs kept for this session only: every start has the launcher off, so right mouse is
## always your weapon's when the game opens.
func lab_not_saved() -> PackedStringArray:
	return PackedStringArray(["on"])


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Test launcher"   ## its section in the Lab (F1)
var lab_tab := "Testing"   ## the Lab tab that section sits in
