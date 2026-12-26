class_name EndlessArena
extends FightArena
## The endless mode's arena (docs/endless_mode.md): waves of enemies without an end, each harder than the one before. After each one the place
## changes (ArenaLayouts), then the next ones come in, a few at a time, each with a sign first (EnemyArrival). You play till you die; the
## furthest wave you reached is kept.
##
## With friends (online) whoever opened the door keeps the waves: their arena says when the place changes and who comes where, the others do as
## it says (changes, sends, has_young). Who runs which enemy, and all that goes between the games, is NetWaves'.
##
## Its parts: "Rules" (its numbers and who comes: EndlessRules), "Layouts" (ArenaLayouts), its hall, a START spot. Everything else (the
## death screen, trying again) is any arena's.

const SIGN := preload("res://scenes/fx/arrival_sign.tscn")
const HATCHES := preload("res://scenes/enemies/hatchling.tscn")
const APART := 3.0   ## nobody comes in nearer than this to another enemy, metres

enum Step { BREATH, CHANGES, WAVE }

static var _warm := false   # (what each kind has to make the first time is made)

@onready var rules: EndlessRules = $Rules
@onready var layouts: ArenaLayouts = $Layouts

var number := 0          ## the wave you're on (0: the first one is still to come)
var best_before := 0     ## the furthest you got before this try
var step := Step.BREATH
var killer: FighterDef   ## who killed you (null: nobody did, a fall)
var with_friends := false   ## you're in here together: its best wave is kept apart from the one you got to alone

var _left := 0.0         # seconds of this breath, or till the next ones come
var _to_come: Array[WaveEnemy] = []
var _sending := 0        # how many of the ones that come together are still to be sent: one a tick
var _arrivals: Array[EnemyArrival] = []
var _rng := RandomNumberGenerator.new()
var _leads := true       # this arena keeps the waves (online: whoever opened the door)


func _ready() -> void:
	super()
	best_before = best_wave()
	_left = rules.breath
	if not _warm:
		_warm = true
		for e in rules.plan.enemies:
			FighterWarmup.get_ready(e.scene)
		FighterWarmup.get_ready(HATCHES)


func starts_at() -> int:
	return 1   # (a boss's phases: none here)


## It's on: the fight goes on between two waves too (the style meter).
func going_on() -> bool:
	return number > 0 and not lost


# Its waves are its own.
func _bring_wave() -> Array[Fighter]:
	return []


func _on_fighter_died() -> void:
	pass   # (_fight looks who's left)


func _physics_process(delta: float) -> void:
	if Net.waves.together():
		_leads = Net.waves.leads()
	if lost:
		return
	match step:
		Step.BREATH:
			if not _leads or (number == 0 and not Net.waves.all_in()):   # (a friend is still on their way in)
				return
			_left -= delta
			if _left <= 0.0:
				_change()
		Step.CHANGES:
			if layouts.is_ready():
				step = Step.WAVE
				_left = 0.0
		Step.WAVE:
			if _leads:
				_fight(delta)


# The next wave: the place changes for it.
func _change() -> void:
	if number == 0:
		_practiced = rules.start_at > 1   # (as this try began: changing it now is for the next one)
	var to := layouts.another(_rng)
	Net.waves.say_change(number + 1 if number > 0 else rules.start_at, to, rules.goes_in, rules.comes_in, rules.full_health, _practiced, rules.moves())
	changes(number + 1 if number > 0 else rules.start_at, to, rules.goes_in, rules.comes_in, rules.full_health, _practiced, rules.moves())
	var players := Net.waves.players()
	var points := rules.points(number, players)
	_to_come = WavePlan.each_of(rules.plan.pick(number, points, _rng))
	var who := {}
	for e in _to_come:
		ComicLook.expect(e.scene)
		var kind := e.scene.resource_path.get_file().get_basename()
		who[kind] = int(who.get(kind, 0)) + 1
	Telemetry.log_event("wave", {"n": number, "place": layouts.title(to), "players": players, "points": snappedf(points, 0.1), "who": who})


