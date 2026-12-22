class_name Run
extends Node
## The mode being played, picked in the Lab's PLAY list (or through a door): VERTIGO, a Fight
## Kit fight, the weapon range or the practice arena. A fight: WARMUP (3-2-1, look around; only
## with a boss there, else it starts at once) ->
## FIGHT -> WON / LOST; its FightArena runs the fight itself (tries, death and win screens,
## retry, records). Everything else is a SANDBOX. Backspace restarts any time.
## (The old bosses' run, with its classic box, clock, best times and end screen, is in
## legacy/scripts/game/run.gd.)

signal state_changed(state: int)
signal countdown_tick(n: int)   ## 3, 2, 1 during warmup, then 0 = GO

enum State { SANDBOX, WARMUP, FIGHT, WON, LOST }

var enabled := true:         ## tests switch the run off to get a sandbox (no 3-2-1)
	set(v):
		enabled = v
		if not v and state == State.WARMUP:   # (a countdown already going ends: sandbox, hands free)
			_set_state(State.SANDBOX)
var mode: int = Modes.ARENA    ## a Modes id, chosen in the Lab (PLAY dropdown), read once at scene start
var arena := "Classic"     ## which place this run is in (Classic = the practice box)
var trip := false          ## came through a hub's door: leaving, dying or restarting goes back there
@export var countdown := 3.0   ## seconds of countdown before a boss fight starts (fights without a boss start at once; a boss with a way in of its own comes in instead: its Way In)

var state := State.SANDBOX:
	set(v):
		state = v
		_hold(v == State.WARMUP and way_in == null)   # however it changes, the 3-2-1 hold follows it
var time := 0.0            ## fight clock (seconds)
var warmup_left := 0.0
## (a Fight Kit mode) the arena its fight runs in; its main fighter is the boss. Null otherwise.
var fight: FightArena
var player: Player
var way_in: WayIn   ## its boss is on its way in, instead of the 3-2-1 (you can move meanwhile)

var _last_count := -1


## The run on now (null: none). What hands out your damage asks it every hit (Combat.can_hurt).
static var current: Run


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	add_to_group("run")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mode = Lab.effective_play_mode()
	if not Modes.has(mode):   # an id this build doesn't know (an old save: a retired boss or hub) -> VERTIGO
		mode = Modes.VERTIGO
	Lab.scene_mode = mode
	if Lab.effective_play_mode() != mode:   # save the fix, or the Lab (still holding the old id) restarts the scene again
		Lab.choose_mode(mode)
	if Progress.trip_mode >= 0 and Progress.trip_mode != mode:
		Progress.trip_mode = -1   # picked something else (menu, Lab): not a door trip any more
	trip = Progress.trip_mode == mode and Modes.boss_of(mode) != ""
	var info := Modes.get_mode(mode)
	if info.is_kit():   # a Fight Kit fight: its own arena scene, its fighters inside it
		arena = info.key
		_build_fight.call_deferred(info)
	else:
		var lv := info.arena()
		arena = lv[0] if not lv.is_empty() else "Classic"
		if not lv.is_empty():
			_build_level.call_deferred(lv[0], lv[1])
		else:
			_put_sky.call_deferred(get_parent().get_node_or_null("Arena"))   # (the classic box: its world's sky too)
	_setup.call_deferred()


func _setup() -> void:
	player = Players.local()
	if player != null:
		player.died.connect(_on_player_died)
	if trip and Lab.level_tuning.door_back_in_fights:   # (a Fight Kit arena was built first: you already stand at its start)
		_add_return_door()
	for d: Node in get_tree().get_nodes_in_group("portals"):
		d.connect("entered_door", _on_door.bind(d))
	if enabled and fight != null:
		_fighters_on(false)   # still through the 3-2-1
		way_in = WayIn.begins(fight, false)
		start_warmup()
		if (not fight.has_boss() or fight.pair != null) and not Net.fights.waiting():   # (two that wait for you with their backs to you: no 3-2-1)
			start_fight()
	else:
		_set_state(State.SANDBOX)


func boss_label() -> String:
	return Modes.boss_of(mode) if fight != null else ""


# ---------------------------------------------------------------- flow

func start_warmup() -> void:
	time = 0.0
	warmup_left = way_in.time if way_in != null else countdown
	_last_count = -1
	if player != null:
		player.respawn_on_death = false
	_set_state(State.WARMUP)


func start_fight() -> void:
	var came := way_in
	way_in = null
	_fighters_on(true)
	_set_state(State.FIGHT)
	if came != null:
		if is_instance_valid(came):
			came.finish()
	elif fight != null and fight.has_boss() and fight.pair == null:   # (no "GO" without a 3-2-1)
		countdown_tick.emit(0)


