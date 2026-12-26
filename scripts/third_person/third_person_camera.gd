class_name ThirdPersonCamera
extends Camera3D
## The camera behind him (ThirdPerson). It looks exactly where you look, at once: the mouse is never slowed, and it never turns by itself. Only where
## it stands is eased. It keeps him on the screen in every move, comes in when a wall is in the way, and lets a thin pillar go by. Enemies are no walls: it
## goes through them, and one that's between it and him goes see-through (ThirdPersonSeeThrough).

@export_group("Where it stands")
@export_range(1.0, 12.0, 0.1) var distance := 3.4   ## how far behind her the camera is, in metres. More = you see more round her and she is smaller, less = closer to the action
@export_range(-2.0, 2.0, 0.05) var side := 0.65   ## how far to her right the camera stands, in metres: it keeps her off the crosshair. 0 = right behind her, below 0 = over her left shoulder
@export_range(-1.0, 3.0, 0.05) var height := 0.35   ## how far above her eyes the camera is, in metres. More = you look down over her, less = you are level with her head
@export_range(0.0, 1.0, 0.05) var slide_drop := 0.6   ## how much of the way down the camera goes with her when she slides. 1 = all of it, 0 = it stays up
@export_group("Going fast")
@export_range(0.0, 8.0, 0.1) var fast_distance := 0.8   ## how much further back the camera goes when she is very fast, in metres. 0 = always the same distance
@export_range(15.0, 100.0, 1.0) var fast_at := 45.0   ## the speed (m/s) where it is all the way back. Less = you get there sooner
@export_range(50.0, 110.0, 1.0) var view_angle := 75.0   ## the field of view from behind her, in degrees (first person has its own: Camera). More = you see more to the sides and she is smaller
@export_range(0.0, 1.0, 0.05) var speed_view := 0.2   ## how much of the widening of your first-person view (going fast) you also get here. 1 = all of it (she gets very small), 0 = the view never widens
@export_range(60.0, 130.0, 1.0) var widest := 92.0   ## the widest the view from behind gets, in degrees
@export_group("Following her")
@export_range(0.0, 0.5, 0.01, "suffix:s") var follow_time := 0.07   ## how long the camera takes to come after her. More = she pulls away from it when she takes off, less = it's stuck to her
@export_range(0.0, 0.5, 0.01, "suffix:s") var follow_time_up := 0.12   ## the same for jumps and falls. More = a jump lifts her up the screen, less = the camera goes up with her
@export_range(0.1, 5.0, 0.1) var most_ahead := 1.5   ## the furthest she can ever get from where the camera expects her, in metres, however fast she goes
@export_group("Walls")
@export_range(0.1, 0.6, 0.01) var room := 0.25   ## how far the camera stays off walls, floors and ceilings, in metres
@export_range(0.0, 2.0, 0.05, "suffix:s") var back_out_time := 0.3   ## after a wall pushed it in: how long it takes to go back out. (In is always at once.) Less = it jumps back, more = it stays close for a while
@export_range(0.0, 1.0, 0.05, "suffix:s") var side_time := 0.15   ## something is right behind the camera's shoulder: it moves in behind her, or over her other shoulder, if there's more room. How long that takes. Less = it hops across
@export_range(0.0, 1.0, 0.05, "suffix:s") var pillar_time := 0.35   ## a thin thing between her and the camera (a pillar) may hide her this long before the camera comes in. 0 = it always comes in at once
@export_range(0.0, 3.0, 0.05) var fade_from := 1.3   ## nearer than this (metres) she starts to go see-through, so she never fills your screen
@export_group("Enemies in the way")
@export_range(0.0, 1.0, 0.05) var enemy_see_through := 0.8   ## an enemy between the camera and her goes this see-through (all of its layers together), so it never hides you. 1 = you don't see it at all, 0 = it stays solid and covers your screen
@export_range(0.05, 1.0, 0.05, "suffix:s") var enemy_fade_time := 0.15   ## how long it takes to go see-through and to come back. Less = at once, more = softer
@export_group("Shake and lean")
@export_range(0.0, 1.0, 0.05) var shake := 0.5   ## how much of your first-person view's shaking and knocks you also get here
@export_range(0.0, 1.0, 0.05) var kicks := 0.5   ## how much of your first-person view's short kicks (it punches in on a parry, a kill, a punch) you also get here. More = they hit harder, 0 = none
@export_range(0.0, 1.0, 0.05) var lean := 0.2   ## how much of your first-person view's leaning (strafe, slide, wall-run) you also get here. More = livelier, but a leaning camera is what makes people sick
@export_range(0.0, 1.0, 0.05) var landing := 0.3   ## how much of the dip of a landing you also get here

