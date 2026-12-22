class_name FightArena
extends Node3D
## A fight's arena (docs/boss_kit.md, 4), designed with its fighter: the root of an arena
## scene. Its geometry, its ArenaSpots (where you start, where fighters come in, perches,
## cover...), its ArenaPieces (what breaks or changes), and its events:
##
##   Events   an AnimationPlayer: each animation is a named arena event ("floor_falls",
##            "lights_out") - pieces move, lights change, spots switch on and off, on the
##            timeline, like a move. A fighter's phase fires them (PhaseDef.events), a
##            breaking piece can too (ArenaPiece.event_on_break).
##
## Its fighters come in at its SPAWN spots when it starts (fighters, in order); fighters
## already placed in the scene stay as they are.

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
## How many may attack you at the same time in this fight, in tickets (most enemies take 2 or 3 each).
## 0 = as Lab > Enemies > All enemies > enemy_attackers says; it never goes under that.
@export_range(0, 40) var at_once := 0

## What it turns into when its boss's next phase begins: the first scene for phase 2, the next for phase 3... Everything built in this scene
## goes, the fighters stay. An empty slot = it stays as it is.
@export var places: Array[PackedScene] = []

@export_group("Retry")
## After you die, how long (seconds) before a key takes you back in: a breath, not a wait.
@export var retry_delay := 1.5

## Tries, best and wins per arena scene: { path: {tries, best, best_phase, won, best_time} },
## kept between sessions (RECORDS_PATH; the user's pick 2026-12-11).
static var records := {}
static var _records_loaded := false
const RECORDS_PATH := "user://fight_records.json"
static var records_path := RECORDS_PATH   ## (tests point this at a throwaway file)
## A run owns this fight (a Fight Kit mode): "leave" asks the run (left) instead of
## respawning you at the level's start.
var run_owned := false
## Practice: every try starts its main fighter at this phase (1 = from the start). Set with
## the console: arena phase <n>.
static var practice_phase := 1
## This fight starts at this phase anyway (a mode that tests one: ModeInfo.start_phase). Practice too.
var start_phase := 1
var _practiced := false   ## this run started past phase 1 (practice): it isn't saved
var _phase_now := 1       ## the main fighter's phase as this try last saw it (each one it leaves is a phase cleared)
var _phase_from := 0.0    ## the fight's clock (time) when that phase began
## This try's time in each phase you got past: {phase: seconds} (the speedrun splits).
var splits := {}


var time := 0.0          ## seconds of fighting this try
var lost := false        ## you died this try
var won := false         ## it's beaten
var only_phase := false  ## (won) only this phase of it is: the rest of the fight isn't built yet. It doesn't count as beaten
var again := false       ## you died in here a moment ago: this is the next try
var pair: Pair           ## its fighters are two that are one boss (a node called "Pair"); null: they aren't
var last_act := false    ## it's cutting the floor out (LastAct): nothing hurts either of you, your time stands
var _end_t := 0.0        ## seconds since it was lost or won (game time: a pause doesn't count)
var killed_by := ""      ## the move that last hit you ("lunge")
var _struck_source := ""   # (the source of the last hit a fighter landed)
var progress := 0.0      ## how much of its main fighter you took this try (0..1)
var phase_reached := 1   ## the main fighter's phase when it ended
var _player: Node3D
var _player_respawned := true

var _events: AnimationPlayer


func _ready() -> void:
	add_to_group("fight_arenas")
	Fighters.fight_tickets = at_once
	Fighters.events.joined.connect(_on_fighter_moved)   # (the fighter list says: no watching every node added)
	Fighters.events.left.connect(_on_fighter_moved)
	_events = get_node_or_null("Events") as AnimationPlayer
	for i in places.size():
		if places[i] != null:
			_held[i + 2] = [places[i].instantiate()] as Array[Node]
	_bring_wave()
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
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		_player_respawned = bool(_player.get("respawn_on_death"))
		_player.set("respawn_on_death", false)   # (dying here is the death screen, then a retry)
		_player.set("fall_kills", true)   # (falling off is a death here too: the arena sees it)
		_player.connect("died", _on_player_died)