func restart() -> void:
	if trip:
		back_to_hub()
		return
	Fx.clear()
	Transition.reload()


func _process(delta: float) -> void:
	if Net.is_paused() and not Net.online():
		return
	match state:
		State.WARMUP:
			if Net.fights.waiting():   # (online) friends are still answering the door invite
				warmup_left = countdown
			elif way_in != null and not is_instance_valid(way_in):
				warmup_left = 0.0
			elif way_in != null and WayIn.waits():   # (it comes in once you can see it)
				pass
			else:
				warmup_left -= delta
			var n := int(ceil(warmup_left))
			if way_in == null and n != _last_count and n > 0:
				_last_count = n
				countdown_tick.emit(n)
			if warmup_left <= 0.0:
				start_fight()
		State.FIGHT:
			if fight == null or not is_instance_valid(fight) or not fight.in_interlude:   # (a scene between two phases: your time stands)
				time += delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and (state != State.SANDBOX or mode == Modes.ARENA):
		restart()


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
	player.crawling = false   # (no more crawling: it's over)
	player.process_mode = Node.PROCESS_MODE_DISABLED   # down, frozen where they fell
	_end(State.LOST)


func _end(s: State) -> void:
	_clear_group("projectiles")
	Volley.clear_all(get_tree())
	_set_state(s)


## The 3-2-1 before a fight: your hits don't land yet (Combat.can_hurt asks).
func in_countdown() -> bool:
	return state == State.WARMUP


func _set_state(s: State) -> void:
	state = s
	state_changed.emit(s)


## The 3-2-1 is the tension before the fight: you can look around, nothing else; GO lets
## you go. (The fighters stand still too: brain_on is off until GO.)
func _hold(on: bool) -> void:
	if player != null and is_instance_valid(player):
		player.controls_locked = on


# ---------------------------------------------------------------- places

## This mode's world's sky over `place` (ModeInfo.sky; Skies puts the plain one back when it goes).
func _put_sky(place: Node) -> void:
	var info := Modes.get_mode(mode)
	if place != null and info != null and info.sky != null:
		Skies.use(place, info.sky)



## Places' scenes, kept once read: coming back to VERTIGO out of a fight door doesn't read its
## files again (a scene nothing holds is dropped and re-read every time).
static var _kept := {}


## Start reading a place's scene in the background (the menu warms VERTIGO while you're on it).
static func warm(path: String) -> void:
	if path != "" and not _kept.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)
		preload("res://scripts/game/startup_log.gd").reading(path)
		var fades := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Transition")   # (by name: Run compiles before the autoloads in tests)
		if fades != null:
			fades.wait_for_read(path)   # (a fade on its way swaps once it's read)


## The place a mode plays in, warmed (see warm).
static func warm_mode(m: int) -> void:
	var info := Modes.get_mode(m)
	if info != null and info.is_kit():
		warm(info.fight_arena)
	elif info != null and not info.arena().is_empty():
		warm(info.arena()[1])


## A place's scene: kept, warmed (waits for the background read if it isn't done), or read now.
static func level_scene(path: String) -> PackedScene:
	var ps := _kept.get(path) as PackedScene
	if ps == null and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ps = ResourceLoader.load_threaded_get(path) as PackedScene
	if ps == null:
		ps = load(path) as PackedScene
	_kept[path] = ps
	return ps

## Swap the classic box (and its practice targets) for a built level.
## Loaded by path: Run compiles before the autoloads exist in tests.
func _build_level(level_name: String, path: String) -> void:
	var main := get_parent()
	_clear_classic()
	var level := level_scene(path).instantiate() as Level   # (every place is one: a test checks)
	level.name = level_name
	main.add_child(level)
	_put_sky(level)
	if level.shadow_distance > 0.0:   # big levels: shadows reach further
		var sun := get_tree().get_first_node_in_group(&"sun") as DirectionalLight3D
		if sun != null:
			sun.directional_shadow_max_distance = level.shadow_distance
	var p := main.get_node_or_null("Player") as Player
	if p != null:
		p.global_position = level.spawn
		p.rotation.y = level.spawn_yaw
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()
		p.set_respawn(p.global_transform)
		var back := return_door(level) if mode == Progress.trip_from else null
		if back != null:   # back from a fight's door: out of that door
			p.global_position = back.exit_point()
			p.rotation.y = back.exit_yaw()
			p.reset_physics_interpolation()
		if Modes.is_hub(mode):
			Progress.return_to = ""
			Progress.trip_from = -1
		_come_out(level, p)


## The door you went through to a fight, anywhere in this level (placed deep in its scene too).
func return_door(level: Node) -> Portal:
	return level.find_child(Progress.return_to, true, false) as Portal if Progress.return_to != "" else null


