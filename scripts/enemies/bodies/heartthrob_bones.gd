class_name HeartthrobBones
extends Node
## A dead Heartthrob: its ribs come off, its bones clatter on the floor, and its heart falls out and beats on there, slower and slower, till it stops. You kick what
## lies there by running through it, and its heart squirts, whatever you do to it. Punched, it flies whole and goes to pieces on the first thing it hits; its own
## heart sent back throws its bones all over the place. How much of all that: HeartthrobRig, "Dying". It hangs on the dead body, and goes with it.

const FINDS := 2.5           ## its dead body is there within this (seconds), or there is none
const ONE_BY_ONE := 0.05     ## its pieces come off this far apart (seconds)
const WHOLE := 0.9           ## punched, it flies in one piece this long at most (seconds)
const HARD := 2.5            ## a bone that's stopped by more than this clatters (m/s)
const REACH := 0.75          ## you kick what's this near your feet (metres)
const RUNS := 3.0            ## ...if you go this fast at least (m/s)
const AGAIN := 0.35          ## the same one again after this (seconds)
const DEAD := Color(0.035, 0.012, 0.05)   ## its heart goes this dark as it dies (a live one, thrown, goes pale)
const ORDER := ["RibsR", "Heart", "RibsL", "LegR", "LegL"]

static var _clattered := 0   # when a bone was last heard, of any of them (milliseconds)

var beats := 0               ## so often its heart has beaten since it died
var _rig_says := {}          # what its rig is set to (HeartthrobRig, "Dying" and "Sounds")
var _id := 0
var _dead: DeadBody
var _how := &""              # what killed it: &"cut", &"thrown", &"torn" (it's in pieces already), &"blown" (its own heart), or &""
var _from := Vector3.ZERO    # where that was
var _t := 0.0
var _off_in := INF           # seconds until the next piece comes off
var _loose := false          # all of it is in pieces
var _went := {}              # DeadPiece -> how fast it went a step ago
var _wait := {}              # DeadPiece -> seconds until it can be kicked, or squirt, again
var _pulse := 0.6
var _flat := 0.0             # you stood on its heart: how flat it is
var _still := false          # it has beaten its last
var _fell := 0.0             # how fast you came down a step ago


## Looks after what `hit` leaves of `f`.
static func watch(rig: HeartthrobRig, f: Fighter, hit: HitInfo) -> void:
	var b := HeartthrobBones.new()
	b.name = "Bones"
	b.process_physics_priority = 3   # (after its dead body's own step)
	for what: String in ["apart_speed", "blown_speed", "beats_on", "kicks", "squirts", "beat", "squirt", "clatter"]:
		b._rig_says[what] = rig.get(what)
	b._id = f.get_instance_id()
	if hit != null:
		b._from = hit.at
		if hit.cut != null:
			b._how = &"cut"
		elif hit.throws != Vector3.ZERO:
			b._how = &"thrown"
		elif hit.has("explosive"):
			b._how = &"torn"
		elif hit.kind == &"parry":
			b._how = &"blown"
	Fx.world().add_child(b)


func _physics_process(delta: float) -> void:
	_t += delta
	if _dead == null:
		_finds_its_body()
		return
	if not _loose:
		_comes_apart(delta)
	var you := Players.local()
	for p: DeadPiece in _dead.pieces.duplicate():
		if p.freeze or p.is_queued_for_deletion():
			_went.erase(p)
			continue
		_wait[p] = maxf(_wait.get(p, 0.0) - delta, 0.0)
		var was: Vector3 = _went.get(p, p.linear_velocity)
		var jolt := (p.linear_velocity - was).length()
		if p.called == "Heart":
			if jolt > 4.0 and p.get_contact_count() == 0 and _wait[p] <= 0.0:   # (you hit it)
				_squirts(p, was - p.linear_velocity, 1.0)
		elif jolt > HARD and p.get_contact_count() > 0:
			_clatters(p, jolt)
		if you != null:
			_kicked(p, you)
		_went[p] = p.linear_velocity
	_fell = you.velocity.y if you != null else 0.0
	_heart(delta)


func _finds_its_body() -> void:
	var it := DeadBodies.all.find_custom(func(b: DeadBody) -> bool: return b.was_alive == _id)
	if it >= 0:
		_dead = DeadBodies.all[it]
		reparent.call_deferred(_dead)
		_t = 0.0
		_off_in = WHOLE if _how == &"thrown" else 0.0
	elif _t > FINDS:
		queue_free()


# Piece by piece, but all at once when its own heart blows it up. (Cut: once the halves are let go. Punched: once it hits something.)
func _comes_apart(delta: float) -> void:
	if _dead.first.freeze:
		return
	if _how == &"thrown" and _off_in > 0.0 and _dead.first.get_contact_count() > 0 and _t > 0.1:
		_off_in = 0.0
	_off_in -= delta
	while _off_in <= 0.0 and not _loose:
		_off_in += 0.0 if _how == &"blown" or _how == &"thrown" else ONE_BY_ONE
		_loose = _how == &"torn" or not _next_comes_off()


