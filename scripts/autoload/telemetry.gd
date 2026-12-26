extends Node
## Autoload "Telemetry": the recorder. What happens while you play goes to lab/runs/<date_time>.jsonl, one JSON object a
## line, to look back at a fight or to see why it stuttered. log_event() writes a line, count() adds to the fight's numbers
## (written once, as it ends), note() is for the report on a slow frame (HitchWatch).
##
##   events   hurt (by what), the boss's attacks and phases, dash, slam, parry, reload, deaths, swaps, what you carry,
##            "gun": one per trigger pull. run_start and run_end stand round every fight: won, lost or left, the
##            boss's health, all its numbers and the style meter's
##   numbers  every weapon by its id (used_, landed_, dmg_, kills_), each weapon effect that changed a hit
##            (effect_<its title>), shots your shotgun popped (shots_cleared), wind-ups cut (windup_cuts), conditions
##            started on enemies (enemy_<id>), how you switch (switch_key, switch_scroll, switch_radial), heal_<by what>...
##   hitches  slow frames: what happened just before, and where the time went
##   s        your place, speed and health, the boss's, the frame rate: sample_rate times a second, not while paused
##   marks    press F9 (console: mark <text>) when something feels wrong: it asks for a line about it (MarkNote)
##
## Cheap: a few dictionaries a second, flushed to disk every 2 s. Off in scripted runs, unless a test turns it on.

const DIR := "res://lab/runs"
const KEEP_FILES := 40   ## the newest; older ones go
const NOTE := "res://scenes/ui/mark_note.tscn"
const ErrorLog := preload("res://scripts/game/error_log.gd")

@export var enabled := true   ## every run is recorded to lab/runs, for looking back at later
@export var sample_rate := 4.0          ## how many times per second the recording notes your position and state
@export var hitch_ms := 50.0            ## frames slower than this many milliseconds are noted as stutters

var dir := DIR
var path := ""
var _file: FileAccess
var _t0 := 0
var _sample_in := 0.0
var _flush_in := 2.0
var _player: Player
var _kit: Fighter   ## the fight's main fighter (its boss)
var _heard := {}    ## every fighter of the fight being recorded: instance id -> its number in the fight (1, 2...)
var _run: Run
var _run_stats := {}            ## the fight's numbers so far
var _in_run := false         ## a fight is on: its numbers are being counted (run_start written, run_end not yet)
var _burst := {}           ## the trigger pull in progress (one "gun" event when it ends): w, shots, hits, dmg, kills, dist, t
var _was_paused := false
var _ended := false         ## the game is closing and the recording is done: a late line would start a new, empty one
var _watch := HitchWatch.new()
var _note: MarkNote          ## F9's question (null until the first)
var _mark_t := 0.0           ## when that F9 was
var errors: ErrorLog           ## catches errors/warnings while recording (see error_log.gd)


func _ready() -> void:
	if SafeFile.scripted_run():
		enabled = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_watch.came_in)
	Fighters.events.joined.connect(_on_fighter_joined)
	# An exported game can't write into its own folder: record into the player's user folder.
	if OS.has_feature("template"):
		dir = "user://runs"
	_t0 = Time.get_ticks_msec()
	if enabled:   # errors and warnings go into the recording too
		errors = ErrorLog.new()
		OS.add_logger(errors)
	# Hitch reports split a slow frame into game code, physics, CPU-side drawing and GPU time.
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _exit_tree() -> void:
	_close()
	_ended = true
	if errors != null:
		OS.remove_logger(errors)
		errors = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:   # (the scene still writes its last lines as it leaves: _exit_tree closes the file)
		if _file != null:
			_file.flush()
	elif what == NOTIFICATION_CRASH:
		_close()
		_ended = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if enabled and _file != null:   # was the window in the background during a freeze?
			log_event("focus", {"on": what == NOTIFICATION_APPLICATION_FOCUS_IN})


# ---------------------------------------------------------------- public

