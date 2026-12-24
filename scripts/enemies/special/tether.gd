class_name Tether
extends Node3D
## A cord from one fighter to another of its side (docs/boss_kit.md, "What an enemy is made of"): a child named "Tether",
## put where the cord leaves its body. The fighter with it flies over the others, tied to one of
## them at a time, and the cord always pulls:
##   its leap misses you   -> a moment later the cord drags it out of your reach
##   you throw it up       -> nothing to hold on to: it's reeled into this one, both fall, open
##   you parry it or knock it down -> the cord snaps, and takes a while to come back
## None of the others left = this one drops to the floor and lies there.

signal corded(who: Fighter)    ## it tied itself to this one
signal dragged(who: Fighter)   ## the cord pulled this one out of your reach
signal snapped(who: Fighter)   ## you broke the cord (a parry, a knock-down)
signal crashed(who: Fighter)   ## you threw this one up and it was reeled in: both fell

enum Cord { NONE, LOOSE, TIGHTENING, REELING }

@export_group("The drag")
## After a leap that missed you, the cord waits this long (seconds) before it drags its enemy away:
## your chance for a quick hit. More = easier to punish; 0 = it's gone at once (feels unfair).
@export_range(0.0, 2.0, 0.05) var drag_delay := 0.35
## How far it drags it away from you (metres). More = your opening is really gone; 0 = it never drags.
@export_range(0.0, 15.0, 0.5) var drag_distance := 5.0

@export_group("The crash")
## How long after you throw the corded one up the cord starts reeling it in (seconds). More = you
## see it hang in the air first; less = it's snatched away at once.
@export_range(0.0, 1.0, 0.02) var reel_delay := 0.14
## How fast it's reeled in (metres per second). More = a hard, sudden crash.
@export_range(2.0, 40.0, 0.5) var reel_speed := 15.0
## It has to be thrown up at least this fast (metres per second) to count. Less = small knocks set
## it off too.
@export_range(0.0, 15.0, 0.5) var reel_from := 2.5
## How long both lie open after the crash (seconds). More = a bigger reward.
@export_range(0.0, 8.0, 0.1) var crash_down := 2.5
## Damage the crash does to the one that was reeled in.
@export_range(0.0, 50.0, 0.5, "or_greater") var crash_damage := 3.5

@export_group("The cord")
## How long until it ties a new cord after the last one is gone (snapped, crashed, its enemy dead),
## in seconds. More = longer to breathe.
@export_range(0.0, 20.0, 0.5) var cord_rest := 4.0
## It looks for others to tie itself to within this many metres.
@export var reach := 45.0
## It hovers this far behind them, seen from you (metres). More = harder to get under.
@export var hover_back := 2.0

@export_group("Look and sound")
## The part of its body that spins while the cord pulls.
@export var drum: NodePath
## The cord's colour.
@export var color := Color(0.66, 0.32, 1.0)
## How thick the cord is while it hangs loose (metres).
@export var thin := 0.045
## How thick it is while it pulls (metres). More = easier to see which one is being pulled.
@export var thick := 0.11
## A low hum while it's up there, played again every hum_every seconds.
@export var hum: SoundDef
@export var hum_every := 0.9   ## (seconds between two hums: less = they overlap more)
## The clunk as the cord goes tight and drags: your opening is over.
@export var tight_sound: SoundDef
## The whine as it reels one in.
@export var reel_sound: SoundDef
## The two of them crashing together.
@export var crash_sound: SoundDef
## How the ring of the crash looks, its own (a RingLook file). Empty: the plain one.
@export var crash_ring: RingLook
## The cord snapping.
@export var snap_sound: SoundDef

const PIECES := 10        ## the cord is drawn as this many straight bits (it sags when loose)
const SAG := 0.9          ## how far it hangs through when loose (metres)
const TOUCH := 1.7        ## this close (metres, middle to middle) the reeled one crashes into it
const APART := 1.2        ## they bounce this far (metres) off each other as they crash
const REEL_LIMIT := 1.5   ## something in the way: it gives up reeling after this long (seconds)
const LONELY_DOWN := 3600.0   ## nobody left to tie to: it lies there (until someone comes)
const CORD_MATERIAL := preload("res://assets/materials/fx/cord.tres")

