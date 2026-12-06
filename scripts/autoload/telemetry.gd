extends Node
## Run recorder ("flight recorder"). Writes what happens while you play to
## lab/runs/<date_time>.jsonl, one JSON object per line, so Claude can read a
## session afterwards instead of you describing it.
##
##   events   hurt (with source), boss hits, boss attacks/phase, dash, slam, parry,
##            reload, deaths, run start/end, frame hitches, your marks
##   samples  every 1/sample_rate s: positions, speed, health, boss state, fps
##   marks    press F9 (or console: mark <text>) when something feels wrong
##
## Cheap: a few dictionaries a second, buffered, flushed to disk every 2 s.
## Off in tests (--lab-defaults) unless enabled by hand.

const DIR := "res://lab/runs"
const KEEP_FILES := 40

@export var enabled := true
@export var sample_rate := 4.0          ## state snapshots per second
@export var hitch_ms := 50.0            ## log frames slower than this

var dir := DIR
var path := ""
var _file: FileAccess
var _t0 := 0
var _sample_in := 0.0
var _flush_in := 2.0
var _player: Node
var _boss: Node
var _run: Node
var _run_stats := {}
var _last_us := 0
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--lab-defaults"):
		enabled = false
	# An exported game can't write into its own folder: record into the player's user folder.
	if OS.has_feature("template"):
		dir = "user://runs"
	_t0 = Time.get_ticks_msec()


func _exit_tree() -> void:
	_close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_CRASH:
		_close()


# ---------------------------------------------------------------- public

## Drop a marker ("something weird just happened").
func mark(note := "") -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.call("play", "mark")
	log_event("mark", {"note": note})
	var fx := get_node_or_null("/root/Fx")
	if _player != null and is_instance_valid(_player) and fx != null:
		fx.call("shockwave", (_player as Node3D).global_position + Vector3.UP * 0.1, 2.5, Color(0.3, 1.0, 1.0))


## Where recordings go, as a normal path (the pause menu opens it).
func folder() -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	return ProjectSettings.globalize_path(dir)