## Drop a marker ("something weird just happened").
func mark(why := "") -> void:
	Sfx.play("mark")
	log_event("mark", {"note": why})
	if _player != null and is_instance_valid(_player):
		Fx.shockwave((_player as Node3D).global_position + Vector3.UP * 0.1, 2.5, Color(0.3, 1.0, 1.0), Fx.mark_ring)


## Where recordings go, as a normal path (the pause menu opens it).
func folder() -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	return ProjectSettings.globalize_path(dir)


func log_event(kind: String, data := {}) -> void:
	if not enabled or _ended:
		return
	if _file == null:
		_open()
		if _file == null:
			return
	var e := {"t": now(), "ev": kind}
	if _run != null and is_instance_valid(_run):
		e["run_t"] = snappedf(_run.time, 0.01)
	e.merge(data)
	_file.store_line(JSON.stringify(e))
	if not kind in ["s", "hitch", "pause", "unpause"]:
		note(kind)


## Something happened this frame: only the report on a slow one says so.
func note(tag: String) -> void:
	_watch.note(tag)


func note_open() -> bool:
	return _note != null and _note.visible


## Ask what happened (F9). The answer goes in beside the mark.
func open_note() -> void:
	if note_open():
		return
	if _note == null:
		_note = (BackgroundReader.here(NOTE) as PackedScene).instantiate() as MarkNote
		add_child(_note)
		_note.written.connect(func(text: String) -> void: log_event("note", {"text": text, "mark_t": _mark_t}))
	_mark_t = now()
	_note.open()


## No answer (the mark stays).
func close_note() -> void:
	if note_open():
		_note.close()


## What your hits did to enemies: wind-ups cut, conditions started (once per fighter: one moved
## out of the tree and back joins again).
func _on_fighter_joined(f: Fighter) -> void:
	if not f.windup_cut.is_connected(_on_windup_cut):
		f.windup_cut.connect(_on_windup_cut)
	if f.conditions != null and not f.conditions.started.is_connected(_on_enemy_condition):
		f.conditions.started.connect(_on_enemy_condition)


func _on_windup_cut() -> void:
	count("windup_cuts")


func _on_enemy_condition(d: ConditionDef) -> void:
	count("enemy_" + String(d.id))


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if not enabled:
		return
	_bind()
	_write_errors()
	var real_ms := _watch.frame_ms()
	var paused := Screens.is_waiting()
	if paused != _was_paused:
		_was_paused = paused
		log_event("pause" if paused else "unpause")
	if real_ms > hitch_ms and Engine.get_process_frames() > 30:
		log_event("hitch", _watch.report(roundi(real_ms), get_viewport().get_viewport_rid()))
	_watch.turn()
	if not _burst.is_empty() and now() - float(_burst["t"]) > 0.6:
		flush_burst()
	_sample_in -= delta
	if _sample_in <= 0.0 and sample_rate > 0.0 and not get_tree().paused:
		_sample_in = 1.0 / sample_rate
		_sample()
	_flush_in -= delta
	if _flush_in <= 0.0:
		_flush_in = 2.0
		if _file != null:
			_file.flush()


func _input(event: InputEvent) -> void:
	if enabled and not note_open() and event.is_action_pressed("run_mark"):   # (F9: the project's input map)
		mark("F9")
		open_note()
		get_viewport().set_input_as_handled()


func _sample() -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	var p := _player
	var s := {
		"p": _v(p.global_position),
		"spd": snappedf(Vector2(p.velocity.x, p.velocity.z).length(), 0.1),
		"vy": snappedf(p.velocity.y, 0.1),
		"hp": roundi(float(p.health)),
		"floor": p.is_on_floor(),
		"fps": roundi(Engine.get_frames_per_second()),
	}
	if p.sliding:
		s["slide"] = true
	if p.crouching:
		s["crouch"] = true
	var gun: Gun = p.gun
	if gun != null:
		s["ammo"] = gun.ammo
	if _kit_boss() != null:
		s["b"] = _v(_kit.global_position)
		s["bst"] = String(_kit.move.id) if _kit.move != null else String(_kit.situation)
		s["bhp"] = snappedf(_kit.health.health, 0.01)
		s["dist"] = snappedf(_kit.global_position.distance_to(p.global_position), 0.1)
	log_event("s", s)


