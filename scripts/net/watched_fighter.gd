class_name WatchedFighter
extends Fighter
## Online, a boss a friend of yours fights while you watch (NetWatch). It's his own scene: his body, his rig, his sounds. But he does nothing by
## himself: where he stands and what he does comes from their game, and his animations play here as far as they are there, so what they call
## (a swing's sound) comes at the right moment too. Nobody can hit him, bump into him or hook him here, and he hits nobody.
## FightArena puts it on in place of Fighter when you only watch: played alone, nothing of this is there.

const STARTED_OVER := 0.1     ## his animation is this much earlier than it was (seconds): it began again
const HURT_AGAIN := 0.08      ## losing health within this many seconds is still the same hit

var _said := false            # something of him has come
var _names: PackedStringArray
var _shown := &""             # the animation he shows now...
var _so_far := 0.0            # ...and how far it is, seconds
var _flies := false
var _things := {}             # what he can throw and raise, by its file


## In place of the plain one, before it comes into the game. All its scene says stays.
static func put_on(f: Fighter) -> void:
	var says := {}
	for p: Dictionary in f.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			says[p["name"]] = f.get(p["name"])
	f.set_script(WatchedFighter)
	for k: String in says:
		f.set(k, says[k])


func _ready() -> void:
	super()
	remove_from_group("enemies")   # (your weapons and your aim look there)
	if is_in_group(ThreatReader.WATCHERS):
		remove_from_group(ThreatReader.WATCHERS)
	collision_layer = 0
	collision_mask = 0
	body.be_there(false)
	_names = NetWatch.names_of(self)
	if _anim != null:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for m in def.moves:
		_keep(m)
	for p in def.phases:
		if p != null:
			for m in p.add_moves:
				_keep(m)
	_keep_volley(def.guard_sends)


func _keep(m: MoveDef) -> void:
	if m == null:
		return
	for v in m.volleys:
		_keep_volley(v)
	_keep_volley(m.at_your_dash)
	for s in m.stabs:
		if s != null:
			_things[s.resource_path] = s


func _keep_volley(v: VolleyDef) -> void:
	if v == null or _things.has(v.resource_path):
		return
	_things[v.resource_path] = v
	if v.shot != null:
		_keep_volley(v.shot.split)


## Something of his by its file: only what he really has (null: he hasn't).
func thing_at(path: String) -> Resource:
	return _things.get(path) as Resource


func _physics_process(delta: float) -> void:
	if health.is_dead:
		return
	clock += delta
	target = Net.watch.who_fights()
	var s := Net.watch.he_now()
	if s.is_empty():
		return
	_comes_to_phase(int(s[NetWatch.PHASE]))
	_is_at(s[NetWatch.AT], float(s[NetWatch.YAW]), delta)
	if not _said and _busy_with(s) == &"dead":
		_is_gone()
		return
	_has_left(float(s[NetWatch.HEALTH]))
	_flies = int(s[NetWatch.BITS]) & NetWatch.IN_THE_AIR != 0
	_lies_open(clampf(float(s[NetWatch.OPEN]), 0.0, 1.0))
	_does(s)
	_said = true


# ---------------------------------------------------------------- as he is there

func _comes_to_phase(n: int) -> void:
	while phase < n and phase - 1 < def.phases.size():
		var p := def.phases[phase - 1]
		if p == null:
			phase += 1
			continue
		if arena != null and arena.place_for(phase + 1) != arena.place:   # (the place first: what a phase does to the room is there then)
			arena.turn_into(phase + 1, true)
			arena.keep_you_in()
		enter_phase(p)


func _is_at(at: Vector3, yaw: float, delta: float) -> void:
	var jumps := not _said or global_position.distance_to(at) > NetTracks.SNAP_DISTANCE
	velocity = Vector3.ZERO if jumps else (at - global_position) / maxf(delta, 0.001)
	global_position = at
	rotation.y = yaw
	if jumps:
		reset_physics_interpolation()


func _has_left(share: float) -> void:
	var left := clampf(share, 0.0, 1.0) * health.max_health
	var lost := health.health - left
	health.health = left
	if not _said or lost < 0.01:
		return
	if feel != null and Fx.now() - hurt_at > HURT_AGAIN:
		var by := Net.watch.who_fights()
		var way := (global_position - by.global_position) * Vector3(1, 0, 1) if by != null else Vector3.ZERO
		feel.hit_it(minf(lost, feel.big_hit * 0.9), way.normalized() if way.length() > 0.1 else -global_basis.z)   # (his flash and his lean; never the freeze: that's for whoever hit him)
	hurt_at = Fx.now()


