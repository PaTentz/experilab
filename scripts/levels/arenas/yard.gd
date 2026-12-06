extends Greybox
## GLOOP's arena, THE YARD: the floor stays open so the swarm can spread (and you can
## see it). Two walkways (5 m) run down the sides on thin legs - the blobs crawl under,
## you run above. Two long beams (12 m) cross the yard: swing over the swarm and SLAM
## down into a cluster (slams hit every blob near you). A gantry (10 m) in the middle
## and four corner posts give more hook points.


func _build() -> void:
	ground()
	box_walls(-46, -46, 46, 46, 8.0)
	# Side walkways on legs, with a ramp up at the spawn end.
	for x: float in [-28.0, 28.0]:
		block(x - 2.0, 4.5, -38, x + 2.0, 5.0, 26, PLATFORM)
		for z: float in [-36.0, -24.0, -12.0, 0.0, 12.0, 24.0]:
			block(x - 0.5, 0, z - 0.5, x + 0.5, 4.5, z + 0.5, WALL)
		ramp(Vector3(x, 0, 38), Vector3(x, 5.0, 26), 4.0)
		block(x - 2.0, 5.0, -38, x + 2.0, 6.0, -37.5)   # lip at the far end
	# Swing beams across the yard, joining the walkways from above.
	beam(Vector3(-28, 12, -24), Vector3(28, 12, -24), 0.8)
	beam(Vector3(-28, 12, 6), Vector3(28, 12, 6), 0.8)
	for x: float in [-28.0, 28.0]:
		for z: float in [-24.0, 6.0]:
			block(x - 0.5, 5.0, z - 0.5, x + 0.5, 12.0, z + 0.5, WALL)   # beam supports from the walkway
	# Centre gantry: a deck at 10 m on four thin legs, behind the boss start.
	block(-5, 9.5, -40, 5, 10.0, -32, PLATFORM)
	for c: Vector2 in [Vector2(-4.5, -39.5), Vector2(4.5, -39.5), Vector2(-4.5, -32.5), Vector2(4.5, -32.5)]:
		block(c.x - 0.4, 0, c.y - 0.4, c.x + 0.4, 9.5, c.y + 0.4, WALL)
	hook_points.append(Vector3(0, 10, -36))
	# Corner posts.
	for c: Vector2 in [Vector2(-40, -40), Vector2(40, -40), Vector2(-40, 32), Vector2(40, 32)]:
		post(c.x, c.y, 14.0, 2.0)
	# A few low crates in the open (jump the stomp ring onto them).
	for c: Vector2 in [Vector2(-14, -6), Vector2(14, -8), Vector2(-10, 20), Vector2(12, 22)]:
		block(c.x - 1.5, 0, c.y - 1.5, c.x + 1.5, 1.2, c.y + 1.5, PLATFORM)