const THIN := 1.5          ## metres: a thing thicker than this is a wall, not a pillar
const BESIDE := 1.3        ## metres to either side: free there = it's narrow too
const LOWER := 0.8         ## metres: how much lower it can go to look under something
const LOOKS_AHEAD := 0.2   ## seconds: it sees a wall coming this long before he brings it there
const OFF_WALL := 2.0      ## running along a wall he leans off it. Toward the camera's side, his head would be under the crosshair: it stands this much further out
const FAR := 600.0         ## how far the crosshair looks for something, metres
const NEAR_AIM := 2.5      ## metres: something nearer under the crosshair counts as this far, or up against a wall his eyes would turn sideways
const WORTH_SAYING := 0.03 ## of the screen's height: what's in the way is this far from the crosshair, or the crosshair is on it anyway
const HELD_IN := 0.35      ## a wall holds it right up against him: it stands this much of the way out to his side and over him, and lags this much, or he'd be off the screen
const GONE := 0.55         ## metres: this near he is not drawn at all
const BIG := 6.0           ## metres: no enemy is wider than this
const JUMPED := 6.0        ## metres in one frame (and more than his speed): he was put somewhere else

var player: Player
var aims_at := Vector3.ZERO              ## the place under the crosshair
var stopped_at: Variant = null           ## what is in the way between him and that place (Vector3), or null: the crosshair can be reached
var too_near := 0.0                      ## 0..1: how see-through he is, the camera being this near
var in_the_way := false                  ## a wall holds the camera in now
var letting_go_by := false               ## a pillar hides him, and it waits for it to go by
var fell := 0.0                          ## metres he has dropped from where your player is held (ThirdPersonBody.fell)
var see_through := ThirdPersonSeeThrough.new()   ## the enemies between it and him

var lab_section := "Third person"        ## its section in the Lab (F1), shared with ThirdPersonBody
var lab_tab := "Camera & controls"       ## the Lab tab that section sits in

var _behind := Vector3.ZERO   ## how far the camera's idea of where he is lies behind him
var _was := Vector3.ZERO
var _high := 1.7
var _speed := 0.0
var _out := -1.0              ## how far back it is now (below 0: not placed yet)
var _hidden_for := 0.0
var _wall := 0.0              ## he runs along a wall: 1 = it's on his left, -1 = on his right (eased)
var _over := Vector2.ZERO      ## how far to his right and above his eyes it stands now
var at_once := false           ## (ThirdPerson) no time passes and it must stand right: nothing eases
var _back := 1.0               ## how much of the way back there is room for (eased): less, and it also stands less to the side
var _room := 1.0               ## ...seen from where it would stand with nothing holding it in. (From where it does stand it would find room, go out, and lose it again)
var _ball := SphereShape3D.new()
var _no_walls: Array[RID] = []   ## bodies it goes through: him, and every enemy near


func _init() -> void:
	LabKnobs.join(self)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	cull_mask = cull_mask & ~(ThirdPerson.UNSEEN | Layers.SEEN_THROUGH | Layers.BOSS_LIGHT)   # (an enemy you see through is in a picture of its own, a boss with the light on him too)


## The next frame it stands where it belongs at once (a respawn, switched to).
func fresh() -> void:
	_out = -1.0


func follow(delta: float) -> void:
	var eyes := player.camera
	near = eyes.near
	far = eyes.far
	var feet := player.get_global_transform_interpolated().origin + Vector3.DOWN * fell
	var go := feet - _was
	_was = feet
	var start := _out < 0.0 or go.length() > maxf(JUMPED, player.velocity.length() * delta * 3.0)
	var high := lerpf(player.eye_stand, player.head.position.y, slide_drop)
	if start:
		_behind = Vector3.ZERO
		_high = high
		_speed = player.velocity.length()
		_hidden_for = 0.0
		_wall = 0.0
	var wall := signf(player.wallrun.wall_normal.dot(Basis(Vector3.UP, player.rotation.y).x)) if player.wallrun.active() else 0.0
	_wall = lerpf(_wall, wall, 1.0 - exp(-9.0 * delta))
	_high = lerpf(_high, high, 1.0 - exp(-14.0 * delta))
	_come_after(go, delta)
	_speed = lerpf(_speed, player.velocity.length(), 1.0 - exp(-5.0 * delta))
	_look(eyes)
	_go_through_enemies(feet)
	_stand(feet, start, delta)
	see_through.look(self, feet + Vector3.UP * _high, delta)


