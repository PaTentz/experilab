class_name FightArena
extends Node3D
## A fight's arena (docs/boss_kit.md, "Arenas"), designed with its fighter: the root of an arena
## scene. Its geometry, its ArenaSpots (where you start, where fighters come in, perches,
## cover...), its ArenaPieces (what breaks or changes), and its events:
##
##   Events   an AnimationPlayer: each animation is a named arena event ("floor_falls",
##            "lights_out") - pieces move, lights change, spots switch on and off, on the
##            timeline, like a move. A fighter's phase fires them (PhaseDef.events), a
##            breaking piece can too (ArenaPiece.event_on_break).
##
## Its fighters come in at its SPAWN spots when it starts (fighters, in order); fighters
## already placed in the scene stay as they are. It knows when you've lost or won, and starts the fight again.

signal event_fired(event: String)
signal lost_fight   ## you died here: the death screen
signal won_fight    ## its last fighter died
signal retried(fresh: FightArena)   ## a retry built this fresh arena in its place
signal left            ## "leave" on its screen (in a run: the run decides where to)

## Fighters that come in at its SPAWN spots, in order.
@export var fighters: Array[PackedScene] = []
## They come in waves: how many of `fighters` in each, in order (1, 3 = the first one alone, then
## the next three together once it's dead). Empty = all at once.
@export var waves := PackedInt32Array()
## Seconds between a wave's last death and the next wave coming in. More = a longer breath.
@export var wave_gap := 2.5
## Its fighters know where you are this many seconds after they come in, wherever you are. Below 0 =
## only once they see or hear you. More = a longer calm before they come.
@export_range(-1.0, 20.0, 0.1) var hunts_after := -1.0
## How many may attack you at the same time in this fight, in tickets (most enemies take 2 each, a few 1 or 3).
## 0 = as Lab > Enemies > All enemies > enemy_attackers says; it never goes under that. Shooters are counted apart (enemy_shooters).
@export_range(0, 40) var at_once := 0

## What it turns into when its boss's next phase begins: the first scene for phase 2, the next for phase 3... Everything built in this scene
## goes, the fighters stay. An empty slot = it stays as it is.
@export var places: Array[PackedScene] = []

@export_group("Retry")
## After you die, how long (seconds) before a key takes you back in: a breath, not a wait.
@export var retry_delay := 1.5

const BESIDE := 3.0   ## (online) those who watch start this far beside the one who fights, and from each other (metres)

## Practice: every try starts its main fighter at this phase (1 = from the start). Set with
## the console: arena phase <n>.
static var practice_phase := 1

# How it's started.
var start_phase := 1     ## this fight starts at this phase anyway (a mode that tests one: ModeInfo.start_phase). Practice too
var run_owned := false   ## a run owns this fight: "leave" asks the run (left) instead of respawning you at the level's start
var again := false       ## you died in here a moment ago: this is the next try
var watched := false     ## (online) a friend of yours fights here and you watch: its boss is a copy of theirs (WatchedFighter), nothing hurts you, and you can't lose or win it
var watcher := 1         ## ...which one of those who watch you are: each stands somewhere else at the start
var pair: Pair           ## its fighters are two that are one boss (a node called "Pair"); null: they aren't

# How this try goes.
var time := 0.0          ## seconds of fighting
var place := 1           ## which of its places you're in: 1 = as it's built, 2 = its boss's phase 2...
var in_interlude: bool:  ## something plays between two phases (begin_interlude): nothing hurts either of you, your time stands
	get:
		return _playing != null
var splits := {}         ## your time in each phase you got past: {phase: seconds} (the speedrun splits)
var lost := false        ## you died
var won := false         ## it's beaten
var only_phase := false  ## (won) only this phase of it is: the rest of the fight isn't built yet. It doesn't count as beaten
var killed_by := ""      ## the move that last hit you ("lunge")
var progress := 0.0      ## how much of its main fighter you took (0..1)
var phase_reached := 1   ## the main fighter's phase when it ended
var ended_name := ""     ## who the fight was about, kept as it ends: the end screen still says it once the bodies are gone
var ended_boss := false  ## ...and whether that was a boss