func _lies_open(left: float) -> void:
	if left <= 0.0:
		_down = false
		return
	if not _down:
		knock_down(1.0)   # (what he has in the air goes with it, as there)
	_open_for = 1.0
	_flinch_left = left


# What he's busy with, and his body as far into it as there.
func _does(s: Array) -> void:
	var n := int(s[NetWatch.SHOWS])
	var id := StringName(_names[n]) if n >= 0 and n < _names.size() else &""
	var to := minf(float(s[NetWatch.TIME]), _anim.get_animation(id).length) if id != &"" else -1.0
	var busy := int(s[NetWatch.BITS]) & NetWatch.MOVING != 0
	var ends := id != &"" and to >= _anim.get_animation(id).length - 0.005
	if move != null and not busy and not (id == move.id and ends):   # (cut off)
		cancel_move()
		_shown = &""
	if busy and int(s[NetWatch.SWING]) != swing and move_by_id(id) != null:
		_begins(move_by_id(id), int(s[NetWatch.SWING]))
	elif id == &"" or to < 0.0:
		if _shown != &"":
			_anim.stop()
			_shown = &""
	elif id != _shown or to < _so_far - STARTED_OVER:
		_plays(id)
	if move != null and stage == Stage.NONE and (int(s[NetWatch.BITS]) >> NetWatch.STAGE_BIT) & 3 != Stage.NONE:
		_winds_up()
	if id != &"" and id == _shown and to > _so_far:
		_anim.advance(to - _so_far + (0.001 if ends else 0.0))   # (its last moment too)
		_so_far = to
	_is_in(_busy_with(s))


static func _busy_with(s: Array) -> StringName:
	return SITUATIONS[clampi(int(s[NetWatch.DOES]), 0, SITUATIONS.size() - 1)]


func _is_in(now: StringName) -> void:
	if now == situation or now == &"dead" or now == &"move" or move != null:   # (a move of his is one here as long as its animation lasts; his death says so itself)
		return
	if situation == &"idle":
		_wakes()
	_go(now)
	Fighters.music_check()


func _begins(m: MoveDef, n: int) -> void:
	if situation == &"idle":
		_wakes()
	_begin_move(m)
	swing = n
	_go(&"move")
	_plays(m.id)
	move_started.emit(m.id)


# He has seen the one he fights.
func _wakes() -> void:
	_met = true
	_go(&"fight")
	Fighters.music_check()
	noticed.emit()


func _plays(id: StringName) -> void:
	_anim.stop()
	_anim.speed_scale = 1.0
	_anim.play(id)
	_anim.advance(0.0)
	_shown = id
	_so_far = 0.0


func _winds_up() -> void:
	stage = Stage.TELL
	Sfx.play_def(move.tell, global_position + Vector3.UP, 1.0, voice)
	if feel != null and move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE):
		feel.danger()


## He died there, by a hit like this: the same death here.
func dies_like(way: Vector3, at: Vector3, thrown: Vector3, blasted: bool, cut: BladeCut) -> void:
	health.health = 0.0
	health.is_dead = true
	_go_down()
	Fighters.music_check()
	death.hit_way = way
	death.cut = cut
	death._hit_at = at
	death._thrown = thrown
	death._blasted = blasted
	if _anim != null:   # (from here on it plays by itself)
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	death.begin()


# He was dead before your arena was there (you restarted after they beat him): nothing of him is left.
func _is_gone() -> void:
	health.health = 0.0
	health.is_dead = true
	_go_down()
	Fighters.music_check()
	hide()
	if arena != null:
		arena.friend_won()
	queue_free()


# ---------------------------------------------------------------- what a fighter does by himself, and he doesn't

func receive_hit(_hit: HitInfo) -> HitResult:
	return HitResult.new()


func in_air() -> bool:
	return _flies


func start_move(_m: MoveDef) -> bool:
	return false


func _open_with(_id: StringName) -> void:
	pass


func notice() -> void:
	pass


func comes_back() -> void:
	pass


# What his animations call. A swing sounds; the rest is done there.

func tell() -> void:   # (his game says when he winds up: _winds_up)
	pass


func strike_on(_shape: StringName) -> void:
	if move == null:
		return
	if stage != Stage.STRIKE:
		Sfx.play_def(move.swing, global_position + Vector3.UP, 1.0, voice)
	stage = Stage.STRIKE


func shoot(_which := 0, _from := NodePath("")) -> void:
	pass


func stab(_which := 0) -> void:
	pass


func plant() -> void:
	pass


func leap(_time: float, _height := 3.0) -> void:
	pass


func leap_at_you(_time: float, _height := 1.2) -> void:
	pass


func step_aside(_fast: float) -> void:
	pass


func chain() -> void:
	pass


func take_off() -> void:
	pass


func land() -> void:
	pass
