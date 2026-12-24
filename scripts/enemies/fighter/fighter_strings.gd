class_name FighterStrings
extends RefCounted
## Online, a fighter that a friend's game runs (Fighter.strings; null: this game runs it). It stands, moves and swings here as it does there
## (NetWatch's frames), it's after them, and nothing it does reaches you. Your hits do land on it: you see at once what they do, and the
## game that runs it is told (`tells`). NetWaves puts the strings on and takes them off again, in the middle of a fight too.
##
## What a part of it works out by itself (the Winch's cord, the Knock's place in the wall) it can't know here: such a part has tells(), what
## there is to know of it, and shows(what), and what happens to it once goes out by its signal `shown` and in again by show_it().

const STARTED_OVER := 0.1     ## its animation is this much earlier than it was (seconds): it began again
const HURT_AGAIN := 0.08      ## losing health within this many seconds is still the same hit
const CAUGHT := "caught winding up"   ## (a hit's tag) it was winding an attack up when a friend hit it
const TOUGH := 0.01           ## a friend's hits leave it this much till their game says it's dead

var f: Fighter
var now: Callable             ## -> how it is there at this moment: a frame ([]: nothing has come yet)
var who: Callable             ## -> the friend it's after, as you see them (null: they aren't here)
var tells: Callable           ## (hit, result): what you did to it

var flies := false
var _said := false            # something of it has come
var _names: PackedStringArray
var _shown := &""             # the animation it shows now...
var _so_far := 0.0            # ...and how far that is, seconds


## From now on another game runs it. What it was doing is over here: it goes on there.
static func put_on(on: Fighter, now_: Callable, who_: Callable, tells_: Callable) -> FighterStrings:
	var s := FighterStrings.new()
	s.f = on
	s.now = now_
	s.who = who_
	s.tells = tells_
	on.cancel_move()
	on.leave_spot()
	on.push.stop()
	on.velocity = Vector3.ZERO
	on.parry_window.goes_dark()
	Fighters.release(on)
	s._names = NetWatch.names_of(on)
	if on._anim != null:
		on._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	on.strings = s
	return s


## This game runs it from now on, and it's after you: it goes on from where it stands.
func take_off() -> void:
	f.strings = null
	_plays_by_itself()
	f.cancel_move()
	f.push.stop()
	f.velocity = Vector3.ZERO
	f._down = false   # (it lay open: it's on its feet again)
	f._flinch_left = 0.0
	f.stand_pose()
	f.target = Players.nearest_target(f.global_position)
	f.home = f.global_position
	f._met = true
	if f.situation != &"fight":
		f.back_to_it()
	Fighters.music_check()


func _plays_by_itself() -> void:
	if f._anim != null:
		f._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS


# ---------------------------------------------------------------- as it is there

## Its tick, in place of its own.
func tick(delta: float) -> void:
	f.clock += delta
	f.target = who.call()
	var s: Array = now.call()
	if s.is_empty():
		f.velocity = Vector3.ZERO
		return
	_comes_to_phase(int(s[NetWatch.PHASE]))
	_is_at(s[NetWatch.AT], float(s[NetWatch.YAW]), delta)
	flies = int(s[NetWatch.BITS]) & NetWatch.IN_THE_AIR != 0
	_lies_open(clampf(float(s[NetWatch.OPEN]), 0.0, 1.0))
	_does(s)
	_said = true


func _comes_to_phase(n: int) -> void:
	while f.phase < n and f.phase - 1 < f.def.phases.size():
		if f.def.phases[f.phase - 1] == null:
			f.phase += 1
		else:
			f.enter_phase(f.def.phases[f.phase - 1])


func _is_at(at: Vector3, yaw: float, delta: float) -> void:
	var jumps := not _said or f.global_position.distance_to(at) > NetTracks.SNAP_DISTANCE
	f.velocity = Vector3.ZERO if jumps else (at - f.global_position) / maxf(delta, 0.001)
	f.global_position = at
	f.rotation.y = yaw
	if jumps:
		f.reset_physics_interpolation()


func _lies_open(left: float) -> void:
	if left <= 0.0:
		f._down = false
		return
	if not f._down:
		f.knock_down(1.0)
	f._open_for = 1.0
	f._flinch_left = left


