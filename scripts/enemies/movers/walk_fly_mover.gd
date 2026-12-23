class_name WalkFlyMover
extends WalkMover
## A fighter that walks and flies (docs/boss_kit.md, "Getting around"). On the ground it walks as any WalkMover; in the air it flies as the
## FlyMover under it says (the child called "Air": how high, how sharply it turns). Its moves switch it: the animation of one calls take_off(),
## of another land(), so both have a wind-up, a sound and a pose like everything it does.
## Knocked down or broken in the air it falls, and is on the ground from then on. Back home with nobody to fight, it lands.

enum Way { GROUND, RISING, AIR, LANDING }

## How fast it goes up as it takes off, metres per second. More = it's out of your reach sooner.
@export_range(1.0, 60.0, 0.5) var rises := 14.0
## How fast it comes down to land, metres per second. Less = you have longer to be under it.
@export_range(1.0, 60.0, 0.5) var comes_down := 16.0

const HEADROOM := 3.0    ## it only takes off with this much room over its head (metres)
const FAR_DOWN := 60.0   ## it only lands with a floor this near under it, and flies again when there's none under it on the ground (metres)
const HELD_UP := 1.0     ## it rises no longer than its way up takes and this much more (seconds): something holds it there
const TRIPS_AT := 5.0    ## over a hole: falling this fast (m/s) it looks for a floor under it...
const LOOKS_EVERY := 0.1 ## ...this often (seconds)
const NO_WAY := 1.0      ## going home and getting nowhere for this long (seconds), it tries the other way: by air, or on foot...
const TRIES := 2         ## ...this many times. After that where it is now is its home
const STILL := 1.0       ## with nobody to fight it comes down once it's this slow (m/s): onto the spot it looked at

var now := Way.GROUND
var air: FlyMover        ## how it flies (none under it: as a FlyMover does by itself)
var _from := 0.0         # when it got to where it is now (Fighter.clock)
var _top := 0.0          # it rises to here
var _look_in := 0.0
var _stuck := 0.0        # on its way home, for this long it hasn't moved...
var _tried := 0          # ...and this often it tried the other way
var _pose_due := false   # it stands or flies now, and its body doesn't show it yet


## Off the ground, on its wings?
func flying() -> bool:
	return now != Way.GROUND


# ---------------------------------------------------------------- the switch

## It takes off. False: it can't here, or it flies already.
func take_off(f: Fighter) -> bool:
	if now != Way.GROUND or not can_rise(f):
		return false
	_top = f.global_position.y + _air().height
	_go(f, Way.RISING)
	f.took_off.emit()
	return true


## It comes down under where it is. False: there's nothing to land on, or it isn't up there.
func land(f: Fighter) -> bool:
	if (now != Way.AIR and now != Way.RISING) or not can_land(f):
		return false
	_go(f, Way.LANDING)
	return true


## Room over its head to take off?
func can_rise(f: Fighter) -> bool:
	var c := f.get_hit_capsule()
	var top := (c[1] as Vector3) + Vector3.UP * float(c[2])
	return not LevelRay.blocked(f, f.get_world_3d().direct_space_state, top - Vector3.UP * 0.1, top + Vector3.UP * HEADROOM)


## A floor under it that it can stand on (no lava, no deep water, unless it doesn't mind that)?
func can_land(f: Fighter) -> bool:
	var floor_hit := _under(f)
	if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.7:
		return false
	var l := Liquid.under(floor_hit["position"], 0.1)   # (lava's floor is its surface)
	return l == null or not Liquid.affects(f, l) or not (l.keeps_walkers_out() or l.kind.hurts())


func _under(f: Fighter) -> Dictionary:
	return LevelRay.hit(f, f.get_world_3d().direct_space_state, f.global_position + Vector3.UP * 0.5, f.global_position + Vector3.DOWN * FAR_DOWN)


func _air() -> FlyMover:
	if air == null:
		air = get_node_or_null("Air") as FlyMover
	if air == null:
		air = FlyMover.new()
		air.name = "Air"
		add_child(air)
	air.falls_after_attack = false   # (what takes it out of the air is up to this one)
	return air


func _go(f: Fighter, to: Way) -> void:
	var flew := flying()
	now = to
	_from = f.clock
	nav.reset()
	_want = Vector3.ZERO
	_left = 0.0   # (whatever it was heading for: it works it out again)
	_air().starts_anew()
	_pose_due = _pose_due or flying() != flew or to == Way.LANDING
	_show(f)


# In a move the move shows it; after that its body stands, or flies, as it is now.
func _show(f: Fighter) -> void:
	if _pose_due and f.move == null and not f.is_down() and f.situation in [&"idle", &"home", &"fight"]:
		_pose_due = false
		f.stand_pose()


# What takes it out of the air whatever it wants, and what brings it down when the fight is over.
func _look(f: Fighter) -> void:
	_show(f)
	if f.situation != &"home":
		_stuck = 0.0
		_tried = 0
	if now == Way.GROUND:
		return
	if f.is_down() or f.situation == &"broken":   # (it drops like anybody else)
		f.velocity.y = minf(f.velocity.y, 0.0)
		_go(f, Way.GROUND)
	elif now == Way.RISING and f.situation == &"held":
		_go(f, Way.AIR)
	elif now == Way.AIR and f.brain_on and f.situation == &"idle" and Vector2(f.velocity.x, f.velocity.z).length() < STILL:   # (walking home it flies there: it may be somewhere only its wings got it)
		land(f)


# ---------------------------------------------------------------- its ticks

