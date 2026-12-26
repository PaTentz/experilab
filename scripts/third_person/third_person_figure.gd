class_name ThirdPersonFigure
extends WholeBody
## The hunter as he's seen from outside: you in third person (ThirdPersonBody), a friend online (RemotePlayer). His body is WholeBody's, moved by poses of
## his own, made to be seen from close by. He is only told what he does (Doing), never who plays him.
## Each frame it picks how he should stand for what he does (_wanted: BodyPose files), and every part of him goes there on a spring of its own: his hips
## first, then his chest, then his arms and the sword, so nothing stops all at once. On top of that: a stride whose feet stay where they stand on the
## floor (ThirdPersonStride), turns in the air, his trunk going along with each cut, and a coat with weight.

const POSES := "res://resources/third_person/poses/%s.tres"
const NAMES: Array[StringName] = [&"ready", &"rest", &"run", &"skid", &"jump", &"float", &"fall", &"reach", &"land", &"dash", &"slide", &"slam", &"dive", &"slam_land",
	&"hook_throw", &"hook_fly", &"tuck", &"wall_run", &"climb", &"vault", &"cut_to_left", &"cut_to_right", &"cut_up", &"cut_down", &"punch", &"air_to_left", &"air_to_right", &"guard", &"parry",
	&"guard_broken", &"guard_spent", &"low", &"down", &"dead"]

## How each part follows: x = how quickly (1/s), y = how much it swings past (1 = not at all, less = more).
const FOLLOWS := {
	BodyPose.HIPS_AT: Vector2(24.0, 0.78), BodyPose.HIPS: Vector2(24.0, 0.8), BodyPose.CHEST: Vector2(19.0, 0.66), BodyPose.HEAD: Vector2(18.0, 0.9),
	BodyPose.TILT: Vector2(20.0, 0.75), BodyPose.FOOT_R: Vector2(28.0, 0.95), BodyPose.FOOT_L: Vector2(26.0, 0.95), BodyPose.TOES: Vector2(28.0, 1.0),
	BodyPose.KNEE_R: Vector2(24.0, 1.0), BodyPose.KNEE_L: Vector2(24.0, 1.0), BodyPose.SWORD_AT: Vector2(17.0, 0.62), BodyPose.SWORD_POINTS: Vector2(14.0, 0.52),
	BodyPose.SWORD_EDGE: Vector2(16.0, 1.0), BodyPose.LEFT_AT: Vector2(15.0, 0.6), BodyPose.LEFT_POINTS: Vector2(14.0, 0.65),
}
const OVER_THE_EDGE := 0.2  ## seconds after a climb till his legs are under him again
const CALM_AFTER := 4.0     ## seconds without doing anything before he takes the sword on his shoulder
const COAT := Vector2(9.5, 0.42)   ## how quickly his coat follows, and how much it swings past (as FOLLOWS)
const SWIRLS := 0.14        ## how far his coat flies out as his hips turn
const HEAD_TURNS := 1.25    ## how far his head turns from his chest (radians)

## What he does now: what WholeBody knows, and what only you see of yourself.
class Doing:
	extends WholeBody.State
	var look := 0.0               ## the way you look, from the way he faces (radians, + = to his left)
	var dead := false
	var slamming := false
	var dives := false            ## ...with the sword first (its plunge)
	var pulled := false           ## the hook has hold and takes him along
	var lands_in := 9.0           ## (falling) seconds till he is down
	var turning := 0.0            ## how fast he turns (radians a second, + = to his left)
	var busy := 0.0               ## seconds since he last did anything
	var climb := 0.0              ## (mantle: climbing a ledge) 0..1: how far along he is
	var edge := Transform3D.IDENTITY   ## ...and its edge ahead of him, in the world: X along it (to his right), Z out of the wall toward him
	var guard_at: BladePose       ## where your own blade is in the guard (camera space; null: as every guard starts)
	var blade: BladePose          ## ...and where it is while something knocks it about: a hit on the guard, a cut that's caught (null: nothing does)
	var broken := 0.0             ## 0..1: his guard is broken, his arm thrown out
	var aims_at: Variant = null   ## (a gun) what it points at, in the world (Vector3)
	var charges := 0.0            ## (a gun) 0..1: he charges a shot
	var changing := 0.0           ## he changes weapons: 0..1..0, how far down the one in his hand is
	var changing_too := 0.0       ## ...and the one in his other hand (two weapons)
	var keys: Variant = null      ## the way your movement keys push him (flat, in the world: Vector3; zero: none held down). null: nobody told (a friend online)
	var gains := 0.0              ## m/s more each second: how fast his speed over the floor grows
	var strolls := 0.0            ## m/s: the speed he walks at when he isn't sprinting (Sprint Mode; 0: he runs)
	var swims := false
	var faces := Vector3.ZERO     ## the way he turns though he goes another way (flat, in the world; zero: he turns the way he goes)

	## He does this now: "swing", "punch", "kick" (a shot).
	func begins(what: String, cut: SwordSwing = null) -> void:
		act = what
		act_t = 0.0
		act_length = {"swing": 0.26, "punch": 0.34, "kick": 0.14}.get(what, 0.25)
		swing = cut
		if cut != null:   # (as long as the cut, and the way back to rest)
			act_length = cut.length + 0.16

	## Down and lying: he pulls himself along, a pull a little under every second, as far as he gets (`speed` m/s).
	func pulls_along(speed: float, delta: float) -> void:
		var pulls := clampf(speed, 0.0, 1.0) if lying else 0.0
		crawls = pulls > 0.1
		crawl = fmod(crawl + delta * TAU * 0.9 * pulls, TAU)

	## Killed in the middle of something: he is out of it.
	func lets_go() -> void:
		sliding = false
		low = false
		pulled = false
		slamming = false
		dives = false
		mantle = false
		drinking = false
		guard = false
		guard_at = null
		aim = 0.0
		wall = 0.0
		dash = 0.0
		changing = 0.0
		changing_too = 0.0
		broken = 0.0
		blade = null
		rope = null

@export_group("How he moves")
@export_range(0.3, 3.0, 0.05) var snappiness := 1.0   ## how fast every part of him gets into a new pose. More = sharper, robotic if far too much; less = heavier, he floats from one into the next
@export_range(0.0, 2.0, 0.05) var looseness := 1.0   ## how much his arms, sword and chest swing past where they go and settle. 0 = he stops dead, more = he's looser
@export_range(0.0, 3.0, 0.05) var bounce := 1.0   ## how much he goes up and down with his steps when he runs. 0 = he glides, more = every step throws him up
@export_dir var own_poses := ""   ## a folder with poses of this body's own: one named as the hunter's takes its place, the rest are his (empty: all his)
@export var longest_step := 1.12   ## metres his foot stays on the floor under him in a run: with it the stride fits his speed and his feet don't slide

@export_group("What he leaves behind")
@export var arc_shader: Shader   ## what the arc of his cuts is drawn with (empty: the glowing one)
@export var ghost_look: ShaderMaterial   ## what the shapes of him are drawn with that a dash leaves behind (empty: dark ones with an outline in his colour)
@export var ghost_soft_looks: Array[ShaderMaterial] = []   ## the same for each of his soft things (his hair, loose cloth), in the order they come in his scene

var stride := ThirdPersonStride.new()
var follows := FOLLOWS        ## how each part of this body follows
var flips := 0                ## (tests) how many turns in the air he made

static var _read := {}        ## folder -> [name -> a pose's parts, name -> how fast he gets into it] (read once: he is made anew in every place, and that takes 15 ms)
var _pose := {}               ## name -> its parts: the hunter's, or this body's own
var _paces := {}              ## name -> how fast he gets into it
var _want := PackedVector3Array()
var _want_quick := 1.0
var _now := PackedVector3Array()      ## where every part of him is
var _going := PackedVector3Array()    ## ...and how fast it moves
var _step_fast := 0.0         ## 0..1: how much of a run his steps are
var _step_hips := Vector3.ZERO        ## what his steps add to where his hips are (kept apart: put into _now, a spring, it grows with every frame, more the more frames a second)
var _doing: Doing
var _steps := 0.0             ## 0..1: his feet are the stride's
var _landed := 9.0            ## seconds since he landed...
var _landed_hard := 0.0       ## ...and how hard (0..1)
var _slammed := 9.0
var _slams := 0.0             ## seconds he has been going down in a slam
var _slid := 9.0              ## seconds since a slide ended
var _slides := 0.0            ## seconds he has been in this one
var _pulls := 0.0             ## seconds the hook has been taking him along
var _dashed := 9.0            ## seconds since a dash ended
var _set_off := 9.0           ## seconds since he set off
var _drives := 0.0            ## 0..1: he is still low, driving out of what he did
var _across := 0.0            ## 1 = he runs to his left, -1 = to his right, as he faces
var _legs_go := 0.0           ## the same for his legs, eased
var _up := 0.0                ## how fast he went up in the last frame...
var _rose := 0.0              ## ...and when he left the floor
var _thrown := 9.0            ## seconds since something threw him
var _reeled := 9.0            ## seconds since a hit went through him...
var _reel := 0.0              ## ...and how hard (0..1)
var _parried := 9.0           ## seconds since a perfect guard
var _breaks := 0.0            ## seconds his guard has been broken
var _dies := 0.0              ## seconds he has been dead
var _climbed := 9.0           ## seconds since he came over a ledge
var _let_go := false          ## his hand has left that ledge
var _braked := 9.0            ## seconds since he stopped, or turned right round, out of a run
var _brake := 0.0
var _was_flat := Vector3.ZERO
var _flip_axis := Vector3.RIGHT
var _flip_far := 0.0          ## radians the turn in the air goes round (0: none)
var _flip_t := 0.0
var _flip_len := 0.5
var _flip_rest := Quaternion.IDENTITY   ## what's left of a turn he broke off: it runs out quickly
var _wind := Vector3.ZERO     ## the pull on his coat, in the world, and how fast it changes
var _wind_going := Vector3.ZERO
var _hips_were := 0.0         ## which way his hips and his shoulders were turned
var _turned := Basis.IDENTITY   ## all of him: how he's turned round his hips now
var _blade_at := Transform3D.IDENTITY
var _spin := GuardSpin.new()
var _guard_was := false


func _init() -> void:
	_take_poses(POSES)


func _ready() -> void:
	super()
	if own_poses != "":
		_take_poses(own_poses.path_join("%s.tres"))


## The poses in that folder; the ones it doesn't have stay the hunter's.
func _take_poses(folder: String) -> void:
	if not _read.has(folder):
		var parts := _pose.duplicate()
		var paces := _paces.duplicate()
		for n in NAMES:
			if folder != POSES and not ResourceLoader.exists(folder % n):
				continue
			var p := BackgroundReader.here(folder % n) as BodyPose
			parts[n] = p.parts()
			paces[n] = p.quick
		_read[folder] = [parts, paces]
	_pose = _read[folder][0]
	_paces = _read[folder][1]


## The long soft things on this body that move by themselves (hair, loose cloth). The hunter has none.
func soft() -> Array[FlowingStrands]:
	return []