# ---------------------------------------------------------------- binding

## A new scene is a new player and a new run: listen to them.
func _bind() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = Players.local()
	if _player == null:
		return
	_run = get_tree().get_first_node_in_group("run") as Run
	log_event("scene", {"name": String(get_tree().current_scene.name) if get_tree().current_scene else "",
		"mode": _run.info.key if _run != null else "?"})
	_hear_body(_player)
	_hear_moves(_player)
	_hear_style(_player.style)
	_hear_hits(_player)
	_hear_what_you_carry(_player)
	var counters: Array = _player.event_sources()   # (your weapons and your moves, like the fist and the hook, count their own details)
	if _player.abilities != null:
		counters.append_array(_player.abilities.all())
	for s: Node in counters:
		if s.has_method("bind_telemetry"):
			s.call("bind_telemetry")
	_hear_weapons(_player.arsenal)
	_hear_run()


# Your health: what hurts you, what heals you (heal_rip, heal_rally, heal_parry...), what you rip out (docs/rip_it_out.md).
func _hear_body(p: Player) -> void:
	p.hurt.connect(func(amount: float) -> void:
		count("hurt_" + String(p.last_hurt_source), amount)
		log_event("hurt", {"dmg": amount, "src": p.last_hurt_source, "hp": roundi(float(p.health))}))
	p.died.connect(func() -> void: log_event("died", {"src": p.last_hurt_source}))
	if p.healing != null:
		p.healing.healed.connect(func(amount: float, why: String) -> void: count("heal_" + (why if why != "" else "other"), amount))
	if p.rip != null:
		p.rip.ripped.connect(func(id: StringName, amount: float) -> void:
			count("rip_out", amount)
			log_event("rip", {"move": String(id), "hp": snappedf(amount, 0.1)}))
		p.rip.lost.connect(func(amount: float, why: String) -> void: count("rip_" + why, amount))   # (it came out, but healed nothing)


func _hear_moves(p: Player) -> void:
	p.dashed.connect(func() -> void:
		count("dashes")
		var e := {"speed": snappedf(float(p.get_horizontal_speed()), 0.1), "up": snappedf(p.velocity.y, 0.1)}
		if p.is_dashing():
			e["out"] = snappedf(p.dash.exit_speed(), 0.1)
		log_event("dash", e))
	p.wallran.connect(func(speed: float) -> void:
		count("wallruns")
		log_event("wallrun", {"speed": snappedf(speed, 0.1)}))
	p.air_jumped.connect(func() -> void:
		count("air_jumps")
		log_event("air_jump"))
	p.slammed.connect(func(fall: float) -> void:
		count("slams")
		log_event("slam", {"fall": snappedf(fall, 0.1)}))
	p.dodged.connect(count.bind("dodges"))
	p.perfect_dodged.connect(count.bind("perfect_dodges"))
	p.jumped.connect(note.bind("jump"))
	p.landed.connect(func(_f: float) -> void: note("land"))
	p.mantled.connect(note.bind("mantle"))


# The style meter (docs/style_meter.md): every line it names, every rank change, every move done for the first time.
func _hear_style(style: StyleMeter) -> void:
	if style == null:
		return
	style.scored.connect(func(text: String, pts: float) -> void: log_event("style", {"text": text, "pts": snappedf(pts, 0.1)}))
	style.rank_changed.connect(func(_r: int, up: bool, by_hit: bool) -> void:
		log_event("style_rank", {"rank": style.letter(), "up": up, "by_hit": by_hit}))
	var xxx := style.player.malfunction   # (ready, let out, over)
	xxx.ready_changed.connect(func(is_ready: bool) -> void: log_event("xxx", {"a": "ready" if is_ready else "not ready"}))
	xxx.started.connect(func() -> void: log_event("xxx", {"a": "on"}))
	xxx.ended.connect(func() -> void: log_event("xxx", {"a": "over"}))
	xxx.leapt.connect(func(_at: Node) -> void: count("xxx_leaps"))
	style.found_move.connect(func(id: StringName) -> void: log_event("style_new", {"move": String(id)}))


