class_name HeartthrobBomb
extends MeshInstance3D
## The heart a Heartthrob throws, as it flies and lies there (ShotDef.look): it rolls, beats faster and faster, swells and goes pale, and then its time is up,
## the same time after the throw wherever it is by then. Some fly at you, some come down in your way and beat there. Sent back it flies straight, bends after the
## ones you sent it at, and blows up in the middle of them.

## It blows at the latest after this many metres. (One of theirs never gets that far, its Life is over before: this is for one you sent back.)
@export_range(5.0, 300.0, 1.0) var goes_at_most := 60.0
## How big it looks: 1 = as it's drawn.
@export_range(0.3, 3.0, 0.05) var big := 1.15
## Beats per second as it leaves the ribs.
@export_range(0.5, 20.0, 0.5) var beats_first := 2.5
## Beats per second just before it blows. More = you feel better that it's about to.
@export_range(0.5, 30.0, 0.5) var beats_last := 14.0
## How much bigger it is just before it blows: 0.5 = half as big again.
@export_range(0.0, 2.0, 0.05) var swells := 0.45
## The colour it goes just before it blows.
@export var goes := Color(0.93, 0.86, 1.0)
## How wide the stain is it leaves, metres. 0 = none.
@export_range(0.0, 8.0, 0.1) var stain := 3.4
## So many drops fly out of it as it blows.
@export_range(0, 120) var drops := 34
## You this near to it as it blows, metres: you don't see its fire and its smoke, only the flash, the ring and the drops. In the middle of them you'd see nothing else.
## 0 = you always see them.
@export_range(0.0, 20.0, 0.5) var clear_view := 5.5
## One beat of it. It gets higher and faster toward the end.
@export var beat: SoundDef
@export_group("In your way")
## So many of them aren't thrown at you: they come down in your way, and lie there beating. 0.4 = four in ten, 0 = none, 1 = all.
@export_range(0.0, 1.0, 0.05) var in_your_way := 0.4
## You run: those lie where you'll be this many seconds after the throw. More = further ahead of you.
@export_range(0.0, 4.0, 0.1) var seconds_ahead := 1.5
## They lie this far before that place, on the side of the one that threw it, metres. You stand still: this far from your feet.
@export_range(0.0, 10.0, 0.1) var before_you := 2.0
@export_group("Sent back")
## Sent back it flies at least this fast, metres a second: one that only rolls about on the floor by then would creep back to them. (One you hit in the air is about this fast anyway.)
@export_range(0.0, 150.0, 1.0) var back_at_least := 42.0
## You send it back: it goes for the ones you aimed at if you're off by this much at most, degrees, and to where they'll be. 0 = it goes exactly where you aim.
@export_range(0.0, 90.0, 1.0) var finds_them := 35.0
## The same for one that lies on the floor. You look down at that and not at them, so it finds them further to the side, degrees.
@export_range(0.0, 180.0, 1.0) var finds_off_the_floor := 80.0
## On its way it bends after them, this many degrees a second. 0 = it doesn't.
@export_range(0.0, 720.0, 10.0) var bends := 150.0
## Sent back, it blows this near to one of them, metres, in the middle of the others there. 0 = only as it touches one.
@export_range(0.0, 10.0, 0.1) var near_them := 2.2

const OFTEN := 0.075         # its beats are heard this far apart at least (seconds)
const SOONEST := 0.4         # one thrown in your way takes this long to come down, at least (seconds)
const QUICKER := 0.6         # ...and this much of the time it would take at its own speed: it has to lie there before you come
const LYING := 0.27          # how high its middle is when it lies there (metres, as it's drawn)
const NEAR_FLOOR := 0.8      # sent back from this near to the floor it doesn't fly down into that (metres)
const UNSEEN := 0.05         # fire and smoke this faint aren't drawn at all

static var out := 0          ## so many of them fly or lie about now (not the ones you sent back)

var _shot: Shot
var _def: ShotDef            # its file, or what became of it as you sent it back
var _after: Node3D           # sent back: it goes for this one
var _middle := Vector3.INF   # ...and for the middle of those round it, where that will be
var _near := false           # it's so near to you that its fire would be in your eyes
var _pulse := 0.0
var _gone := 0.0             # metres so far
var _heard := 0.0
var _turned := Basis.IDENTITY
var _counts := false
var _blood := DeadBody.PLAIN  # what its Heartthrob bleeds: the stain and the drops are that colour (Blood in the Lab)