## He was put somewhere: into his pose at once, no springs.
func fresh() -> void:
	_fresh = true
	_landed = 9.0
	_slammed = 9.0
	_climbed = 9.0
	_braked = 9.0
	_flip_far = 0.0
	_flip_rest = Quaternion.IDENTITY
	_cuts = false
	_broke_off = 9.0
	_dashed = 9.0
	_set_off = 9.0
	_thrown = 9.0
	_reeled = 9.0
	_parried = 9.0
	_was_flat = Vector3.ZERO


# ---------------------------------------------------------------- what happens to him (whoever moves him tells)

## How hard a hit of that much damage throws him.
static func how_hard(damage: float) -> float:
	return clampf(damage / USUAL_HIT, 0.5, 1.7)

const USUAL_HIT := 25.0   ## damage: an ordinary hit on you (as FightFeel has it)


## A hit finds him, from over there (flat, as he stands; zero: from nowhere, the floor or lava), how hard (1 = an ordinary one): it throws him the way it went.
func struck(from: Vector3, hard: float) -> void:
	if from == Vector3.ZERO:
		from = Vector3(0.0, 0.0, 0.7)
	thrown(Vector3(-from.z * 38.0, -from.x * 34.0, from.x * 30.0) * hard, (-from * 0.14 + Vector3.DOWN * 0.12) * hard)
	reels(hard)


## His blade was knocked into something else than a cut: a hit on the guard, a perfect one, a broken one, a cut that an enemy caught or a wall threw back.
## It throws all of him, `much` as far. `holds`: his guard is up and stays up.
func jolted(by: BladeAction, holds: bool, much: float) -> void:
	if by.parries:   # (he goes into it)
		thrown(Vector3(-14.0, 14.0, 3.0) * much, Vector3(0.0, -0.03, -0.06) * much)
		if much > 0.0:
			parried()
		return
	var kick := by.kick   # (how your own view jolts with it)
	if holds:   # (it goes down into his legs)
		thrown(Vector3(kick.x * 24.0, -kick.y * 20.0, kick.y * 16.0).limit_length(45.0) * much, Vector3(-kick.y * 0.05, -0.10 * kick.x, 0.13 * kick.x) * much)
		return
	thrown(Vector3(kick.x * 15.0, -kick.y * 16.0, kick.y * 13.0).limit_length(50.0) * much, Vector3(-kick.y * 0.04, -0.02 * kick.x, 0.07 * kick.x) * much)


## The gun he holds went off, as heavy as that (0..1, GunFeel.weight). It moves his hands (WholeBody); a body that answers with all of it does so here.
func shot(_hard: float) -> void:
	pass


## In the air: he turns over (flip), if nothing keeps him from it: a cut, a gun that stays on what he aims at.
func turns_over(axis: Vector3, times: float, seconds: float) -> void:
	if _doing != null and _doing.act_t > _doing.act_length and not (_model != null and _carry.aims):
		flip(axis, times, seconds)


## Seconds till someone at `at`, going `down` m/s, is on the floor (9: not soon).
static func lands_in(world: World3D, at: Vector3, down: float, but_for: Array[RID]) -> float:
	if down < 1.0:
		return 9.0
	at.y += 0.1
	var hit := world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * FLOOR_SEEN, Layers.SOLID, but_for))
	return at.distance_to(hit.position) / down if not hit.is_empty() else 9.0

const FLOOR_SEEN := 6.0   ## metres under him he sees the floor coming


## Metres down to the floor under someone at `at` (`far`: none that near).
static func floor_under(world: World3D, at: Vector3, far: float, but_for: Array[RID]) -> float:
	at.y += 0.1
	var hit := world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * far, Layers.SOLID, but_for))
	return maxf(at.distance_to(hit.position) - 0.1, 0.0) if not hit.is_empty() else far

const DROPS := 60.0       ## killed in the air: metres he falls at most, with no floor under him
const DROP := 28.0        ## ...and how fast (m/s more each second)


func landed(fall_speed: float) -> void:
	_landed = 0.0
	_landed_hard = clampf(inverse_lerp(3.0, 24.0, fall_speed), 0.0, 1.0)
	end_flip()


func slam_landed() -> void:
	_slammed = 0.0
	_landed = 9.0
	end_flip()


## Something throws him: his chest that far (degrees, as BodyPose has them), his hips and head with it, and all of him `at` metres off. Part of it at once (a
## hit freezes the game: he's thrown in that picture already), the rest on his springs, which bring him back.
func thrown(by: Vector3, at := Vector3.ZERO) -> void:
	if _now.size() != BodyPose.PARTS or _fresh:
		return
	_thrown = 0.0
	var turn := by * PI / 180.0
	_shove(BodyPose.CHEST, turn, 0.8)
	_shove(BodyPose.HIPS, turn * 0.4, 0.4)
	_shove(BodyPose.HEAD, turn * 0.5, 0.45)
	_shove(BodyPose.HIPS_AT, at, 0.2)
	var arm := Vector3(turn.z * -0.12, 0.05 * absf(turn.x), 0.22 * turn.x)
	_shove(BodyPose.LEFT_AT, arm, 0.2)
	if _doing == null or _doing.blade == null:
		_shove(BodyPose.SWORD_AT, arm, 0.2)


## A hit, how hard (0..1): his arms fly open and he goes down in his knees, over feet that stay where they are.
func reels(hard: float) -> void:
	_reeled = 0.0
	_reel = clampf(hard, 0.0, 1.0)


## A perfect guard: he is in it at once (the game holds still on this picture), hips over his front foot, his shoulder behind his fist.
func parried() -> void:
	if _now.size() != BodyPose.PARTS or _fresh:
		return
	_parried = 0.0
	_thrown = 9.0
	var parts := PARRIES.duplicate()
	if _doing.on_floor and Vector2(_doing.velocity.x, _doing.velocity.z).length() < 0.6:
		parts.append_array([BodyPose.HIPS_AT, BodyPose.HIPS])
	for i: int in parts:
		_now[i] = _now[i].lerp((_pose[&"parry"] as PackedVector3Array)[i], 0.65)

const PARRIES := [BodyPose.CHEST, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS]


## (never further than `most` from where that part should be, however many hits)
func _shove(part: int, by: Vector3, most: float) -> void:
	var off := _now[part] - _want[part]
	_now[part] = _want[part] + (off + by * 0.4).limit_length(maxf(most, off.length()))
	_going[part] = (_going[part] + by * 0.75 * (follows[part] as Vector2).x * snappiness).limit_length(most * (follows[part] as Vector2).x * 1.5)


## A turn in the air: round `axis` (his own space), so many times, in so many seconds.
func flip(axis: Vector3, times: float, seconds: float) -> void:
	end_flip()
	_flip_axis = axis.normalized()
	_flip_far = times * TAU
	_flip_t = 0.0
	_flip_len = seconds
	flips += 1


## He does something else: the turn ends, the short way back.
func end_flip() -> void:
	if flipping():
		_flip_rest = (_in_the_turn() * Basis(_flip_rest)).get_rotation_quaternion()
		_flip_far = 0.0


func _in_the_turn() -> Basis:
	return Basis(_flip_axis, _flip_far * (1.0 - pow(1.0 - pow(clampf(_flip_t / _flip_len, 0.0, 1.0), 1.45), 1.9)))   # (he throws himself into it, fastest early on, and it runs out)


## The way he goes now (m/s, in the world).
func moves_at() -> Vector3:
	return _doing.velocity if _doing != null else Vector3.ZERO


## The way he turns though he goes another way (Doing.faces). The hunter always runs the way he goes.
func faces(_d: Doing) -> Vector3:
	return Vector3.ZERO


## The tip of his sword goes along the floor.
func drags_blade() -> bool:
	return _doing != null and _doing.sliding


func flipping() -> bool:
	return _flip_far != 0.0


# ---------------------------------------------------------------- every frame

func stand(s: WholeBody.State, delta: float) -> void:
	delta = _gets_there(s, delta)
	_s = s
	_doing = s as Doing
	_delta = delta
	_clock += delta
	var going := global_basis.orthonormalized().inverse() * s.velocity / size
	var flat := Vector3(going.x, 0.0, going.z)
	_landed += delta
	_slammed += delta
	_slams = _slams + delta if _doing.slamming else 0.0
	_slid = 0.0 if s.sliding else _slid + delta
	_slides = _slides + delta if s.sliding else 0.0
	_pulls = _pulls + delta if _doing.pulled else 0.0
	_dashed = 0.0 if s.dash > 0.5 else _dashed + delta
	_set_off = 0.0 if flat.length() < 1.5 else _set_off + delta
	_thrown += delta
	_reeled += delta
	_parried += delta
	_breaks = _breaks + delta if _doing.broken > 0.0 else 0.0
	_dies = _dies + delta if _doing.dead else 0.0
	if going.y > _up + 2.0:   # (a jump, another one in the air, off a wall)
		_rose = going.y
	_up = going.y
	if s.mantle and _climbed > 0.0:
		_let_go = false
	_climbed = 0.0 if s.mantle else _climbed + delta
	_braked += delta
	var hits := s.act in ["punch", "kick"] and s.act_t < s.act_length
	if s.mantle or s.wall != 0.0 or _doing.slamming or _doing.pulled or s.dash > 0.5 or s.guard or hits or _doing.blade != null or _doing.broken > 0.0 or _doing.dead or s.lying:
		end_flip()
	_lies = move_toward(_lies, float(s.lying), delta / LIES_DOWN) if not _fresh else float(s.lying)
	_notice_brakes(delta)
	_aim = _near(_aim, s.aim, 14.0, delta)
	_fast = _near(_fast, smoothstep(5.0, 14.0, flat.length()) * (1.0 if s.on_floor or s.wall != 0.0 else 0.4), 8.0, delta)
	_guard = move_toward(_guard, 1.0 if s.guard else 0.0, delta / 0.10) if not _fresh else (1.0 if s.guard else 0.0)
	_wanted(going, flat)
	_with_cut()
	_want[BodyPose.CHEST].z += 0.30 * _across   # (into his run, whatever his arms do)
	_follow(delta)
	_step(flat, delta)
	_whole(delta)
	_bones()
	_coat(going, delta)
	_legs()
	_point(delta)
	_weapon()


## A run that ends, or turns right round: he brakes.
func _notice_brakes(_d: float) -> void:
	var flat := Vector3(_s.velocity.x, 0.0, _s.velocity.z)
	if _s.on_floor and not _s.sliding and _was_flat.length() > 6.0:
		if flat.length() < 2.0:
			brakes(1.0)
		elif flat.normalized().dot(_was_flat.normalized()) < -0.3:
			brakes(0.75)
	_was_flat = flat


func brakes(how: float) -> void:
	if _landed > 0.1:
		_braked = 0.0
		_brake = how


## A punch that lands freezes the game in the very moment you press: his fist and his body still get into them, in real time, and there he stands still.
func _gets_there(s: WholeBody.State, delta: float) -> float:
	var now := Time.get_ticks_usec()
	var real := minf((now - _ticks) / 1000000.0, 0.05)
	_ticks = now
	if s.act != "punch" or Fx.freeze_left() <= 0.0:
		_caught = 0.0
		return delta
	if _caught >= CATCHES_UP:
		return delta
	_caught += real
	s.act_t = maxf(s.act_t, minf(s.act_t + real, FIST_LANDS))
	_catches_up = maxf(real, delta)
	return _catches_up