var cord := Cord.NONE
var on: Fighter              ## the one it's tied to, or null
var lonely := false          ## nobody left: it dropped

var _f: Fighter
var _rest := 0.0
var _t := 0.0                ## seconds in this state of the cord
var _leapt := false          ## the corded one left the ground in the attack it's doing
var _hum_in := 0.0
var _mat: StandardMaterial3D
var _bits: Array[MeshInstance3D] = []
var _tight := 0.0            ## how tight it looks (0 = loose, 1 = pulling)
var _pull_show := 0.0        ## seconds it still looks tight after a drag
var _told_pull := false      # (online, a friend's) it was pulling when last told: the same again is no new pull


func _ready() -> void:
	_f = get_parent() as Fighter
	_mat = CORD_MATERIAL.duplicate() as StandardMaterial3D
	var m := CylinderMesh.new()
	m.top_radius = 0.5
	m.bottom_radius = 0.5
	m.height = 1.0
	m.radial_segments = 6
	m.rings = 1
	m.material = _mat
	for i in PIECES:
		var b := MeshInstance3D.new()
		b.mesh = m
		b.top_level = true
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (set every frame)
		b.visible = false
		add_child(b)
		_bits.append(b)


func _exit_tree() -> void:
	_let_go()


## The others it could tie itself to: alive, near, with no cord of their own to give.
func others() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for o in Fighters.near(_f.global_position, reach):
		if _has_use(o):
			out.append(o)
	return out


# (Not one of its own kind, and not one that never attacks.)
func _has_use(o: Fighter) -> bool:
	return o != _f and o.tether == null and not o.def.moves.is_empty()


# None of those (the same question every tick: it stops at the first one it finds).
func _alone() -> bool:
	return not Fighters.any_near(_f.global_position, reach, _has_use)


## Is another one already tied to `who`?
static func tied(who: Fighter) -> bool:
	for f in Fighters.all():
		if f.tether != null and f.tether.on == who:
			return true
	return false


func _physics_process(delta: float) -> void:
	if _f == null or _f.health == null:
		return
	if _f.health.is_dead:
		_let_go()
		return
	_t += delta
	_rest -= delta
	_pull_show -= delta
	if (on != null or cord != Cord.NONE) and (not is_instance_valid(on) or on.health.is_dead):   # (one that was taken away counts as null)
		_let_go()
	if _f.strings != null:   # (online, a friend's game runs it: shows() says who it holds)
		_hum(delta)
		return
	if _f.situation == &"idle" or _f.situation == &"home":
		_let_go()
		return
	_check_lonely()
	if _f.is_down():
		_let_go()
		return
	_hum(delta)
	if _f.situation != &"fight":   # (frozen, thrown: it can't pull now)
		if cord != Cord.NONE:
			_set_cord(Cord.LOOSE)
		return
	match cord:
		Cord.NONE:
			if _rest <= 0.0:
				_tie(_pick())
		Cord.LOOSE:
			_watch()
		Cord.TIGHTENING:
			if not _missed():   # (it hit you after all, or something else took over)
				_set_cord(Cord.LOOSE)
			elif _t >= drag_delay:
				_drag()
		Cord.REELING:
			_reel()


## The one that's next to attack: one attacking now, else the one that has waited longest.
func _pick() -> Fighter:
	var best: Fighter = null
	var best_score := -INF
	for o in others():
		if not o.fighting() or tied(o):
			continue
		var s := 1000.0 if o.situation == &"move" and o.move != null and o.move.is_attack() else o.waited()
		if o.strings != null:   # (a friend's game runs that one, it can't be pulled from here: only when there's no other)
			s -= 100000.0
		if s > best_score:
			best_score = s
			best = o
	return best


func _tie(who: Fighter) -> void:
	if who == null:
		return
	_hold(who)
	_leapt = false
	_set_cord(Cord.LOOSE)
	corded.emit(on)


