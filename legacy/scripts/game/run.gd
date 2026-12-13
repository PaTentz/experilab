class_name Run
extends Node
## One run = one boss fight, timed. WARMUP (3-2-1, move around) -> FIGHT (boss on,
## clock running) -> WON / LOST. Backspace restarts any time; on the end screen
## jump / shoot / Enter restart too. Pick "Arena (practice)" in the Lab's PLAY menu for
## the practice arena: no boss, targets and turrets stay.

signal state_changed(state: int)
signal countdown_tick(n: int)   ## 3, 2, 1 during warmup, then 0 = GO

enum State { SANDBOX, WARMUP, FIGHT, WON, LOST }

const BEST_PATH := "user://best_times.json"

## Readable names for the ids in Modes (the one list of ways to play; a test checks they match).
enum Mode { BONK = 0, ARENA = 1, SPINDL = 2, MOLTO = 3, GLOOP = 4, PIQUE = 5, VERTIGO = 7, DROMO = 8, MURMUR = 9, ARGOSY = 10, SHRIKE = 11, DUMMY = 12, GUNNER = 13, RANGE = 14 }

var enabled := true:         ## tests switch the run off to get a sandbox with the boss idle
	set(v):
		enabled = v
		if not v and state == State.WARMUP:   # (a countdown already going ends: sandbox, hands free)
			_set_state(State.SANDBOX)
var mode := Mode.BONK    ## chosen in the Lab (PLAY dropdown), read once at scene start
var arena := "Classic"     ## which arena this run is in (Classic = the practice box)
var trip := false          ## came through a hub's door: leaving, dying or restarting goes back there
@export var countdown := 3.0   ## seconds of countdown before a fight starts
@export var practice_targets_in_fight := false   ## the practice targets stay during the boss fight
@export var turrets_in_fight := false            ## the practice turrets stay during the boss fight
@export var end_restart_delay := 0.8             ## seconds after the end screen appears before jump or shoot can restart
@export var end_summary := true                 ## the end screen shows a summary: what hit you, your aim, your moves
@export var back_after_death := 2.5            ## after dying in a boss you entered through a door, seconds before you're back where you came from

var state := State.SANDBOX:
	set(v):
		state = v
		_hold(v == State.WARMUP)   # however it changes, the 3-2-1 hold follows it
var time := 0.0            ## fight clock (seconds)
var warmup_left := 0.0
var best := -1.0           ## best time for this boss before this run
var new_best := false
var tweaked := false        ## the Lab changed the fight: this run can't set a best
var boss: BossBase
## (a Fight Kit mode) the arena its fight runs in; its main fighter is the boss. Null otherwise.
var fight: FightArena
var player: Player
var stats := RunStats.new()   ## this run's numbers (end-of-run summary)

var _end_t := 0.0
var _parked: Array[Node] = []     ## practice stuff taken out of the tree during the fight
var _save_files := true
var _last_count := -1
static var _boss_scene: PackedScene   ## the last boss fought, kept loaded between retries


func _ready() -> void:
	add_to_group("run")
	process_mode = Node.PROCESS_MODE_ALWAYS
	mode = Lab.effective_play_mode() as Mode
	if not Modes.has(mode):   # an id this build doesn't know (old save): a removed hub (CIRCUIT) -> VERTIGO, else the tutorial
		mode = Mode.VERTIGO if Modes.RETIRED.has(int(mode)) else Mode.BONK
	Lab.scene_mode = mode
	if Lab.effective_play_mode() != mode:   # save the fix, or the Lab (still holding the old id) restarts the scene again
		Lab.choose_mode(mode)
	var arenas := Lab.effective_boss_arenas()
	Lab.scene_arenas = int(arenas) if _has_own_arena(mode) else -1   # -1: the switch changes nothing here
	if Progress.trip_mode >= 0 and Progress.trip_mode != mode:
		Progress.trip_mode = -1   # picked something else (menu, Lab): not a door trip any more
	trip = Progress.trip_mode == mode and Modes.boss_of(mode) != ""
	var info := Modes.get_mode(mode)
	if info.is_kit():   # a Fight Kit fight: its own arena scene, its fighters inside it
		arena = info.key
		_build_fight.call_deferred(info)
	else:
		_spawn_boss.call_deferred(info)
		var lv := level_for(mode, arenas)
		arena = lv[0] if not lv.is_empty() else "Classic"
		if not lv.is_empty():
			_build_level.call_deferred(lv[0], lv[1])
		else:
			_put_sky.call_deferred(get_parent().get_node_or_null("Arena"))   # (the classic box: its world's sky too)
	_save_files = not OS.get_cmdline_user_args().has("--lab-defaults")
	_setup.call_deferred()