const CATCHES_UP := 0.08   ## seconds of a freeze he still moves
var _ticks := 0            ## when he was last posed (real time)
var _caught := 0.0


# ---------------------------------------------------------------- which way he should stand

func _take(pose: StringName) -> void:
	_want = (_pose[pose] as PackedVector3Array).duplicate()
	_want_quick = _paces[pose]


func _blend(pose: StringName, k: float) -> void:
	if k <= 0.0:
		return
	_want = BodyPose.mix(_want, _pose[pose], minf(k, 1.0))
	_want_quick = lerpf(_want_quick, _paces[pose], minf(k, 1.0))


func _wanted(going: Vector3, flat: Vector3) -> void:
	var d := _doing
	var speed := flat.length()
	_across = 0.0
	_drives = 0.0
	if d.dead:
		_goes_down()
	elif d.lying:
		_crawls()
		return
	elif d.mantle:   # (up with his hand on the edge, then his legs swing over it past that hand)
		_take(&"climb")
		_blend(&"vault", smoothstep(0.30, 0.62, d.climb))
	elif d.sliding:
		_take(&"slide")
		_rides(speed)
	elif d.slamming:
		_take(&"dive" if d.dives else &"slam")
		var winds_up := 1.0 - smoothstep(0.05, 0.15, _slams)   # (his knees come up and his blade goes up over him, then all of him goes down with it)
		_want = BodyPose.mix_some(_want, _pose[&"tuck"], winds_up, [BodyPose.HIPS, BodyPose.CHEST, BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L])
		_want[BodyPose.SWORD_AT] += Vector3(0.02, 0.42 if d.dives else 0.26, 0.12) * winds_up
		_alive(1.0)
	elif d.dash > 0.5:
		_take(&"dash")
	elif d.wall != 0.0:
		_take(&"wall_run")
		_want[BodyPose.TILT] = Vector3(0.0, 0.0, deg_to_rad(38.0) * d.wall)   # (his feet on the wall, the rest of him away from it)
		_want[BodyPose.HIPS_AT] += Vector3(-0.17 * d.wall, 0.0, 0.0)
	elif d.pulled and d.rope is Vector3:
		_take(&"hook_fly")
		var to := global_basis.orthonormalized().inverse() * ((d.rope as Vector3) - global_position - Vector3.UP * 1.3)
		var up := Vector3.UP.slerp(to.normalized(), 0.8) if to.length() > 0.5 and to.normalized().y > -0.95 else Vector3.UP
		var q := Quaternion(Vector3.UP, up.normalized())
		_want[BodyPose.TILT] = q.get_axis() * q.get_angle() if q.get_angle() > 0.001 else Vector3.ZERO
		_flies_in(to.length(), going.length())
	elif not d.on_floor:
		_in_the_air(going, flat)
	elif d.low:
		_take(&"low")
		var walks := smoothstep(0.6, 2.5, speed)   # (a little higher, or his knees drag on the floor)
		_want[BodyPose.HIPS_AT].y += 0.11 * walks
		_want[BodyPose.CHEST].x -= 0.16 * walks
	elif speed > 0.6:
		_runs(going, speed)
	else:
		_take(&"ready")
		_blend(&"rest", smoothstep(CALM_AFTER, CALM_AFTER + 0.6, d.busy))
	if d.guard and not d.sliding and d.dash < 0.5:
		if d.on_floor and speed < 0.6:
			_blend(&"guard", 1.0)
			_want[BodyPose.HIPS_AT].y += 0.014 * sin(_clock * 2.3)   # (he breathes)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"guard"], 1.0, PARRIES)
	if _parried < 0.42 and d.broken <= 0.0 and not d.dead and not d.sliding and d.dash < 0.5:
		var into := 1.0 - smoothstep(0.12, 0.42, _parried)
		if d.on_floor and speed < 0.6:
			_blend(&"parry", into)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"parry"], into, PARRIES)
	if d.broken > 0.0 and not d.dead:   # (his blade knocked out of his guard: it tears him open, he folds over with the blade hanging, and pulls himself up)
		var spent := smoothstep(0.13, 0.32, _breaks)
		var staggers := BodyPose.mix(_pose[&"guard_broken"], _pose[&"guard_spent"], spent)
		if d.on_floor and speed < 6.0 and not d.sliding:
			_want = BodyPose.mix(_want, staggers, d.broken)
			_want_quick = lerpf(_want_quick, lerpf(_paces[&"guard_broken"], _paces[&"guard_spent"], spent), d.broken)
		else:
			_want = BodyPose.mix_some(_want, staggers, d.broken, [BodyPose.CHEST, BodyPose.HEAD, BodyPose.SWORD_AT, BodyPose.SWORD_POINTS, BodyPose.SWORD_EDGE, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])
	if _reeled < 0.34 and d.broken <= 0.0 and not d.guard and not d.dead and d.on_floor and not d.sliding and d.dash < 0.5:   # (a hit: his arms fly open, he goes down in his knees)
		var r := _reel * (1.0 - smoothstep(0.10, 0.34, _reeled))
		_want = BodyPose.mix_some(_want, _pose[&"guard_broken"], r * 0.6, [BodyPose.SWORD_AT, BodyPose.SWORD_POINTS, BodyPose.SWORD_EDGE, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])
		if speed < 0.6:
			_want[BodyPose.HIPS_AT] += Vector3(0.0, -0.10, 0.06) * r
			_want[BodyPose.FOOT_R] += Vector3(0.04 * r, 0.05 * sin(PI * r), 0.18 * r)
	if d.rope is Vector3 and not d.pulled and d.on_floor and not d.sliding:
		if speed < 0.6:
			_blend(&"hook_throw", 1.0)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"hook_throw"], 0.8, [BodyPose.CHEST])
	if d.on_floor and not d.sliding and not d.dead and d.dash < 0.5:
		var stands := 1.0 - smoothstep(1.0, 6.0, speed)
		_brakes_in(_brake * (1.0 - smoothstep(0.10, 0.26, _braked)))
		if _slammed < 0.6:
			_blend(&"slam_land", (1.0 - smoothstep(0.26, 0.56, _slammed)) if stands > 0.5 else (1.0 - smoothstep(0.03, 0.18, _slammed)))
		elif _landed < 0.5:
			var over := lerpf(0.10, 0.24, _landed_hard) * lerpf(0.9, 1.0, stands)
			var lands := (0.25 + 0.75 * _landed_hard) * lerpf(0.85, 1.0, stands) * (1.0 - smoothstep(over * 0.4, over * 1.7, _landed))
			_blend(&"land", lands)
			_drives = maxf(_drives, lands * (1.0 - stands))   # (his hips this low, he takes flat steps, or his heel would come over his hip)
	if _climbed > 0.0 and _climbed < OVER_THE_EDGE and not d.dead and not d.sliding and not d.slamming and d.dash < 0.5:
		_blend(&"vault", 1.0 - smoothstep(0.25, 1.0, _climbed / OVER_THE_EDGE))
	if d.pulled:
		_treads(0.8)
	if d.sliding or d.pulled or (d.on_floor and (d.low or speed < 0.6) and not d.dead):
		_alive(1.8 if d.sliding else (1.0 if d.pulled or d.guard else 0.45))
	if _thrown < 0.3 and d.broken <= 0.0 and d.on_floor and not d.sliding and d.dash < 0.5:   # (thrown, he comes back slowly)
		_want_quick = minf(_want_quick, lerpf(0.8, 3.0, smoothstep(0.05, 0.3, _thrown)))
	if _carry.aims and not d.dead:
		_carries_a_gun()


## A gun: his chest as that gun is carried.
func _carries_a_gun() -> void:
	_want[BodyPose.CHEST].y = -deg_to_rad(_carry.chest_turn)
	_want[BodyPose.CHEST].x *= 0.55


## How he stands as he brakes.
func _brakes_in(k: float) -> void:
	_blend(&"skid", k)


## Running: into the turns, lower the faster; his hips and knees go where he runs, his chest stays where he faces. Out of a slide, a dash or a slam, and as
## he sets off, he stays low and drives on for a few steps.
func _runs(going: Vector3, speed: float) -> void:
	_take(&"run")
	_blend(&"ready", 1.0 - smoothstep(1.0, 6.0, speed))
	var fast := smoothstep(1.0, 6.0, speed)
	var ahead := maxf(-going.z / speed, 0.0)
	_across = -going.x / speed * fast
	var bows := lerpf(1.0 - 0.5 * fast, 1.0, ahead)   # (sideways or back he bows less)
	_want[BodyPose.CHEST].x *= bows
	_want[BodyPose.HIPS].x *= bows
	_want[BodyPose.HIPS] += Vector3(0.0, 0.7, 0.14) * _across
	var lean := clampf(_doing.turning * speed * 0.011, -0.36, 0.36)
	_want[BodyPose.CHEST].z += lean
	_want[BodyPose.HIPS].z += lean * 0.8
	_want[BodyPose.HIPS_AT] -= Vector3(lean * 0.32, absf(lean) * 0.18, 0.0) * ahead   # (his hips go to the inside, his feet stay outside)
	var more := clampf((speed - 10.0) / 25.0, 0.0, 1.0)
	_want[BodyPose.CHEST].x -= 0.28 * more
	_want[BodyPose.HIPS].x -= 0.14 * more
	_drives = maxf(1.0 - smoothstep(0.10, 0.42, _slid), 0.9 * (1.0 - smoothstep(0.10, 0.42, _slammed)))
	_drives = maxf(_drives, 0.45 * (1.0 - smoothstep(0.02, 0.32, _dashed)))
	_drives = maxf(_drives, 0.35 * (1.0 - smoothstep(0.06, 0.36, _set_off))) * fast
	_want[BodyPose.HIPS_AT].y -= 0.26 * _drives
	_want[BodyPose.HIPS].x -= 0.20 * _drives * bows
	_want[BodyPose.CHEST].x -= 0.50 * _drives * bows
	_want_quick = lerpf(_want_quick, 1.6, _drives)


## Sliding: thrown back into it, then he settles; he leans his whole body into a turn, and the floor knocks at his heel, then his hips, then his chest.
func _rides(speed: float) -> void:
	var into := 1.0 - smoothstep(0.06, 0.42, _slides)
	_want[BodyPose.CHEST].x += 0.16 * into
	_want[BodyPose.FOOT_L].y += 0.20 * into
	_want[BodyPose.LEFT_AT] += Vector3(-0.06, 0.42, -0.06) * into
	_want[BodyPose.SWORD_POINTS].y += 0.15 * into
	var carves := clampf(_doing.turning * speed * 0.006, -0.28, 0.28)
	_want[BodyPose.CHEST].z += carves
	_want[BodyPose.HIPS].z += carves * 0.7
	_want[BodyPose.HIPS_AT].x -= carves * 0.3
	_want[BodyPose.FOOT_L].x += carves * 0.5
	_want[BodyPose.SWORD_POINTS].y -= carves * 0.8
	var skips := smoothstep(6.0, 20.0, speed)
	_want[BodyPose.FOOT_L].y += 0.05 * absf(sin(_clock * 13.0)) * skips
	_want[BodyPose.HIPS_AT].y += 0.015 * absf(sin(_clock * 13.0 - 0.6)) * skips
	_want[BodyPose.CHEST].x -= 0.05 * absf(sin(_clock * 13.0 - 1.2)) * skips