var _events: AnimationPlayer
var _held := {}          # (place -> its parts, kept out of the tree: the ones to come, and the ones that were; the Lab finds them there)
var _spots: Array[ArenaSpot] = []
var _spots_dirty := true
var _fighters: Array[Fighter] = []
var _fighters_dirty := true
var _came := 0           # (how many of `fighters` came in so far)
var _wave := 0           # (the wave that came in last: 1 = the first)
var _wave_in := -1.0     # (seconds until the next one; below 0: none on the way)
var _dead := 0           # (its fighters you took down)
var _practiced := false  # (it started past phase 1: it isn't saved)
var _phase_now := 1      # (the main fighter's phase as this try last saw it: each one it leaves is a phase cleared)
var _phase_from := 0.0   # (the fight's clock when that phase began)
var _struck_source := ""  # (the source of the last hit a fighter landed)
var _end_t := 0.0        # (seconds since it was lost or won, in game time: a pause doesn't count)
var _going_again := false   # (the press came, the fight starts again in a moment)
var _player: Player
var _playing: Node       # (what plays between two phases)
var _spared: Player      # (...and who nothing hurts meanwhile)


func _ready() -> void:
	add_to_group("fight_arenas")
	Fighters.fight_on(self, at_once)
	Fighters.events.joined.connect(_on_fighter_moved)   # (the fighter list says: no watching every node added)
	Fighters.events.left.connect(_on_fighter_moved)
	_events = get_node_or_null("Events") as AnimationPlayer
	for i in places.size():
		if places[i] != null:
			_held[i + 2] = [places[i].instantiate()] as Array[Node]
	_bring_wave()
	for later: PackedScene in fighters.slice(_came):
		ComicLook.expect(later)
	for f in find_children("*", "Fighter", true, false):
		_hook(f)
	pair = get_node_or_null("Pair") as Pair
	if pair != null and all_fighters().size() >= 2:
		pair.begin(self, all_fighters())
	Lab.bind_fight()   # (its parts in the Lab, with the Lab's numbers)
	if starts_at() > 1:
		_practiced = true
		_phase_now = starts_at()   # (the phases it skips aren't cleared)
		var m := main_fighter()
		if m != null:
			turn_into(starts_at())
			m.skip_to_phase.call_deferred(starts_at())
	_player = Players.local()
	if _player != null and watched:
		_player.spare(self)
	elif _player != null:
		_player.fight = self   # (dying here, falling off too, is the death screen, then a retry)
		_player.died.connect(_on_player_died)


func _exit_tree() -> void:
	Fighters.fight_over(self)
	if _player != null and is_instance_valid(_player):
		if watched:
			_player.unspare(self)
		if _player.fight == self:
			_player.fight = null
		if _player.died.is_connected(_on_player_died):
			_player.died.disconnect(_on_player_died)
		if _player.process_mode == Node.PROCESS_MODE_DISABLED:
			_player.process_mode = Node.PROCESS_MODE_INHERIT


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n: int in _held:
			for part: Node in _held[n]:
				if is_instance_valid(part) and not part.is_inside_tree():
					part.free()


func _process(delta: float) -> void:
	if lost or won:
		_end_t += delta / maxf(Engine.time_scale, 0.05)   # (a kill moment's slow motion doesn't stretch it)
		return
	if _wave_in >= 0.0:
		_wave_in -= delta
		if _wave_in < 0.0:
			for f in _bring_wave():
				_hook(f)
				f.notice()   # (they know you're here)
	for f in all_fighters():
		if is_instance_valid(f) and f.fighting():
			time += delta
			return


## The arena around `n` (it sits inside one), or null.
static func of(n: Node) -> FightArena:
	var p := n.get_parent()
	while p != null:
		if p is FightArena:
			return p
		p = p.get_parent()
	return null


## The phase this fight starts at.
func starts_at() -> int:
	return start_phase if watched else maxi(start_phase, practice_phase)   # (a friend's fight: your practice isn't theirs)


## A practice run (it skipped ahead), or not your fight: its tries and times don't go in the records.
func practicing() -> bool:
	return _practiced or starts_at() > 1 or watched


## Seconds in the phase you're in now, this try.
func phase_time() -> float:
	return time - _phase_from


## This fight's record, kept between sessions (FightRecords).
func record() -> Dictionary:
	return FightRecords.of(FightRecords.key_of(scene_file_path) if scene_file_path != "" else String(name))


# ---------------------------------------------------------------- its fighters