## The place changes, for wave `n`. (`whole`: everyone gets their health back, whoever is down gets up. `practice`: it doesn't count.
## `fast`: how fast its own parts move, going on from `from` seconds.)
func changes(n: int, to: int, goes_in: float, others_in: float, whole: bool, practice: bool, fast: float, from := 0.0) -> void:
	step = Step.CHANGES
	if number == 0:
		with_friends = Net.waves.with_friends()
		best_before = best_wave()
	_practiced = practice
	number = n
	for f in _up():   # (online: one that the game with the waves has seen dead)
		f.queue_free()
	var owners: Array = [self]
	owners.append_array(all_fighters())
	Volley.clear_all(get_tree(), owners)   # (what the last ones fired and left)
	if number > 1 and whole:
		_make_whole()
	_keep_best()
	layouts.change_to(clampi(to, 0, layouts.layouts.size() - 1), goes_in, others_in, clampf(fast, 0.0, 20.0), maxf(from, 0.0))


## (online) You come in, or back in, in the middle of it: wave `n`, in this layout (-1: none stands yet), whose own parts
## have moved this long, and this fast.
func is_at(n: int, layout: int, practice: bool, run: float, fast: float) -> void:
	if n <= 0 or layout < 0:
		return
	changes(n, layout, 0.1, rules.comes_in, false, practice, fast, run)


## The layout that stands, or is on its way in.
func stands_in() -> int:
	return layouts.to_come()


func _make_whole() -> void:
	var p := Players.local()
	if p != null and Net.down.down:   # (a friend kept it going till here)
		Net.down.get_up(p, 1.0)
	if p == null or p.health <= 0.0:
		return
	p.healing.clear()
	p.health = p.max_health
	p.dash.charges = float(p.dash.max_charges())


# Saved as you get there: leaving in the middle of a try loses nothing.
func _keep_best() -> void:
	if practicing() or number <= best_wave():
		return
	record()[_best_key()] = number
	FightRecords.save()


## The furthest wave you ever got to: alone, or (you're in here with friends) together.
func best_wave() -> int:
	return int(record().get(_best_key(), 0))


func _best_key() -> String:
	return "best_wave_together" if with_friends else "best_wave"


# ---------------------------------------------------------------- a wave

func _fight(delta: float) -> void:
	_left -= delta
	var up := _up()
	if _to_come.is_empty() and _arrivals.is_empty() and up.is_empty():
		step = Step.BREATH
		_left = rules.breath
		return
	if _left <= 0.0:
		_left = maxf(rules.come_every, 0.02)
		_sending = rules.together
	if _sending > 0:
		_sending -= 1
		if up.size() + _arrivals.size() < rules.most_alive:
			_send_next(up)


## Its enemies that are still up.
func _up() -> Array[Fighter]:
	return all_fighters().filter(func(f: Fighter) -> bool: return not f.health.is_dead)


# The first in line who can come now, if there's a place for it.
func _send_next(up: Array[Fighter]) -> void:
	for i in _to_come.size():
		var e := _to_come[i]
		if not _may_come(e, up):
			continue
		var at := _spot_for(e, up)
		if at == Vector3.INF:
			continue
		_to_come.remove_at(i)
		sends(e.scene, at, rules.sign_time, rules.show_sign, Net.waves.brings(e.scene.resource_path, at, e.needs_others, rules.sign_time, rules.show_sign))
		return


## `who` comes in at `at` in `sign_for` seconds (`id`: its number online, 0 alone).
func sends(who: PackedScene, at: Vector3, sign_for: float, seen: bool, id := 0) -> void:
	if lost:
		return
	var a := EnemyArrival.start(SIGN, self, who, at, sign_for, seen)
	a.id = id
	a.came.connect(_on_came.bind(a))
	_arrivals.append(a)


## (online) What a friend's enemy hatched: `mother`'s, if she's still there.
func has_young(who: PackedScene, mother: Fighter, at: Vector3, yaw: float, id: int) -> void:
	if lost:
		return
	var f := who.instantiate() as Fighter
	f.mother = mother if mother != null else self.main_fighter()
	add_child(f)
	f.add_to_group(Brood.GROUP)
	f.place_at(at)
	f.rotation.y = yaw
	Net.waves.is_in(f, id)


## (online) The enemy of that file, one that can come in here. Null: none of these.
func scene_of(file: String) -> PackedScene:
	if file == HATCHES.resource_path:
		return HATCHES
	for e in rules.plan.enemies:
		if e.scene.resource_path == file:
			return e.scene
	return null


# Its arrival, while it's still coming in.
func _arrival(id: int) -> EnemyArrival:
	for a in _arrivals:
		if a.id == id:
			return a
	return null


## (online) Where number `id` is about to come in...
func comes_at(id: int) -> Vector3:
	var a := _arrival(id)
	return a.global_position if a != null else global_position


## ...and in how many seconds.
func comes_in(id: int) -> float:
	var a := _arrival(id)
	return a.time_left() if a != null else 0.0


