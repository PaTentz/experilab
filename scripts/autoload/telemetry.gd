extends Node
## Run recorder ("flight recorder"). Writes what happens while you play to
## lab/runs/<date_time>.jsonl, one JSON object per line, so Claude can read a
## session afterwards instead of you describing it.
##
##   events   hurt (with source), boss hits, boss attacks/phase, dash, slam, parry,
##            every weapon by its id in the run stats (used_, landed_, dmg_, kills_), each
##            weapon effect that changed a hit (effect_<its title>), enemy shots your shotgun
##            popped (shots_cleared), wind-ups cut (windup_cuts), conditions started on enemies
##            (enemy_<id>), switches by how (switch_key, switch_scroll, switch_radial), ammo
##            running dry (ammo_dry_<weapon>), ammo pickups, loadout changes,
##            reload, deaths, run start/end, frame hitches, your marks
##   hitches  also say what happened in the 2 frames before ("before": shots, hits, swaps,
##            jumps…), how many nodes spawned, and which scenes appeared for the first
##            time ("new"): first-time effects are the usual GPU warm-up suspects
##   samples  every 1/sample_rate s: positions, speed, health, boss state, fps
##   marks    press F9 (or console: mark <text>) when something feels wrong
##
## Cheap: a few dictionaries a second, buffered, flushed to disk every 2 s.
## Off in tests (--lab-defaults) unless enabled by hand.

const DIR := "res://lab/runs"
const KEEP_FILES := 40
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
var _kit: Fighter   ## (a Fight Kit mode) its main fighter, recorded like a boss
var _heard := {}    ## (a Fight Kit mode) every fighter of it being recorded: instance id -> its number in the fight (1, 2...)
var _run: Run
var _run_stats := {}
var _in_run := false         ## a fight is on: its numbers are being counted (run_start written, run_end not yet)
var _burst := {}           ## the trigger pull in progress (one "gun" event when it ends): w, shots, hits, dmg, kills, dist, t
var _last_us := 0
var _was_paused := false
var _ended := false         ## the game is closing and the recording is done: a late line would start a new, empty one
## What happened recently, for hitch reports: this frame and the one before.
var _recent := {}          ## tag -> count
var _recent_prev := {}
var _spawned := 0
var _spawned_prev := 0
var _new := []             ## scenes seen for the first time this frame
var _new_prev := []
var _seen_scenes := {}
var errors: ErrorLog           ## catches errors/warnings while recording (see error_log.gd)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	Fighters.events.joined.connect(_on_fighter_joined)
	if OS.get_cmdline_user_args().has("--lab-defaults"):
		enabled = false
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
func mark(note := "") -> void:
	Sfx.play("mark")
	log_event("mark", {"note": note})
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


## (Also for a weapon's own notes: bind_telemetry.) Remember that something happened this frame (shows up in the next hitch report).
func note(tag: String) -> void:
	if _recent.size() < 16 or _recent.has(tag):
		_recent[tag] = int(_recent.get(tag, 0)) + 1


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