func _setup() -> void:
	boss = get_tree().get_first_node_in_group("boss") as BossBase
	player = Players.local()
	if boss != null:
		boss.defeated.connect(_on_boss_defeated)
	if player != null:
		player.died.connect(_on_player_died)
	stats.bind(player, boss)
	if Net.fights.follower() and boss != null:   # (online) someone else runs this fight: their boss, their clock
		boss.net_copy = true
	if trip:   # (a Fight Kit arena was built first: you already stand at its start)
		_add_return_door()
	for d: Node in get_tree().get_nodes_in_group("portals"):
		d.connect("entered_door", _on_door.bind(d))
	best = _load_best()
	if enabled and fight != null:
		_fighters_on(false)   # still through the 3-2-1
		start_warmup()
	elif enabled and boss != null and Modes.boss_of(mode) != "" and not boss.net_copy:
		start_warmup()
	else:
		_set_state(State.SANDBOX)


func _exit_tree() -> void:
	for n in _parked:
		if is_instance_valid(n):
			n.free()
	_parked.clear()


func boss_label() -> String:
	if fight != null:
		return Modes.boss_of(mode)
	return boss.boss_name if boss != null else ""


# ---------------------------------------------------------------- flow

func start_warmup() -> void:
	# Practice props leave as soon as a boss run starts (one target sits right on the
	# boss spawn and used to carry the boss around during the countdown).
	_park_practice()
	time = 0.0
	warmup_left = countdown
	_last_count = -1
	new_best = false
	tweaked = false
	if player != null:
		player.respawn_on_death = false
	stats.reset()
	_set_state(State.WARMUP)


func start_fight() -> void:
	_park_practice()
	if boss != null:
		boss.active = true
	_fighters_on(true)
	stats.counting(true)
	_set_state(State.FIGHT)
	countdown_tick.emit(0)


func restart() -> void:
	if trip:
		back_to_hub()
		return
	Fx.clear()
	Transition.reload()


func _process(delta: float) -> void:
	if boss != null and boss.net_copy:
		_follow_runner()
	if Net.is_paused() and not Net.online():
		return
	match state:
		State.WARMUP:
			if Net.fights.waiting():   # (online) friends are still answering the door invite
				warmup_left = countdown
			elif boss == null or not boss.net_copy:
				warmup_left -= delta
			var n := int(ceil(warmup_left))
			if n != _last_count and n > 0:
				_last_count = n
				countdown_tick.emit(n)
			if warmup_left <= 0.0 and (boss == null or not boss.net_copy):
				start_fight()
		State.FIGHT:
			time += delta
		State.WON, State.LOST:
			_end_t += get_process_delta_time()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and (state != State.SANDBOX or mode == Mode.ARENA):
		restart()
		return
	if fight != null:   # (a Fight Kit fight: its own screens take the keys after it ends)
		return
	if (state == State.WON or state == State.LOST) and _end_t >= end_restart_delay and not Fx.kill_moment.active():
		var go := event.is_action_pressed("jump") or event.is_action_pressed("fire") \
			or event.is_action_pressed("ui_accept")
		if go:
			restart()