# The next of its fighters come in at its SPAWN spots (all of them without waves).
func _bring_wave() -> Array[Fighter]:
	var out: Array[Fighter] = []
	var spawn := spots(ArenaSpot.Kind.SPAWN)
	var n := waves[_wave] if _wave < waves.size() else fighters.size() - _came
	_wave += 1
	for i in n:
		var at := _came + i
		if at >= fighters.size() or fighters[at] == null:
			push_warning("%s: wave %d wants %d fighters, but slot %d of its Fighters list is empty: that one doesn't come" % [scene_file_path, _wave, n, at + 1])
			continue
		if i >= spawn.size():
			push_warning("%s: wave %d has %d fighters but only %d SPAWN spots are there: %s doesn't come" % [scene_file_path, _wave, n, spawn.size(), fighters[at].resource_path.get_file()])
			continue
		var f := fighters[at].instantiate() as Node3D
		if watched and f is Fighter:
			WatchedFighter.put_on(f as Fighter)
		add_child(f)
		f.global_transform = spawn[i].global_transform
		if f is Fighter:
			out.append(f)
			if hunts_after >= 0.0 and not watched:
				var hunter := f as Fighter
				get_tree().create_timer(maxf(hunts_after, 0.05), false, true).timeout.connect(hunter.notice_if_idle)
	_came += n
	return out


## More of its fighters still to come?
func more_to_come() -> bool:
	return not waves.is_empty() and _came < fighters.size()


func _hook(f: Node) -> void:
	if f.has_signal("struck") and not f.is_connected("struck", _on_struck):
		f.connect("struck", _on_struck)
	if f.has_signal("died") and not f.is_connected("died", _on_fighter_died):
		f.connect("died", _on_fighter_died)
	if f.has_signal("phase_event") and not f.is_connected("phase_event", fire):
		f.connect("phase_event", fire)
	if f is Fighter and not (f as Fighter).phase_changed.is_connected(_on_phase):
		(f as Fighter).phase_changed.connect(_on_phase.bind(f))


## Its fighters (living or not), in scene order. (Found once, and again only when a fighter
## comes or goes: the arena asks every frame.)
func all_fighters() -> Array[Fighter]:
	_find_fighters()
	var out: Array[Fighter] = []
	for i in _fighters.size():
		if is_instance_valid(_fighters[i]):
			out.append(_fighters[i])
	return out


func _find_fighters() -> void:
	if not _fighters_dirty:
		return
	_fighters_dirty = false
	_fighters.clear()
	for n in find_children("*", "Fighter", true, false):
		if (n as Fighter).mother == null:   # (what hatched in the fight isn't one to beat)
			_fighters.append(n as Fighter)


func _on_fighter_moved(f: Fighter) -> void:
	if is_ancestor_of(f) or _fighters.has(f):
		_fighters_dirty = true


## The fighter its fight is about: the first boss (or mini-boss), else the first fighter.
func main_fighter() -> Fighter:
	_find_fighters()
	var first: Fighter = null
	var up: Fighter = null   # (in a pack: one that's still up)
	for i in _fighters.size():
		if not is_instance_valid(_fighters[i]):
			continue
		var f := _fighters[i]
		if f.def.tier >= FighterDef.Tier.MINI_BOSS:
			return f
		if first == null:
			first = f
		if up == null and not f.health.is_dead:
			up = f
	return up if up != null else first


## Is its fight about a boss (or a mini-boss)? Plain enemies get no 3-2-1 and no clock.
func has_boss() -> bool:
	var m := main_fighter()
	return m != null and m.def.tier >= FighterDef.Tier.MINI_BOSS


# ---------------------------------------------------------------- its spots

## Its spots of this kind that are switched on, in scene order.
func spots(kind: int) -> Array[ArenaSpot]:
	var out: Array[ArenaSpot] = []
	for a in all_spots():
		if a.kind == kind and a.active:
			out.append(a)
	return out


## Every spot in it (switched on or not), found once and again only when one comes or goes.
func all_spots() -> Array[ArenaSpot]:
	if _spots_dirty or not is_inside_tree():
		_spots_dirty = not is_inside_tree()
		_spots.clear()
		for s in find_children("*", "ArenaSpot", true, false):
			_spots.append(s as ArenaSpot)
	return _spots.filter(func(a: ArenaSpot) -> bool: return is_instance_valid(a) and not a.is_queued_for_deletion())


## (ArenaSpot) A spot came or went under this arena.
func spots_changed() -> void:
	_spots_dirty = true


