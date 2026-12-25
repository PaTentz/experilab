class_name Run
extends Node
## The game being played: a node of scenes/main.tscn that reads which mode is on (GameFlow.mode, a Modes id), builds its
## place, puts you in it and says how the fight stands: WARMUP (the 3-2-1, only with a boss) -> FIGHT -> WON / LOST. The
## fight itself (tries, death and win screens, retry, records) is its FightArena's. A place without a fight is a SANDBOX.
## Its doors and ways through come here too. Backspace restarts, but not in a place you just roam (VERTIGO, the range).

signal state_changed(state: int)
signal countdown_tick(n: int)   ## 3, 2, 1 during warmup, then 0 = GO

enum State { SANDBOX, WARMUP, FIGHT, WON, LOST }

var enabled := true:         ## tests switch the run off to get a sandbox (no 3-2-1)
	set(v):
		enabled = v
		if not v and state == State.WARMUP:   # (a countdown already going ends: sandbox, hands free)
			_set_state(State.SANDBOX)
var info: ModeInfo             ## what you play: its place, its boss, its sky. Read once, as the scene starts (the Lab's PLAY list)
var mode: int = Modes.ARENA    ## its Modes id
var trip := false          ## came through a hub's door: leaving or restarting goes back there (a retry after dying doesn't)
@export var countdown := 3.0   ## seconds of countdown before a boss fight starts (fights without a boss start at once; a boss with a way in of its own comes in instead: its Way In)

var state := State.SANDBOX:
	set(v):
		state = v
		_hold(v == State.WARMUP and way_in == null)   # however it changes, the 3-2-1 hold follows it
## Seconds since the fight began (recordings). Not the time you see: that and your best times are FightArena.time, which
## stands still while no enemy is fighting.
var time := 0.0
var warmup_left := 0.0
## The arena its fight runs in; its main fighter is the boss. Null when this mode has no fight.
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
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)
	process_mode = Node.PROCESS_MODE_ALWAYS
	PlayAlone.check_left()
	info = PlayAlone.place if PlayAlone.place != null else Modes.get_mode(Lab.effective_play_mode())
	if info == null:   # an id this build doesn't know (an old save: a retired boss or hub) -> VERTIGO
		info = Modes.get_mode(Modes.VERTIGO)
		GameFlow.mode = info.id
		Lab.choose_mode(info.id)   # (saved, or the Lab, still holding the old id, restarts the scene again)
	mode = info.id
	GameFlow.mode = mode
	if Trip.to != mode:   # (picked something else, in the menu or the Lab: not a door trip any more)
		Trip.to = -1
	trip = Trip.to == mode and info.has_a_door()
	_build_place.call_deferred()
	_setup.call_deferred()


func _setup() -> void:
	if not is_inside_tree():   # (the place couldn't be built: _build_place has gone back to the menu already)
		return
	player = Players.local()
	if player != null:
		player.died.connect(_on_player_died)
	if trip and Lab.level_tuning.door_back_in_fights:   # (its arena was built first: you already stand at its start)
		_add_return_door()
	for d: Node in get_tree().get_nodes_in_group("portals"):
		d.connect("entered_door", _on_door.bind(d))
	if fight != null and fight.watched:   # (online: a friend's fight, theirs to start, lose and win)
		_set_state(State.SANDBOX)
	elif enabled and fight != null:
		_fighters_on(false)   # still through the 3-2-1
		way_in = WayIn.begins(fight, false)
		start_warmup()
		if (not fight.has_boss() or fight.pair != null) and (info.waves or not Net.fights.waiting()):   # (two that wait for you with their backs to you: no 3-2-1)
			start_fight()
	else:
		_set_state(State.SANDBOX)


func boss_label() -> String:
	return info.boss if fight != null else ""


# ---------------------------------------------------------------- flow

func start_warmup() -> void:
	time = 0.0
	warmup_left = way_in.time if way_in != null else countdown
	_last_count = -1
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


## This mode afresh: Backspace, the pause menu, the console. A fight you came to through a door is still that trip: its
## "leave" takes you back out of the door.
func restart() -> void:
	GameFlow.restart()