var _came := 0         # (how many of `fighters` came in so far)
var _wave := 0         # (the wave that came in last: 1 = the first)
var _wave_in := -1.0   # (seconds until the next one; below 0: none on the way)


## The next of its fighters come in at its SPAWN spots (all of them without waves).
func _bring_wave() -> Array[Fighter]:
	var out: Array[Fighter] = []
	var spawn := spots(ArenaSpot.Kind.SPAWN)
	var n := waves[_wave] if _wave < waves.size() else fighters.size() - _came
	_wave += 1
	for i in n:
		var at := _came + i
		if at >= fighters.size() or i >= spawn.size() or fighters[at] == null:
			continue
		var f := fighters[at].instantiate() as Node3D
		add_child(f)
		f.global_transform = spawn[i].global_transform
		if f is Fighter:
			out.append(f)
			if hunts_after >= 0.0:
				var hunter := f as Fighter
				get_tree().create_timer(maxf(hunts_after, 0.05), false, true).timeout.connect(hunter.notice_if_idle)
	_came += n
	return out


## More of its fighters still to come?
func more_to_come() -> bool:
	return not waves.is_empty() and _came < fighters.size()


func _exit_tree() -> void:
	Fighters.fight_tickets = 0
	if _player != null and is_instance_valid(_player):
		_player.set("respawn_on_death", _player_respawned)
		_player.set("fall_kills", false)
		if _player.is_connected("died", _on_player_died):
			_player.disconnect("died", _on_player_died)
		if _player.process_mode == Node.PROCESS_MODE_DISABLED:
			_player.process_mode = Node.PROCESS_MODE_INHERIT


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for n: int in _held:
			for part: Node in _held[n]:
				if is_instance_valid(part) and not part.is_inside_tree():
					part.free()


## The phase this fight starts at.
func starts_at() -> int:
	return maxi(start_phase, practice_phase)


# ---------------------------------------------------------------- what it turns into

var place := 1        ## which of its places you're in: 1 = as it's built, 2 = its boss's phase 2...
var _held := {}       # (place -> its parts, kept out of the tree: the ones to come, and the ones that were; the Lab finds them there)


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
	var floor_ := LooseFloor.of(self)
	var scars: Array[MeshInstance3D] = []
	if floor_ != null:
		scars = floor_.take_scars()
	Volley.clear_all(get_tree(), all_fighters())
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
		for f in c.find_children("*", "PitRoom", true, false) + [c]:
			if f is PitRoom:
				(f as PitRoom).scars = scars
		add_child(c)
	var m := main_fighter()
	var spawn := spots(ArenaSpot.Kind.SPAWN)
	if m != null and not stays and not spawn.is_empty():
		if not m.health.is_dead:   # (else LastAct brings it back)
			m.break_off()
		m.place_at(spawn[0].global_position)
		m.rotation = Vector3(0, spawn[0].global_rotation.y, 0)
		m.reset_physics_interpolation()
	var start := spots(ArenaSpot.Kind.START)
	var p := _player as Player
	if p != null and not start.is_empty():
		p.grapple.release()
	if p != null and not stays and not start.is_empty():
		p.global_transform = Transform3D(Basis(Vector3.UP, start[0].global_rotation.y), start[0].global_position)
		p.velocity = Vector3.ZERO
		p.reset_physics_interpolation()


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


func _hook(f: Node) -> void:
	if f.has_signal("struck") and not f.is_connected("struck", _on_struck):
		f.connect("struck", _on_struck)
	if f.has_signal("died") and not f.is_connected("died", _on_fighter_died):
		f.connect("died", _on_fighter_died)
	if f.has_signal("phase_event") and not f.is_connected("phase_event", fire):
		f.connect("phase_event", fire)
	if f is Fighter and not (f as Fighter).phase_changed.is_connected(_on_phase):
		(f as Fighter).phase_changed.connect(_on_phase.bind(f))


func _on_phase(n: int, f: Fighter) -> void:
	if f == main_fighter():
		turn_into.call_deferred(n)
		if not lost and not won and n > _phase_now:
			for k in range(_phase_now, n):
				_cleared(k)
			if not practicing():
				_save_records()
		_phase_now = maxi(_phase_now, n)