## The spot of this kind for `who` standing at `from`: "nearest", "farthest" or "random"
## (`rng`); one another fighter stands on is skipped. Null if none.
func pick_spot(kind: int, from: Vector3, how := "nearest", who: Node = null, rng: RandomNumberGenerator = null, ok := Callable()) -> ArenaSpot:
	var free := spots(kind).filter(func(s: ArenaSpot) -> bool: return (s.taken_by == null or not is_instance_valid(s.taken_by)) and (who == null or s.taken_by != who) \
		and (not ok.is_valid() or ok.call(s)))   # (not the one it stands on: no leap in place; `ok`: one it can get to)
	if free.is_empty():
		return null
	if how == "random":
		return free[(rng.randi() if rng != null else randi()) % free.size()]
	free.sort_custom(func(a: ArenaSpot, b: ArenaSpot) -> bool: return a.global_position.distance_to(from) < b.global_position.distance_to(from))
	return free[0] if how != "farthest" else free[-1]


# ---------------------------------------------------------------- its events

## An arena event: plays its animation in Events (if it has one). Each event happens once
## (a floor only falls once) unless `repeat`.
func fire(event: String, repeat := false) -> void:
	if not repeat and has_meta("fired_" + event):
		return
	set_meta("fired_" + event, true)
	if _events != null and _events.has_animation(event):
		_events.play(event)
	event_fired.emit(event)
	LevelEvents.fire(get_tree(), event, self)   # (movers and hazards in the arena set to this event; not the rest of the level)


## Has this event happened?
func fired(event: String) -> bool:
	return has_meta("fired_" + event)


# ---------------------------------------------------------------- what it turns into

func has_place(n: int) -> bool:
	return n == place or _held.has(n)


## The place phase `n` is in: its own, or the last one before it (a phase without a place of its own goes on where it is).
func place_for(n: int) -> int:
	while n > 1 and not has_place(n):
		n -= 1
	return n


## Into its next place, now: the parts of this one go, that one's come, its boss at its SPAWN, you at its START. Nothing else about either of
## you changes. `stays`: you both stay where you are (LastAct puts you down there).
func turn_into(n: int, stays := false) -> void:
	n = place_for(n)
	if n == place or not _held.has(n):
		return
	var loose := LooseFloor.of(self)
	var scars: Array[MeshInstance3D] = loose.take_scars() if loose != null else ([] as Array[MeshInstance3D])
	Volley.clear_all(get_tree(), all_fighters())
	_swap_parts(n, scars)
	if not stays:
		_put_boss_at_spawn()
	var start := spots(ArenaSpot.Kind.START)
	if _player == null or start.is_empty():
		return
	_player.grapple.release()
	if not stays:
		_player.global_transform = Transform3D(Basis(Vector3.UP, start[0].global_rotation.y), start[0].global_position)
		_player.velocity = Vector3.ZERO
		_player.reset_physics_interpolation()


# `scars`: what the fight cut into the floor that fell, to lie in the next one too.
func _swap_parts(n: int, scars: Array[MeshInstance3D]) -> void:
	var was: Array[Node] = []
	for c in get_children():
		if c is Fighter or c is LastAct or c == _events:
			continue
		if c.owner == self:
			was.append(c)
			remove_child(c)
		else:   # (what the fight left there: a line in the floor, a hole in the wall)
			c.queue_free()
	_held[place] = was
	place = n
	for c: Node in _held[n]:
		var room := PitRoom.of(c)
		if room != null:
			room.scars = scars
		add_child(c)


func _put_boss_at_spawn() -> void:
	var m := main_fighter()
	var spawn := spots(ArenaSpot.Kind.SPAWN)
	if m == null or spawn.is_empty():
		return
	if not m.health.is_dead:   # (else LastAct brings it back)
		m.break_off()
	m.place_at(spawn[0].global_position)
	m.rotation = Vector3(0, spawn[0].global_rotation.y, 0)
	m.reset_physics_interpolation()


## Its parts of this kind, in the places it isn't in now too (the Lab).
func parts_like(type: String) -> Array[Node]:
	var out := find_children("*", type, true, false)
	for n: int in _held:
		if n != place:
			for c: Node in _held[n]:
				if is_instance_valid(c):
					out.append_array(([c] if c.is_class(type) or _is_a(c, type) else []) + c.find_children("*", type, true, false))
	return out


static func _is_a(c: Node, type: String) -> bool:
	var s := c.get_script() as Script
	while s != null:
		if s.get_global_name() == type:
			return true
		s = s.get_base_script()
	return false


# ---------------------------------------------------------------- between two phases