func _ready() -> void:
	set_physics_process(false)
	_shot = get_parent() as Shot
	if _shot == null:
		return
	set_physics_process(true)
	set_instance_shader_parameter(&"shift", randf() * 10.0)
	_def = _shot.def
	if _shot.shooter is Fighter:
		_blood = (_shot.shooter as Fighter).blood_color()
	_counts = true
	out += 1
	_shot.parried_shot.connect(_sent_back)
	if randf() < in_your_way and _shot.target_ok():
		_shot.velocity = _comes_down(_shot.target)


func _physics_process(delta: float) -> void:
	if _shot.ended:
		return
	if _shot.is_parried:
		_goes_for_them(delta)
	var v := _shot.velocity
	_gone += v.length() * delta
	if _shot.ended or _gone > goes_at_most:
		_shot.end(_shot.global_position, Vector3.ZERO, false)
		return
	if _shot.stayed and not _shot.is_parried:   # (lying there it has no longer than in the air)
		_shot.life = _def.life - _shot.age
	_keeps_your_eyes_clear()
	var near := clampf(_shot.age / _def.life, 0.0, 1.0)   # (how near its end is, 0..1)
	_beats(near, delta)
	var thump := HeartthrobRig.beat_of(_pulse)
	var size := big * (1.0 + swells * near * near) * (1.0 + (0.10 + 0.10 * near) * thump)
	if v.length() > 0.3:
		_turned = (Basis(Vector3.UP.cross(v).normalized() if absf(v.normalized().y) < 0.99 else Vector3.RIGHT, minf(v.length() / _def.radius, 22.0) * delta) * _turned).orthonormalized()
	global_basis = _turned * Basis.from_scale(Vector3.ONE * size)
	position = Vector3.UP * _off_the_floor(size)
	set_instance_shader_parameter(&"over", Color(goes, clampf(near * 1.5 - 0.65, 0.0, 0.85) * (0.55 + 0.45 * thump)))


func _beats(near: float, delta: float) -> void:
	_heard += delta
	_pulse += delta * lerpf(beats_first, beats_last, near * near)
	if _pulse < 1.0:
		return
	_pulse = fposmod(_pulse, 1.0)
	if _heard > OFTEN:
		_heard = 0.0
		Sfx.play_def(beat, global_position, 0.7 + 0.5 * near, 0.9 + 0.75 * near)


# A shot goes into the floor up to its middle before it bounces: what you see of it stays on top.
func _off_the_floor(size: float) -> float:
	var half := LYING * size
	var under := _shot.level_hit(_shot.global_position + Vector3.UP * 0.1, _shot.global_position + Vector3.DOWN * half)
	return maxf((under["position"] as Vector3).y + half - _shot.global_position.y, 0.0) if not under.is_empty() else 0.0


# How it has to fly to come to rest in your way: down to the floor there, less what it still bounces on.
func _comes_down(you: Node3D) -> Vector3:
	var from := _shot.global_position
	var lies := Foresight.over_floor(you, Foresight.at(you, seconds_ahead) if Foresight.speed(you) > 1.0 else you.global_position)
	var way := Vector3(lies.x - from.x, 0.0, lies.z - from.z)
	var far := maxf(way.length() - before_you, 1.0)
	var secs := maxf(far / _def.speed * QUICKER, SOONEST)
	var up := (lies.y - from.y) / secs + 0.5 * _def.gravity * secs
	var falls := _def.gravity * secs - up
	var rolls := 0.0   # (how far it bounces on, in seconds at its first speed)
	for i in range(1, _def.bounces + 1):
		var hops := falls * _def.bounce_keep
		falls = sqrt(hops * hops + 2.0 * _def.gravity * _def.radius)   # (it begins each hop its own radius over the floor: Shot)
		rolls += pow(_def.bounce_keep, i) * (hops + falls) / _def.gravity
	return way.normalized() * far / (secs + rolls) + Vector3.UP * up


# You're so near that you'd stand in its fire as it blows and see nothing but that: then there's none of it.
func _keeps_your_eyes_clear() -> void:
	var eye := get_viewport().get_camera_3d()
	var near := eye != null and _def.explosion != null and eye.global_position.distance_to(_shot.global_position) < clear_view
	if near == _near:
		return
	_near = near
	_shot.def = _def
	if near:
		_shot.def = _def.duplicate() as ShotDef
		var blast := _def.explosion.duplicate() as ExplosionLook
		blast.explosion_light *= blast.explosion_opacity / UNSEEN
		blast.explosion_opacity = UNSEEN
		_shot.def.explosion = blast