## Along the chain: it whips him off his feet, he rolls round it as he goes, the wind shakes his legs, and near its end his knees come up to land.
func _flies_in(far: float, speed: float) -> void:
	var whips := 1.0 - smoothstep(0.08, 0.40, _pulls)
	_want[BodyPose.HIPS].x += 0.22 * whips
	_want[BodyPose.CHEST].x += 0.30 * whips
	_want[BodyPose.FOOT_R] += Vector3(0.0, -0.10, 0.22) * whips
	_want[BodyPose.FOOT_L] += Vector3(0.0, 0.0, 0.10) * whips
	_want[BodyPose.SWORD_AT] += Vector3(0.05, -0.10, 0.14) * whips
	var rolls := sin(_pulls * 3.6) * (1.0 - whips)
	_want[BodyPose.HIPS].y += 0.34 * rolls
	_want[BodyPose.CHEST].y += 0.16 * rolls
	_want[BodyPose.CHEST].z += 0.12 * rolls
	_want[BodyPose.SWORD_AT] += Vector3(0.10, 0.12, 0.0) * rolls
	var shakes := smoothstep(8.0, 24.0, speed)
	_want[BodyPose.FOOT_L] += Vector3(0.02 * sin(_clock * 9.0), 0.05 * sin(_clock * 12.0), 0.0) * shakes
	_want[BodyPose.FOOT_R].y += 0.03 * sin(_clock * 12.0 - 1.4) * shakes
	var there := (1.0 - smoothstep(0.10, 0.30, far / maxf(speed, 1.0))) * (1.0 - whips)   # (seconds till he is there)
	_want = BodyPose.mix_some(_want, _pose[&"tuck"], there * 0.7, [BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L, BodyPose.HIPS])


## Down, but not dead (online: a friend can get him up): flat on his face. One arm after the other pulls him along, the knee on that side comes up with it.
func _crawls() -> void:
	_take(&"down")
	var pull := sin(_doing.crawl) if _doing.crawls else 0.0
	_want[BodyPose.CHEST].y += 0.12 * pull
	_want[BodyPose.HIPS].y -= 0.10 * pull
	_want[BodyPose.FOOT_R].y += 0.16 * maxf(pull, 0.0)
	_want[BodyPose.FOOT_L].y += 0.16 * maxf(-pull, 0.0)

const LIES_DOWN := 0.3    ## seconds till what he holds is down on the floor with him, or up with him again
var _lies := 0.0          ## 0..1: he lies


## Killed: the blow tears him open, his knees go, then his chest, his head and his arms.
func _goes_down() -> void:
	_take(&"land")
	_want = BodyPose.mix(_want, _pose[&"dead"], 1.0 if _fresh else smoothstep(0.05, 0.28, _dies))
	var open := 0.0 if _fresh else 1.0 - smoothstep(0.14, 0.32, _dies)
	_want = BodyPose.mix_some(_want, _pose[&"guard_broken"], open, [BodyPose.CHEST, BodyPose.HEAD, BodyPose.SWORD_AT, BodyPose.SWORD_POINTS, BodyPose.SWORD_EDGE, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])
	_want_quick = lerpf(_paces[&"dead"], 1.2, open)


## Held for long, a pose isn't frozen: his chest, his head and his free arm go a little, each in its own time. At rest his weight goes from one leg to
## the other.
func _alive(k: float) -> void:
	var t := _clock
	_want[BodyPose.CHEST] += Vector3(0.035 * sin(t * 2.3), 0.05 * sin(t * 1.7 + 1.0), 0.03 * sin(t * 1.3 + 2.0)) * k
	_want[BodyPose.HEAD] += Vector3(0.03 * sin(t * 1.9 + 0.5), 0.05 * sin(t * 1.1 + 2.4), 0.03 * sin(t * 1.5)) * k
	_want[BodyPose.LEFT_AT] += Vector3(0.02 * sin(t * 2.1), 0.035 * sin(t * 2.7 + 1.5), 0.03 * sin(t * 1.9)) * k
	_want[BodyPose.SWORD_AT] += Vector3(0.0, 0.015 * sin(t * 2.0 + 0.7), 0.015 * sin(t * 1.6)) * k
	var calm := smoothstep(CALM_AFTER, CALM_AFTER + 0.6, _doing.busy) if _doing.on_floor and not _doing.sliding else 0.0
	var side := sin(t * 0.55) * calm
	_want[BodyPose.HIPS_AT].x += 0.035 * side
	_want[BodyPose.HIPS].z -= 0.05 * side
	_want[BodyPose.CHEST].z += 0.045 * side


func _in_the_air(going: Vector3, flat: Vector3) -> void:
	_take(&"float")
	_blend(&"jump", smoothstep(0.05, 0.85, going.y / maxf(_rose, 11.0)))   # (up with one knee ahead; at the top he gathers himself; down his legs have changed over)
	_blend(&"fall", smoothstep(1.0, 10.0, -going.y))
	var blows := smoothstep(8.0, 26.0, -going.y)   # (the faster he falls, the more it lifts his arms and legs)
	_want[BodyPose.SWORD_AT] += Vector3(0.04, 0.16, 0.0) * blows
	_want[BodyPose.LEFT_AT] += Vector3(-0.02, 0.20, 0.0) * blows
	_want[BodyPose.FOOT_L] += Vector3(0.0, 0.12, 0.04) * blows
	_want[BodyPose.FOOT_R] += Vector3(0.0, 0.06, 0.06) * blows
	_want[BodyPose.CHEST].x += 0.16 * blows
	_blend(&"reach", 1.0 - smoothstep(0.08, 0.20, _doing.lands_in))
	var ahead := clampf(-flat.z / 30.0, -0.6, 1.0)
	_want[BodyPose.CHEST].x -= 0.35 * ahead
	_want[BodyPose.HIPS].x -= 0.25 * ahead
	_treads(1.0)
	if flipping():
		var turned := clampf(_flip_t / _flip_len, 0.0, 1.0)   # (a ball at once, and he opens up before it's over)
		_blend(&"tuck", smoothstep(0.0, 0.18, turned) * (1.0 - smoothstep(0.50, 0.78, turned)))


## With nothing under him his arms and legs keep him level: nobody hangs still in the air.
func _treads(k: float) -> void:
	var t := _clock * 4.4
	var tread := Vector3(0.0, 0.07 * sin(t), 0.15 * cos(t)) * k
	_want[BodyPose.FOOT_R] += tread
	_want[BodyPose.FOOT_L] -= tread
	_want[BodyPose.LEFT_AT] += Vector3(0.0, 0.10 * sin(t * 0.8), 0.07 * cos(t * 0.8)) * k
	_want[BodyPose.SWORD_AT] += Vector3(0.0, 0.07 * cos(t * 0.7), 0.06 * sin(t * 0.7)) * k
	_want[BodyPose.CHEST].y += 0.10 * sin(t * 0.8) * k


## A cut takes his whole body along: the way the blade goes, whatever line it's set to.
func _with_cut() -> void:
	var s := _s
	if s.act == "punch" and s.act_t < s.act_length and not s.sliding:   # (all of him behind the fist)
		var hits := 1.0 - smoothstep(FIST_THROUGH, s.act_length, s.act_t)
		var on := fist_goes_on(s) * hits
		var was := _want
		if s.on_floor and Vector2(s.velocity.x, s.velocity.z).length() < 6.0:
			_blend(&"punch", hits)
			_carries_on(was, _pose[&"punch"], 0.7)
		else:
			_want = BodyPose.mix_some(_want, _pose[&"punch"], hits, [BodyPose.CHEST])
			_want = BodyPose.mix_some(_want, _pose[&"punch"], hits * 0.5, [BodyPose.HIPS])
			_carries_on(was, _want.duplicate(), 0.7)
			_want_quick = lerpf(_want_quick, _paces[&"punch"], hits)   # (his shoulder goes with his fist, not after it)
		_want[BodyPose.CHEST] += Vector3(-0.10, -0.50, -0.10) * on   # (and all of him goes on through with it)
		_want[BodyPose.HIPS] += Vector3(-0.04, -0.28, 0.0) * on
		_want[BodyPose.HIPS_AT].z -= 0.07 * on
		return
	if s.act != "swing" or s.act_t >= s.act_length or _path == null or s.swing == null or s.lying:
		return
	var side := _path.plane(s.swing).side   # (where the blade starts)
	var across := absf(side.x)
	var share := across / maxf(across + absf(side.y), 0.01)
	var cut: PackedVector3Array = _pose[&"cut_to_left"] if side.x > 0.0 else _pose[&"cut_to_right"]
	cut = BodyPose.mix(cut, _pose[&"cut_down"] if side.y > 0.0 else _pose[&"cut_up"], (1.0 - share) * (1.0 if side.y > 0.0 else 0.75))
	_cut_pose = cut
	_comes_round = cut[BodyPose.SWORD_AT].x < 0.15
	var rests: Array[Vector3] = [_want[BodyPose.SWORD_AT], _want[BodyPose.SWORD_POINTS], _want[BodyPose.SWORD_EDGE]]
	var k := 1.0 - smoothstep(FLOWS_BACK, 1.0, s.act_t / s.act_length)
	var stands := s.on_floor and Vector2(s.velocity.x, s.velocity.z).length() < 6.0
	var before := _want
	if s.sliding:   # (lying back: he sits up into it, his free arm out against the blade)
		_want = BodyPose.mix_some(_want, cut, 0.0 if _comes_round else k, [BodyPose.SWORD_AT, BodyPose.SWORD_POINTS])
		_want[BodyPose.CHEST].x = lerpf(_want[BodyPose.CHEST].x, cut[BodyPose.CHEST].x, 0.45 * k)
		_want[BodyPose.CHEST].y += cut[BodyPose.CHEST].y * 0.6 * k
		_want[BodyPose.HIPS].y += cut[BodyPose.HIPS].y * 0.4 * k
		_want[BodyPose.LEFT_AT] = _want[BodyPose.LEFT_AT].lerp(Vector3(-0.58, -0.06, 0.02), k)
		_want[BodyPose.LEFT_POINTS] = _want[BodyPose.LEFT_POINTS].lerp(Vector3(-0.9, 0.2, -0.35).normalized(), k)
		_carries_on(before, _want.duplicate(), 0.7)
		_want_quick = lerpf(_want_quick, 3.0, k)
		return
	if stands:
		_want = BodyPose.mix(_want, cut, k)
		var done := s.act_t / s.act_length   # (he steps out of it: the front foot first)
		var front := 1.0 - smoothstep(0.30, 0.62, done)
		var behind := 1.0 - smoothstep(0.58, 0.95, done)
		var right_ahead := cut[BodyPose.FOOT_R].z < cut[BodyPose.FOOT_L].z
		_want[BodyPose.FOOT_R] = before[BodyPose.FOOT_R].lerp(cut[BodyPose.FOOT_R], front if right_ahead else behind)
		_want[BodyPose.FOOT_L] = before[BodyPose.FOOT_L].lerp(cut[BodyPose.FOOT_L], behind if right_ahead else front)
	else:
		_want = BodyPose.mix_some(_want, cut, k, [BodyPose.CHEST, BodyPose.SWORD_AT, BodyPose.SWORD_POINTS, BodyPose.LEFT_AT, BodyPose.LEFT_POINTS])
		var flies := not s.on_floor and s.wall == 0.0
		_want = BodyPose.mix_some(_want, cut, k * (0.8 if flies else 0.5), [BodyPose.HIPS])
		if flies:   # (nothing to stand on: his legs go against the cut; in one from above his knees snap up over it)
			var kick_out: PackedVector3Array = _pose[&"air_to_left" if side.x > 0.0 else &"air_to_right"]
			if side.y > 0.0:
				kick_out = BodyPose.mix(kick_out, _pose[&"tuck"], (1.0 - share) * 1.1)
			_want = BodyPose.mix_some(_want, kick_out, k, [BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L])
			var kicks := 0.3 * (1.0 - smoothstep(0.0, 0.5, s.act_t / s.act_length))
			for i: int in [BodyPose.FOOT_R, BodyPose.FOOT_L]:
				_want[i] += (kick_out[i] - before[i]) * kicks
			_treads(0.7 * k)
		if _from_dash:   # (he stays in the lunge of his dash, and comes up out of it after the cut)
			var lunge: PackedVector3Array = _pose[&"dash"]
			var low := _lunges()
			_want = BodyPose.mix_some(_want, lunge, low, [BodyPose.HIPS_AT, BodyPose.HIPS, BodyPose.FOOT_R, BodyPose.FOOT_L, BodyPose.TOES, BodyPose.KNEE_R, BodyPose.KNEE_L])
			_want[BodyPose.CHEST].x = lerpf(_want[BodyPose.CHEST].x, lunge[BodyPose.CHEST].x * 0.85, low)
			if s.on_floor:   # (his front foot comes down flat)
				_want[BodyPose.FOOT_R] = _want[BodyPose.FOOT_R].lerp(Vector3(0.10, 0.0, -0.54), low)
				_want[BodyPose.TOES].x = lerpf(_want[BodyPose.TOES].x, 0.0, low)
	_carries_on(before, cut, 1.0 if stands else 0.7)
	if _comes_round:   # (the blade goes its own way back, _in_cut: straight from there to here would be through him)
		for i in 3:
			_want[BodyPose.SWORD_AT + i] = rests[i]
	_want_quick = lerpf(_want_quick, 3.0, k)