## Seconds in the phase you're in now, this try.
func phase_time() -> float:
	return time - _phase_from


# You got past phase k: its split, and (not practice) its count and best.
func _cleared(k: int) -> void:
	splits[str(k)] = time - _phase_from
	_phase_from = time
	if practicing():
		return
	var r := record()
	count(r, "cleared", str(k))
	var best: Dictionary = r.get("best_split", {})
	if Lab.tweaked().is_empty() and (not best.has(str(k)) or float(splits[str(k)]) < float(best[str(k)])):
		best[str(k)] = splits[str(k)]
		r["best_split"] = best


## One more in a record's count: r[what][key] (cleared, died, killed_by).
static func count(r: Dictionary, what: String, key: String) -> void:
	var d: Dictionary = r.get(what, {})
	d[key] = int(d.get(key, 0)) + 1
	r[what] = d


## The arena around `n` (it sits inside one), or null.
static func of(n: Node) -> FightArena:
	var p := n.get_parent()
	while p != null:
		if p is FightArena:
			return p
		p = p.get_parent()
	return null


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


var _spots: Array[ArenaSpot] = []
var _spots_dirty := true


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


## An arena event: plays its animation in Events (if it has one). Each event happens once
## (a floor only falls once) unless `again`.
func fire(event: String, again := false) -> void:
	if not again and has_meta("fired_" + event):
		return
	set_meta("fired_" + event, true)
	if _events != null and _events.has_animation(event):
		_events.play(event)
	event_fired.emit(event)
	LevelEvents.fire(get_tree(), event, self)   # (movers and hazards in the arena set to this event; not the rest of the level)


## Has this event happened?
func fired(event: String) -> bool:
	return has_meta("fired_" + event)


# ---------------------------------------------------------------- tries

## Its fighters (living or not), in scene order. (Found once, and again only when a fighter
## comes or goes: the arena asks every frame.)
func all_fighters() -> Array[Fighter]:
	if _fighters_dirty:
		_fighters_dirty = false
		_fighters.clear()
		for n in find_children("*", "Fighter", true, false):
			if (n as Fighter).mother == null:   # (what hatched in the fight isn't one to beat)
				_fighters.append(n as Fighter)
	return _fighters.filter(func(f: Fighter) -> bool: return is_instance_valid(f))


var _fighters: Array[Fighter] = []
var _fighters_dirty := true


func _on_fighter_moved(f: Fighter) -> void:
	if is_ancestor_of(f) or _fighters.has(f):
		_fighters_dirty = true


## (ArenaSpot) A spot came or went under this arena.
func spots_changed() -> void:
	_spots_dirty = true


## The fighter its fight is about: the first boss (or mini-boss), else the first fighter.
func main_fighter() -> Fighter:
	var all := all_fighters()
	for f in all:
		if f.def.tier >= FighterDef.Tier.MINI_BOSS:
			return f
	for f in all:
		if not f.health.is_dead:   # (in a pack: one that's still up)
			return f
	return all[0] if not all.is_empty() else null


## Who the fight was about, kept as it ends: the end screen still says it once the bodies are gone.
var ended_name := ""
var ended_boss := false


func _note_end() -> void:
	var m := main_fighter()
	ended_name = pair.def.title if pair != null else m.title if m != null else ""
	ended_boss = has_boss()


## Is its fight about a boss (or a mini-boss)? Plain enemies get no 3-2-1 and no clock.
func has_boss() -> bool:
	var m := main_fighter()
	return m != null and m.def.tier >= FighterDef.Tier.MINI_BOSS


## This arena's record, kept between sessions: {tries, best, best_phase, won, best_time}, and (since 2026-12-21) wins, total_time
## (seconds, every try), cleared / died: {phase: times you got past it / a try ended in it}, killed_by: {what: times it killed you},
## best_split: {phase: your fastest time through it} (a fight the Lab changed sets none, like best_time).
func record() -> Dictionary:
	return record_of(record_key(scene_file_path) if scene_file_path != "" else String(name))