# The next one that still hangs on it. False: there is none.
func _next_comes_off() -> bool:
	for called: String in ORDER:
		for p in _dead.pieces:
			if p.called != called or p.on == null:
				continue
			var out := p.middle() - _dead.first.middle()
			out.y = 0.0
			out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
			var v := p.linear_velocity + (out + Vector3(randfn(0.0, 0.25), randf_range(0.2, 0.9), randfn(0.0, 0.25))) * float(_rig_says["apart_speed"])
			if _how == &"blown":
				var away := (p.middle() - _from).normalized() + Vector3.UP * 0.55 + Vector3(randfn(0.0, 0.3), randfn(0.0, 0.2), randfn(0.0, 0.3))
				v = away * float(_rig_says["blown_speed"]) * randf_range(0.7, 1.25)
			p.thick = minf(p.thick, 0.07)   # (bones: only a small torn end)
			_dead.loses(called, v, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (4.0 + v.length()))
			return true
	return false


# You run through what lies there: off it goes. You come down on its heart: flat.
func _kicked(p: DeadPiece, you: Player) -> void:
	if float(_rig_says["kicks"]) <= 0.0 or _wait[p] > 0.0 or p.on != null:
		return
	var off := p.middle() - you.global_position
	if absf(off.y) > 0.8 or Vector2(off.x, off.z).length() > REACH:
		return
	if p.called == "Heart" and _fell < -6.0 and you.is_on_floor():
		_wait[p] = AGAIN
		_flat = 1.0
		_squirts(p, Vector3.UP, 1.6)
		return
	var v := Vector3(you.velocity.x, 0.0, you.velocity.z)
	if v.length() < RUNS or v.dot(off) < 0.0:
		return
	v = v * randf_range(0.8, 1.15) + Vector3.UP * randf_range(2.5, 4.5) + Vector3(randfn(0.0, 1.0), 0.0, randfn(0.0, 1.0))
	_dead.push(p, v * float(_rig_says["kicks"]) - p.linear_velocity, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 14.0)
	if p.called == "Heart":
		_squirts(p, v, 0.8)
	else:
		_clatters(p, 9.0)
	_wait[p] = AGAIN


# It beats on, slower and slower, with one last one when you think it's over.
func _heart(delta: float) -> void:
	var lasts := float(_rig_says["beats_on"])
	var left := 1.0 - _t / lasts if lasts > 0.0 else 0.0
	var before := _pulse
	_pulse += delta * lerpf(0.42, 1.9, maxf(left, 0.0)) if left > 0.0 or _pulse < 1.0 else 0.0
	_flat = maxf(_flat - delta * 1.5, 0.0)
	var over := left <= 0.0 and _pulse >= 1.0 and _flat <= 0.0
	if over and _still:
		return
	_still = over
	var beaten := _pulse >= 1.0 and left > 0.0
	if beaten:
		_pulse -= 1.0
		beats += 1
	var thump := HeartthrobRig.beat_of(_pulse) * lerpf(0.6, 1.0, maxf(left, 0.0))
	var knocks := before < 0.1 and _pulse >= 0.1
	for p in _dead.pieces:
		if p.called != "Heart" or p.freeze or p.cutting:
			continue
		if knocks:
			_knocks(p, maxf(left, 0.0))
		_shapes(p, thump)
		for s in p.skins:
			s.set_instance_shader_parameter(&"over", Color(DEAD, lerpf(0.8, 0.5, maxf(left, 0.0))))


# One beat of it: heard, a little blood, and it jumps where it lies.
func _knocks(p: DeadPiece, left: float) -> void:
	Sfx.play_def(_rig_says["beat"], p.middle(), 0.35 + 0.5 * left, 0.75 + 0.2 * left)
	if _dead.bleeds > 0.0:
		Fx.bleed(p.middle(), p.global_basis.y + Vector3.UP * 0.6, roundi(5 * _dead.bleeds) + 1, 2.0 + 2.5 * left, _dead.blood_is, 0.25)
	if p.get_contact_count() > 0 or p.sleeping:
		_dead.push(p, Vector3(randfn(0.0, 0.35), 0.7 + 0.8 * left, randfn(0.0, 0.35)), Vector3(randfn(0.0, 1.5), randfn(0.0, 1.5), randfn(0.0, 1.5)))


# Swollen with the beat, flat under your feet.
func _shapes(p: DeadPiece, thump: float) -> void:
	var up := (p.global_basis.inverse() * Vector3.UP).normalized()
	var wide := (1.0 + 0.17 * thump) * (1.0 + 0.4 * _flat)
	var tall := (1.0 + 0.17 * thump) * (1.0 - 0.7 * _flat)
	var made := Basis(Vector3(wide, 0, 0) + up * up.x * (tall - wide), Vector3(0, wide, 0) + up * up.y * (tall - wide), Vector3(0, 0, wide) + up * up.z * (tall - wide))
	var mid := p.box.get_center()
	for s in p.skins:
		if not p.rest.has(s):
			p.rest[s] = s.transform
		s.transform = Transform3D(made, mid - made * mid - up * 0.15 * _flat) * (p.rest[s] as Transform3D)


func _squirts(p: DeadPiece, way: Vector3, much: float) -> void:
	_wait[p] = AGAIN
	if _dead.bleeds > 0.0:
		Fx.bleed(p.middle(), way.normalized() + Vector3.UP * 0.5, roundi(int(_rig_says["squirts"]) * much), 8.0, _dead.blood_is, 0.45, 1.2)
	Sfx.play_def(_rig_says["squirt"], p.middle(), 0.9, randf_range(0.9, 1.15))


func _clatters(p: DeadPiece, hard: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _clattered < 35 or _wait.get(p, 0.0) > AGAIN - 0.05:
		return
	_clattered = now
	Sfx.play_def(_rig_says["clatter"], p.middle(), clampf(hard / 9.0, 0.25, 1.0), randf_range(0.8, 1.35) * (0.8 if p.trunk else 1.0))