const FLOWS_BACK := 0.34       ## how far into a cut he starts to come back out of it, slowly at first (its whole length is 1)
const CARRIES_ON := 0.30       ## how much further than its pose a blow takes him, before he settles into it


## The weight of a blow: his hips, his chest and his free arm go further than its pose, and settle back into it. He's never still in it.
func _carries_on(from: PackedVector3Array, pose: PackedVector3Array, much: float) -> void:
	var over := CARRIES_ON * much * (1.0 - smoothstep(0.0, 0.5, _s.act_t / _s.act_length))
	for i: int in [BodyPose.HIPS_AT, BodyPose.HIPS, BodyPose.CHEST, BodyPose.LEFT_AT]:
		_want[i] += (pose[i] - from[i]) * over


var _cut_pose := PackedVector3Array()   ## how he stands at the end of the cut he makes
var _comes_round := false     ## that cut ends in front of him or to his left
var _from_dash := false       ## ...and was made out of a dash


## How much of the lunge is left in a cut out of a dash (1..0).
func _lunges() -> float:
	return 1.0 - smoothstep(0.12, 0.28, _s.act_t) if _from_dash and _s.act == "swing" and _s.swing != null else 0.0


# ---------------------------------------------------------------- how he gets there

func _follow(delta: float) -> void:
	if _fresh or _now.size() != BodyPose.PARTS:
		_now = _want.duplicate()
		_going = PackedVector3Array()
		_going.resize(BodyPose.PARTS)
		return
	if delta <= 0.0:
		return
	var from: Array[Vector3] = [_now[BodyPose.FOOT_R], _now[BodyPose.FOOT_L]]
	for i in BodyPose.PARTS:
		var f: Vector2 = follows[i]
		var w := f.x * _want_quick * snappiness
		var z := clampf(1.0 - (1.0 - f.y) * looseness, 0.2, 1.0)
		var was := _now[i] - _want[i]
		var v := _going[i]
		if z > 0.98:
			var e := exp(-w * delta)
			var c := v + was * w
			_now[i] = _want[i] + (was + c * delta) * e
			_going[i] = (v - c * w * delta) * e
		else:
			var wd := w * sqrt(1.0 - z * z)
			var e := exp(-z * w * delta)
			var cs := cos(wd * delta)
			var sn := sin(wd * delta) / wd
			_now[i] = _want[i] + (was * cs + (v + was * z * w) * sn) * e
			_going[i] = (v * cs - (v * z * w + was * w * w) * sn) * e
	for i: int in [BodyPose.FOOT_R, BodyPose.FOOT_L]:   # (down into a slide a foot has a long way to go: you see it swing there)
		var went := _now[i] - from[i - BodyPose.FOOT_R]
		if went.length() > FOOT_FASTEST * delta:
			_now[i] = from[i - BodyPose.FOOT_R] + went.limit_length(FOOT_FASTEST * delta)
			_going[i] = _going[i].limit_length(FOOT_FASTEST)

const FOOT_FASTEST := 15.0   ## m/s


## Running: his feet are the stride's, and the rest of him goes with them.
func _step(now_flat: Vector3, delta: float) -> void:
	var s := _s
	_goes = s.velocity if _steps <= 0.0 or _fresh else _goes.lerp(s.velocity, 1.0 - exp(-TURNS_HIS_STEPS * delta))   # (you can turn right round in one frame, legs can't)
	var flat := global_basis.orthonormalized().inverse() * _goes / size
	flat.y = 0.0
	flat = _steps_at(flat)
	var runs := (s.on_floor or s.wall != 0.0) and not s.sliding and not s.lying and not s.mantle and _climbed > OVER_THE_EDGE * 0.6 and _lunges() < 0.5 and not _doing.dead and s.dash < 0.5 and now_flat.length() > 0.6 and _braked > 0.12
	if runs and _striding <= 0.0 and not _fresh:   # (his first step is with the foot he has ahead of him)
		var ahead := (_now[BodyPose.FOOT_R] - _now[BodyPose.FOOT_L]).dot(flat.normalized())
		if absf(ahead) > 0.15:
			stride.phase = 0.93 if ahead > 0.0 else 0.43
	_steps = move_toward(_steps, 1.0 if runs else 0.0, delta / ((0.14 if s.low else 0.09) if runs else 0.09)) if not _fresh else float(runs)
	if runs:
		_legs_go = clampf(-flat.x / maxf(flat.length(), 0.001), -1.0, 1.0)
		stride.go(flat, longest_step * (0.8 if s.low else 1.0), 0.45 if s.low else 1.0 - 0.5 * _drives, delta)
	var k := smoothstep(0.0, 1.0, _steps)
	_put_feet(runs, delta)
	if k <= 0.0:
		_sway = 0.0
		_step_hips = Vector3.ZERO
		_step_fast = 0.0
		return
	if runs:
		_step_fast = _near(_step_fast, 0.6 if s.low else smoothstep(2.0, 10.0, flat.length()), 20.0, delta)
	var fast := _step_fast
	_step_hips = Vector3(stride.hip.x, stride.hip.y * bounce, 0.0) * fast * k
	_sway = stride.swing * fast * k


## The way and the speed his feet run at.
func _steps_at(flat: Vector3) -> Vector3:
	return flat


## Where his feet are. Into a run they come from his pose to the stride; out of it they go on from where they are, as fast as they went, and the springs of
## his next pose take them.
func _put_feet(runs: bool, delta: float) -> void:
	if runs:
		_striding = 1.0 if _fresh else minf(_striding + delta / (0.14 if _s.low else 0.10), 1.0)
	elif _striding > 0.0:
		_striding = 0.0
		for i in 2:
			_going[BodyPose.FOOT_R + i] = _foot_goes[i].limit_length(7.0)
			_now[BodyPose.FOOT_R + i] = _foot[i] + _going[BodyPose.FOOT_R + i] * (delta if feet_go_on else 0.0)   # (this frame too, or they stand still for the blink of it)
		_now[BodyPose.TOES] = Vector3(_toe.x, _toe.y, _now[BodyPose.TOES].z)
	var k := smoothstep(0.0, 1.0, _striding)
	for i in 2:
		var was := _foot[i]
		_foot[i] = _now[BodyPose.FOOT_R + i].lerp(stride.foot[i], k)
		if _fresh:   # (put there, he didn't step there)
			_foot_goes[i] = Vector3.ZERO
		elif delta > 0.0:
			_foot_goes[i] = (_foot[i] - was) / delta
	var toes := _now[BodyPose.TOES]
	_toe = Vector2(lerpf(toes.x, stride.toe[0], k), lerpf(toes.y, stride.toe[1], k))


# What another body does otherwise (KeresFigure).
var feet_go_on := false         ## as a run ends her feet go on in that very frame
var drags_below := 0.22         ## metres over the floor: the tip of the sword still sparks
var swims_free := false         ## in water she has no floor under her, also right over the bottom
var steps_apart := false      ## a foot that goes somewhere always comes off the floor, not only in a blow (KeresFigure)
var shoulders_swing := 0.24     ## radians his shoulders turn against his hips with every step
var sword_swings := Vector3(0.05, 0.05, 0.0)   ## metres his sword hand swings with his steps: ahead, back, and up as it goes ahead
var guard_sways := 0.0          ## how much his guard goes with his steps as he runs (1 = a hand's breadth)
var arm_out := 0.58             ## metres from his shoulder to the launcher he holds out at the hook

var _striding := 0.0            ## 0..1: his feet are the stride's
const TURNS_HIS_STEPS := 15.0   ## 1/s: how quickly his steps go another way
var _sway := 0.0    ## -1..1: which leg is ahead (1 = his right one)
var _goes := Vector3.ZERO       ## the way his steps go, in the world
var _foot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   ## where his feet are: his pose's, the stride's, or on the way from one to the other (right, left)
var _foot_goes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   ## ...how fast they go there
var _toe := Vector2.ZERO        ## ...and his toes
var _lifts: Array[float] = [0.0, 0.0]   ## how far a foot comes off the floor as he steps in a cut


## All of him, round his hips: leaning off a wall, along the chain, turning over in the air.
func _whole(delta: float) -> void:
	var t := _now[BodyPose.TILT]
	var b := Basis(t.normalized(), t.length()) if t.length() > 0.0005 else Basis.IDENTITY
	if flipping():
		_flip_t += delta
		b = b * _in_the_turn()
		if _flip_t >= _flip_len:
			_flip_far = 0.0
	if not _flip_rest.is_equal_approx(Quaternion.IDENTITY):
		_flip_rest = _flip_rest.slerp(Quaternion.IDENTITY, 1.0 - exp(-24.0 * delta))
		b = b * Basis(_flip_rest)
	_turned = b
	var at := (_now[BodyPose.HIPS_AT] + _step_hips) * size
	figure.transform = Transform3D(b.scaled_local(Vector3.ONE * size), at - b * at)