# Yours now: it doesn't bounce any more, it isn't one of theirs, and off it goes to the ones you aimed at.
func _sent_back() -> void:
	_gone = 0.0
	_uncount()
	_def = _def.duplicate() as ShotDef
	_def.bounces = 0
	_def.stays = ShotStay.Kind.NO
	_shot.def = _def
	_near = false
	var fast := maxf(_shot.velocity.length(), back_at_least)
	_shot.velocity = _shot.velocity.normalized() * fast
	var low := _shot.velocity.y < 0.0 and not _shot.level_hit(_shot.global_position, _shot.global_position + Vector3.DOWN * NEAR_FLOOR).is_empty()
	_after = _whom(finds_off_the_floor if low else finds_them)
	if _after != null:
		_middle = _where_they_will_be()
		_shot.velocity = _shot.global_position.direction_to(_middle) * fast
	elif low and _ahead(_shot.velocity) != Vector3.ZERO:
		_shot.velocity = _ahead(_shot.velocity) * fast   # (along the floor, not into it)


# That way, but neither up nor down.
static func _ahead(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z).normalized()


# The one nearest to where you aimed, off by `most` degrees at most (looking down at a heart, you aim at what's in front of you). Null: nobody is.
func _whom(most: float) -> Node3D:
	var at := _shot.global_position
	var level := _shot.velocity.y < 0.0
	var way := _ahead(_shot.velocity) if level else _shot.velocity.normalized()
	var best := cos(deg_to_rad(most)) if most > 0.0 else INF
	var found: Node3D = null
	for t: Node3D in Combat.enemies(get_tree()):
		var to := Combat.center(t) - at
		var straight := way.dot(_ahead(to) if level else to.normalized())
		if straight > best and Combat.can_hurt(t) and not Combat.level_between(_shot.get_world_3d().direct_space_state, at, Combat.center(t), t):
			best = straight
			found = t
	return found


# The middle of it and the others its blast gets with it, as it gets there.
func _where_they_will_be() -> Vector3:
	var at := Combat.center(_after)
	var sum := Vector3.ZERO
	var n := 0
	for t: Node3D in Combat.enemies(get_tree()):
		if t == _after or (Combat.center(t).distance_to(at) < _def.blast_radius and Combat.can_hurt(t)):
			sum += Combat.center(t) + (t as CharacterBody3D).velocity * _shot.global_position.distance_to(at) / maxf(_shot.velocity.length(), 1.0) if t is CharacterBody3D else Combat.center(t)
			n += 1
	return sum / n if n > 0 else at


# Sent back: it bends after them, and blows in the middle of them.
func _goes_for_them(delta: float) -> void:
	var at := _shot.global_position
	var v := _shot.velocity
	if _after != null and (not is_instance_valid(_after) or not _after.is_inside_tree() or not Combat.can_hurt(_after)):
		_after = null
	if _after != null:
		_middle = _where_they_will_be()
		var to := at.direction_to(_middle)
		var off := v.angle_to(to)
		if off > 0.001 and off < PI * 0.5:
			_shot.velocity = v.normalized().slerp(to, minf(deg_to_rad(bends) * delta / off, 1.0)) * v.length()
			v = _shot.velocity
	if _after != null and at.distance_to(_middle) > v.length() * delta and v.dot(_middle - at) > 0.0:   # (their middle is still ahead of it)
		return
	for t: Node3D in Combat.enemies(get_tree()):
		if Combat.center(t).distance_to(at) < near_them and Combat.can_hurt(t):
			_shot.end(at, Vector3.ZERO, true)
			return


func _uncount() -> void:
	if _counts:
		_counts = false
		out -= 1


# It blew up: drops of its blood, and a stain on whatever is under it (or behind it).
func _exit_tree() -> void:
	_uncount()
	if _shot == null or not _shot.ended:
		return
	var at := _shot.ended_at
	Fx.bleed(at, Vector3.UP, drops, 13.0, _blood, 0.9, 1.6)
	if stain <= 0.0:
		return
	for look: Vector3 in [Vector3.DOWN, _shot.velocity.normalized()]:
		var hit := Combat.level_hit(_shot.get_world_3d().direct_space_state, at + Vector3.UP * 0.3, at + look * 1.8)
		if not hit.is_empty():
			Fx.blood.splash.call_deferred(hit["position"], hit["normal"], stain, _blood, hit["collider"])
			return