func log_event(kind: String, data := {}) -> void:
	if not enabled:
		return
	if _file == null:
		_open()
		if _file == null:
			return
	var e := {"t": _now(), "ev": kind}
	if _run != null and is_instance_valid(_run):
		e["run_t"] = snappedf(float(_run.get("time")), 0.01)
	e.merge(data)
	_file.store_line(JSON.stringify(e))


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if not enabled:
		return
	_bind()
	# Wall-clock frame time: delta is scaled by hit-stop, which faked "hitches".
	var now_us := Time.get_ticks_usec()
	var real_ms := (now_us - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now_us
	var paused := get_tree().paused
	if paused != _was_paused:
		_was_paused = paused
		log_event("pause" if paused else "unpause")
	if real_ms > hitch_ms and Engine.get_process_frames() > 30:
		log_event("hitch", {"ms": roundi(real_ms)})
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
	if enabled and event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_F9:
		mark("F9")


func _sample() -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	var p := _player as CharacterBody3D
	var s := {
		"p": _v(p.global_position),
		"spd": snappedf(Vector2(p.velocity.x, p.velocity.z).length(), 0.1),
		"vy": snappedf(p.velocity.y, 0.1),
		"hp": roundi(float(p.get("health"))),
		"floor": p.is_on_floor(),
		"fps": roundi(Engine.get_frames_per_second()),
	}
	if p.get("sliding"):
		s["slide"] = true
	if p.get("crouching"):
		s["crouch"] = true
	var gun: Node = p.get("gun")
	if gun != null:
		s["ammo"] = gun.get("ammo")
	if _boss != null and is_instance_valid(_boss) and _boss.is_inside_tree():
		s["b"] = _v((_boss as Node3D).global_position)
		s["bst"] = String(_boss.call("state_name"))
		s["bhp"] = roundi(float(_boss.get_node("HealthComponent").get("health")))
		s["dist"] = snappedf((_boss as Node3D).global_position.distance_to(p.global_position), 0.1)
	log_event("s", s)


# ---------------------------------------------------------------- binding

## (Re)connect whenever the scene is (re)loaded.
func _bind() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return
	_boss = get_tree().get_first_node_in_group("boss")
	_run = get_tree().get_first_node_in_group("run")
	var lab := get_node_or_null("/root/Lab")
	log_event("scene", {"name": String(get_tree().current_scene.name) if get_tree().current_scene else "",
		"mode": ["bonk", "arena", "spindl", "molto", "gloop", "pique"][int(lab.get("scene_mode"))] if lab != null and int(lab.get("scene_mode")) >= 0 else "?"})

	_player.connect("hurt", func(amount: float) -> void:
		_count("hurt_" + String(_player.get("last_hurt_source")), amount)
		log_event("hurt", {"dmg": amount, "src": _player.get("last_hurt_source"), "hp": roundi(float(_player.get("health")))}))
	_player.connect("died", func() -> void: log_event("died", {"src": _player.get("last_hurt_source")}))
	_player.connect("dashed", func() -> void: _count("dashes"))
	_player.connect("air_jumped", func() -> void: _count("air_jumps"); log_event("air_jump"))
	_player.connect("healed", func(amount: float) -> void:
		_count("heals")
		log_event("heal", {"amount": roundi(amount), "hp": roundi(float(_player.get("health"))), "left": _player.get("heals_left")}))
	_player.connect("heal_wasted", func() -> void:
		_count("heals_wasted")
		log_event("heal_wasted"))
	_player.connect("dodged", func() -> void: _count("dodges"))
	var hook: Node = _player.get("grapple")
	if hook != null:
		hook.connect("attached", func(d: float) -> void: _count("grapples"); log_event("grapple", {"dist": snappedf(d, 0.1)}))
	_player.connect("slammed", func(fall: float) -> void: _count("slams"); log_event("slam", {"fall": snappedf(fall, 0.1)}))
	_player.connect("hit_confirmed", func(r: Object) -> void: _count("other_hits"); _count("other_dmg", float(r.get("damage"))))
	var gun: Node = _player.get("gun")
	if gun != null:
		gun.connect("fired", func() -> void: _count("shots"))
		gun.connect("hit_confirmed", func(r: Object) -> void:
			_count("gun_hits")
			_count("gun_dmg", float(r.get("damage")))
			if r.get("crit"):
				_count("gun_crits"))
		gun.connect("reloaded", func(perfect: bool) -> void:
			_count("reloads")
			if perfect:
				_count("perfect_reloads"))
	var melee: Node = _player.get("melee")
	if melee != null:
		melee.connect("punched", func() -> void: _count("punches"))
		melee.connect("parried", func(n: int) -> void: _count("parries", n); log_event("parry", {"n": n}))
	if _boss != null:
		_boss.connect("attack_started", func(a: StringName) -> void: _count("boss_" + String(a)); log_event("boss_attack", {"a": String(a)}))
		_boss.connect("phase_changed", func(ph: int) -> void: log_event("boss_phase", {"phase": ph}))
		_boss.get_node("HealthComponent").connect("damaged", func(amount: float, _at: Vector3, crit: bool) -> void:
			_count("boss_dmg", amount)
			if bool(_boss.get("stunned")):
				_count("boss_dmg_while_stunned", amount)
			if crit:
				_count("boss_crit_hits"))
	if _run != null:
		_run.connect("state_changed", _on_run_state)
		if int(_run.get("state")) == 1:   # countdown already started before we bound
			_on_run_state(1)


func _on_run_state(s: int) -> void:
	match s:
		1:   # WARMUP
			_run_stats = {}
			var lab := get_node_or_null("/root/Lab")
			log_event("run_start", {"tweaks": lab.get("_overrides") if lab != null else {},
				"boss": _run.call("boss_label"), "best": _run.get("best")})
		2:
			log_event("fight")
		3, 4:
			var boss_hp := -1.0
			if _boss != null and is_instance_valid(_boss):
				boss_hp = float(_boss.get_node("HealthComponent").get("health"))
			log_event("run_end", {"result": "won" if s == 3 else "lost", "time": snappedf(float(_run.get("time")), 0.01),
				"boss_hp_left": maxi(roundi(boss_hp), 0), "new_best": _run.get("new_best"), "stats": _rounded(_run_stats)})
			if _file != null:
				_file.flush()


# ---------------------------------------------------------------- helpers

func _count(key: String, amount := 1.0) -> void:
	_run_stats[key] = float(_run_stats.get(key, 0.0)) + amount


func _rounded(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in d:
		out[k] = roundi(float(d[k]))
	return out


func _now() -> float:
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
		"commit": _git_commit(), "exported": OS.has_feature("template"), "screen": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]}))


func _close() -> void:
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
	var head := FileAccess.get_file_as_string("res://.git/HEAD").strip_edges()
	if head.begins_with("ref: "):
		return FileAccess.get_file_as_string("res://.git/" + head.substr(5)).strip_edges().left(7)
	return head.left(7)