## Enemies move: as walls they'd push it into his back, let go and push again.
func _go_through_enemies(feet: Vector3) -> void:
	_no_walls.clear()
	_no_walls.append(player.get_rid())
	for f in Fighters.near(feet, distance + fast_distance + most_ahead + BIG):
		_no_walls.append(f.get_rid())


## He goes, the camera comes after him: the faster, the further he gets, but never further than most_ahead.
func _come_after(go: Vector3, delta: float) -> void:
	_behind -= go
	var flat := Vector3(_behind.x, 0.0, _behind.z) * _left(follow_time, delta)
	_behind = Vector3(flat.x, _behind.y * _left(follow_time_up, delta), flat.z).limit_length(most_ahead * 5.0)


static func _left(time: float, delta: float) -> float:
	return exp(-delta / time) if time > 0.001 else 0.0


## The way you look, with a part of what shakes and leans your own view, and how wide.
func _look(eyes: CameraRig) -> void:
	var pitch := player.head.rotation.x
	var look := Basis.from_euler(Vector3(pitch, player.rotation.y, 0.0))
	var knocked := (look.inverse() * eyes.global_basis).get_euler()   # (how far off it is from where you look: looking straight down, the angles of the view itself jump)
	global_basis = look * Basis.from_euler(Vector3(clampf(pitch + knocked.x * shake, -1.555, 1.555) - pitch, knocked.y * shake, knocked.z * lean))
	h_offset = eyes.h_offset * shake
	v_offset = eyes.v_offset * shake
	var aimed := player.aim_fov_mult()
	var wider := eyes.fov / maxf(aimed, 0.01) - eyes.base_fov - eyes.kicked
	fov = clampf(view_angle + wider * speed_view + eyes.kicked * kicks, 1.0, maxf(widest, view_angle)) * aimed
	eyes.fov = fov   # (the crosshair's spread and the speed lines are drawn for the view you have; your own camera works its own out anew each frame)


## Where: from him, to over his shoulder, then back. Each step stops short of what's solid.
func _stand(feet: Vector3, start: bool, delta: float) -> void:
	var space := get_world_3d().direct_space_state
	_ball.radius = room
	var him := feet + Vector3.UP * (_high - 0.15)
	var up := height + 0.15 - player.camera.land_dip * landing
	var right := Basis(Vector3.UP, player.rotation.y).x
	var back := global_basis.z
	var want := distance + fast_distance * smoothstep(player.run_speed, maxf(fast_at, player.run_speed + 1.0), _speed)
	var to := _roomiest(space, him, right, up, back * want)
	var room_back := 1.0 if letting_go_by else _room
	_over = to if start or at_once else _over.lerp(to, 1.0 - _left(side_time * 0.4, delta))
	_back = room_back if start or at_once else lerpf(_back, minf(room_back, clampf(_out / maxf(want, 0.01), 0.0, 1.0)), 1.0 - _left(side_time * 0.3, delta))
	var part := lerpf(HELD_IN, 1.0, _back)
	var behind := _behind * (most_ahead / (most_ahead + _behind.length())) * part   # (eased toward the most, never stopped dead at it)
	var at := _go(space, him, behind)
	at = _go(space, at, (right * _over.x + Vector3.UP * _over.y) * part)
	var free := want * _free(space, at, back * want)
	in_the_way = free < want - 0.01
	letting_go_by = in_the_way and not start and _hidden_for < pillar_time and _is_thin(space, at, back, free, want)
	_hidden_for = _hidden_for + delta if in_the_way else 0.0
	if letting_go_by:
		free = want
	if start or at_once or free < _out:
		_out = free
	else:
		_out = lerpf(_out, free, 1.0 - _left(back_out_time * 0.4, delta))   # (most of the way there in back_out_time)
	global_position = at + back * _out
	var off := global_position - (feet + Vector3.UP * _high)
	too_near = 1.0 - smoothstep(GONE, maxf(fade_from, GONE + 0.01), Vector2(off.x, off.z).length() if absf(off.y) < 0.5 else off.length())