# Hits that aren't a gun's (a gun counts its own: gun_hits), and each weapon effect that changed a hit, by its title or file.
func _hear_hits(p: Player) -> void:
	p.hit_confirmed.connect(func(r: HitResult) -> void:
		if r.weapon == null or r.weapon.kind != WeaponDef.Kind.GUN:
			count("other_hits")
			count("other_dmg", r.damage))
	p.effect_applied.connect(func(e: WeaponEffect) -> void:
		var title := e.title
		if title == "":
			title = e.resource_path.get_file().get_basename() if e.resource_path != "" else "unnamed"
		count("effect_" + title.replace(" ", "_")))


# Every weapon the same way, whatever works it: used_<id>, landed_<id>, dmg_<id>, kills_<id> (its WeaponDef id). A projectile's
# hit counts for the weapon that fired it, however much later it lands (docs/weapons.md, "Weapon events").
func _hear_weapons(arsenal: Arsenal) -> void:
	if arsenal == null:
		return
	arsenal.swapped.connect(func(w: int) -> void:
		flush_burst()
		count("swaps")
		log_event("swap", {"to": gun_name(w)}))
	arsenal.used.connect(func(d: WeaponDef, a: StringName) -> void:
		if d == null:
			return
		count("used_" + String(d.id))
		var act := d.action(a)
		if act != null and act.button == WeaponAction.UseButton.SECOND:   # (right mouse: the Kickback...)
			count("second_" + String(d.id)))
	arsenal.landed.connect(func(d: WeaponDef, _a: StringName, r: HitResult) -> void:
		if d == null or r == null:
			return
		var wid := String(d.id)
		count("landed_" + wid)
		count("dmg_" + wid, r.damage)
		if r.killed:
			count("kills_" + wid))


# Your loadout (how you switch: key, scroll, radial), your items (each logs its own details), your ammo.
func _hear_what_you_carry(p: Player) -> void:
	var lo := p.loadout
	if lo != null:
		lo.switched.connect(func(how: String) -> void: count("switch_" + how))
		lo.changed.connect(func() -> void:
			log_event("loadout", {"carry": lo.carry, "slots": lo.slot_ids().map(func(s: StringName) -> String: return String(s)), "items": lo.items}))
	if p.items != null:
		for it: Item in p.items.all():
			if it.stat != "":
				it.finished.connect(count.bind(it.stat))
				it.wasted.connect(count.bind(it.stat + "_wasted"))
			it.wasted.connect(log_event.bind(String(it.id) + "_wasted"))
	if p.ammo != null:
		p.ammo.ran_dry.connect(func(slot: int) -> void: count("ammo_dry_" + String(Weapons.def(slot).id)))
		p.ammo.picked_up.connect(func(_share: float) -> void: count("ammo_pickups"))


func _hear_run() -> void:
	if _run == null:
		return
	_run.state_changed.connect(_on_run_state)
	_run.tree_exiting.connect(_end_run.bind("left"))   # (a restart, "leave", the menu, the window closing)
	if _run.state in [Run.State.WARMUP, Run.State.FIGHT]:   # (it started before we listened)
		_on_run_state(Run.State.WARMUP)
	if _run.state == Run.State.FIGHT:   # (no boss: no countdown)
		_on_run_state(Run.State.FIGHT)


## The arena's main fighter (the living one, in a pack); null without a fight. Every fighter of the
## fight is hooked up the first time it's seen (a wave's as they come, a retry's fresh ones): its
## moves, knock-downs, phases and the damage it takes, with its number in the fight ("n").
func _kit_boss() -> Fighter:
	if _run == null or not is_instance_valid(_run) or _run.fight == null or not is_instance_valid(_run.fight) or _run.fight.watched:   # (a friend's fight isn't yours)
		return null
	var f := _run.fight.main_fighter()
	if f != null:
		_kit = f
	for one: Fighter in _run.fight.all_fighters():
		if not _heard.has(one.get_instance_id()):
			_hear(one)
	return _kit if is_instance_valid(_kit) else null


