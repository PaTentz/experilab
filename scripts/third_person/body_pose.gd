class_name BodyPose
extends Resource
## One way he stands in third person (resources/third_person/poses/): where his hips and feet are, how his trunk leans and turns, where his sword and
## his left hand are. ThirdPersonFigure picks one for what he does and takes him from one to the next. Change a number here and the move looks different.
## Places are in metres of a man 1.8 m tall: +X his right, +Y up, -Z ahead. Turns are in degrees: x leaning back (below 0: forward), y turned to his left
## (below 0: right), z leaning to his left.

@export_range(0.2, 4.0, 0.05) var quick := 1.0   ## how fast he gets into it. More = he snaps into it, less = he eases into it
@export_group("Hips and trunk")
@export var hips_at := Vector3(0.0, 0.93, 0.0)   ## the middle between his hips, from the spot under him. Lower = deeper in his knees
@export var hips := Vector3.ZERO   ## how his hips lean and turn
@export var chest := Vector3.ZERO   ## how his chest leans and turns (not on top of his hips: as you see it)
@export var head := Vector3.ZERO   ## his head, on top of where he looks
@export_range(0.0, 1.0, 0.05) var head_looks := 1.0   ## 1 = his head keeps looking where you look, 0 = it goes with his chest
@export var tilt := Vector3.ZERO   ## all of him at once, round his hips
@export_group("Feet")
@export var foot_r := Vector3(0.12, 0.0, 0.0)   ## his right foot, from the spot under him
@export var foot_l := Vector3(-0.12, 0.0, 0.0)   ## his left foot
@export_range(-90.0, 60.0, 1.0) var toes_r := 0.0   ## how far the toes of his right foot point up (below 0: down)
@export_range(-90.0, 60.0, 1.0) var toes_l := 0.0   ## the same for his left foot
@export var knee_r := Vector3(0.15, 0.1, -1.0)   ## the way his right knee points
@export var knee_l := Vector3(-0.15, 0.1, -1.0)   ## the way his left knee points
@export_group("Hands (from the middle between his shoulders, turning with his chest)")
@export var sword_at := Vector3(0.28, -0.48, 0.1)   ## his sword hand
@export var sword_points := Vector3(0.25, -0.3, 0.9)   ## the way the blade points
@export var sword_edge := Vector3(0.0, -1.0, -0.3)   ## the way its edge faces
@export var left_at := Vector3(-0.23, -0.5, -0.05)   ## his left hand, with the hook's launcher in it
@export var left_points := Vector3(0.0, -0.7, -0.7)   ## the way the launcher points

## The same as a row of vectors (turns in radians), which is what gets mixed.
enum { HIPS_AT, HIPS, CHEST, HEAD, TILT, FOOT_R, FOOT_L, TOES, KNEE_R, KNEE_L, SWORD_AT, SWORD_POINTS, SWORD_EDGE, LEFT_AT, LEFT_POINTS, PARTS }


## (TOES: right, left, and how much his head looks where you look.)
func parts() -> PackedVector3Array:
	var turn := PI / 180.0
	return PackedVector3Array([hips_at, hips * turn, chest * turn, head * turn, tilt * turn, foot_r, foot_l,
		Vector3(toes_r * turn, toes_l * turn, head_looks), knee_r.normalized(), knee_l.normalized(),
		sword_at, sword_points.normalized(), sword_edge.normalized(), left_at, left_points.normalized()])


static func mix(a: PackedVector3Array, b: PackedVector3Array, k: float) -> PackedVector3Array:
	var out := a.duplicate()   # (never the pose itself: what comes out gets changed)
	for i in PARTS:
		out[i] = a[i].lerp(b[i], clampf(k, 0.0, 1.0))
	return out


## The same the other way round, left for right: what the right side did the left one does. (How fast each part moves, too.)
static func other_way(p: PackedVector3Array) -> PackedVector3Array:
	var out := p.duplicate()
	if p.size() != PARTS:
		return out
	var side := Vector3(-1.0, 1.0, 1.0)
	var turn := Vector3(1.0, -1.0, -1.0)
	for i: int in [HIPS_AT, SWORD_POINTS, SWORD_EDGE, LEFT_POINTS]:
		out[i] = p[i] * side
	for i: int in [HIPS, CHEST, HEAD, TILT]:
		out[i] = p[i] * turn
	for two: Array in [[FOOT_R, FOOT_L], [KNEE_R, KNEE_L], [SWORD_AT, LEFT_AT]]:
		out[two[0]] = p[two[1]] * side
		out[two[1]] = p[two[0]] * side
	out[TOES] = Vector3(p[TOES].y, p[TOES].x, p[TOES].z)
	return out


## Only some parts of `b`.
static func mix_some(a: PackedVector3Array, b: PackedVector3Array, k: float, which: Array) -> PackedVector3Array:
	var out := a.duplicate()
	for i: int in which:
		out[i] = a[i].lerp(b[i], clampf(k, 0.0, 1.0))
	return out