## Something plays between two phases now (`by`: LastAct, Shed, a Pair walking out): your time stands and nothing can hurt you, until it says
## it's over or goes.
func begin_interlude(by: Node) -> void:
	_playing = by
	_spared = Players.local()
	if _spared != null:
		_spared.spare(self)
	by.tree_exiting.connect(end_interlude.bind(by), CONNECT_ONE_SHOT)


func end_interlude(by: Node) -> void:
	if _playing != by:   # (it said so before it went)
		return
	_playing = null
	if _spared != null and is_instance_valid(_spared):
		_spared.unspare(self)
	_spared = null


func _on_phase(n: int, f: Fighter) -> void:
	if f != main_fighter():
		return
	turn_into.call_deferred(n)
	if not lost and not won and n > _phase_now:
		for k in range(_phase_now, n):
			_cleared(k)
		if not practicing():
			FightRecords.save()
	_phase_now = maxi(_phase_now, n)


# You got past phase k: its split, and (not practice) its count and best.
func _cleared(k: int) -> void:
	var took := time - _phase_from
	splits[str(k)] = took
	_phase_from = time
	if not practicing():
		FightRecords.add_cleared(record(), str(k), took)


# ---------------------------------------------------------------- how it ends

# What got you: the move of the one whose hit it is (with more than one up, another can be swinging at the same moment).
func _on_struck(hit: HitInfo) -> void:
	var f: Fighter = hit.by as Fighter if is_instance_valid(hit.by) else null
	if f == null or f.move == null:
		f = main_fighter()
		for n in all_fighters():   # (a hit nobody signed: the one swinging now)
			if n.move != null and n.stage == Fighter.Stage.STRIKE:
				f = n
				break
	killed_by = Fighter.move_label(f.move) if f != null and f.move != null else hit.source
	_struck_source = hit.source


func _on_player_died() -> void:
	if lost or won:
		return
	lost = true
	_end()
	# Not its hit that finished you (lava, a saw, a fall): that's what killed you.
	var p := Players.local()
	if p != null and p.last_hurt_source != "" and p.last_hurt_source != _struck_source:
		killed_by = p.last_hurt_source
	var m := main_fighter()
	if m != null:
		progress = 1.0 - clampf(m.health.health / maxf(m.health.max_health, 1.0), 0.0, 1.0)
		if pair != null:
			progress = pair.progress()
		if not waves.is_empty():   # (how many of all of them you took down, and how much of this one)
			progress = (float(_dead) + (progress if not m.health.is_dead else 0.0)) / maxf(fighters.size(), 1.0)
		phase_reached = m.phase
	if not practicing():
		FightRecords.add_try(self)
	for f in all_fighters():   # (it stops where it is)
		if is_instance_valid(f) and not f.health.is_dead:
			f.brain_on = false
			f.cancel_move()
	Volley.clear_all(get_tree(), all_fighters())   # (what its own fighters fired and left: not yours, not another fight's)
	if _player != null:
		_player.process_mode = Node.PROCESS_MODE_DISABLED   # down where you fell
	lost_fight.emit()


func _on_fighter_died() -> void:
	if lost or won:
		return
	_dead += 1
	for f in all_fighters():
		if is_instance_valid(f) and not f.health.is_dead:
			return
	if more_to_come():
		_wave_in = wave_gap
		return
	won = true
	_end()
	progress = 1.0
	var last := main_fighter()
	_cleared(maxi(last.phase if last != null else 1, _phase_now))
	if not practicing():
		FightRecords.add_try(self)
	Volley.clear_all(get_tree(), all_fighters())   # (what its own fighters fired and left: not yours, not another fight's)
	won_fight.emit()
	fire("fight_won")   # (the room can answer: the Pit's ceiling tears open)


## (Online, you watch) The one who fights here won: the place and the sky answer that, and you stay till they leave.
func friend_won() -> void:
	Volley.clear_all(get_tree(), all_fighters())
	won_fight.emit()
	fire("fight_won")


## (Pair) This phase is won and there's no next one yet: it ends here, and doesn't count as beaten.
func phase_over() -> void:
	if lost or won:
		return
	end_interlude(_playing)
	won = true
	only_phase = true
	_end()
	progress = 1.0
	won_fight.emit()


func _end() -> void:
	_end_t = 0.0
	var m := main_fighter()
	ended_name = pair.def.title if pair != null else m.title if m != null else ""
	ended_boss = has_boss()


## Seconds since it was lost or won.
func since_end() -> float:
	return _end_t