## "leave" on a fight's own screens: back to the door you came in by, or (you came by none) this mode afresh.
func leave() -> void:
	if trip:
		back_to_hub()
	else:
		GameFlow.restart()


func _process(delta: float) -> void:
	if get_tree().paused:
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
	if event.is_action_pressed("restart") and (state != State.SANDBOX or mode == Modes.ARENA) and not Screens.menu_up():
		restart()


# Only the online tests get past the first two lines: fights together aren't joined to the arenas yet.
func _on_player_died() -> void:
	if fight != null:   # (the arena sees it and says so: _on_fight_lost)
		return
	if state != State.FIGHT and state != State.WARMUP:
		return
	if Net.down.can_go_down():   # a fight together: down, not out (NetDown)
		Net.down.go_down(player)
		return
	_lose()


## Online: you were down and now everyone is: the fight is lost (true if it just ended here).
func lose_together() -> bool:
	if fight is EndlessArena:   # (it ends like any fight in an arena: _on_fight_lost)
		return (fight as EndlessArena).all_down()
	if state != State.FIGHT and state != State.WARMUP:
		return false
	_lose()
	return true


func _lose() -> void:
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

## This mode's place, next to the player in main.tscn: an arena is a fight, a level isn't. A file that isn't there or is
## neither says so and takes you to VERTIGO instead of an empty world (to the menu when VERTIGO is the broken one, or a
## scene tried from the editor: that leaves the saved pick alone).
func _build_place() -> void:
	var ps := SceneLoader.scene(info.scene)
	var place: Node = ps.instantiate() if ps != null else null
	if place is FightArena:
		_start_in_fight(place as FightArena)
	elif place is Level:
		_start_in_level(place as Level)
	else:
		if place != null:
			place.free()
		push_error("%s: its scene \"%s\" is missing, or neither a Level nor a FightArena" % [info.key, info.scene])
		if mode == Modes.VERTIGO or PlayAlone.place != null:
			GameFlow.to_menu()
		else:
			GameFlow.play(Modes.VERTIGO)


## Its world's sky over the place (Skies puts the plain one back when the place goes).
func _put_sky(place: Node) -> void:
	if info.sky != null:
		Skies.use(place, info.sky)
	Look.pixels.use(place, info.painted)
	Look.comic.use(info)


func _start_in_level(level: Level) -> void:
	var main := get_parent()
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
		var back := return_door(level) if mode == Trip.hub else null
		if back != null:   # back from a fight's door: out of that door
			p.global_position = back.exit_point()
			p.rotation.y = back.exit_yaw()
			p.reset_physics_interpolation()
		if Modes.is_hub(mode):
			Trip.door = ""
			Trip.hub = -1
		_come_out(level, p)


## The door you went through to a fight, anywhere in this level (placed deep in its scene too).
func return_door(level: Node) -> Portal:
	return level.find_child(Trip.door, true, false) as Portal if Trip.door != "" else null


# ---------------------------------------------------------------- fights

## A fight's arena, you at its start. The arena runs the fight (tries, death and win screens, retry); the run keeps the
## mode (3-2-1, door trips, Progress).
func _start_in_fight(a: FightArena) -> void:
	a.run_owned = true
	a.start_phase = info.start_phase
	a.watched = Net.fights.watching()
	a.watcher = Net.fights.my_place_in_it()
	get_parent().add_child(a)
	_bind_fight(a)
	a.put_player_at_start()
	var p := get_parent().get_node_or_null("Player") as Player
	if p != null:
		p.set_respawn(p.global_transform)
		_come_out(a, p)
	_put_sky(a)


func _bind_fight(a: FightArena) -> void:
	fight = a
	a.won_fight.connect(_on_fight_won)
	a.lost_fight.connect(_on_fight_lost)
	a.retried.connect(_on_fight_retried)
	a.left.connect(leave)


## Its fighters fight (true) or stand still (false: the 3-2-1).
func _fighters_on(on: bool) -> void:
	if fight == null or not is_instance_valid(fight):
		return
	for f in fight.all_fighters():
		if is_instance_valid(f):
			f.brain_on = on