func _on_node_added(n: Node) -> void:
	_spawned += 1
	var scene := n.scene_file_path
	if scene != "" and not _seen_scenes.has(scene):
		_seen_scenes[scene] = true
		if _new.size() < 8:
			_new.append(scene.get_file().get_basename())


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if not enabled:
		return
	_bind()
	_write_errors()
	# Wall-clock frame time: delta is scaled by hit-stop, which faked "hitches".
	var now_us := Time.get_ticks_usec()
	var real_ms := (now_us - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now_us
	var paused := Net.is_paused()
	if paused != _was_paused:
		_was_paused = paused
		log_event("pause" if paused else "unpause")
	if real_ms > hitch_ms and Engine.get_process_frames() > 30:
		log_event("hitch", _hitch_context(roundi(real_ms)))
	var r := _recent_prev   # (the two swap and the old one is emptied: nothing new made every frame)
	_recent_prev = _recent
	_recent = r
	_recent.clear()
	_spawned_prev = _spawned
	_spawned = 0
	var n := _new_prev
	_new_prev = _new
	_new = n
	_new.clear()
	if not _burst.is_empty() and now() - float(_burst["t"]) > 0.6:
		flush_burst()
	_sample_in -= delta
	if _sample_in <= 0.0 and sample_rate > 0.0:
		_sample_in = 1.0 / sample_rate
		_sample()
	_flush_in -= delta
	if _flush_in <= 0.0:
		_flush_in = 2.0
		if _file != null:
			_file.flush()


func _input(event: InputEvent) -> void:
	if note_open():
		if event.is_action_pressed("ui_cancel"):   # skip the note, keep the mark
			close_note()
			get_viewport().set_input_as_handled()
		return
	if enabled and event.is_action_pressed("run_mark"):   # (F9: the project's input map)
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

## (Re)connect whenever the scene is (re)loaded.
func _bind() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = Players.local()
	if _player == null:
		return
	_run = get_tree().get_first_node_in_group("run") as Run
	log_event("scene", {"name": String(get_tree().current_scene.name) if get_tree().current_scene else "",
		"mode": Modes.key_of(Lab.scene_mode),
		"arena": _run.arena.to_lower() if _run != null else "?"})

	_player.hurt.connect(func(amount: float) -> void:
		count("hurt_" + String(_player.last_hurt_source), amount)
		log_event("hurt", {"dmg": amount, "src": _player.last_hurt_source, "hp": roundi(float(_player.health))}))
	_player.died.connect(func() -> void: log_event("died", {"src": _player.last_hurt_source}))
	if _player.style != null:   # the style meter (docs/style_meter.md): every line it names, every rank change
		_player.style.scored.connect(func(text: String, pts: float) -> void: log_event("style", {"text": text, "pts": snappedf(pts, 0.1)}))
		_player.style.rank_changed.connect(func(_r: int, up: bool, by_hit: bool) -> void:
			log_event("style_rank", {"rank": _player.style.letter(), "up": up, "by_hit": by_hit}))
		_player.style.found_move.connect(func(id: StringName) -> void: log_event("style_new", {"move": String(id)}))
	if _player.healing != null:   # every heal by where it came from (run_end stats: heal_rip, heal_rally, heal_parry...)
		_player.healing.healed.connect(func(amount: float, why: String) -> void: count("heal_" + (why if why != "" else "other"), amount))
	if _player.rip != null:   # rip it out (docs/rip_it_out.md): each rip, and health that came out but healed nothing
		_player.rip.ripped.connect(func(id: StringName, amount: float) -> void: count("rip_out", amount); log_event("rip", {"move": String(id), "hp": snappedf(amount, 0.1)}))
		_player.rip.lost.connect(func(amount: float, why: String) -> void: count("rip_" + why, amount))
	_player.dashed.connect(func() -> void: count("dashes"); log_event("dash", {"speed": snappedf(float(_player.get_horizontal_speed()), 0.1), "up": snappedf(_player.velocity.y, 0.1)}.merged(
		{"out": snappedf(_player.dash.exit_speed(), 0.1)} if _player.is_dashing() else {})))
	_player.wallran.connect(func(speed: float) -> void: count("wallruns"); log_event("wallrun", {"speed": snappedf(speed, 0.1)}))
	_player.jumped.connect(func() -> void: note("jump"))
	_player.landed.connect(func(_f: float) -> void: note("land"))
	_player.mantled.connect(func() -> void: note("mantle"))
	_player.air_jumped.connect(func() -> void: count("air_jumps"); log_event("air_jump"))
	_player.effect_applied.connect(func(e: WeaponEffect) -> void:   # each weapon effect that changed a hit, by its title (or file)
		count("effect_" + (e.title if e.title != "" else (e.resource_path.get_file().get_basename() if e.resource_path != "" else "unnamed")).replace(" ", "_")))
	if _player.items != null:   # every item: counted when it takes effect (it logs its own details)
		for it: Item in _player.items.all():
			if it.stat != "":
				var stat := it.stat
				it.finished.connect(func() -> void: count(stat))
				it.wasted.connect(func() -> void: count(stat + "_wasted"))
			var id := String(it.id)
			it.wasted.connect(func() -> void: log_event(id + "_wasted"))
	_player.dodged.connect(func() -> void: count("dodges"))
	_player.perfect_dodged.connect(func() -> void: count("perfect_dodges"))
	_player.slammed.connect(func(fall: float) -> void: count("slams"); log_event("slam", {"fall": snappedf(fall, 0.1)}))
	_player.hit_confirmed.connect(func(r: HitResult) -> void:   # (hits not from a gun: those count in gun_hits)
		if r.weapon == null or r.weapon.kind != WeaponDef.Kind.GUN:
			count("other_hits")
			count("other_dmg", r.damage))
	if _player.loadout != null:   # how you switch (key / scroll / radial), what you carry
		_player.loadout.switched.connect(func(how: String) -> void: count("switch_" + how))
		_player.loadout.changed.connect(func() -> void:
			log_event("loadout", {"carry": _player.loadout.carry, "slots": _player.loadout.slot_ids().map(func(s: StringName) -> String: return String(s)), "items": _player.loadout.items}))
	if _player.ammo != null:   # ammo on: running dry (by weapon), pickups
		_player.ammo.ran_dry.connect(func(slot: int) -> void: count("ammo_dry_" + String(Weapons.def(slot).id)))
		_player.ammo.picked_up.connect(func(_share: float) -> void: count("ammo_pickups"))
	# Your weapons and your moves (the fist, the hook) each count their own details (bind_telemetry).
	var counters: Array = _player.event_sources()
	if _player.abilities != null:
		counters.append_array(_player.abilities.all())
	for s: Node in counters:
		if s.has_method("bind_telemetry"):
			s.call("bind_telemetry")
	if _player.arsenal != null:
		_player.arsenal.swapped.connect(func(w: int) -> void:
			flush_burst()
			count("swaps")
			log_event("swap", {"to": gun_name(w)}))
	# Every weapon the same way, whatever works it (a gun, the sword, the Lab's test launcher, new
	# families later): used_<id>, landed_<id>, dmg_<id>, kills_<id> (its WeaponDef id). A
	# projectile's hit counts for the weapon that fired it, however much later it lands.
	# (The holder's weapon events: docs/weapons.md "Weapon events".)
	if _player.arsenal != null:
		_player.arsenal.used.connect(func(d: WeaponDef, a: StringName) -> void:
			if d == null:
				return
			count("used_" + String(d.id))
			var act := d.action(a)
			if act != null and act.button == WeaponAction.UseButton.SECOND:   # (right mouse: the Kickback...)
				count("second_" + String(d.id)))
		_player.arsenal.landed.connect(func(d: WeaponDef, _a: StringName, r: HitResult) -> void:
			if d == null or r == null:
				return
			var wid := String(d.id)
			count("landed_" + wid)
			count("dmg_" + wid, r.damage)
			if r.killed:
				count("kills_" + wid))
	if _run != null:
		_run.state_changed.connect(_on_run_state)
		if _run.state in [Run.State.WARMUP, Run.State.FIGHT]:   # it already started before we bound
			_on_run_state(1)
		if _run.state == Run.State.FIGHT:   # (no boss: no countdown)
			_on_run_state(2)


## (a Fight Kit mode) The arena's main fighter (the living one, in a pack). Every fighter of the
## fight is hooked up the first time it's seen (a wave's as they come, a retry's fresh ones): its
## moves, knock-downs, phases and the damage it takes, with its number in the fight ("n").
func _kit_boss() -> Fighter:
	if _run == null or not is_instance_valid(_run) or _run.fight == null or not is_instance_valid(_run.fight):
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
		"rank_time": per_rank, "moves": s["moves"], "most_used": s["most_used"], "used": used, "went_stale": s["went_stale"]}