## Winning opened a way on from here (a WayThrough in its room).
func way_on() -> bool:
	return not find_children("*", "WayThrough", true, false).is_empty()


# ---------------------------------------------------------------- again, or out

## The death screen's key can take you back in now.
func can_retry() -> bool:
	return lost and since_end() >= retry_delay


func _unhandled_input(event: InputEvent) -> void:
	if not (lost or won) or since_end() < retry_delay or _going_again:
		return
	if lost and (event.is_action_pressed("jump") or event.is_action_pressed("fire") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_retry_pressed(event)
	elif lost and loadout_key(event):   # (change your loadout, then try again: Loadout.offered_on_retry)
		get_viewport().set_input_as_handled()
		Pause.open_loadout()
	elif event.is_action_pressed("interact") or event.is_action_pressed("pad_use"):
		get_viewport().set_input_as_handled()
		leave()


# The press that starts the fight again is the screen's, not yours: you'd jump or slash with it (you read your keys
# yourself, so "handled" doesn't stop you). So it's let go of, and you're back two steps later, when it isn't new any more.
func _retry_pressed(event: InputEvent) -> void:
	_going_again = true
	for action: String in Pad.GAME_BUTTONS:
		if InputMap.has_action(action) and event.is_action(action):
			Input.action_release(action)
	for i in 2:
		await get_tree().physics_frame
	if is_inside_tree() and retry() == null:
		_going_again = false   # (it couldn't: the keys work again, you can still leave)


## The death screen's "change your loadout" key (loadout_change in the input map: L), while the Lab allows it and there's something to change (Loadout.offered_on_retry).
func loadout_key(event: InputEvent) -> bool:
	if not event.is_action_pressed("loadout_change"):
		return false
	return _player != null and _player.loadout != null and _player.loadout.offered_on_retry()


## Again: the arena as it was at the start (fresh fighters, pieces, events), you at its
## start, whole. Returns the new arena (null: this one isn't a scene of its own).
func retry() -> FightArena:
	if scene_file_path == "":
		return null
	var parent := get_parent()
	var at := transform
	var fresh := (BackgroundReader.here(scene_file_path) as PackedScene).instantiate() as FightArena
	fresh.transform = at
	fresh.run_owned = run_owned
	fresh.start_phase = start_phase
	fresh.watched = watched
	fresh.watcher = watcher
	fresh.again = true
	_unfreeze()
	Fx.clear_dead()
	parent.remove_child(self)   # (not free(): this may be its own input callback)
	queue_free()
	parent.add_child(fresh)
	if watched and _player != null:   # (you stay where you are)
		_player.grapple.release()
		fresh.keep_you_in()
	else:
		fresh.put_player_at_start()
	retried.emit(fresh)
	return fresh


## Out of the fight: the arena goes, you're back at the level's start.
func leave() -> void:
	practice_phase = 1   # (leaving ends practice: the next arena starts from the beginning)
	_unfreeze()
	if run_owned:   # (a run's fight: back to the hub, or the mode afresh: Run.leave)
		left.emit()
		return
	var p := _player
	queue_free()
	if p != null:
		p.respawn()
	# (the music: its fighters leave the list as it goes, Fighters.music_check)


func _unfreeze() -> void:
	if _player != null and is_instance_valid(_player):
		_player.process_mode = Node.PROCESS_MODE_INHERIT


## You at its START spot, whole, facing the way it faces.
func put_player_at_start() -> void:
	if _player == null:
		return
	var start := spots(ArenaSpot.Kind.START)
	var at: Transform3D = start[0].global_transform if not start.is_empty() else global_transform
	at.origin += Vector3.UP * 0.1
	if watched:   # (beside whoever fights: on their right, on their left, further right...)
		@warning_ignore("integer_division")
		at.origin += at.basis.x.normalized() * BESIDE * ((watcher + 1) / 2) * (1 if watcher % 2 == 1 else -1)
	_player.respawn(Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin))


## (Online, you watch) The place changed around you: if you're in or behind its walls now, you're put at its start.
func keep_you_in() -> void:
	for i in 2:   # (its walls are there for a ray only then)
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	var start := spots(ArenaSpot.Kind.START)
	if _player == null or start.is_empty():
		return
	var from := start[0].global_position + Vector3.UP * 1.5
	if Combat.level_between(get_world_3d().direct_space_state, from, _player.global_position + Vector3.UP * 0.9, _player):
		put_player_at_start()