func _hear(f: Fighter) -> void:
	var n := _heard.size() + 1
	_heard[f.get_instance_id()] = n
	f.move_started.connect(func(a: StringName) -> void: count("boss_" + String(a)); log_event("boss_attack", {"a": String(a), "n": n}))
	f.guarded.connect(func(_h: HitInfo) -> void: count("boss_guarded"); log_event("boss_guarded", {"n": n}))
	f.hook_parried.connect(func(_at: Vector3) -> void: count("hooks_parried"); log_event("hook_parried", {"n": n}))
	f.cut_deep.connect(func(_h: HitInfo) -> void: count("deep_cuts"); log_event("deep_cut", {"n": n}))
	f.knocked_down.connect(func(time: float) -> void: count("boss_down"); log_event("boss_down", {"for": time, "n": n}))
	f.hit_taken.connect(func(_h: HitInfo, r: HitResult) -> void:
		if r.extra > 0.0:   # (what the pistol's mark added)
			count("marked_hits")
			count("marked_extra", r.extra))
	if f.tether != null:   # (its cord: each drag, snap and crash)
		f.tether.dragged.connect(func(_w: Fighter) -> void: count("cord_drags"); log_event("cord", {"a": "drag", "n": n}))
		f.tether.snapped.connect(func(_w: Fighter) -> void: count("cord_snaps"); log_event("cord", {"a": "snap", "n": n}))
		f.tether.crashed.connect(func(_w: Fighter) -> void: count("cord_crashes"); log_event("cord", {"a": "crash", "n": n}))
	f.phase_changed.connect(func(ph: int) -> void: log_event("boss_phase", {"phase": ph, "n": n}))
	f.health.damaged.connect(func(amount: float, _at: Vector3, crit: bool) -> void:
		count("boss_dmg", amount)
		if crit:
			count("boss_crit_hits"))


## The style meter's numbers for run_end (how we tune it on real play): best rank, score, time
## at the top, time per rank, the thing used most, damage per thing, how often things went stale.
## {} with no meter (or switched off).
func style_summary() -> Dictionary:
	if _player == null or not is_instance_valid(_player) or _player.style == null or not _player.style.on:
		return {}
	var s: Dictionary = _player.style.fight_stats()
	var per_rank := {}
	for l: String in s["rank_time"]:
		per_rank[l] = snappedf(float(s["rank_time"][l]), 0.1)
	var used := {}
	for t: String in s["used"]:
		used[t] = snappedf(float(s["used"][t]), 0.01)   # (damage: a rifle bullet is 2; before 2026-12-22 all of yours and enemy health were a tenth)
	return {"best": s["best_letter"], "score": roundi(float(s["score"])), "top_time": snappedf(float(s["top_time"]), 0.1),
		"rank_time": per_rank, "moves": s["moves"], "most_used": s["most_used"], "used": used, "went_stale": s["went_stale"],
		"from": (s["from"] as Dictionary).duplicate(), "hurt": roundi(float(s["hurt"])), "best_number": s["best_number"]}


func _on_run_state(s: int) -> void:
	var fresh := s == Run.State.WARMUP or s == Run.State.FIGHT and not _in_run   # (a retry from the death screen skips the 3-2-1)
	if fresh:
		for id: int in _heard.keys():   # (a new fight: the last one's are gone, the numbers start again)
			if not is_instance_id_valid(id) or (instance_from_id(id) as Node).is_queued_for_deletion():
				_heard.erase(id)
	_kit_boss()   # (hook its boss now, not at the first sample: its first hits count too; a retry's fresh one on its FIGHT)
	if fresh:
		flush_burst()   # (shots from before it belong to nothing of this run)
		_run_stats = {}
		_in_run = true
		log_event("run_start", {"tweaks": Lab.tuning(), "boss": _run.boss_label()}.merged({"retry": true} if s == Run.State.FIGHT else {}))
	match s:
		Run.State.FIGHT:
			log_event("fight")
		Run.State.WON:
			_end_run("won")
		Run.State.LOST:
			_end_run("lost")