func _on_boss_defeated() -> void:
	if state != State.FIGHT:
		return
	if Net.down.down:   # won while down: you won too, up you get
		Net.down.get_up(player, 1.0)
	if Net.fights.in_fight():
		Net.fights_won += 1
	Progress.mark_beaten(boss_label())
	Progress.note_fight(boss_label(), true)
	tweaked = not Lab.tweaked().is_empty()
	new_best = not tweaked and (best < 0.0 or time < best)
	if new_best:
		_save_best(time)
	_end(State.WON)
	if boss != null:
		Fx.finisher(boss.global_position + Vector3.UP * 2.0, boss)


func _on_player_died() -> void:
	if fight != null:   # (a Fight Kit fight: the arena sees it and says so: _on_kit_lost)
		return
	if state != State.FIGHT and state != State.WARMUP:
		return
	if Net.down.can_go_down():   # a fight together, a friend still up: down, not out (NetDown)
		Net.down.go_down(player)
		return
	_lose()


## Online: you were down and now everyone is: the fight is lost (true if it just ended here).
func lose_together() -> bool:
	if state != State.FIGHT and state != State.WARMUP:
		return false
	_lose()
	return true


func _lose() -> void:
	if Net.fights.in_fight():
		Net.fights_lost += 1
	if boss != null:
		boss.active = false
	player.crawling = false   # (no more crawling: it's over)
	player.process_mode = Node.PROCESS_MODE_DISABLED   # down, frozen where they fell
	_end(State.LOST)
	if boss != null:
		Progress.note_fight(boss_label(), false)
	if trip:   # died on a door trip: back to the hub after a moment
		get_tree().create_timer(back_after_death).timeout.connect(func() -> void:
			if is_inside_tree() and state == State.LOST:
				back_to_hub())


func _end(s: State) -> void:
	stats.counting(false)
	_end_t = 0.0
	_clear_group("projectiles")
	_clear_group("hazards")
	Volley.clear_all(get_tree())
	_set_state(s)


## The 3-2-1 before a fight: your hits don't land yet (Combat.can_hurt asks).
func in_countdown() -> bool:
	return state == State.WARMUP


func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)


## The 3-2-1 is the tension before the fight: you can look around, nothing else; GO lets
## you go. (The boss isn't fighting yet either, active is off, but it keeps its own idle
## life: ARGOSY cruises overhead, the others idle in their own way.)
func _hold(on: bool) -> void:
	if player != null and is_instance_valid(player):
		player.controls_locked = on


# ---------------------------------------------------------------- helpers

func _park_practice() -> void:
	if not practice_targets_in_fight:
		_park("targets")
	if not turrets_in_fight:
		_park("turrets")
		_clear_group("projectiles")


## Take a group's nodes out of the tree (kept alive so the Lab can still tune them).
func _park(group: String) -> void:
	for n: Node in get_tree().get_nodes_in_group(group):
		n.get_parent().remove_child(n)
		_parked.append(n)


## The boss this mode fights, and only that one (the others never load). It goes in
## right before the Run, where the scene used to hold the bosses (same update order).
func _spawn_boss(m: ModeInfo) -> void:
	var path := m.boss_scene
	if path == "":
		return
	if _boss_scene == null or _boss_scene.resource_path != path:
		_boss_scene = load(path)   # kept (static): a retry of the same fight doesn't load it again
	var b := _boss_scene.instantiate() as Node3D
	b.position = Modes.BOSS_SPAWN   # set before it enters: bosses note where they start in _ready
	var main := get_parent()
	main.add_child(b)
	main.move_child(b, get_index())
	b.reset_physics_interpolation()


## A boss with an arena of its own (Lab > Game > boss_arenas; off = the classic box for all).
func _has_own_arena(m: int) -> bool:
	var info := Modes.get_mode(m)
	return info.is_boss() and not info.arena().is_empty()


## Which built level this run uses: [name, script path], or [] for the classic arena.
func level_for(m: Mode, boss_arenas: bool) -> Array:
	var info := Modes.get_mode(m)
	var lv := info.arena()
	if info.is_boss() and not boss_arenas:
		return []
	return lv