## The name a fight goes by in the saved records: the path its scene had when the first record was saved. Never change it: every
## fight anyone has would look never played (older games share the file too). So an arena's scene can move to any folder, but
## renaming its file starts a new record.
static func record_key(scene_path: String) -> String:
	return "res://scenes/" + "kit/arenas/" + scene_path.get_file()   # (in two parts: a name, no folder of today)


## The record with this name.
static func record_of(key: String) -> Dictionary:
	_load_records()
	if not records.has(key):
		records[key] = {"tries": 0, "best": 0.0, "best_phase": 1, "won": false, "best_time": -1.0}
	return records[key]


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


func _on_struck(hit: HitInfo) -> void:
	var f := main_fighter()
	for n in all_fighters():   # (the one swinging now)
		if n.move != null and n.stage == Fighter.Stage.STRIKE:
			f = n
			break
	killed_by = Fighter.move_label(f.move) if f != null and f.move != null else hit.source
	_struck_source = hit.source


## Your style this try (the style meter, docs/style_meter.md section 8) into the record: the best
## rank you ever reached here (best_style, its letter in best_style_letter) and best style score.
func _style_record(r: Dictionary) -> void:
	var p := Players.local()
	if p == null or p.style == null or not p.style.on:
		return
	var s := p.style.fight_stats()
	if int(s["best_rank"]) > int(r.get("best_style", -1)):
		r["best_style"] = int(s["best_rank"])
		r["best_style_letter"] = String(s["best_letter"])
	r["best_style_score"] = maxf(float(r.get("best_style_score", 0.0)), roundf(float(s["score"])))


## A practice run (it skipped ahead): its tries and times don't go in the records.
func practicing() -> bool:
	return _practiced or starts_at() > 1


func _on_player_died() -> void:
	if lost or won or last_act:
		return
	lost = true
	_note_end()
	# Not its hit that finished you (lava, a saw, a fall): that's what killed you.
	var p := Players.local()
	if p != null and p.last_hurt_source != "" and p.last_hurt_source != _struck_source:
		killed_by = p.last_hurt_source
	_end_t = 0.0
	var m := main_fighter()
	if m != null:
		progress = 1.0 - clampf(m.health.health / maxf(m.health.max_health, 1.0), 0.0, 1.0)
		if pair != null:
			progress = pair.progress()
		if not waves.is_empty():   # (how many of all of them you took down, and how much of this one)
			progress = (float(_dead) + (progress if not m.health.is_dead else 0.0)) / maxf(fighters.size(), 1.0)
		phase_reached = m.phase
	if not practicing():   # (a practice run skipped ahead: it doesn't count)
		var r := record()
		r["tries"] = int(r["tries"]) + 1
		if progress > float(r["best"]):
			r["best"] = progress
			r["best_phase"] = phase_reached
		count(r, "died", str(phase_reached))
		if killed_by != "":
			count(r, "killed_by", killed_by)
		r["total_time"] = float(r.get("total_time", 0.0)) + time
		_style_record(r)
		_save_records()
	for f in all_fighters():   # (it stops where it is)
		if is_instance_valid(f) and not f.health.is_dead:
			f.brain_on = false
			f.cancel_move()
	Volley.clear_all(get_tree(), all_fighters())   # (what its own fighters fired and left: not yours, not another fight's)
	if _player != null:
		_player.process_mode = Node.PROCESS_MODE_DISABLED   # down where you fell
	lost_fight.emit()


var _dead := 0   # (its fighters you took down this try)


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
	_note_end()
	_end_t = 0.0
	progress = 1.0
	var last := main_fighter()
	_cleared(maxi(last.phase if last != null else 1, _phase_now))
	if not practicing():
		var r := record()
		r["tries"] = int(r["tries"]) + 1
		r["best"] = 1.0
		r["won"] = true
		r["wins"] = int(r.get("wins", 0)) + 1
		r["total_time"] = float(r.get("total_time", 0.0)) + time
		if Lab.tweaked().is_empty() and (float(r["best_time"]) < 0.0 or time < float(r["best_time"])):
			r["best_time"] = time   # (a fight the Lab changed can't set a best time, like the old bosses)
		_style_record(r)
		_save_records()
	Volley.clear_all(get_tree(), all_fighters())   # (what its own fighters fired and left: not yours, not another fight's)
	won_fight.emit()
	fire("fight_won")   # (the room can answer: the Pit's ceiling tears open)


