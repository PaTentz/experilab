extends Greybox
## MOLTO's arena, THE CALDERA: the floor is still the burning grid (it must stay flat
## at y = 0), but rock spires of different heights ring the volcano. Hook from spire to
## spire through a flood and drop down only to hit a vent and slam the crater. Up high
## is safe from the floor, but MOLTO spits at you more there - so keep moving.
## Two terraces in the back corners (ramp up, 4 m) give high ground without the hook.
## The three vents (around the boss, 11 m out) are kept clear.


func _build() -> void:
	ground()
	box_walls(-46, -46, 46, 46, 9.0, BLOCK)
	# Spires: a 4x4 standable cap; heights differ so every hop goes up or down.
	for s: Array in [[-22, -38, 12.0], [22, -38, 10.0], [-27, -10, 8.0], [27, -12, 9.0], [-14, 14, 6.5], [16, 18, 7.5]]:
		post(s[0], s[1], s[2], 4.0)
	# Stepping stones (1.2 m, never burn) between the spires and the walls.
	for s: Array in [[-36, 22], [36, 26], [-33, -22], [33, -24], [-9, 26], [-24, 32], [24, 32]]:
		block(s[0] - 1.5, 0, s[1] - 1.5, s[0] + 1.5, 1.2, s[1] + 1.5, PLATFORM)
	# Back-corner terraces with a ramp each.
	block(-46, 0, -46, -36, 4.0, -36, PLATFORM)
	ramp(Vector3(-41, 0, -26), Vector3(-41, 4.0, -36), 4.0)
	block(36, 0, -46, 46, 4.0, -36, PLATFORM)
	ramp(Vector3(41, 0, -26), Vector3(41, 4.0, -36), 4.0)
	# A beam high over the back: swing from it to the crater.
	beam(Vector3(-30, 16, -38), Vector3(30, 16, -38), 0.8)