func _on_run_state(s: int) -> void:
	var fresh := s == 1 or s == 2 and not _in_run   # (a retry from the death screen skips the 3-2-1: straight to FIGHT)
	if fresh:
		for id: int in _heard.keys():   # (a new fight: the last one's are gone, the numbers start again)
			if not is_instance_id_valid(id) or (instance_from_id(id) as Node).is_queued_for_deletion():
				_heard.erase(id)
	_kit_boss()   # (a Fight Kit fight: hook its boss now, not at the first sample: its first hits count too; a retry's fresh one on its FIGHT)
	if fresh:
		flush_burst()   # (shots from before it belong to nothing of this run)
		_run_stats = {}
		_in_run = true
		log_event("run_start", {"tweaks": Lab._overrides, "boss": _run.boss_label()}.merged({"retry": true} if s == 2 else {}))
	match s:
		2:
			log_event("fight")
		3, 4:
			flush_burst()   # (the burst that ended it: its "gun" event comes before the summary)
			_in_run = false
			var boss_hp := -1.0
			if _kit_boss() != null:
				boss_hp = _kit.health.health
			log_event("run_end", {"result": "won" if s == 3 else "lost", "time": snappedf(_run.time, 0.01),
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
	var name: String = gun_name(int(b["w"]))
	var e := {"w": name, "shots": b["shots"], "hits": b["hits"], "dmg": snappedf(float(b["dmg"]), 0.01), "kills": b["kills"]}
	for k: String in ["second", "aimed"]:   # (of those shots: how many on right mouse, how many aimed)
		if b.has(k):
			e[k] = b[k]
	var d: Array = b["dist"]
	if not d.is_empty():
		d.sort()
		e["dist"] = snappedf(float(d[d.size() / 2]), 0.1)   # median distance of the hits
	log_event("gun", e)


# ---------------------------------------------------------------- helpers

## Add to a run stat (counted in run_end; a weapon's own counters call this: bind_telemetry).
func count(key: String, amount := 1.0) -> void:
	_run_stats[key] = float(_run_stats.get(key, 0.0)) + amount
	if not key.ends_with("_dmg") and not key.begins_with("dmg_"):
		note(key)


## A hitch report: how long, plus what happened in the 2 frames before it.
func _hitch_context(ms: int) -> Dictionary:
	var before := _recent_prev.duplicate()
	for k: String in _recent:
		before[k] = int(before.get(k, 0)) + int(_recent[k])
	var d := {"ms": ms, "spawned": _spawned_prev + _spawned}
	if not before.is_empty():
		d["before"] = before
	var fresh: Array = _new_prev + _new
	if not fresh.is_empty():
		d["new"] = fresh
	# Where the time went (ms, the last measured frame) and what state the window was in.
	var vp := get_viewport().get_viewport_rid()
	d["cost"] = {"proc": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1),
		"phys": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1),
		"draw_cpu": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), 0.1),
		"gpu": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp), 0.1),
		"calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}
	d["win"] = {"focus": DisplayServer.window_is_focused(), "mode": DisplayServer.window_get_mode(), "mouse": Input.mouse_mode, "paused": Net.is_paused()}
	return d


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
		"commit": _git_commit(), "build": build_id(), "exported": OS.has_feature("template"), "screen": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]}))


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