func _bones() -> void:
	var fast := _sway
	_hips = _now[BodyPose.HIPS] + Vector3(0.0, 0.20 * fast, 0.05 * fast)
	_lean = _now[BodyPose.CHEST] + _chest_sways()
	var breath := sin(_clock * 1.7)
	if _doing.pitch != 0.0 and not _doing.dead:
		_lean.x += _doing.pitch * (0.16 if _doing.pitch < 0.0 else 0.26) * (1.0 if _s.on_floor else 0.5)
	_lean.x += breath * 0.012 * (1.0 - _steps)
	legs.turn = _hips.y
	legs.hip = _now[BodyPose.HIPS_AT] + _step_hips + Vector3(0.0, breath * 0.004 * (1.0 - _steps), 0.0)
	var bp := _leaning(_hips)
	var bc := _leaning(_lean)
	_pelvis = Transform3D(bp, legs.hip)
	_waist = Transform3D(bp.slerp(bc, 0.5), _pelvis * (WAIST - PELVIS))
	_chest = Transform3D(bc, _waist * (CHEST - WAIST) + Vector3(0.0, breath * 0.004, 0.0))
	_head = Transform3D(_looks(bc), _chest * (NECK - CHEST))
	_chest_in = _chest.affine_inverse()
	_bone(0, _pelvis, PELVIS)
	_bone(1, _waist, WAIST)
	_bone(2, _chest, CHEST)
	_bone(3, _head, NECK)


## How far his chest turns with this step, against his hips.
func _chest_sways() -> Vector3:
	return Vector3(0.0, -shoulders_swing * _sway, -0.03 * _sway)


## His head: where you look, as far as a neck goes; right behind him he looks ahead.
func _looks(chest: Basis) -> Basis:
	var d := _doing
	var yaw := clampf(d.look, -1.3, 1.3) * (1.0 - smoothstep(1.9, 2.5, absf(d.look)))
	var want := _turned.inverse() * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(d.pitch * 0.9, -1.0, 0.6) + (0.35 if _s.drinking else 0.0))
	var h := _now[BodyPose.HEAD]
	var k := clampf(_now[BodyPose.TOES].z, 0.0, 1.0)
	var q := chest.get_rotation_quaternion()
	var to := want.orthonormalized().get_rotation_quaternion()
	var off := q.angle_to(to)
	to = q.slerp(to, k * (minf(off, HEAD_TURNS) / maxf(off, 0.001)))
	_head_q = to if _fresh else _head_q.slerp(to, 1.0 - exp(-22.0 * _delta))
	return Basis(_head_q) * Basis.from_euler(h)

var _head_q := Quaternion.IDENTITY


## His coat: the wind of where he goes and its own weight, whichever way up he is, and it swings on when he stops.
func _coat(_g: Vector3, delta: float) -> void:
	var v := _s.velocity / size
	var pull := (-v * 0.105).limit_length(2.3) + Vector3(0.05 * sin(_clock * 0.9), 0.0, 0.05 * sin(_clock * 1.3))
	var drops := 1.0 if _doing.slamming else (0.0 if _s.on_floor else smoothstep(4.0, 14.0, -_s.velocity.y))
	pull.y = lerpf(pull.y, minf(pull.y, 1.5), drops)   # (straight up, his coat would hide all of him from behind: falling fast it blows up behind him)
	pull += global_basis.orthonormalized().z * 1.1 * drops
	var twist := _hips.y * 0.6 + _lean.y * 0.4
	if delta > 0.0 and not _fresh:   # (it hangs on his hips: it stays behind as they turn, flies out, and swings on when they stop)
		var turns := clampf(angle_difference(_hips_were, twist) / delta + _doing.turning, -16.0, 16.0)
		pull += global_basis.orthonormalized() * Vector3(-turns * SWIRLS, absf(turns) * SWIRLS * 0.4, 0.0)
	_hips_were = twist
	if _fresh:
		_wind = pull
		_wind_going = Vector3.ZERO
	elif delta > 0.0:
		var w := COAT.x * (1.7 if pull.length() > _wind.length() else 1.0)   # (quick to fly up, slow to come down)
		var wd := w * sqrt(1.0 - COAT.y * COAT.y)
		var e := exp(-COAT.y * w * delta)
		var was := _wind - pull
		var cs := cos(wd * delta)
		var sn := sin(wd * delta) / wd
		_wind = pull + (was * cs + (_wind_going + was * COAT.y * w) * sn) * e
		_wind_going = (_wind_going * cs - (_wind_going * COAT.y * w + was * w * w) * sn) * e
	var here := (global_basis.orthonormalized() * _turned).inverse()
	_blow = here * (_wind + Vector3.DOWN) + Vector3.UP + Vector3(0.0, 0.0, 0.08)   # (the cloth hangs down his body: what pulls it any other way)
	_blow += _beats(0.0)
	_blow *= 1.0 - _lies   # (lying down, it lies along him)
	var upright := _s.on_floor and _turned.y.y > 0.98
	var hang := Transform3D(Basis(Vector3.UP, _hips.y * 0.6), Vector3.ZERO)
	hang.origin = _pelvis.origin - hang.basis * PELVIS
	var floor_at := -hang.origin.y + 0.01 if upright else -1000.0
	var blow := hang.basis.inverse() * _blow
	tails.transform = hang
	tails.set_instance_shader_parameter(&"blow", blow)
	tails.set_instance_shader_parameter(&"ground", floor_at)
	for f in flaps:
		f.transform = hang
		f.set_instance_shader_parameter(&"blow", Vector3(blow.x * 0.15, maxf(blow.y, 0.0) * 0.5, -maxf(blow.y, 0.0) * 0.3))
		f.set_instance_shader_parameter(&"ground", floor_at)
	var up := Basis(Vector3.UP, _lean.y)
	strips.transform = Transform3D(up, _chest * (STRIPS - CHEST) - up * STRIPS_TOP)
	strips.set_instance_shader_parameter(&"blow", up.inverse() * (_blow + (_beats(1.2) - _beats(0.0)) * (1.0 - _lies)))
	strips.set_instance_shader_parameter(&"ground", -strips.position.y + 0.01 if upright else -1000.0)


## The wind beats at his coat: with his steps in a run, on its own else. `late`: the strips on his back come after its tails.
func _beats(late: float) -> Vector3:
	var strong := smoothstep(0.5, 1.4, _wind.length())
	var runs := _step_fast * smoothstep(0.0, 1.0, _steps)
	var side := lerpf(sin(_clock * 7.3 - late), sin(TAU * stride.phase - late), runs)
	return Vector3(0.18 * side, 0.26 * sin(_clock * 9.0 - late), 0.0) * strong


## A knee or an elbow: which way it sticks out of the straight line between the two ends of that leg or arm. It goes round that line to where it does best
## the short way, never at once, and turns along with the line as the leg swings.
class Joint:
	var along := Vector3.DOWN    ## that line...
	var out := Vector3.FORWARD   ## ...and out of it (both seen from `base`: his hips, his chest)
	var speed := 0.0             ## how fast it goes round (radians a second)

	## Where it was, the line gone to where that is now.
	func _had(base: Basis, line: Vector3) -> Vector3:
		var had := base * out
		var was := base * along
		if was.dot(line) > -0.999:
			had = Quaternion(was, line) * had
		return (had - line * had.dot(line)).normalized()


	## Where it is with the line there, not going anywhere.
	func now(base: Basis, line: Vector3) -> Vector3:
		return _had(base, line)


	## (He is turned round left for right.)
	func other_way() -> Joint:
		along.x = -along.x
		out.x = -out.x
		speed = -speed
		return self


	## Right there, unless that is further round than `most` (radians): so far, then.
	func go_at_most(base: Basis, line: Vector3, to: Vector3, most: float, at_once: bool) -> Vector3:
		var best := to - line * to.dot(line)
		var had := _had(base, line)
		if best.length() > 0.001:
			best = best.normalized()
			var off := had.signed_angle_to(best, line)
			had = best if at_once or had == Vector3.ZERO or absf(off) <= most else had.rotated(line, signf(off) * most)
		along = base.inverse() * line
		out = base.inverse() * had
		return had


	func go(base: Basis, line: Vector3, to: Vector3, quick: float, delta: float, at_once: bool) -> Vector3:
		var best := to - line * to.dot(line)
		var had := _had(base, line)
		if best.length() > 0.001 and (at_once or had == Vector3.ZERO):
			had = best.normalized()
		elif best.length() > 0.001:
			var sure := clampf(best.length() / to.length() * 2.5, 0.05, 1.0)   # (that way nearly along the line: it says next to nothing)
			var off := -had.signed_angle_to(best, line)
			var pull := quick * 1.6 * sure   # (a spring that never swings past, however long the frame)
			var go_on := (speed + pull * off) * delta
			var less := exp(-pull * delta)
			speed = (speed - pull * go_on) * less
			had = had.rotated(line, (off + go_on) * less - off)
		if at_once:
			speed = 0.0
		along = base.inverse() * line
		out = base.inverse() * had
		return had

const KNEE_FOLLOWS := 20.0   ## 1/s
const FOLDED := 0.36         ## metres from his hip to his ankle, his leg folded as far as it goes
var _knees: Array[Joint] = [Joint.new(), Joint.new()]


func _legs() -> void:
	var steps_out := _striding <= 0.0 and _s.on_floor and not _s.sliding and not _from_dash and (steps_apart or _s.act in ["swing", "punch"] and _s.act_t < _s.act_length + 0.15)   # (into a cut and out of it he steps: a foot that goes somewhere comes off the floor)
	for i in 2:
		var g: float = [1.0, -1.0][i]
		var top := _pelvis * Vector3(g * BodyLegs.HIP_WIDE, 0.0, 0.0)
		var goes := Vector2(_foot_goes[i].x, _foot_goes[i].z).length() if steps_out else 0.0
		_lifts[i] = _near(_lifts[i], minf(goes * 0.04, 0.09), 35.0, _delta)
		var ankle := _foot[i] + Vector3(0.0, BodyLegs.ANKLE + _lifts[i], 0.0)
		var from_hip := ankle - top
		var folds := maxf(FOLDED - from_hip.length(), 0.0) / FOLDED
		from_hip += Vector3(g, -0.35, 0.0).normalized() * FOLDED * folds * folds * (3.0 - 2.0 * folds)   # (going down into a slide, his foot comes forward round his hip, not through it)
		ankle = top + from_hip.limit_length(WholeLegs.REACH * 0.995)
		var way := _now[BodyPose.KNEE_R + i].lerp(Vector3(g * (0.45 if _s.low else 0.12), 0.1, -1.0), _steps)
		way = Basis(Vector3.UP, lerpf(_hips.y * 0.5, 0.85 * _legs_go, _steps)) * way   # (his knees go where he runs)
		var down := (ankle - top).normalized()
		var bulge := _knees[i].go(_pelvis.basis, down, way, KNEE_FOLLOWS, _delta, _fresh)
		var kn := BodyArm.bent(top, ankle, BodyLegs.THIGH, BodyLegs.SHIN, bulge)
		var b := 8 + i * 4
		_put(b, BodyArm.limb(top, kn, bulge, 1.0))
		_put(b + 1, BodyArm.limb(kn, ankle, bulge, 1.0))
		var out := atan2(-way.x, -way.z) * 0.8   # (his foot points where his knee does)
		var toe := _toe[i]
		var foot := Basis(Vector3.UP, out) * Basis(Vector3.RIGHT, toe)
		var leg := (kn - ankle).normalized()
		var off := foot.y.angle_to(leg)
		if off > 0.75:   # (never bent further from the shin than an ankle goes)
			foot = Basis(foot.y.cross(leg).normalized(), off - 0.75) * foot
		_put(b + 2, Transform3D(foot, ankle))
		_put(b + 3, Transform3D(Basis(Quaternion(foot.y, leg)) * foot, ankle))   # (its shaft stays round his shin)
		flaps[i].set_instance_shader_parameter(&"leg", (flaps[i].basis.inverse() * (kn - top)).normalized())