func _on_fight_won() -> void:
	if state != State.FIGHT:
		return
	if Net.down.down:   # won while down: you won too, up you get
		Net.down.get_up(player, 1.0)
	var part := fight != null and is_instance_valid(fight) and fight.only_phase   # (one phase of a boss that isn't all there yet)
	if not part and not (fight != null and is_instance_valid(fight) and fight.practicing()):   # (a practice win doesn't count)
		Progress.mark_beaten(boss_label())
	if not part:
		Progress.note_fight(boss_label(), true)
	_end(State.WON)


func _on_fight_lost() -> void:
	if state != State.FIGHT and state != State.WARMUP:
		return
	Progress.note_fight(boss_label(), false)
	_end(State.LOST)


## A retry from the death screen: straight back in, no 3-2-1 (the user's pick 2026-12-11). A boss with its own way in comes in again, faster.
func _on_fight_retried(fresh: FightArena) -> void:
	_bind_fight(fresh)
	_put_sky(fresh)   # (its light went with the old one)
	if fresh.watched:
		return
	time = 0.0
	way_in = WayIn.begins(fresh, true) if enabled else null
	if way_in != null:
		_fighters_on(false)
		start_warmup()
	else:
		start_fight()


func _clear_group(group: String) -> void:
	for n: Node in get_tree().get_nodes_in_group(group):
		n.queue_free()


static func format_time(t: float) -> String:
	if t < 0.0:
		return "--:--.--"
	@warning_ignore("integer_division")
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


# ---------------------------------------------------------------- doors (hubs <-> fights)

## A door was walked into: a hub -> that fight (remember the hub and the door), or back to
## the hub.
func _on_door(target: int, door: Node) -> void:
	Telemetry.log_event("door", {"from": info.key, "to": target, "door": String(door.name)})
	if Modes.is_hub(mode):
		if Net.online():   # (online) your game runs this fight; friends here get asked to join
			Net.fights.open(target, String(door.name), mode)
		Trip.begin(mode, door.name, target)
		GameFlow.play(target)
	else:
		back_to_hub()


## Into a WayThrough: the place it leads to, out of its other end.
func go_through(way: WayThrough) -> void:
	if Transition.is_black():   # (already on your way)
		return
	Telemetry.log_event("way", {"from": info.key, "to": Modes.key_of(way.leads_to())})
	var m := way.leads_to()   # (before the next line: it may be the fight left last)
	if fight != null:
		Trip.fight_left = mode
	Trip.to = m if Trip.to == mode else -1   # (in by a hub's door: still the same trip, however far you go; "leave" takes you back to that door)
	Trip.out_of = way.out_of
	GameFlow.play(m)


# You came here by a WayThrough: out of its other end (once: the next start here is a normal one).
func _come_out(place: Node, p: Player) -> void:
	var by := Trip.out_of
	Trip.out_of = ""
	var way := place.find_child(by, true, false) as WayThrough if by != "" else null
	if way != null:
		way.bring_out(p)


## Leave a door trip: the fight is dropped (fresh next time), the hub you came from
## reloads (VERTIGO if that's unknown).
func back_to_hub() -> void:
	Trip.to = -1
	GameFlow.play(Trip.home())


## The way back on a door trip: a door just behind where you start (Lab > door_back_in_fights; off for now, the user
## 2026-12-19: the win and death screens' "leave" is the way back).
func _add_return_door() -> void:
	var door := Portal.new()
	door.name = "DoorBack"
	var hub := Modes.get_mode(Trip.home())
	door.target_mode = hub.id
	door.title = "back to " + hub.key
	door.color = Color(0.4, 0.95, 1.0)
	door.exit_distance = 3.5
	door.world = hub.sky   # (the way back: the hub's own sky through it)
	get_parent().add_child(door)
	var at := player.global_position if player != null else Vector3(0, 0, 34)
	door.global_position = at + Vector3(0, 0, 3.5).rotated(Vector3.UP, player.rotation.y if player != null else 0.0)
	door.rotation.y = (player.rotation.y if player != null else 0.0) + PI   # its front (+Z) faces you


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Run"   ## its section in the Lab (F1)
var lab_tab := "HUD & screen"   ## the Lab tab that section sits in
