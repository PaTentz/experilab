class_name GunThrows
extends RefCounted
## What a gun throws instead of a bullet: the bow's arrow, a bomb, the boomerang, the rifle's grenade, the
## pistol's tossed bullet. The flying itself is the Shot's (its shot file). The Gun throws these; the
## landing ring (LandingMarker) and the Lab's test launcher ask where a throw starts.

const AHEAD := 0.6         ## metres in front of your eyes a throw starts
const TOSS_DOWN := 0.15    ## ... and a tossed bullet this much lower
const TOSS_KICK := 0.3     ## metres the gun jumps back in your hands as it tosses one


## One thing that flies, along `dir`. A direct hit does the shot's damage (the gun's, with charge and
## perfect-reload boost); the file's blast and push scale in the same proportion (a file with no direct
## damage: by the shot's scale).
static func throw_shot(gun: Gun, dir: Vector3, s: GunShot) -> void:
	var file := s.action.shot
	var scale := s.damage / file.damage if file.damage > 0.0 else s.scale
	var flying := Shot.fire_yours(file, gun.player, gun.def(), start(gun.player, dir), dir, gun, null,
		speed(gun, s.action, s.charge), scale, gun.stats.head_mult)
	if flying == null:
		return
	flying.action = s.id
	if file.returns_after > 0.0:   # (it comes back: out until it does)
		gun.inst.thrown = flying


## Toss one unfired bullet up in front of you (the pistol's right mouse: TossDef), ahead of where you
## face, however far up or down you look. No recoil, and the gun kicks only a little: nothing was fired.
static func toss(gun: Gun, a: WeaponAction) -> void:
	var player := gun.player
	var file := a.shot as TossDef
	gun.fires.emit()
	var ahead := -player.global_basis.z
	var v := ahead * file.speed + Vector3.UP * file.toss_up + player.velocity * file.toss_carry
	var power := (gun.stats.perfect_damage_mult if gun.perfect_buff > 0.0 else 1.0) * gun.speed_mult()
	var flying := Shot.fire_yours(file, player, gun.def(), start(player, ahead, TOSS_DOWN), v, gun, null, v.length() / maxf(file.speed, Shot.SLOWEST),
		power, gun.stats.head_mult)
	if flying != null:
		flying.action = a.id
	gun.view.shot(0.0, gun.shot_kick * TOSS_KICK / maxf(gun.stats.kick_back, 0.001))


## Where a throw along `dir` starts: `ahead` metres in front of your eyes (`down` metres lower), or, right
## up against a wall, at the wall.
static func start(player: Player, dir: Vector3, down := 0.0, ahead := AHEAD) -> Vector3:
	var eye := player.camera.global_position
	var from := eye + dir * ahead + Vector3.DOWN * down
	var wall := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, from, Layers.SOLID, [player.get_rid()]))
	return from if wall.is_empty() else (wall["position"] as Vector3) - dir * 0.05


## How fast it flies, times its file's speed. A gun you charge (a bow) throws it faster the more it's drawn.
static func speed(gun: Gun, a: WeaponAction, charge: float) -> float:
	return a.shot_speed * (lerpf(gun.stats.charge_min_speed, 1.0, charge) if gun.charges() else 1.0)