# ---------------------------------------------------------------- his hands

## A blade that cuts, guards and rests as yours does, by your own numbers (null: by its file's).
func swings_as(st: BladeStats) -> void:
	if _path != null:
		_path.st = st if st != null else _def.blade


## A gun points at what's under the crosshair, however he hangs or leans: not further round than his arms go.
func _point(delta: float) -> void:
	if not _has_a_gun():
		return
	var way := Basis(Vector3.UP, _doing.look) * Basis(Vector3.RIGHT, _s.pitch) * Vector3.FORWARD
	if _doing.aims_at is Vector3:
		var there := _turned * (figure.global_transform.affine_inverse() * (_doing.aims_at as Vector3) - _half())
		if there.length() > _points_from:
			way = there.normalized()
	var yaw := clampf(atan2(-way.x, -way.z), -GUN_TURNS, GUN_TURNS)
	var to := (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, asin(clampf(way.y, -1.0, 1.0)))).get_rotation_quaternion()
	_points = to if _fresh else _points.slerp(to, 1.0 - exp(-45.0 * delta))

func _has_a_gun() -> bool:
	return _carry.aims


const GUN_TURNS := 1.2      ## radians to either side of him
var _points := Quaternion.IDENTITY   ## the way his gun points, as he stands upright
var _points_from := 1.5     ## metres: what's nearer than that he points at the way he looks, not at the very spot


func _look() -> Basis:
	return _turned.inverse() * Basis(_points) if _carry.aims else super()


func _weapon() -> void:
	var was := held.transform
	super()
	if _model != null and _lies > 0.0 and not _fresh:   # (down on the floor with him, and up again: it's on its way, never there at once)
		held.transform = was.interpolate_with(held.transform, 1.0 - exp(-16.0 * _delta))
	if _model != null and _doing.changing > 0.0:   # (down to his hip with the one, up with the other)
		held.position += _chest.basis * Vector3(0.05, -0.34, 0.20) * _doing.changing
	if _model != null and _swapped < SWAP:   # (the other one comes up from where his hand was, hanging)
		_swapped += _delta
		var k := smoothstep(0.0, 1.0, _swapped / SWAP)
		var hangs := (_chest.basis * Vector3(0.25, -1.0, 0.15)).normalized()
		var low := Basis.looking_at(hangs, _chest.basis * Vector3.FORWARD) if _carry.aims else BladePose.edge_on(hangs, _chest.basis * Vector3.FORWARD)
		held.transform = Transform3D(low, _chest * _swapped_at).interpolate_with(held.transform, k)
	if _model != null and _carry.aims and _doing.dead:   # (it hangs out of his hand)
		var points := (_chest.basis * _now[BodyPose.SWORD_POINTS]).normalized()
		held.transform = Transform3D(Basis.looking_at(points, Vector3.UP if absf(points.y) < 0.95 else Vector3.BACK), _half() + _chest.basis * _now[BodyPose.SWORD_AT])


const SWAP := 0.16             ## seconds: how long another weapon takes up from where his hand was
var _swapped := 9.0            ## seconds since he took it
var _swapped_at := Vector3.ZERO   ## where his hand was, seen from his chest


## A shot is about to leave the barrel: where that is now is where it comes from.
func has_it_up() -> void:
	pass


func hold(def: WeaponDef, model: WeaponModel) -> void:
	_comes_up(_model != null and model != null)
	super(def, model)


func _comes_up(swaps: bool) -> void:
	_swapped = 0.0 if swaps and not _fresh else 9.0
	_swapped_at = _chest.affine_inverse() * held.position


func _other_way_round() -> void:
	super()
	var turn := Vector3(1.0, -1.0, -1.0)
	_now = BodyPose.other_way(_now)
	_going = BodyPose.other_way(_going)
	_want = BodyPose.other_way(_want)
	stride.other_way()
	_foot = [_foot[1] * OTHER_SIDE, _foot[0] * OTHER_SIDE]
	_foot_goes = [_foot_goes[1] * OTHER_SIDE, _foot_goes[0] * OTHER_SIDE]
	_lifts.reverse()
	_toe = Vector2(_toe.y, _toe.x)
	_step_hips *= OTHER_SIDE
	_sway = -_sway
	_across = -_across
	_legs_go = -_legs_go
	_hips_were = -_hips_were
	_at_hook *= OTHER_SIDE
	_knees = [_knees[1].other_way(), _knees[0].other_way()]
	_elbows = [_elbows[1].other_way(), _elbows[0].other_way()]
	_head_q = other_turn(_head_q)
	_points = other_turn(_points)
	_flip_axis *= turn
	_flip_rest = other_turn(_flip_rest)
	_turned = Basis(other_turn(_turned.get_rotation_quaternion()))
	_cuts = false
	_broke_off = 9.0
	_spin.stop(_s.guard)
	_blade_at = held.transform
	_comes_up(_model != null)


## The blade: at rest where the pose has it, in a cut on the cut's own line (the one that hits), in the guard across him.
func _blade() -> Transform3D:
	var rest := _at_rest()
	if _path == null:
		return rest
	var out := rest
	var guards := _s.guard
	var up := _his(_doing.guard_at if _doing.guard_at != null else _path.guard(0))
	_guard_hangs = move_toward(_guard_hangs, 1.0 if guards else 0.0, 1.0 if _fresh else _delta / 0.12)
	if _guard_hangs > 0.0:   # (held up it hangs a little; and running, his whole upper body works under it)
		var runs := _sway * guard_sways
		var hangs := Vector3(0.035 * runs, 0.012 * sin(_clock * 2.3 + 0.4) - 0.035 * absf(runs), 0.02 * runs) * _guard_hangs
		up = Transform3D(Basis(Vector3.BACK, (0.035 * sin(_clock * 2.3 + 0.8) + 0.10 * runs) * _guard_hangs) * up.basis, up.origin + hangs)
	if guards != _guard_was:
		_guard_was = guards
		_spin.start(_blade_at if guards else up, up if guards else rest, guards, 0.16)
	if _doing.broken > 0.0 and not guards and _spin.turning():   # (knocked out of it: it doesn't go round, it flies)
		_spin.stop(false)
		_let_fly()
	if guards or _spin.turning():
		out = _spin.pose(up if guards else rest, _delta)
	if _doing.blade != null:
		return _knocked(guards)
	if _knocked_for >= 0.0:   # (that's over: back to where he holds it)
		_knocked_for = -1.0
		if not guards:
			_let_fly()
	var cut := _s.act == "swing" and _s.swing != null and _s.act_t < _s.act_length
	if cut:
		_spin.stop(false)
		out = _in_cut(rest)
	elif _cuts and _s.act != "swing":   # (a punch in the middle of it)
		_let_fly()
	_cuts = cut
	if _broke_off < BACK and not cut and not guards:
		_broke_off += _delta
		var k := smoothstep(0.0, BACK, _broke_off)
		var there := _from_chest() * _broke_at
		out = _round_him(there, rest, k) if _comes_round else there.interpolate_with(rest, k)
	_blade_at = out
	return out


## The blade as he holds it when it does nothing.
func _at_rest() -> Transform3D:
	return _held_at(_sword_hand(), _now[BodyPose.SWORD_POINTS], _now[BodyPose.SWORD_EDGE])


## Where his sword hand is at rest, seen from his chest: his steps swing it.
func _sword_hand() -> Vector3:
	var goes := maxf(-_sway, 0.0)
	return _now[BodyPose.SWORD_AT] + Vector3(0.0, sword_swings.z * goes - 0.02 * absf(_sway), sword_swings.y * maxf(_sway, 0.0) - sword_swings.x * goes)


const BACK := 0.14             ## seconds: how quickly the blade goes back when something else breaks off a cut
var _cuts := false             ## he was in a cut the last time
var _broke_off := 9.0          ## seconds since a cut was broken off...
var _broke_at := Transform3D.IDENTITY   ## ...and where the blade was, seen from his chest
var _guard_hangs := 0.0              ## 0..1: how much of that his guard has (none while something knocks it about, and it comes back by and by)
var _knocked_for := -1.0       ## seconds something has been knocking the blade about (below 0: nothing does)


## From where the blade is now, back to where he holds it.
func _let_fly() -> void:
	_broke_off = 0.0
	_broke_at = _from_chest().affine_inverse() * _blade_at


## Something knocks the blade about: it goes where your own one goes.
func _knocked(guards: bool) -> Transform3D:
	if _knocked_for < 0.0:
		_knocked_for = 0.0
		_cut_from = _blade_at
		_goes_round = _blade_at.basis.get_rotation_quaternion()
		_spin.stop(guards)
	_knocked_for += _delta
	_guard_hangs = 0.0
	_cuts = false
	_broke_off = 9.0
	_blade_at = _into_cut(_his(_doing.blade) if guards else _on_its_line(_doing.blade), smoothstep(0.0, 0.035, _knocked_for))
	return _blade_at


func _in_cut(rest: Transform3D) -> Transform3D:
	var s := _s.swing
	var t := _s.act_t
	s.time = t
	if t < s.cuts_till():
		var on := _on_its_line(_path.pose(s, s.along()))
		return _into_cut(on, smoothstep(0.0, 0.03, t))
	var past := t - s.cuts_till()
	var end := _on_its_line(_path.pose(s, 1.0 + _path.follow_through() * (1.0 - exp(-past * 16.0))))
	if not _comes_round:
		return end.interpolate_with(rest, smoothstep(0.01, 0.13, past))   # (carried on, his arm swung out, to where the pose of this cut ends)
	end = end.interpolate_with(_held_at(_cut_pose[BodyPose.SWORD_AT], _cut_pose[BodyPose.SWORD_POINTS], _cut_pose[BodyPose.SWORD_EDGE]), smoothstep(0.01, 0.10, past))
	return _round_him(end, rest, smoothstep(0.08, maxf(_s.act_length - s.cuts_till(), 0.2), past))


