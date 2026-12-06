extends Greybox
## SPINDL's arena, THE RING: an eight-sided bowl, so ricochets come off odd angles.
## Four tall hook pillars stand round the boss, with a square of beams across their tops
## (14 m): swing round above the spirals and drop back in. Half-way up each pillar is a
## ledge (step block -> double jump + climb), and low walls (1.2 m) and blocks (2.6 m)
## break up the floor: duck a ring, stand on top, find the gap.


func _build() -> void:
	ground()
	wall_ring(Vector3(0, 0, -2), 40.0, 10.0, 8)
	# Four pillars around the boss, joined by beams over the top.
	var corners := [Vector3(-20, 0, -36), Vector3(20, 0, -36), Vector3(20, 0, 6), Vector3(-20, 0, 6)]
	for c: Vector3 in corners:
		post(c.x, c.z, 15.0, 3.0)
		# Ledge on the inside face at 5.5 m, a step block below it.
		var inward := -signf(c.x)
		block(c.x + inward * 1.5, 5.0, c.z - 2.0, c.x + inward * 4.5, 5.5, c.z + 2.0, PLATFORM)
		block(c.x + inward * 3.0, 0.0, c.z + (4.0 if c.z > -10 else -4.0) - 1.5, c.x + inward * 6.0, 2.6, c.z + (4.0 if c.z > -10 else -4.0) + 1.5, BLOCK)
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		beam(Vector3(a.x, 14.0, a.z), Vector3(b.x, 14.0, b.z), 0.8)
	# A cross of beams higher up, over the middle: a long swing straight over the boss.
	beam(Vector3(-20, 15.5, -15), Vector3(20, 15.5, -15), 0.6)
	# Cover: low walls (shots pass over if you jump) and tall blocks (stand on / hide).
	block(-14, 0, 14, -7, 1.2, 15)
	block(7, 0, 14, 14, 1.2, 15)
	block(-31, 0, -18, -30, 1.2, -10)
	block(30, 0, -18, 31, 1.2, -10)
	block(-20, 0, 26, -14, 2.6, 29, PLATFORM)
	block(-30, 0, 18, -25, 2.6, 23, PLATFORM)
	block(25, 0, 18, 30, 2.6, 23, PLATFORM)
	# Two short walls far back: hide from the spiral for a breath.
	block(-12, 0, -40, -6, 3.0, -39)
	block(6, 0, -40, 12, 3.0, -39)
