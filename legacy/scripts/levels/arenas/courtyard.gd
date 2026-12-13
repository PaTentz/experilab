extends Greybox
## PIQUE's arena, THE COURTYARD: smaller and walled, a duel ground. Two colonnades of
## pillars (hook them, weave through them, break its line for the daggers) carry a
## walkable roof at 6 m. Two bell towers (14 m) are the escape: hook up when it presses
## you - but camp up high and it LEAPS at you, so the towers buy a breath, not a hiding
## place. A low fountain basin sits in the middle.


func _build() -> void:
	wants_nav = true   # PIQUE walks round the fountain and the pillars
	ground()
	spawn = Vector3(0, 0.1, 27)
	box_walls(-32, -42, 32, 32, 9.0)
	# Colonnades: pillars every 8 m with a roof strip on top.
	for x: float in [-15.0, 15.0]:
		for z: float in [-34.0, -26.0, -18.0, -10.0, -2.0, 6.0, 14.0]:
			block(x - 0.7, 0, z - 0.7, x + 0.7, 6.0, z + 0.7, hook_mat)
		block(x - 1.8, 6.0, -35, x + 1.8, 6.6, 15, PLATFORM)
		# Stairs up at the spawn end: a 2.6 m block, then the roof (double jump + climb).
		block(x - 1.5, 0, 17, x + 1.5, 2.6, 20, BLOCK)
	# Bell towers in opposite corners, a standable top and a ledge half way.
	for t: Vector2 in [Vector2(-25, -35), Vector2(25, 25)]:
		post(t.x, t.y, 14.0, 4.0)
		var inward := -signf(t.y)   # ledge on the side facing the yard
		var z0 := t.y + inward * 2.0
		block(t.x - 2.0, 7.0, minf(z0, z0 + inward * 1.5), t.x + 2.0, 7.5, maxf(z0, z0 + inward * 1.5), PLATFORM)
	# Fountain basin: a low rim (0.8 m) round a dry centre.
	block(-4, 0, -6, 4, 0.8, -5)
	block(-4, 0, 1, 4, 0.8, 2)
	block(-4, 0, -5, -3, 0.8, 1)
	block(3, 0, -5, 4, 0.8, 1)
	post(0, -2, 4.0, 1.2)   # the fountain's spout
