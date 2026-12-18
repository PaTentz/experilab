class_name RageLabLog
extends RefCounted

# THE PLAYABLE LAB's playtest log: per section the same numbers the climber reports (flings and minutes
# from first reaching a section to first reaching the next one, falls, metres lost), plus every fall with
# where it started and ended — where people fail is the first thing to tune (death heatmaps). Written to
# user://tower_lab_logs/lab_<date>_<time>.txt after every section cleared, fall and on leaving.

var _path := ""
var _setup := ""
var _per: Array = []           # per tower section: {flings, falls, lost, enter_f, enter_t, cleared_f, cleared_t}
var _falls: Array[String] = []
var _flings := 0
var _furthest := -1


func _init(setup_line: String) -> void:
	_setup = setup_line
	for s in RageTower.SECTIONS.size():
		_per.append({"flings": 0, "falls": 0, "lost": 0, "enter_f": -1, "enter_t": 0.0, "cleared_f": -1, "cleared_t": 0.0})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tower_lab_logs"))
	_path = "user://tower_lab_logs/lab_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")


func path() -> String:
	return ProjectSettings.globalize_path(_path)


# --- EVERY FLING (2026-12-02): the data to calibrate the climber's human model (its aim error, learning,
# aim time — all assumptions until now) against a real player. One CSV row per fling, next to the text log:
# lab_<date>_flings.csv. The drag is recovered from the launch velocity (v = 324 x sqrt(power), measured exact).
# Lab jumps (PgUp/PgDn/Home/start) are rows too, so an analyzer can leave skipped sections out.
const CSV_HEAD := "kind,n,t,section,wind,charges,from_x,from_row,vx,vy,power,angle,aim_s,from_air,land_x,land_row,land_section,flight_s,settled"
var _csv := ""


func csv_path() -> String:
	return ProjectSettings.globalize_path(_csv)


func _csv_line(line: String) -> void:
	if _csv == "":
		_csv = _path.trim_suffix(".txt") + "_flings.csv"
		var h := FileAccess.open(_csv, FileAccess.WRITE)
		if h == null:
			return
		h.store_line("# %s | tower v%d | sticky %s" % [_setup, RageTower.TOWER_VERSION, str(RageLabArgs.stick_landing)])
		h.store_line(CSV_HEAD)
		h.close()
	var f := FileAccess.open(_csv, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.close()


# A finished fling (r: RageManager's record). power and angle are the drag's: power 0..1 as the game reads it,
# angle in degrees from straight up (+ = to the right).
func shot(r: Dictionary) -> void:
	var v: Vector2 = r.v
	var power := pow(clampf(v.length() / 324.0, 0.0, 1.0), 2.0)
	var angle := rad_to_deg(Vector2.UP.angle_to(v)) if v.length() > 0.1 else 0.0
	_csv_line("fling,%d,%.2f,%d,%d,%d,%.1f,%.2f,%.1f,%.1f,%.3f,%.1f,%.2f,%d,%.1f,%.2f,%d,%.2f,%d" % [
		r.n, r.t, r.section, r.wind, r.charges, r.from_x, r.from_row, v.x, v.y, power, angle, r.aim_s,
		1 if r.from_air else 0, r.land_x, r.land_row, r.land_section, r.flight_s, 1 if r.settled else 0])


# A lab jump: everything between this and the next one is a separate attempt.
func teleport(t: float, to_section: int) -> void:
	_csv_line("jump,%d,%.2f,%d,,,,,,,,,,,,,,," % [_flings, t, to_section])


# Each physics frame (cheap): which section the knight is in, and the run clock.
func track(section: int, t: float) -> void:
	if section < 0:
		return
	if _per[section].enter_f < 0:
		_per[section].enter_f = _flings
		_per[section].enter_t = t
	# reaching a section above clears every section below it that was entered
	if section > _furthest:
		for s in range(0, section):
			if _per[s].enter_f >= 0 and _per[s].cleared_f < 0:
				_per[s].cleared_f = _flings - _per[s].enter_f
				_per[s].cleared_t = t - _per[s].enter_t
		var was := _furthest
		_furthest = section
		if was >= 0:
			write()


func fling(section: int) -> void:
	_flings += 1
	if section >= 0:
		_per[section].flings += 1


func fall(section: int, from_m: int, to_m: int, x: float) -> void:
	if section < 0:
		return
	_per[section].falls += 1
	_per[section].lost += maxi(0, from_m - to_m)
	_falls.append("  fall in %s: %d m -> %d m (lost %d m) at x %.0f" % [RageTower.SECTIONS[section].name, from_m, to_m, from_m - to_m, x])
	write()


func write() -> void:
	var lines := PackedStringArray([_setup, "flings %d" % _flings, ""])
	for s in _per.size():
		var p: Dictionary = _per[s]
		if p.enter_f < 0:
			continue
		var clear := "cleared in %d flings, %.1f min" % [p.cleared_f, p.cleared_t / 60.0] if p.cleared_f >= 0 else "not cleared yet"
		lines.append("  s%d %-18s %s | here: flings %d, falls %d, lost %d m" % [s, RageTower.SECTIONS[s].name, clear, p.flings, p.falls, p.lost])
	lines.append("")
	lines.append("FALLS (%d):" % _falls.size())
	lines.append_array(_falls)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()


# One section's numbers so far (the lab panel's THIS SECTION).
func section_line(s: int) -> String:
	if s < 0 or s >= _per.size() or _per[s].enter_f < 0:
		return "not entered yet"
	var p: Dictionary = _per[s]
	var clear := "cleared in %d flings, %.1f min" % [p.cleared_f, p.cleared_t / 60.0] if p.cleared_f >= 0 else "not cleared yet"
	return "flings %d, falls %d, lost %d m\n%s" % [p.flings, p.falls, p.lost, clear]