# What it's busy with, and its body as far into it as there.
func _does(s: Array) -> void:
	var anim := f._anim
	var n := int(s[NetWatch.SHOWS])
	var id := StringName(_names[n]) if n >= 0 and n < _names.size() else &""
	var to := minf(float(s[NetWatch.TIME]), anim.get_animation(id).length) if id != &"" else -1.0
	var bits := int(s[NetWatch.BITS])
	var busy := bits & NetWatch.MOVING != 0
	var ends := id != &"" and to >= anim.get_animation(id).length - 0.005
	if f.move != null and not busy and not (id == f.move.id and ends):   # (cut off)
		f.cancel_move()
		_shown = &""
	if busy and int(s[NetWatch.SWING]) != f.swing & 255 and f.move_by_id(id) != null:
		_begins(f.move_by_id(id), int(s[NetWatch.SWING]))
	elif id == &"" or to < 0.0:
		if _shown != &"":
			anim.stop()
			_shown = &""
	elif id != _shown or to < _so_far - STARTED_OVER:
		_plays(id)
	if f.move != null and f.stage == Fighter.Stage.NONE and (bits >> NetWatch.STAGE_BIT) & 3 != Fighter.Stage.NONE:
		f.stage = Fighter.Stage.TELL   # (no red and no glint: those tell you what's coming at YOU)
		Sfx.play_def(f.move.tell, f.global_position + Vector3.UP, 1.0, f.voice)
	if id != &"" and id == _shown and to > _so_far:
		anim.advance(to - _so_far + (0.001 if ends else 0.0))   # (its last moment too)
		_so_far = to
	_is_in(Fighter.SITUATIONS[clampi(int(s[NetWatch.DOES]), 0, Fighter.SITUATIONS.size() - 1)])


func _is_in(situation: StringName) -> void:
	if situation == f.situation or situation == &"dead" or situation == &"move" or f.move != null:   # (a move is one here as long as its animation lasts; its death says so itself)
		return
	_wakes()
	f._go(situation)
	Fighters.music_check()


func _begins(m: MoveDef, n: int) -> void:
	_wakes()
	f._begin_move(m)
	f.swing = n
	f._go(&"move")
	_plays(m.id)
	f.move_started.emit(m.id)


func _wakes() -> void:
	if f.situation != &"idle":
		return
	f._met = true
	f._go(&"fight")
	Fighters.music_check()
	f.noticed.emit()


func _plays(id: StringName) -> void:
	f._anim.stop()
	f._anim.speed_scale = 1.0
	f._anim.play(id)
	f._anim.advance(0.0)
	_shown = id
	_so_far = 0.0


## Its animation says its blow falls (Fighter.strike_on): the sound of it, and it hurts nobody here.
func strikes() -> void:
	if f.move == null:
		return
	if f.stage != Fighter.Stage.STRIKE:
		Sfx.play_def(f.move.swing, f.global_position + Vector3.UP, 1.0, f.voice)
	f.stage = Fighter.Stage.STRIKE


# ---------------------------------------------------------------- your hits, and theirs

## You hit it: all you see and feel of that is as ever, and their game hears of it.
func hit(h: HitInfo) -> HitResult:
	if f.stage == Fighter.Stage.TELL and f.move != null and f.move.is_attack():
		h.tags = h.tags + PackedStringArray([CAUGHT])   # (as you saw it: there it may have let go by the time they hear)
	var r := f._land_hit(h)
	if r.borne:   # (another one took it, and that one's game hears of it)
		return r
	if r.damage > 0.0:
		tells.call(h, r)
	f.hit_taken.emit(h, r)   # (your healing, your style, its wounds; what its own parts do about a hit, they do there)
	return r


## It has this much health left there, less what of your hits is still on its way to them.
func has_left(health: float) -> void:
	if f.health.is_dead:
		return
	var left := maxf(health, TOUGH)
	var lost := f.health.health - left
	f.health.health = left
	if lost < 0.01:
		return
	if f.feel != null and Fx.now() - f.hurt_at > HURT_AGAIN:
		var by: Node3D = who.call()
		flinches_at(f, lost, f.global_position - by.global_position if by != null else -f.global_basis.z)
	f.hurt_at = Fx.now()


## Somebody else's hit, seen: its flash and its lean. (Never the freeze: that's for whoever hit it.)
static func flinches_at(it: Fighter, damage: float, way: Vector3) -> void:
	way.y = 0.0
	it.feel.hit_it(minf(damage, it.feel.big_hit * 0.9), way.normalized() if way.length() > 0.1 else -it.global_basis.z)