# The fight is over, or you walked out of it: its summary.
func _end_run(result: String) -> void:
	if not _in_run:
		return
	flush_burst()   # (the burst that ended it: its "gun" event comes before the summary)
	_in_run = false
	var fight_time := _run.fight.time if is_instance_valid(_run.fight) else 0.0   # (what the end screen shows; "time" also runs while nothing is fighting yet)
	var boss_hp := _kit.health.health if _kit_boss() != null else -1.0
	log_event("run_end", {"result": result, "time": snappedf(_run.time, 0.01), "fight_time": snappedf(fight_time, 0.01),
		"boss_hp_left": maxi(roundi(boss_hp), 0), "stats": _rounded(_run_stats), "style": style_summary()})
	if _file != null:
		_file.flush()


# ---------------------------------------------------------------- gun bursts

## The burst for this gun: the one in progress, or a new one (a different gun or a pause
## of 0.6 s ends the last).
func burst_for(w: int) -> Dictionary:
	if not _burst.is_empty() and (int(_burst["w"]) != w or now() - float(_burst["t"]) > 0.6):
		flush_burst()
	if _burst.is_empty():
		_burst = {"w": w, "shots": 0, "hits": 0, "dmg": 0.0, "kills": 0, "dist": [], "t": now()}
	return _burst


## One "gun" event per trigger pull / spray: what you fired, what landed, how far.
func flush_burst() -> void:
	if _burst.is_empty():
		return
	var b := _burst
	_burst = {}
	var e := {"w": gun_name(int(b["w"])), "shots": b["shots"], "hits": b["hits"], "dmg": snappedf(float(b["dmg"]), 0.01), "kills": b["kills"]}
	for k: String in ["second", "aimed"]:   # (of those shots: how many on right mouse, how many aimed)
		if b.has(k):
			e[k] = b[k]
	var d: Array = b["dist"]
	if not d.is_empty():
		d.sort()
		@warning_ignore("integer_division")
		e["dist"] = snappedf(float(d[d.size() / 2]), 0.1)   # median distance of the hits
	log_event("gun", e)


# ---------------------------------------------------------------- helpers

## Add to a run stat (counted in run_end; a weapon's own counters call this: bind_telemetry).
func count(key: String, amount := 1.0) -> void:
	_run_stats[key] = float(_run_stats.get(key, 0.0)) + amount
	if not key.ends_with("_dmg") and not key.begins_with("dmg_"):
		note(key)


func _rounded(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in d:
		out[k] = roundi(float(d[k]))
	return out


## The recorder's clock (seconds; a weapon's own counters use it too: bind_telemetry).
func now() -> float:
	return snappedf((Time.get_ticks_msec() - _t0) / 1000.0, 0.01)


func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1), snappedf(v.z, 0.1)]


func _open() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_prune()
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	path = "%s/%s.jsonl" % [dir, stamp]
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		enabled = false
		push_warning("Telemetry: can't write %s" % path)
		return
	_file.store_line(JSON.stringify({"t": 0.0, "ev": "session", "godot": Engine.get_version_info()["string"],
		"commit": BuildInfo.commit(), "build": BuildInfo.label(), "exported": OS.has_feature("template"), "screen": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]}))


func _close() -> void:
	if _file != null and errors != null:
		_write_errors()
		var c: Dictionary = errors.counts()
		if not c.is_empty():
			log_event("error_counts", {"counts": c})
	if _file != null:
		_file.flush()
		_file.close()
		_file = null


func _prune() -> void:
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".jsonl"))
	files.sort()
	while files.size() >= KEEP_FILES:
		DirAccess.remove_absolute("%s/%s" % [dir, files.pop_front()])


## Errors caught since last frame -> "error" events (kind, msg, where, n = how many times so far).
func _write_errors() -> void:
	if errors == null:
		return
	for e: Dictionary in errors.drain():
		log_event("error", e)


## A weapon's name in recordings (its WeaponDef id: rifle, shotgun, sniper, sword, rail).
static func gun_name(slot: int) -> String:
	var d := Weapons.def(slot)
	return String(d.id) if d != null else "other"


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Telemetry"   ## its section in the Lab (F1)
var lab_tab := "Testing"   ## the Lab tab that section sits in
