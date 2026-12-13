## Reference only (legacy/ has a .gdignore: never compiled or run).
## Two checks from tests/smoke_test.gd's setup that used old content, as they were at git tag
## old-content: ARENA's turret firing at you, and SHRIKE's flare bursting next to you.
## (The live setup now fires a plain enemy shot instead.)

func _setup_old_checks(player) -> void:
	# Turret: winds up, fires a projectile that hurts and knocks back the player
	var turret = get_nodes_in_group("turrets")[0]
	turret.fire_interval = 0.3
	turret.windup = 0.1
	turret._timer = 0.2
	turret.active = true
	player.global_position = turret.global_position + Vector3(0, 0, 8)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var hp_before: float = player.health
	var saw_projectile := false
	for i in 60:
		await physics_frame
		saw_projectile = saw_projectile or get_nodes_in_group("projectiles").size() > 0
		if player.health < hp_before:
			break
	turret.active = false
	_check("turret fires", saw_projectile)
	_check("projectile hurts player", player.health < hp_before, player.health)
	await _frames(30)
	for p in get_nodes_in_group("projectiles"):
		p.queue_free()

	# SHRIKE's flare bursting next to you hurts you.
	player.respawn()
	await _frames(3)
	var hp_flare: float = player.health
	var flare = load("res://scripts/enemies/shrike_flare.gd").new()
	root.add_child(flare)
	flare.global_position = player.global_position + Vector3(1.0, 0, 0)
	flare._burst()
	await _frames(2)
	_check("a flare bursting beside you hurts you", player.health < hp_flare and player.last_hurt_source == "shrike flare", [hp_flare, player.health, player.last_hurt_source])
	flare.queue_free()
