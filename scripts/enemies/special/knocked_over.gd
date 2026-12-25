class_name KnockedOver
extends Node
## Bowling: put this under a fighter, and sliding or dashing into it sends it flying, dead, the way you go; and whichever of its kind it flies into goes the same way,
## and so on. How it flies is its Punch kill (KillLook.punch); a fist or an explosion that sends one flying starts it too.

signal knocked(by_you: bool)

## Off: you slide and dash through it, and a dead one flies past it.
@export var enabled := true
@export_group("You into it")
## Sliding into it does it.
@export var by_sliding := true
## Dashing into it does it.
@export var by_dashing := true
## You have to be at least this fast, in metres per second. More = only a real slide does it.
@export_range(0.0, 60.0, 0.5) var from_speed := 7.0
## How near your middle has to pass its middle, in metres. More = you catch more of them, less = you have to hit it square on.
@export_range(0.1, 5.0, 0.05) var reach := 0.95
## It flies off this many times as fast as you go. More = it's gone at once, 1 = it flies along beside you.
@export_range(0.1, 5.0, 0.05) var faster := 1.3
@export_group("One of its kind into it")
## A dead one that flies into it knocks it over too. Off: only the ones you touch go.
@export var by_flying_ones := true
## That one has to go at least this fast, in metres per second. Less = a rolling one does it as well.
@export_range(0.0, 60.0, 0.5) var flying_from := 11.0
## How near it has to pass, middle to middle, in metres. More = a triangle of them goes down more surely.
@export_range(0.1, 5.0, 0.05) var touches := 1.1
## It flies off at this share of the speed of the one that hit it. 1 = just as fast, less = it dies down from one to the next.
@export_range(0.1, 3.0, 0.05) var passes_on := 0.92
@export_group("Off it flies")
## Never slower than this, in metres per second.
@export_range(0.0, 100.0, 0.5) var least := 15.0
## Never faster than this, in metres per second. (A dash is very fast.)
@export_range(1.0, 200.0, 0.5) var most := 38.0
## How much it goes to the side you touched it on: 0 = straight your way, more = they burst apart.
@export_range(0.0, 3.0, 0.05) var aside := 0.8
## The damage it takes. More than its health = it dies of it (alive, it's only shoved).
@export_range(0.0, 200.0, 0.5, "or_greater") var damage := 10.0
## The sound of it, each one that's hit.
@export var clack: SoundDef

const AGAIN := 0.4      # it lived: it isn't hit again for this long (seconds)
const FREEZES := 0.5    # you into a crowd of them: the game freezes on the first one, then not for this long (seconds)
const TALL := 1.7       # one that flies by this much over or under its middle misses it (metres)

static var _flying: Array = []   # the dead ones that fly now: [their kind, where, how fast]
static var _flying_at := -1
static var _froze := -100.0

var _f: Fighter
var _again := 0.0


func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, {enabled = [true]})
	for n: String in ["flying_from", "touches", "passes_on"]:
		out[n] = {enabled = [true], by_flying_ones = [true]}
	return out


func _ready() -> void:
	_f = get_parent() as Fighter
	set_physics_process(_f != null)


func _physics_process(delta: float) -> void:
	_again -= delta
	if not enabled or _again > 0.0 or _f.health.is_dead or _f.strings != null:
		return
	if not _you_into_it(delta) and by_flying_ones and DeadBodies.any():
		_one_flies_into_it()


## You slide or dash so fast now that touching it would send it flying. (It doesn't step out of your way then: MarchMover.)
func you_come() -> bool:
	var you := _f.target as Player if _f != null else null
	return enabled and you != null and ((by_sliding and you.sliding) or (by_dashing and you.is_dashing())) \
			and Vector2(you.velocity.x, you.velocity.z).length() >= from_speed


func _you_into_it(delta: float) -> bool:
	if not you_come():
		return false
	var you := _f.target as Player
	var v := you.velocity
	v.y = 0.0
	var fast := v.length()
	var off := _f.global_position - you.global_position
	if off.length_squared() > pow(reach + fast * delta + 2.0, 2.0) or absf(off.y) > TALL:
		return false
	off.y = 0.0
	var way := v / fast
	var along := clampf(off.dot(way), -fast * delta, 0.0)   # (where on your way of this tick you were nearest to it)
	var by := off - way * along
	if by.length() > reach:
		return false
	var s := Strike.new()
	s.own_freeze = Fx.now() - _froze < FREEZES
	if not s.own_freeze:
		_froze = Fx.now()
	_goes(s, way, by - way * by.dot(way), fast * faster, true)
	return true


func _one_flies_into_it() -> void:
	var at := _f.global_position + Vector3.UP * 0.9
	for e: Array in _those_that_fly():
		var by := at - (e[1] as Vector3)
		if absf(by.y) > TALL or e[0] != _f.title.to_lower():
			continue
		by.y = 0.0
		var v: Vector3 = e[2]
		v.y = 0.0
		var fast := v.length()
		if fast < flying_from or by.length() > touches:
			continue
		var way := v / fast
		var s := Strike.new()
		s.own_freeze = true
		_goes(s, way, by - way * by.dot(way), fast * passes_on, false)
		return


# Off it goes: `way`, and to the side it was hit on (`by`: how far off its middle that was).
func _goes(s: Strike, way: Vector3, by: Vector3, fast: float, by_you: bool) -> void:
	_again = AGAIN
	fast = clampf(fast, least, most)
	var goes := (way + by.normalized() * clampf(by.length() / reach, 0.0, 1.0) * aside).normalized().rotated(Vector3.UP, randfn(0.0, 0.06))
	var look := _f.feel.kill_look().punch if _f.feel != null else null
	s.source = &"strike"
	s.travel = goes
	s.throws = (goes * fast + Vector3.UP * randf_range(-2.0, 7.0)) / maxf(look.speed if look != null else fast, 0.1)
	s.push = fast * 0.5
	var at: Variant = null if by_you and not s.own_freeze else _f.global_position + Vector3.UP   # (the first one: right in your ears)
	Sfx.play_def(clack, at, 1.0 if by_you else 0.8, randf_range(0.72, 0.9) if by_you else randf_range(0.92, 1.25))
	var r := Combat.strike(_f, &"hit", damage, _f.global_position + Vector3.UP * 0.7, s)   # (no punch: your fist gets no blood on it, and it no dent from it)
	if r != null and r.damage > 0.0 and Players.local() != null:
		Players.local().hit_confirmed.emit(r)
	knocked.emit(by_you)


# The dead ones that fly (worked out once a tick for all of them).
static func _those_that_fly() -> Array:
	var tick := Engine.get_physics_frames()
	if tick != _flying_at:
		_flying_at = tick
		_flying.clear()
		for b in DeadBodies.all:
			if is_instance_valid(b.first) and not b.first.freeze and b.first.linear_velocity.length_squared() > 1.0:
				_flying.append([b.who, b.first.middle(), b.first.linear_velocity])
	return _flying