## (Pair) This phase is won and there's no next one yet: it ends here, and doesn't count as beaten.
func phase_over() -> void:
	if lost or won:
		return
	won = true
	only_phase = true
	last_act = false
	_note_end()
	_end_t = 0.0
	progress = 1.0
	won_fight.emit()


static func _load_records() -> void:
	if _records_loaded:
		return
	_records_loaded = true
	var data: Variant = SafeFile.read_json(records_path)
	if data is Dictionary:
		for k: String in data:
			if data[k] is Dictionary:
				records[k] = data[k]


## Read the file again before the next answer: the fights since don't count (PlayAlone).
static func forget_records() -> void:
	_records_loaded = false
	records = {}


## (scripted runs with --lab-defaults don't write: they'd push out the real records)
static func _save_records() -> void:
	if SafeFile.keeps_fights(records_path, RECORDS_PATH):
		SafeFile.write_text(records_path, JSON.stringify(records, "  "))


## Seconds since it was lost or won.
func since_end() -> float:
	return _end_t


## Winning opened a way on from here (a WayThrough in its room).
func way_on() -> bool:
	return not find_children("*", "WayThrough", true, false).is_empty()


## The death screen's key can take you back in now.
func can_retry() -> bool:
	return lost and since_end() >= retry_delay


func _unhandled_input(event: InputEvent) -> void:
	if not (lost or won) or since_end() < retry_delay or _going_again:
		return
	if lost and (event.is_action_pressed("jump") or event.is_action_pressed("fire") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_retry_pressed(event)
	elif lost and loadout_key(event):   # (change your loadout, then try again: Loadout.change_on_retry)
		get_viewport().set_input_as_handled()
		Pause.open_loadout()
	elif event.is_action_pressed("interact") or event.is_action_pressed("pad_use"):
		get_viewport().set_input_as_handled()
		leave()


var _going_again := false   # (the press came, the fight starts again in a moment)


## The press that starts the fight again is the screen's, not yours: you'd jump or slash with it (you read your keys
## yourself, so "handled" doesn't stop you). So it's let go of, and you're back two steps later, when it isn't new any more.
func _retry_pressed(event: InputEvent) -> void:
	_going_again = true
	for action: String in Pad.GAME_BUTTONS:
		if InputMap.has_action(action) and event.is_action(action):
			Input.action_release(action)
	for i in 2:
		await get_tree().physics_frame
	if is_inside_tree():
		retry()


## The death screen's "change your loadout" key (loadout_change in the input map: L), while the Lab allows it (Loadout.change_on_retry).
func loadout_key(event: InputEvent) -> bool:
	if not event.is_action_pressed("loadout_change"):
		return false
	var lo: Loadout = _player.get("loadout") if _player != null else null
	return lo != null and lo.change_on_retry


## Again: the arena as it was at the start (fresh fighters, pieces, events), you at its
## start, whole. Returns the new arena.
func retry() -> FightArena:
	if scene_file_path == "":
		return null
	var parent := get_parent()
	var at := transform
	var fresh := (load(scene_file_path) as PackedScene).instantiate() as FightArena
	fresh.transform = at
	fresh.run_owned = run_owned
	fresh.start_phase = start_phase
	fresh.again = true
	_unfreeze()
	parent.remove_child(self)   # (not free(): this may be its own input callback)
	queue_free()
	parent.add_child(fresh)
	fresh.put_player_at_start()
	retried.emit(fresh)
	return fresh


## Out of the fight: the arena goes, you're back at the level's start.
func leave() -> void:
	practice_phase = 1   # (leaving ends practice: the next arena starts from the beginning)
	_unfreeze()
	if run_owned:   # (a run's fight: back to the hub, or the mode afresh: Run.restart)
		left.emit()
		return
	var p := _player
	queue_free()
	if p != null and p.has_method("respawn"):
		p.call("respawn")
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
	if _player.has_method("respawn"):
		_player.call("respawn", Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin))
	else:
		_player.global_transform = at