## This mode's world's sky over `place` (ModeInfo.sky; Skies puts the plain one back when it goes).
func _put_sky(place: Node) -> void:
	var info := Modes.get_mode(mode)
	if place != null and info != null and info.sky != null:
		Skies.use(place, info.sky)


## Swap the classic arena (and its practice targets / turrets) for a built level (a scene, or a
## script that builds it in code).
## Loaded by path: Run compiles before the autoloads exist in tests.
func _build_level(level_name: String, path: String) -> void:
	var main := get_parent()
	_clear_classic()
	var res: Resource = load(path)
	var level := (res.instantiate() if res is PackedScene else res.new()) as Greybox   # (every place is one: a test checks)
	level.name = level_name
	main.add_child(level)
	_put_sky(level)
	if level.shadow_distance > 0.0:   # big levels: shadows reach further
		var sun := main.get_node_or_null("Sun") as DirectionalLight3D
		if sun != null:
			sun.directional_shadow_max_distance = level.shadow_distance
	var p := main.get_node_or_null("Player") as Player
	if p != null:
		p.global_position = level.spawn
		p.rotation.y = level.spawn_yaw
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		p._spawn = p.global_transform
		var back := return_door(level) if mode == Progress.trip_from else null
		if back != null:   # back from a boss door: out of that door
			p.global_position = back.exit_point()
			p.rotation.y = back.exit_yaw()
			p.reset_physics_interpolation()
		if Modes.is_hub(mode):
			Progress.return_to = ""
			Progress.trip_from = -1


## The door you went through to a fight, anywhere in this level (placed deep in its scene too).
func return_door(level: Node) -> Portal:
	return level.find_child(Progress.return_to, true, false) as Portal if Progress.return_to != "" else null


## The classic box and its practice targets / turrets go: a built level or arena takes over.
func _clear_classic() -> void:
	var main := get_parent()
	for n: String in ["Arena", "Targets", "Turrets"]:
		var old := main.get_node_or_null(n)
		if old == null:
			continue
		for c: Node in [old] + old.get_children():
			for g: StringName in c.get_groups():
				c.remove_from_group(g)
		main.remove_child(old)   # out now: a target sits right on the boss spawn
		old.queue_free()


# ---------------------------------------------------------------- Fight Kit fights

## A Fight Kit mode: its arena scene in place of the classic box, you at its start. The arena
## runs the fight (tries, death and win screens, retry); the run keeps the mode (3-2-1, door
## trips, Progress).
func _build_fight(info: ModeInfo) -> void:
	_clear_classic()
	var a := (load(info.fight_arena) as PackedScene).instantiate() as FightArena
	a.run_owned = true
	get_parent().add_child(a)
	_bind_fight(a)
	a.put_player_at_start()
	var p := get_parent().get_node_or_null("Player") as Player
	if p != null:
		p._spawn = p.global_transform   # (a respawn puts you here, not at the classic box)
	_put_sky(a)


func _bind_fight(a: FightArena) -> void:
	fight = a
	a.won_fight.connect(_on_kit_won)
	a.lost_fight.connect(_on_kit_lost)
	a.retried.connect(_on_kit_retried)
	a.left.connect(_on_kit_left)


## Its fighters fight (true) or stand still (false: the 3-2-1).
func _fighters_on(on: bool) -> void:
	if fight == null or not is_instance_valid(fight):
		return
	for f in fight.all_fighters():
		if is_instance_valid(f):
			f.brain_on = on


func _on_kit_won() -> void:
	if state != State.FIGHT:
		return
	if not (fight != null and is_instance_valid(fight) and fight.practicing()):   # (a practice win doesn't count)
		Progress.mark_beaten(boss_label())
	Progress.note_fight(boss_label(), true)
	_end(State.WON)


func _on_kit_lost() -> void:
	if state != State.FIGHT and state != State.WARMUP:
		return
	Progress.note_fight(boss_label(), false)
	_end(State.LOST)


