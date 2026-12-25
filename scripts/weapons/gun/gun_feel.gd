class_name GunFeel
extends RefCounted
## How a shot feels: the recoil that moves your view, the kick in your hands, the shake, the flash, the
## zoom punch and the freeze on a head hit. One table for every gun, by how heavy its shot is
## (WeaponStats.shot_weight, 0..1); the Gun's Shot feel settings scale the whole table.


## How much harder one shot kicks than another: a light tap 0.06, the heaviest 0.28 (each gun's own kick is
## set for its weight; a charge or a second shot scales it by this).
static func kick(w: float) -> float:
	return 0.06 + 0.22 * w


## Screen shake: a light tap 0.08, the heaviest 0.55.
static func shake(w: float) -> float:
	return 0.08 + 0.47 * w


## Share of the zoom punch: none for light shots, from medium up to all of it for the heaviest.
static func zoom(w: float) -> float:
	return smoothstep(0.5, 1.0, w)


## Share of the head-hit freeze: none for light (fast) guns, all of it for the heaviest.
static func head_freeze(w: float) -> float:
	return smoothstep(0.3, 1.0, w)


## The recoil pattern, shot `i` of a spray: straight climb for the first shots, then a sideways S-wiggle.
static func recoil(gun: Gun, i: int) -> void:
	var stats := gun.stats
	var climb := stats.recoil_climb if i < stats.recoil_climb_shots else stats.recoil_climb * stats.recoil_late_climb_scale
	climb *= lerpf(1.0, stats.ads_recoil_mult, gun.aim_amount if stats.can_aim() or not stats.ads_enabled else 1.0)   # (a gun that can't aim any more keeps the steadier hands aiming gave it)
	var wiggle := sin(float(i) * 0.7) * stats.recoil_wiggle * clampf((float(i) - 3.0) / 4.0, 0.0, 1.0)
	gun.player.camera.add_recoil(climb, wiggle)


## How heavy this shot was (0..1). A charge gun's weighs by its charge; a second shot as much as they get, except a Burn Out's bullets.
static func weight(gun: Gun, s: GunShot) -> float:
	return 1.0 if s.second and not s.burns() else gun.stats.shot_weight * (lerpf(0.5, 1.0, s.charge) if gun.charges() else 1.0)


## A shot left.
static func play(gun: Gun, s: GunShot) -> void:
	var cam := gun.player.camera
	var stats := gun.stats
	var w := weight(gun, s)
	cam.add_trauma(shake(w) * gun.shot_shake)
	gun.view.flash_in(gun.def().streak_now())
	gun.view.shot(w, kick(w) / kick(stats.shot_weight) * gun.shot_kick)   # (its own kick, harder for a full charge or a second shot)
	if zoom(w) * gun.shot_zoom > 0.05:
		cam.punch_fov(zoom(w) * gun.shot_zoom)
	if stats.close_hitstop > 0.0 and s.close_hits >= stats.close_hitstop_pellets:   # point blank: the meaty one
		Fx.hitstop(stats.close_hitstop)
		cam.punch_fov(3.0)