## From where the blade was into the cut. (Half a turn away, the short way round can be the other one a frame later: it keeps to the way it took.)
func _into_cut(on: Transform3D, k: float) -> Transform3D:
	var to := on.basis.get_rotation_quaternion()
	if to.dot(_goes_round) < 0.0:
		to = -to
	_goes_round = to
	return Transform3D(Basis(_cut_from.basis.get_rotation_quaternion().slerpni(to, k)), _cut_from.origin.lerp(on.origin, k))


func _from_chest() -> Transform3D:
	return Transform3D(_chest.basis, _half())


## In his hand, seen from his chest: where, which way it points, which way its edge faces.
func _held_at(at: Vector3, points: Vector3, edge: Vector3) -> Transform3D:
	return Transform3D(_chest.basis * BladePose.edge_on(points, edge), _half() + _chest.basis * at)


## A cut goes where it hits, however he hangs (along the chain, off a wall): it leans as you look, not as he does.
func _on_its_line(p: BladePose) -> Transform3D:
	var half := _half()
	var level := _turned.inverse()
	return Transform3D(level, half - level * half) * _with_arm(_his(p))


## From his left to his right with the blade in front of him, never through him.
func _round_him(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var ahead := _held_at(Vector3(-0.02, -0.06, -0.48), Vector3(-0.25, 0.5, -0.85), Vector3.DOWN)
	var beside := _held_at(Vector3(0.42, -0.10, -0.20), Vector3(0.85, 0.35, -0.30), Vector3.DOWN)
	return _by_way_of(a, ahead, beside, k).interpolate_with(_by_way_of(ahead, beside, b, k), k)

var _cut_from := Transform3D.IDENTITY   ## where the blade was before this cut
var _goes_round := Quaternion.IDENTITY   ## the way it turns into it (_into_cut)


## A new cut starts: from where the blade is.
func cut_starts() -> void:
	_cut_from = _blade_at
	_goes_round = _blade_at.basis.get_rotation_quaternion()
	_from_dash = _doing != null and _doing.dash > 0.5
	end_flip()


## Where the blade is, `k` of the way through the cut he makes (his own space as you see him, not turned): what the arc is drawn along.
func blade_in_cut(s: SwordSwing, k: float) -> Transform3D:
	var at := figure.transform * _on_its_line(_path.pose(s, k))
	return MirroredMesh.MIRROR * at if mirrored else at


# ---------------------------------------------------------------- his elbows, seen from close by: they swing, they don't jump

const ELBOW_FOLLOWS := Vector2(24.0, 55.0)     ## how quickly they go where they do best, and in a punch or a cut
const ELBOW_OUT := Vector3(-0.8, -0.6, 0.0)    ## where that is for his left one when his arm points the way it should bend (seen from his chest)
var _elbows: Array[Joint] = [Joint.new(), Joint.new()]


func _arm(i: int, grip: Transform3D, pose: StringName, turns: bool, way: Vector3, what: StringName, delta: float) -> void:
	way = _elbow_out(i, grip.origin, way)
	if i == 0 and turns:
		if stays_on and _hand_for[0] != what and _hand_for[0] in [&"held", &"guard"]:   # (the same handle, called the other way round now: his fist stays round it as it is)
			_slant[0] = -_slant[0]
			_fist.along = -_fist.along
		grip.basis = _round_the_handle(grip, way, delta)
		turns = false
	super._arm(i, grip, pose, turns, way, what, delta)
	var from := _bone_at(4 + i * 2)
	var elbow := _bone_at(5 + i * 2)
	var hand := _shown_hand(i, pose).transform
	var arm := (hand.origin - from).normalized()
	var middle := from + arm * (elbow - from).dot(arm)
	var out := elbow - middle
	if out.length() < 0.005:   # (stretched out)
		return
	var now := _elbows[i].go(_chest.basis, arm, out, _elbow_follows(i, what), delta, _fresh)
	elbow = middle + now * out.length()
	_put(4 + i * 2, BodyArm.limb(from, elbow, now, 1.0))
	_put(5 + i * 2, BodyArm.limb(elbow, hand.origin, hand.basis.z, 1.0))


## The way his elbow points: his left one goes out to his side when his arm lies along the way it should bend.
func _elbow_out(i: int, at: Vector3, way: Vector3) -> Vector3:
	if i == 0:
		return way
	var along := absf((at - _shoulder(1)).normalized().dot(way.normalized()))
	return way.normalized().lerp(_chest.basis * ELBOW_OUT, smoothstep(0.6, 0.95, along))


func _elbow_follows(i: int, what: StringName) -> float:
	return ELBOW_FOLLOWS.y if what == &"punch" or i == 0 and (_cuts or _doing.blade != null) else ELBOW_FOLLOWS.x


## His fist round a handle that runs along the grip's X, his wrist on the side of it where his elbow is. It goes round it like his joints do, and it leans in
## his fist where the handle points at his elbow. (WholeBody's way looks for the best place anew each time: with the handle in line with his arm, that one
## jumps from side to side.)
func _round_the_handle(grip: Transform3D, way: Vector3, delta: float) -> Basis:
	var x := grip.basis.x.normalized()
	var to := _elbow_at(_shoulder(0), grip.origin, way, 0.0) - grip.origin
	var y := _fist.go(_chest.basis, x, to, _fist_follows(), delta, _fresh)
	var slant := atan2(to.dot(x), maxf(to.dot(y), 0.0))
	slant = signf(slant) * clampf(absf(slant) - deg_to_rad(BodyArm.SIDEWAYS) * 0.6, 0.0, SLANT)
	_slant[0] = _near(_slant[0], slant, _fist_follows(), delta)
	var z := x.cross(y)
	return Basis(x.rotated(z, -_slant[0]), y.rotated(z, -_slant[0]), z)

const FIST_FOLLOWS := 24.0   ## 1/s

func _fist_follows() -> float:
	return FIST_FOLLOWS

var _fist := Joint.new()


## (Round the arm the short way: the same place is a whole turn further too.)
func _best_elbow(i: int, from: Vector3, wrist: Vector3, way: Vector3, past: Callable, was := 0.0) -> Vector2:
	var best := super._best_elbow(i, from, wrist, way, past, wrapf(was, -PI, PI))
	best.x = was + wrapf(best.x - was, -PI, PI)
	return best


## His left hand on the edge he climbs over: he reaches out for it, and lets go once it's too far behind him (then: false).
func _on_the_edge(delta: float) -> bool:
	var at := figure.global_transform.affine_inverse() * (_doing.edge * Vector3(sided(-0.24), 0.0, -0.06))
	var from := _shoulder(1)
	var behind := (_turned * (at - from)).z
	_let_go = _let_go or behind > 0.38
	if _let_go or at.distance_to(from) > (1.6 if behind < 0.0 else REACH + 0.25):
		return false
	var up := _turned.inverse() * Vector3.UP
	var thumb := _turned.inverse() * Vector3.RIGHT
	var wrist := (up.cross(thumb) * -1.0 + (from - at).normalized() * 0.6).normalized()   # (behind his hand, and up toward his shoulder)
	_hang_launcher()
	_arm(1, Transform3D(Basis(thumb, wrist, thumb.cross(wrist)).orthonormalized(), at), &"open", false, Vector3(-0.9, -0.3, 0.3), &"edge", delta)
	_hand_k[1] = minf(_hand_k[1] + delta / 0.12, 1.0)   # (a climb is short: his hand is there at once)
	return true


func _left(delta: float) -> void:
	var s := _s
	_bring_launcher(delta)
	if s.lying:
		super._left(delta)
		return
	var busy := s.act == "punch" and s.act_t < s.act_length
	if not busy and _climbed < OVER_THE_EDGE and _on_the_edge(delta):
		return
	if busy or s.drinking:
		super._left(delta)
		return
	if held.visible and not s.rope is Vector3:
		var h := _model.friend_hand(true) as HandHold
		if h != null and h.is_visible_in_tree():
			super._left(delta)
			return
	var from := _shoulder(1)
	_reaches_for_hook(delta)
	var at := _left_hand()
	var way := _chest.basis * _now[BodyPose.LEFT_POINTS]
	var rest := Transform3D(_pointing(way.normalized()), _half() + _chest.basis * at)
	if _out <= 0.0:
		_hold_nothing(rest, delta)
		return
	_hold_launcher(rest.interpolate_with(Transform3D(_pointing(_at_hook), from + _at_hook * arm_out), smoothstep(0.0, 1.0, _holds_out)), delta)


func _reaches_for_hook(delta: float) -> void:
	if _s.rope is Vector3:   # the launcher held out at the hook
		var to := (figure.global_transform.affine_inverse() * (_s.rope as Vector3)) - _shoulder(1)
		_at_hook = to.normalized() if to.length() > 0.1 else Vector3.FORWARD
	_holds_out = move_toward(_holds_out, 1.0 if _s.rope is Vector3 else 0.0, delta / (0.06 if _s.rope is Vector3 else 0.16)) if not _fresh else float(_s.rope is Vector3)


## Where his left hand is, seen from his chest: his steps swing it.
func _left_hand() -> Vector3:
	var at := _now[BodyPose.LEFT_AT] + Vector3(-0.02 * absf(_sway), 0.05 * maxf(_sway, 0.0) - 0.05 * maxf(-_sway, 0.0), -0.26 * maxf(_sway, 0.0) + 0.13 * maxf(-_sway, 0.0))
	var to_hand := at - _chest.basis.inverse() * (_shoulder(1) - _half())
	var folds := maxf(ARM_FOLDED - to_hand.length(), 0.0) / ARM_FOLDED
	return at + Vector3(-1.0, -0.6, 0.0).normalized() * ARM_FOLDED * folds * folds * (3.0 - 2.0 * folds)   # (from behind him to in front of him his hand goes round his shoulder, not through it)


const ARM_FOLDED := 0.28          ## metres from his shoulder to his hand: nearer his arm doesn't fold
var _at_hook := Vector3.FORWARD   ## the way to the hook, from his shoulder
var _holds_out := 0.0             ## 0..1: he holds the launcher out at it


## The hook's launcher is only there while he uses it (the user, 2026-12-25: "the default should be to hold nothing in the left hand. the grappler should appear
## and disappear upon use"): it pops into his hand, a little too big at first, and shrinks away once his arm is back.
func _bring_launcher(delta: float) -> void:
	var used := _s.rope is Vector3
	_out = move_toward(_out, float(used), delta / (COMES if used else GOES)) if not _fresh else float(used)
	launcher.visible = _out > 0.0
	var k := _out - 1.0
	launcher_there = maxf(1.0 + 2.7 * k * k * k + 1.7 * k * k if used else smoothstep(0.0, 0.45, _out), 0.05)

const COMES := 0.10            ## seconds till it's there
const GOES := 0.28             ## ... and till it's gone
var _out := 0.0                ## 0..1: it's there


## His left hand with nothing in it: where the launcher would be, open.
func _hold_nothing(rest: Transform3D, delta: float) -> void:
	_hold_launcher(rest, delta, &"open")


## Pointing `way`, upright; straight up or down its top goes over ahead of him, bit by bit: his hand never flips.
func _pointing(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP.lerp(_chest.basis * Vector3.FORWARD * -signf(way.y), smoothstep(0.75, 0.98, absf(way.y))))