## A retry from the death screen: straight back in, no 3-2-1 (the user's pick 2026-12-11).
func _on_kit_retried(fresh: FightArena) -> void:
	_bind_fight(fresh)
	time = 0.0
	stats.reset()
	start_fight()


## "leave" on its screen: back to the hub you came from, else this mode afresh.
func _on_kit_left() -> void:
	if trip:
		back_to_hub()
	else:
		Fx.clear()
		Transition.reload()


func _clear_group(group: String) -> void:
	for n: Node in get_tree().get_nodes_in_group(group):
		n.queue_free()


func _load_best() -> float:
	if not FileAccess.file_exists(BEST_PATH):
		return -1.0
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(BEST_PATH))
	if data is Dictionary and (data as Dictionary).has(_best_key()):
		return float(data[_best_key()])
	return -1.0


func _save_best(t: float) -> void:
	if not _save_files:
		return
	var data: Variant = {}
	data = SafeFile.read_json(BEST_PATH)
	if not data is Dictionary:
		data = {}
	data[_best_key()] = t
	SafeFile.write_text(BEST_PATH, JSON.stringify(data, "  "))


static func format_time(t: float) -> String:
	if t < 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


## Bests are kept per boss and arena: a new arena is a new fight.
func _best_key() -> String:
	return boss_label() if arena == "Classic" else "%s @ %s" % [boss_label(), arena]


# ---------------------------------------------------------------- doors (hubs <-> bosses)

## A door was walked into: a hub -> that boss (remember the hub and the door), or back to
## the hub.
func _on_door(target: int, door: Node) -> void:
	Telemetry.log_event("door", {"from": arena.to_lower(), "to": target, "door": String(door.name)})
	if Modes.is_hub(mode):
		if Net.online():   # (online) your game runs this fight; friends here get asked to join
			Net.fights.open(target, String(door.name), mode)
		Progress.trip_mode = target
		Progress.trip_from = mode
		Progress.return_to = door.name
		go_mode(target)
	else:
		back_to_hub()


## Leave a door trip: the boss fight is dropped (fresh next time), the hub you came from
## reloads (VERTIGO if that's unknown).
func back_to_hub() -> void:
	Progress.trip_mode = -1
	go_mode(hub_of_trip())


## The hub this trip started from.
func hub_of_trip() -> int:
	return Progress.trip_from if Modes.is_hub(Progress.trip_from) else Mode.VERTIGO


func go_mode(m: int) -> void:
	Fx.clear()
	Lab.choose_mode(m)   # a different mode: the Lab restarts the scene into it
	if Lab.scene_mode == m:
		Transition.reload()


## The way back on a door trip: a door just behind where you start.
func _add_return_door() -> void:
	var door := Portal.new()
	door.name = "DoorBack"
	door.target_mode = hub_of_trip()
	door.title = "back to " + Modes.key_of(hub_of_trip())
	door.color = Color(0.4, 0.95, 1.0)
	door.exit_distance = 3.5
	var hub := Modes.get_mode(hub_of_trip())
	door.world = hub.sky if hub != null else null   # (the way back: the hub's own sky through it)
	get_parent().add_child(door)
	var at := player.global_position if player != null else Vector3(0, 0, 34)
	door.global_position = Vector3(at.x, at.y if fight != null else 0.0, at.z) + Vector3(0, 0, 3.5).rotated(Vector3.UP, player.rotation.y if player != null else 0.0)
	door.rotation.y = (player.rotation.y if player != null else 0.0) + PI   # its front (+Z) faces you


## (online, a copy of someone else's fight) The 3-2-1 and the fight follow theirs.
func _follow_runner() -> void:
	var lr: Array = Net.fight_run
	if lr.is_empty():
		return
	match int(lr[0]):
		State.WARMUP:
			if state == State.SANDBOX:
				start_warmup()
			if state == State.WARMUP:
				warmup_left = float(lr[1])
		State.FIGHT:
			if state == State.SANDBOX or state == State.WARMUP:
				start_fight()