## The classic box and its practice targets go: a built level or a fight's arena takes over.
func _clear_classic() -> void:
	var main := get_parent()
	for n: String in ["Arena", "Targets"]:
		var old := main.get_node_or_null(n)
		if old == null:
			continue
		for c: Node in [old] + old.get_children():
			for g: StringName in c.get_groups():
				c.remove_from_group(g)
		main.remove_child(old)
		old.queue_free()


# ---------------------------------------------------------------- Fight Kit fights

## A Fight Kit mode: its arena scene in place of the classic box, you at its start. The arena
## runs the fight (tries, death and win screens, retry); the run keeps the mode (3-2-1, door
## trips, Progress).
func _build_fight(info: ModeInfo) -> void:
	_clear_classic()
	var a := level_scene(info.fight_arena).instantiate() as FightArena
	a.run_owned = true
	a.start_phase = info.start_phase
	get_parent().add_child(a)
	_bind_fight(a)
	a.put_player_at_start()
	var p := get_parent().get_node_or_null("Player") as Player
	if p != null:
		p.set_respawn(p.global_transform)   # (a respawn puts you here, not at the classic box)
		_come_out(a, p)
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
	if Net.down.down:   # won while down: you won too, up you get
		Net.down.get_up(player, 1.0)
	if Net.fights.in_fight():
		Net.fights_won += 1
	var part := fight != null and is_instance_valid(fight) and fight.only_phase   # (one phase of a boss that isn't all there yet)
	if not part and not (fight != null and is_instance_valid(fight) and fight.practicing()):   # (a practice win doesn't count)
		Progress.mark_beaten(boss_label())
	if not part:
		Progress.note_fight(boss_label(), true)
	_end(State.WON)


func _on_kit_lost() -> void:
	if state != State.FIGHT and state != State.WARMUP:
		return
	Progress.note_fight(boss_label(), false)
	_end(State.LOST)


## A retry from the death screen: straight back in, no 3-2-1 (the user's pick 2026-12-11). A boss with its own way in comes in again, faster.
func _on_kit_retried(fresh: FightArena) -> void:
	_bind_fight(fresh)
	_put_sky(fresh)   # (its light went with the old one)
	time = 0.0
	way_in = WayIn.begins(fresh, true) if enabled else null
	if way_in != null:
		_fighters_on(false)
		start_warmup()
	else:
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


static func format_time(t: float) -> String:
	if t < 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


# ---------------------------------------------------------------- doors (hubs <-> fights)

## A door was walked into: a hub -> that fight (remember the hub and the door), or back to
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


## Into a WayThrough: the place it leads to, out of its other end.
func go_through(way: WayThrough) -> void:
	if Transition.phase == Transition.Phase.OUT or Transition.phase == Transition.Phase.WAIT:
		return
	Telemetry.log_event("way", {"from": arena.to_lower(), "to": Modes.key_of(way.leads_to())})
	var m := way.leads_to()   # (before the next line: it may be the fight left last)
	if fight != null:
		Progress.fight_left = mode
	Progress.trip_mode = m if Progress.trip_mode == mode else -1   # (in by a hub's door: still the same trip, however far you go; "leave" takes you back to that door)
	Progress.out_of = way.out_of
	go_mode(m)


# You came here by a WayThrough: out of its other end (once: the next start here is a normal one).
func _come_out(place: Node, p: Player) -> void:
	var by := Progress.out_of
	Progress.out_of = ""
	var way := place.find_child(by, true, false) as WayThrough if by != "" else null
	if way != null:
		way.bring_out(p)


## Leave a door trip: the fight is dropped (fresh next time), the hub you came from
## reloads (VERTIGO if that's unknown).
func back_to_hub() -> void:
	Progress.trip_mode = -1
	go_mode(hub_of_trip())


## The hub this trip started from.
func hub_of_trip() -> int:
	return Progress.trip_from if Modes.is_hub(Progress.trip_from) else Modes.VERTIGO


func go_mode(m: int) -> void:
	Fx.clear()
	Lab.choose_mode(m)   # a different mode: the Lab restarts the scene into it
	if Lab.scene_mode == m:
		Transition.reload()


## The way back on a door trip: a door just behind where you start (Lab > door_back_in_fights; off for now, the user
## 2026-12-19: the win and death screens' "leave" is the way back).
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
	door.global_position = at + Vector3(0, 0, 3.5).rotated(Vector3.UP, player.rotation.y if player != null else 0.0)
	door.rotation.y = (player.rotation.y if player != null else 0.0) + PI   # its front (+Z) faces you


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Run"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in