# The one on the cord (null: nobody).
func _hold(who: Fighter) -> void:
	if on != null and is_instance_valid(on) and on.knocked_down.is_connected(_on_knocked):
		on.knocked_down.disconnect(_on_knocked)
		on.thrown_up.disconnect(_on_thrown)
	on = who
	if on != null:
		on.knocked_down.connect(_on_knocked)
		on.thrown_up.connect(_on_thrown)


func _let_go() -> void:
	if cord != Cord.NONE:
		_rest = cord_rest
	_hold(null)
	_set_cord(Cord.NONE)


func _set_cord(c: Cord) -> void:
	if cord != c:
		cord = c
		_t = 0.0


## Waiting for its leap to miss.
func _watch() -> void:
	if on.strings != null:
		return
	if on.move == null or not on.move.is_attack():
		_leapt = false
	elif on.leaping():
		_leapt = true
	elif _missed() and drag_distance > 0.0:
		_set_cord(Cord.TIGHTENING)


## It leapt, came down, and never touched you.
func _missed() -> bool:
	return _leapt and on.situation == &"move" and on.move != null and on.move.is_attack() \
		and on.stage == Fighter.Stage.RECOVER and not on.touched()


## Away from you, and toward this one as far as that still is away.
func _drag() -> void:
	var away := _flat(on.global_position - on.target.global_position) if on.target != null else Vector3.ZERO
	var way := away + _flat(_f.global_position - on.global_position) * 0.7
	on.push.drag(way if way.length() > 0.1 else away, drag_distance)
	_leapt = false
	_pull_show = 0.6
	Sfx.play_def(tight_sound, on.global_position + Vector3.UP)
	_set_cord(Cord.LOOSE)
	dragged.emit(on)


static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.01 else Vector3.ZERO


## Something of yours threw it up at `v` m/s: the cord has it now.
func _on_thrown(v: float) -> void:
	if v < reel_from or _f.strings != null or _f.situation != &"fight" or _f.health.is_dead or cord == Cord.REELING:
		return
	_set_cord(Cord.REELING)


func _reel() -> void:
	if _t < reel_delay:
		return
	if _t - get_physics_process_delta_time() < reel_delay:   # (the first tick of it)
		on.grabbed(REEL_LIMIT)
		Sfx.play_def(reel_sound, _f.global_position)
	var gap := Combat.center(_f) - Combat.center(on)
	if gap.length() <= TOUCH:
		_crash()
	elif _t > reel_delay + REEL_LIMIT:   # (stuck under a roof: it falls back down)
		_let_go()
	else:
		on.push.tow(gap.normalized() * reel_speed)


func _crash() -> void:
	var who := on
	var at := (Combat.center(_f) + Combat.center(who)) * 0.5
	_let_go()
	Fx.hitstop(0.08)
	Fx.shockwave(at, 3.0, color, crash_ring)
	Fx.word(at, "CRASH", color)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		Fx.shake(0.4 * clampf(1.0 - cam.global_position.distance_to(at) / 20.0, 0.0, 1.0))
	Sfx.play_def(crash_sound, at)
	if crash_damage > 0.0:
		var h := HitInfo.make(crash_damage, Vector3.ZERO, "crash", 0, PackedStringArray(["crash"]))
		h.kind = &"hit"
		h.posture = 0.0
		h.at = who.global_position + Vector3.UP * 0.1   # (its feet: a plain part, never its weak spot)
		h.soft = true
		h.by = who.target
		who.receive_hit(h)
	who.fall_open(crash_down)
	_f.fall_open(crash_down)
	var to_you := _flat(who.target.global_position - who.global_position) if who.target != null else Vector3.ZERO
	if to_you == Vector3.ZERO:
		to_you = -_flat(_f.global_basis.z)
	who.push.drag(to_you, APART)   # (they fall side by side, not one on top of the other: the one it reeled in nearer to you)
	_f.push.drag(-to_you, APART)
	crashed.emit(who)


func _on_knocked(_time: float) -> void:
	if _f.strings != null:
		return
	var who := on
	Sfx.play_def(snap_sound, (Combat.center(_f) + Combat.center(who)) * 0.5)
	_let_go()
	snapped.emit(who)


