extends Greybox
## DROMO's arena, THE VELODROME: a round track built for speed. An open field in the
## middle, a flat track round it (DROMO laps it), then a banked slope (35 degrees: you can
## run along it, and coming down it builds speed) up to a tall rim you can wallrun. Hook
## cubes hang over the field and over the track: swing from them to build speed, or hook
## DROMO itself while it runs and let it drag you.
## Sizes: field to r 22, track r 22-33, bank r 33-40 (up to 4.9 m), rim r 40, 12 m tall.

const BANK_IN := 33.0      ## the bank starts this far from the middle
const BANK_OUT := 40.0     ## ...and meets the rim here
const BANK_DEG := 35.0     ## its slope (the player walks up to 50)
const RIM_H := 12.0        ## the rim wall's height
const SEGMENTS := 40       ## pieces in the bank and the rim
const LAP_R := 28.0        ## where DROMO laps (the middle of the track)
const CUBE := 3.6          ## hook cube size (big: easy to see and to hit from across the track)


func _build() -> void:
	ground()
	spawn = Vector3(0, 0.1, 18)
	_bank()
	wall_ring(Vector3.ZERO, BANK_OUT, RIM_H, SEGMENTS)
	# Track lines on the floor: the inner edge of the track and the lap line, flat strips.
	for r: float in [22.0, LAP_R]:
		_ring_strip(r, 0.35, PLATFORM if r == LAP_R else BLOCK)
	# Hook cubes: a ring over the field (to swing across it) and one over the track.
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		_hook_cube(Vector3(sin(a) * 14.0, 15.0, cos(a) * 14.0))
	for i in 8:
		var a := TAU * i / 8.0
		_hook_cube(Vector3(sin(a) * LAP_R, 18.0, cos(a) * LAP_R))


## The banked slope: SEGMENTS tilted slabs round the track, each overlapping the next.
func _bank() -> void:
	var th := deg_to_rad(BANK_DEG)
	var run := BANK_OUT - BANK_IN          # flat distance the slope covers
	var slope_len := run / cos(th)
	var seg := TAU * BANK_OUT / SEGMENTS + 0.6
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var out := Vector3(sin(a), 0, cos(a))
		var up_slope := (out * cos(th) + Vector3.UP * sin(th)).normalized()
		var n := (Vector3.UP * cos(th) - out * sin(th)).normalized()   # the surface's normal (up and inward)
		var x := n.cross(up_slope).normalized()
		var mid := out * (BANK_IN + run * 0.5) + Vector3.UP * (run * tan(th) * 0.5)
		_box(Transform3D(Basis(x, n, up_slope), mid - n * 0.3), Vector3(seg, 0.6, slope_len), RAMP)
	# A walkable lip on top of the bank, against the rim.
	_ring_strip(BANK_OUT - 0.6, 1.2, PLATFORM, run * tan(th))


## A flat strip round the middle (painted on the floor, or a lip up high).
func _ring_strip(r: float, width: float, mat: Material, y := 0.0) -> void:
	var seg := TAU * r / SEGMENTS + 0.3
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var xf := Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * r + Vector3.UP * (y + 0.01))
		_box(xf, Vector3(seg, 0.04 if y == 0.0 else 0.3, width), mat)


func _hook_cube(at: Vector3) -> void:
	var h := CUBE * 0.5
	block(at.x - h, at.y - h, at.z - h, at.x + h, at.y + h, at.z + h, hook_mat)
	hook_points.append(at)