## It died there, by this hit (null: nobody's): the same death here.
func dies(h: HitInfo) -> void:
	if f.health.is_dead:
		return
	if h != null:
		f.death.remember(h)
	lets_go()
	f.health.health = 0.0
	f.health.is_dead = true
	f._die()


## It's dead here: what's left of its animations plays by itself.
func lets_go() -> void:
	_plays_by_itself()


## (The game that runs it) A friend's hit reached it. They saw `dealt` land; `kills`: they saw it die, so it does (`h` null: nobody knows of what).
static func lands(it: Fighter, h: HitInfo, dealt: float, kills: bool) -> void:
	if it.health.is_dead:
		return
	if h == null:
		h = HitInfo.make(dealt, -it.global_basis.z, "")
		h.at = it.body.chest()
	it.notice_if_idle()
	it.mover.lets_hit(it, h)   # (they saw it land; a slam digs it out of the ground)
	it.death.remember(h)
	if it.feel != null:
		flinches_at(it, dealt, h.from_dir)
	var r := HitResult.new()
	r.damage = maxf(dealt, it.health.health) if kills else dealt
	if kills:
		it.health.stops_at = Callable()
	r.killed = it.health.take_damage(r.damage, h.at)
	it.hurt_at = Fx.now()
	if not r.killed:
		it._after_hit(h, it.part_at(h.at), true, false, r)
	it.hit_taken.emit(h, r)


# ---------------------------------------------------------------- a hit, as it goes to another game

## A hit on `it` as plain values. Where it landed goes along as the place on its body: it may stand elsewhere there by now.
static func pack(it: Fighter, h: HitInfo) -> Array:
	var part := it.part_at(h.at)
	var on: Node3D = part if part != null else it
	var builds := {}
	for c: Variant in h.build:
		if c is Resource and (c as Resource).resource_path != "":
			builds[(c as Resource).resource_path] = float(h.build[c])
	var cut := []
	if h.cut != null:
		cut = [it.to_local(h.cut.plane.project(h.at)), h.cut.plane.normal, h.cut.travel, h.cut.color]
	return [h.amount, h.posture, h.tags, h.from_dir, it.parts.find(part), on.to_local(h.at), String(h.kind), Vector3(h.push, h.lift, h.pull), h.throws, h.soft, h.crit, h.source, builds, cut]


const _KINDS := [NetLink.NUMBER, NetLink.NUMBER, TYPE_PACKED_STRING_ARRAY, TYPE_VECTOR3, TYPE_INT, TYPE_VECTOR3, TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL, TYPE_STRING, TYPE_DICTIONARY, TYPE_ARRAY]

## The hit again, on `it` here, dealt by `by` (null: that isn't one).
static func unpack(it: Fighter, a: Array, by: Node3D) -> HitInfo:
	if not NetLink.fits(a, _KINDS):
		return null
	for v: Variant in a:
		if v is Vector3 and not (v as Vector3).is_finite():
			return null
	var part := it.parts[int(a[4])] if int(a[4]) >= 0 and int(a[4]) < it.parts.size() else null
	var on: Node3D = part if part != null else it
	var h := HitInfo.make(clampf(float(a[0]), 0.0, 100000.0), a[3], String(a[11]).left(60), 0, a[2])
	h.posture = clampf(float(a[1]), 0.0, 100000.0)
	h.at = on.to_global(a[5])
	h.kind = StringName(a[6])
	h.by = by
	h.push = clampf((a[7] as Vector3).x, 0.0, 200.0)
	h.lift = clampf((a[7] as Vector3).y, 0.0, 200.0)
	h.pull = clampf((a[7] as Vector3).z, 0.0, 200.0)
	h.throws = (a[8] as Vector3).limit_length(200.0)
	h.soft = a[9]
	h.crit = a[10]
	for path: Variant in a[12]:
		if path is String and (path as String).begins_with("res://resources/") and ResourceLoader.exists(path):
			var condition := BackgroundReader.here(path) as ConditionDef
			if condition != null:
				h.build[condition] = clampf(float(a[12][path]), 0.0, 1000.0)
	var c: Array = a[13]
	if NetLink.fits(c, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_COLOR]) and (c[0] as Vector3).is_finite() and (c[1] as Vector3).is_normalized() and (c[2] as Vector3).is_finite():
		h.cut = BladeCut.make(it.to_global(c[0]), c[1], c[2], c[3])
	return h