func _git_commit() -> String:
	var info := _build_info()
	if info.has("commit"):
		return String(info["commit"])
	var head := FileAccess.get_file_as_string("res://.git/HEAD").strip_edges()
	if head.begins_with("ref: "):
		return FileAccess.get_file_as_string("res://.git/" + head.substr(5)).strip_edges().left(7)
	return head.left(7)


# ---------------------------------------------------------------- build stamp

## Written into exported builds by addons/build_stamp (commit + date).
const BUILD_INFO := "res://build_info.json"

func _build_info() -> Dictionary:
	if not FileAccess.file_exists(BUILD_INFO):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUILD_INFO))
	return d if d is Dictionary else {}


## The commit this game was built from ("09b3865"; "" if unknown). Online play only lets
## games of the same commit play together.
func commit() -> String:
	return _git_commit()


## "build 09b3865 · 2026-12-06" in exports, "dev build 09b3865" from the editor.
func build_id() -> String:
	var info := _build_info()
	if info.has("commit"):
		return "build %s · %s" % [info["commit"], info.get("date", "")]
	var c := _git_commit()
	return "dev build " + c if c != "" else "dev build"


# ---------------------------------------------------------------- F9 note

var last_note := ""          ## the last note written (tests)
var _note_layer: CanvasLayer
var _note_edit: LineEdit
var _note_mark_t := 0.0


func note_open() -> bool:
	return _note_layer != null and _note_layer.visible


## F9: freeze the game and ask what happened, in one line. Enter saves it into the
## recording next to the mark, Esc skips (the mark stays).
func open_note() -> void:
	if note_open():
		return
	if _note_layer == null:
		_build_note()
	_note_mark_t = now()
	_note_edit.text = ""
	_note_layer.visible = true
	Screens.settle()
	_note_edit.grab_focus()


func submit_note(text: String) -> void:
	text = text.strip_edges()
	if text != "":
		last_note = text
		log_event("note", {"text": text, "mark_t": _note_mark_t})
	close_note()


func close_note() -> void:
	if not note_open():
		return
	_note_layer.visible = false
	_note_edit.release_focus()
	Screens.settle()


func _build_note() -> void:
	_note_layer = CanvasLayer.new()
	_note_layer.layer = 95   # over the pause menu, under the Lab
	_note_layer.visible = false
	add_child(_note_layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -380.0
	panel.offset_right = 380.0
	panel.offset_top = -230.0
	panel.offset_bottom = -120.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.04, 0.14, 0.92)
	bg.border_color = Color(0.3, 1.0, 1.0)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(10)
	bg.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", bg)
	_note_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var l := Label.new()
	l.text = "what happened? one line is plenty"
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.3, 1.0, 1.0))
	v.add_child(l)
	_note_edit = LineEdit.new()
	_note_edit.placeholder_text = "e.g. didn't see the grab coming, this jump felt floaty"
	_note_edit.max_length = 200
	_note_edit.add_theme_font_size_override("font_size", 20)
	_note_edit.text_submitted.connect(submit_note)
	v.add_child(_note_edit)
	var hint := Label.new()
	hint.text = "enter: save   ·   esc: skip"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	v.add_child(hint)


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
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Telemetry"   ## its section in the Lab (F1)
var lab_tab := "Testing"   ## the Lab tab that section sits in