## Where round his head it had better stand (to his right, up): over his shoulder, unless something is behind it there, or will be in a moment the way he
## goes, and there is clearly more room lower down (he slid out from under something), right behind him or over the other shoulder.
func _roomiest(space: PhysicsDirectSpaceState3D, him: Vector3, right: Vector3, up: float, back: Vector3) -> Vector2:
	var go := player.velocity * LOOKS_AHEAD
	if not player.is_on_floor():
		go.y = maxf(go.y, 0.0)   # (falling past an edge or onto one, the spot below is in it for a moment: that swung the view aside)
	var soon := _go(space, him, go)
	var shoulder := side * lerpf(1.0, OFF_WALL, clampf(_wall * signf(side), 0.0, 1.0))
	var best := Vector2(shoulder, up)
	var most := -1.0
	for s: Vector2 in [best, Vector2(shoulder, up - LOWER), Vector2(side * 0.1, up), Vector2(-side, up)]:
		var over := right * s.x + Vector3.UP * s.y
		var clear := minf(_free(space, _go(space, him, over), back), _free(space, _go(space, soon, over), back))
		if clear > most + 0.25:
			most = clear
			best = s
		if clear > 0.95:
			break
	_room = maxf(most, 0.0)
	return best


## How far (0..1) the camera gets from `from` along `way` before it touches something.
func _free(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3) -> float:
	if way.length() < 0.001:
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform.origin = from
	q.motion = way
	q.collision_mask = Layers.SOLID
	q.exclude = _no_walls
	return space.cast_motion(q)[0]


func _go(space: PhysicsDirectSpaceState3D, from: Vector3, way: Vector3) -> Vector3:
	return from + way * maxf(_free(space, from, way) - 0.02 / maxf(way.length(), 0.02), 0.0)   # (a hair off what it touched: resting on it, the next step wouldn't see it)


## What's between is only a pillar: the far spot is free, the thing is thin, and there's nothing on at least one side of it.
func _is_thin(space: PhysicsDirectSpaceState3D, at: Vector3, back: Vector3, free: float, want: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform.origin = at + back * want
	q.collision_mask = Layers.SOLID
	q.exclude = _no_walls
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var from_there := want * _free(space, at + back * want, -back * want)
	if want - free - from_there > THIN:
		return false
	var beside := global_basis.x * BESIDE
	for s: float in [1.0, -1.0]:
		if _ray(space, at + beside * s, at + beside * s + back * want, Layers.SOLID, _no_walls).is_empty():
			return true
	return false


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, but: Array[RID] = [player.get_rid()]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = but
	return space.intersect_ray(q)


## Your own camera, at his eyes, looks at what is under the crosshair of this one: cuts, shots, the hook and parries all go out from there.
## (What's between this camera and him doesn't count: it looks from level with him on.)
func turn_his_eyes() -> void:
	PartBox.asked()
	var space := get_world_3d().direct_space_state
	var eyes := player.camera
	var from := eyes.global_position
	var ahead := -global_basis.z
	var level_with := maxf((from - global_position).dot(ahead), 0.0) + 0.2
	var hit := _ray(space, global_position + ahead * level_with, global_position + ahead * (level_with + FAR), Layers.SHOT_HITS)
	aims_at = hit["position"] if not hit.is_empty() else global_position + ahead * (level_with + FAR)
	var look_at_it := aims_at
	var flying := Shot.shootable_on(get_tree(), global_position + ahead * level_with, aims_at) if player.held_handler() == player.gun else null
	if flying != null:   # (your own grenade in the air: you can shoot it)
		aims_at = flying.global_position
		look_at_it = aims_at
	elif (aims_at - from).dot(ahead) < NEAR_AIM:
		look_at_it = global_position + ahead * (level_with - 0.2 + NEAR_AIM)
	eyes.global_transform = Transform3D(Basis.looking_at(look_at_it - from, global_basis.y), from)
	stopped_at = null
	var first := _ray(space, from, look_at_it, Layers.SHOT_HITS)
	if not first.is_empty() and (first["position"] as Vector3).distance_to(look_at_it) > 0.7:
		var off := unproject_position(first["position"]) - get_viewport().get_visible_rect().size * 0.5
		if off.length() > get_viewport().get_visible_rect().size.y * WORTH_SAYING:
			stopped_at = first["position"]


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func lab_needs() -> Dictionary:
	if is_inside_tree() and get_tree().get_first_node_in_group(ThirdPerson.FROM_BEHIND) != null:   # (a place that starts from behind him, whatever the switch says)
		return {}
	return LabKnobs.all_behind(self, {"third_person": [true]})