## Nobody left to tie to: down it goes. Somebody came: up again.
func _check_lonely() -> void:
	var alone := _alone()
	if alone and (_f.situation == &"fight" or (_f.is_down() and not lonely)):
		lonely = true
		_f.fall_open(LONELY_DOWN)
	elif lonely and not alone:
		lonely = false
		_f.get_up()


# ---------------------------------------------------------------- where it flies

## Over the others (over the one it's tied to, more), a little behind them as you see them. Its
## mover adds its height. (Fighter: between attacks.)
func fly(delta: float) -> void:
	var sum := Vector3.ZERO
	var n := 0.0
	var low := INF
	for o in others():
		if not o.fighting():
			continue
		var w := 2.0 if o == on else 1.0
		sum += o.global_position * w
		n += w
		low = minf(low, o.global_position.y)
	if n <= 0.0:
		_f.hold(delta)
		return
	var mid := sum / n
	mid.y = low
	if _f.target != null:
		mid += _flat(mid - _f.target.global_position) * hover_back
	_f.walk(mid, _f.top_speed(_f.def.walk_speed), delta)


# ---------------------------------------------------------------- look and sound

func _hum(delta: float) -> void:
	_hum_in -= delta
	if _hum_in <= 0.0 and hum != null:
		_hum_in = maxf(hum_every, 0.2)
		Sfx.play_def(hum, _f.global_position)


## (Online, for the friends' games: FighterStrings) Who it holds, and how.
func tells() -> Array:
	return [on if is_instance_valid(on) else null, cord, _pull_show > 0.0]


func shows(what: Array) -> void:
	if what.size() < 3 or not what[1] is int or not what[2] is bool:
		return
	if what[0] as Fighter != on:
		_hold(what[0] as Fighter)
	_set_cord(clampi(int(what[1]), 0, Cord.REELING) as Cord if on != null else Cord.NONE)
	var pulls: bool = what[2] and not _told_pull
	_told_pull = what[2]
	if pulls:
		_pull_show = 0.6
		if on != null:
			Sfx.play_def(tight_sound, on.global_position + Vector3.UP)


## Is the cord pulling right now (tight and bright)?
func pulling() -> bool:
	return cord == Cord.REELING or _pull_show > 0.0


func _process(delta: float) -> void:
	var shown := on != null and is_instance_valid(on) and cord != Cord.NONE and not _f.health.is_dead
	for b in _bits:
		b.visible = shown
	var want := 0.0
	if pulling():
		want = 1.0
	elif cord == Cord.TIGHTENING:   # (it goes tight as your opening runs out)
		want = 0.7 * clampf(_t / maxf(drag_delay, 0.01), 0.0, 1.0)
	_tight = move_toward(_tight, want, delta * 12.0)
	var d := get_node_or_null(drum) as Node3D
	if d != null and _tight > 0.0:
		d.rotate_object_local(Vector3.RIGHT, _tight * delta * 22.0)
	if not shown:
		return
	var a := get_global_transform_interpolated().origin
	var c := on.get_hit_capsule()
	var spot := on.get_weak_spot()
	var lag := on.get_global_transform_interpolated().origin - on.global_position
	var e: Vector3 = (spot[0] if not spot.is_empty() else (c[0] + c[1]) * 0.5) + lag
	var w := lerpf(thin, thick, _tight)
	var prev := a
	for i in PIECES:
		var k := float(i + 1) / PIECES
		var p := a.lerp(e, k) + Vector3.DOWN * SAG * (1.0 - _tight) * 4.0 * k * (1.0 - k)
		_lay(_bits[i], prev, p, w)
		prev = p
	_mat.albedo_color = Color(color, lerpf(0.75, 1.0, _tight))
	_mat.emission = color
	_mat.emission_energy_multiplier = lerpf(1.4, 6.0, _tight)


## One straight bit of it, from `a` to `b`.
static func _lay(bit: MeshInstance3D, a: Vector3, b: Vector3, w: float) -> void:
	var y := b - a
	var l := y.length()
	if l < 0.001:
		bit.visible = false
		return
	y /= l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	bit.global_transform = Transform3D(Basis(x * w, y * l, x.cross(y) * w), (a + b) * 0.5)