func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	_look(f)
	match now:
		Way.GROUND:
			super.drive(f, goal, speed, delta)
			_no_way_home(f, speed, delta)
		Way.AIR:
			_air().drive(f, goal, speed, delta)
			_no_way_home(f, speed, delta)
		_:
			var to := goal - f.global_position
			to.y = 0.0
			_up_or_down(f, to.normalized() * speed if now == Way.RISING and to.length() > arrive else Vector3.ZERO, delta)   # (landing: straight down, where it looked)


func drive_at(f: Fighter, point: Vector3, speed: float, delta: float) -> void:
	_look(f)
	if now == Way.AIR:
		_air().drive_at(f, point, speed, delta)
	else:
		drive(f, point, speed, delta)


func hold(f: Fighter, delta: float) -> void:
	_look(f)
	match now:
		Way.GROUND:
			super.hold(f, delta)
		Way.AIR:
			_air().hold(f, delta)
		_:
			_up_or_down(f, Vector3.ZERO, delta)


func keep_going(f: Fighter, delta: float) -> bool:
	_look(f)
	match now:
		Way.GROUND:
			return super.keep_going(f, delta)
		Way.AIR:
			return _air().keep_going(f, delta)
	return false


# No way home on foot (it flew here, or its home is up there): it goes by air. None by air either (a home indoors): on foot.
func _no_way_home(f: Fighter, speed: float, delta: float) -> void:
	if f.situation != &"home":
		return
	_stuck = _stuck + delta if f.get_real_velocity().length() < speed * 0.1 else 0.0
	if _stuck <= NO_WAY:
		return
	_stuck = 0.0
	_tried += 1
	if _tried > TRIES:
		f.home = f.global_position
	elif now == Way.GROUND:
		take_off(f)
	else:
		land(f)


# Taking off or landing: up or down at its own pace; along the ground as `want` says.
func _up_or_down(f: Fighter, want: Vector3, delta: float) -> void:
	var change := maxf(rises, comes_down) * 8.0
	var up := minf(rises, sqrt(2.0 * change * maxf(_top - f.global_position.y, 0.0)) + 0.5) if now == Way.RISING else -comes_down   # (slower as it gets there: not over it)
	f.velocity.x = move_toward(f.velocity.x, want.x, _air().accel * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, _air().accel * delta)
	f.velocity.y = move_toward(f.velocity.y, up, change * delta)
	if now == Way.RISING:
		if f.global_position.y >= _top or f.is_on_ceiling() or been(f) > _air().height / rises + HELD_UP:
			_go(f, Way.AIR)
	elif f.is_on_floor() and been(f) > 0.0:
		_go(f, Way.GROUND)
		f.landed.emit()
	elif _nothing_under(f, delta):   # (the floor went away)
		_go(f, Way.AIR)


func fall(f: Fighter, delta: float) -> void:
	_look(f)
	match now:
		Way.GROUND:
			super.fall(f, delta)
			_over_a_hole(f, delta)
		Way.AIR:
			_air().fall(f, delta)
		_:
			_up_or_down(f, Vector3(f.velocity.x, 0.0, f.velocity.z), delta)


# On its feet with nothing under them (off an edge, thrown over a hole): it has wings.
func _over_a_hole(f: Fighter, delta: float) -> void:
	if f.is_on_floor() or f.velocity.y > -TRIPS_AT or f.is_down() or f.situation == &"broken" or f.situation == &"held":
		return
	if _nothing_under(f, delta):
		_go(f, Way.AIR)
		f.took_off.emit()


# No floor under it, however far (looked up now and then).
func _nothing_under(f: Fighter, delta: float) -> bool:
	_look_in -= delta
	if _look_in > 0.0:
		return false
	_look_in = LOOKS_EVERY
	return _under(f).is_empty()


# ---------------------------------------------------------------- what others ask

func walks() -> bool:
	return now == Way.GROUND


func flies_at() -> float:
	return 0.0 if now == Way.GROUND else _air().height


## Rising or landing it's on its way: no attack till it's there.
func settled(_f: Fighter) -> bool:
	return now == Way.GROUND or now == Way.AIR


func airborne(f: Fighter) -> bool:
	return super.airborne(f) if now == Way.GROUND else false


func can_rest(f: Fighter) -> bool:
	return now == Way.GROUND and super.can_rest(f)


func distance(f: Fighter, to: Vector3) -> float:
	return super.distance(f, to) if now == Way.GROUND else _air().distance(f, to)


func pose() -> StringName:
	return &"fly" if flying() else &"RESET"


func level(f: Fighter) -> float:   # (it flies its height over where it's told to go: over your feet, not over itself)
	return super.level(f) if now == Way.GROUND or not is_instance_valid(f.target) else f.target.global_position.y


func spacing(f: Fighter, to: Vector3) -> float:   # (how high it is over you doesn't count)
	return super.distance(f, to)


func picks_up() -> float:
	return accel if now == Way.GROUND else _air().accel


func placed(f: Fighter) -> void:
	_go(f, Way.GROUND)


func allows(f: Fighter, m: MoveDef) -> bool:
	if m.only_from != MoveDef.From.ANYWHERE and now != (Way.AIR if m.only_from == MoveDef.From.AIR else Way.GROUND):
		return false
	var calls := f.timeline(m.id).calls
	return (not calls.has(&"take_off") or (now == Way.GROUND and can_rise(f))) and (not calls.has(&"land") or (now == Way.AIR and can_land(f)))


func been(f: Fighter) -> float:
	return f.clock - _from


## Its page in the Lab: how it flies.
func lab_parts() -> Array:
	return [["movement in the air", _air()]]
