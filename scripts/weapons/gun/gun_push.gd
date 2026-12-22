class_name GunPush
extends RefCounted
## How a shot throws you about: the shotgun's Kickback (right mouse), the blast jump and the shove in the
## air (Shots Push You, off by default). `dir` is where you aim; the Gun calls these as a shot leaves.


## A second shot throws you away from where you aim, any way you look: at least stats.kick_push m/s that
## way; already going that way, half of it on top. On the ground it always takes you off your feet
## (stats.kick_hop). On the rope you stay on the rope.
static func kick_back(gun: Gun, dir: Vector3) -> void:
	var stats := gun.stats
	var player := gun.player
	if stats.kick_push <= 0.0:
		return
	var away := -dir
	var v := player.velocity
	var along := v.dot(away)
	v += away * (maxf(along + stats.kick_push * 0.5, stats.kick_push) - along)
	if player.is_on_floor():
		v.y = maxf(v.y, stats.kick_hop)
	if player.grapple.is_pulling():
		player.velocity = v
	else:
		player.launch(v)
	player.keep_thrown(stats.kick_hold)
	gun.kicked_back.emit()


## Look down and fire: the blast throws you up. Straight down = pure lift; an angled shot also shoves you
## sideways. Limited per airtime (gun.blast_jumps_left). True: it did.
static func blast_jump(gun: Gun, dir: Vector3) -> bool:
	var stats := gun.stats
	var need := sin(deg_to_rad(stats.blast_jump_angle))
	if stats.blast_jump <= 0.0 or gun.blast_jumps_left <= 0 or -dir.y < need:
		return false
	var lift := stats.blast_jump * lerpf(0.7, 1.0, inverse_lerp(need, 1.0, -dir.y))
	var v := gun.player.velocity
	v.y = maxf(v.y + lift * 0.5, lift)   # catches a fall; on top of a jump it adds half
	v += Vector3(-dir.x, 0.0, -dir.z) * stats.blast_jump * stats.blast_jump_push
	gun.player.launch(v)
	gun.blast_jumps_left -= 1
	gun.blast_jumped.emit()
	return true


## In the air or on the rope a blast shoves you back: steer a swing, stop a fall toward an enemy, kick off
## sideways. Never upward: that's the blast jump.
static func air_kick(gun: Gun, dir: Vector3) -> void:
	var player := gun.player
	if gun.stats.air_kick > 0.0 and (not player.is_on_floor() or player.grapple.is_pulling()):
		player.velocity += Vector3(-dir.x, minf(-dir.y, 0.0), -dir.z) * gun.stats.air_kick