func _may_come(e: WaveEnemy, up: Array[Fighter]) -> bool:
	var file := e.scene.resource_path
	if e.most > 0:
		var there := up.filter(func(f: Fighter) -> bool: return f.scene_file_path == file).size() \
			+ _arrivals.filter(func(a: EnemyArrival) -> bool: return a.file == file).size()
		if there >= e.most:
			return false
	if e.needs_others and up.all(func(f: Fighter) -> bool: return f.scene_file_path == file):   # (nobody there yet. Nobody left to wait for: it comes)
		return not _to_come.any(func(o: WaveEnemy) -> bool: return not o.needs_others) and _arrivals.is_empty()
	return true


# A free place for it, away from you (none that far: the furthest), with room over it for a tall one. INF: all taken.
func _spot_for(e: WaveEnemy, up: Array[Fighter]) -> Vector3:
	var yous := Net.waves.places_of_all()
	var free: Array[Vector3] = []
	var room := e.needs_room()
	for at in layouts.spots(e.slot):
		if room > 0.0 and LevelRay.blocked(null, get_world_3d().direct_space_state, at + Vector3.UP * 0.2, at + Vector3.UP * room):
			continue
		if not up.any(func(f: Fighter) -> bool: return f.global_position.distance_to(at) < APART) \
				and not _arrivals.any(func(a: EnemyArrival) -> bool: return a.global_position.distance_to(at) < APART):
			free.append(at)
	if free.is_empty():
		return Vector3.INF
	var off := func(at: Vector3) -> float: return yous.reduce(func(least: float, you: Vector3) -> float: return minf(least, at.distance_to(you)), INF)
	var far := free.filter(func(at: Vector3) -> bool: return off.call(at) >= rules.away_from_you)
	if not far.is_empty():
		return far[_rng.randi() % far.size()]
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return off.call(a) > off.call(b))
	return free[0]


func _on_came(f: Fighter, a: EnemyArrival) -> void:
	_arrivals.erase(a)
	if not Net.waves.knows(a.id):   # (online: dead already, in the game that runs it)
		f.queue_free()
		return
	_hook(f)
	if not Net.waves.is_in(f, a.id):   # (a friend's game runs it)
		return
	f.notice()   # (it knows where you are)
	f.rest_for(rules.first_rest)


# ---------------------------------------------------------------- how it ends

func _on_player_died() -> void:
	if lost:
		return
	_got_you()
	if Net.waves.together() and Net.down.can_go_down():   # (down, not out. All of you down: all_down())
		Net.down.go_down(Players.local())
		return
	Net.waves.say_lost()
	_over()


## (online) You're down, and so is everyone else: it's over. False: it was already.
func all_down() -> bool:
	if not lost:
		Net.waves.say_lost()
	return lose()


## (online) Everyone is down: it's over for all of you. False: it was already.
func lose() -> bool:
	if lost:
		return false
	if Net.down.down:   # (no more crawling)
		Net.down.clear_down()
		Players.local().crawling = false
	else:
		_got_you()
	_over()
	return true


# Who hit you last, as you go down: by the time it's over they may be long gone.
func _got_you() -> void:
	var p := Players.local()
	var by := p.last_hurt_by as Fighter if p != null and is_instance_valid(p.last_hurt_by) else null
	killer = by.def if by != null else null


func _over() -> void:
	for a in _arrivals:
		a.set_physics_process(false)   # (its time may be up this very tick)
		a.queue_free()
	_arrivals.clear()
	super._on_player_died()


## Again. With friends it's the one who keeps the waves who starts it, for all of you.
func retry() -> FightArena:
	if Net.waves.together() and not Net.waves.leads():
		Net.waves.ask_again()
		return null
	return goes_again()


## (online) The one who keeps the waves started again: so do you.
func goes_again() -> FightArena:
	if Net.down.down:
		Net.down.clear_down()
		Players.local().crawling = false
	return super.retry()


## You at its start (friends each next to the other).
func put_player_at_start() -> void:
	super()
	var n := Net.fights.my_place_in_it() if Net.waves.together() else 0
	if n > 0 and _player != null:
		@warning_ignore("integer_division")
		_player.global_position += _player.global_basis.x * BESIDE * ((n + 1) / 2) * (1 if n % 2 == 1 else -1)
		_player.reset_physics_interpolation()


## (the Lab) What only a fight with an end uses.
func lab_leaves_out() -> Array:
	return ["wave_gap", "hunts_after"]
