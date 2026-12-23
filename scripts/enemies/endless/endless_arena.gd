class_name EndlessArena
extends FightArena
## The endless mode's arena (docs/endless_mode.md): waves of enemies without an end, each harder than the one before. After each one the place
## changes (ArenaLayouts), then the next ones come in, a few at a time, each with a sign first (EnemyArrival). You play till you die; the
## furthest wave you reached is kept.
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

var _left := 0.0         # seconds of this breath, or till the next ones come
var _to_come: Array[WaveEnemy] = []
var _sending := 0        # how many of the ones that come together are still to be sent: one a tick
var _arrivals: Array[EnemyArrival] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	best_before = int(record().get("best_wave", 0))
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
	if lost:
		return
	match step:
		Step.BREATH:
			_left -= delta
			if _left <= 0.0:
				_change()
		Step.CHANGES:
			if layouts.is_ready():
				step = Step.WAVE
				_left = 0.0
		Step.WAVE:
			_fight(delta)


# The next wave: the place changes for it.
func _change() -> void:
	step = Step.CHANGES
	if number == 0:
		_practiced = rules.start_at > 1   # (as this try began: changing it now is for the next one)
	number = number + 1 if number > 0 else rules.start_at
	var owners: Array = [self]
	owners.append_array(all_fighters())
	Volley.clear_all(get_tree(), owners)   # (what the last ones fired and left)
	if number > 1 and rules.full_health:
		_make_whole()
	_keep_best()
	var to := layouts.another(_rng)
	layouts.change_to(to, rules.goes_in, rules.comes_in)
	_to_come = rules.plan.pick(number, rules.points(number), _rng)
	var who := {}
	for e in _to_come:
		var kind := e.scene.resource_path.get_file().get_basename()
		who[kind] = int(who.get(kind, 0)) + 1
	Telemetry.log_event("wave", {"n": number, "place": layouts.title(to), "points": snappedf(rules.points(number), 0.1), "who": who})


func _make_whole() -> void:
	var p := Players.local()
	if p == null or p.health <= 0.0:
		return
	p.healing.clear()
	p.health = p.max_health
	p.dash.charges = float(p.dash.max_charges())


# Saved as you get there: leaving in the middle of a try loses nothing.
func _keep_best() -> void:
	if practicing() or number <= int(record().get("best_wave", 0)):
		return
	record()["best_wave"] = number
	FightRecords.save()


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
		var a := EnemyArrival.start(SIGN, self, e.scene, at, rules.sign_time, rules.show_sign)
		a.came.connect(_on_came.bind(a))
		_arrivals.append(a)
		return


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


# A free place for it, away from you (none that far: the furthest). INF: all taken.
func _spot_for(e: WaveEnemy, up: Array[Fighter]) -> Vector3:
	var you := Players.local()
	var free: Array[Vector3] = []
	for at in layouts.spots(e.slot):
		if not up.any(func(f: Fighter) -> bool: return f.global_position.distance_to(at) < APART) \
				and not _arrivals.any(func(a: EnemyArrival) -> bool: return a.global_position.distance_to(at) < APART):
			free.append(at)
	if free.is_empty():
		return Vector3.INF
	if you == null:
		return free[_rng.randi() % free.size()]
	var from := you.global_position
	var far := free.filter(func(at: Vector3) -> bool: return at.distance_to(from) >= rules.away_from_you)
	if not far.is_empty():
		return far[_rng.randi() % far.size()]
	free.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(from) > b.distance_to(from))
	return free[0]


func _on_came(f: Fighter, a: EnemyArrival) -> void:
	_arrivals.erase(a)
	_hook(f)
	f.notice()   # (it knows where you are)
	f.rest_for(rules.first_rest)


# ---------------------------------------------------------------- how it ends

func _on_player_died() -> void:
	if lost:
		return
	for a in _arrivals:
		a.set_physics_process(false)   # (its time may be up this very tick)
		a.queue_free()
	_arrivals.clear()
	var p := Players.local()
	var by := p.last_hurt_by as Fighter if p != null and is_instance_valid(p.last_hurt_by) else null
	killer = by.def if by != null else null
	super()


## (the Lab) What only a fight with an end uses.
func lab_leaves_out() -> Array:
	return ["wave_gap", "hunts_after"]
