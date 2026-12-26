class_name FightRecords
## Your record of each fight, kept between sessions (tries, best, wins, times, what killed you). FightArena writes one as a try ends, the
## end screen shows it (FightUi), and WallCuts keeps the cuts in the hall's wall in it. A test run (SafeFile.scripted_run) never writes yours.
##
## One fight's record: {tries, best, best_phase, won, wins, best_time, total_time (seconds, every try), cleared / died: {phase: times you
## got past it / a try ended in it}, killed_by: {what: times it killed you}, best_split: {phase: your fastest time through it}, best_style,
## best_style_letter, best_style_score, best_sum, best_sum_letter (the points at the end), wall_cuts, best_wave, best_wave_together (the endless mode: the furthest wave you reached, alone and with friends)}.

const PATH := "user://fight_records.json"

static var all := {}         ## a fight's key (key_of) -> its record
static var path := PATH      ## where they're kept (tests point it at a throwaway file)
static var loaded := false   ## the file was read


## The name a fight goes by in the file: the path its scene had when the first record was saved. Never change it: every
## fight anyone has would look never played (older games share the file too). So an arena's scene can move to any folder, but
## renaming its file starts a new record.
static func key_of(scene_path: String) -> String:
	return "res://scenes/" + "kit/arenas/" + scene_path.get_file()   # (in two parts: a name, no folder of today)


## The record with this key (a new one if it was never played).
static func of(key: String) -> Dictionary:
	read()
	if not all.has(key):
		all[key] = {"tries": 0, "best": 0.0, "best_phase": 1, "won": false, "best_time": -1.0}
	return all[key]


## This run keeps nothing: a test on your real file, or a scene you only try out (PlayAlone).
static func hands_off() -> bool:
	return not SafeFile.keeps_fights(path, PATH)


## Read the file again before the next answer: the fights since don't count (PlayAlone).
static func forget() -> void:
	loaded = false
	all = {}


static func read() -> void:
	if loaded:
		return
	loaded = true
	var data: Variant = SafeFile.read_json(path)
	if data is Dictionary:
		for k: String in data:
			if data[k] is Dictionary:
				all[k] = data[k]


static func save() -> void:
	if not hands_off():
		SafeFile.write_text(path, JSON.stringify(all, "  "))


## A try is over, won or lost: it counts (not practice: the arena sees to that).
static func add_try(a: FightArena) -> void:
	var r := a.record()
	r["tries"] = int(r["tries"]) + 1
	r["total_time"] = float(r.get("total_time", 0.0)) + a.time
	if a.won:
		r["best"] = 1.0
		r["won"] = true
		r["wins"] = int(r.get("wins", 0)) + 1
		if Lab.tweaked().is_empty() and (float(r["best_time"]) < 0.0 or a.time < float(r["best_time"])):   # (a fight the Lab changed can't set a best time)
			r["best_time"] = a.time
	else:
		if a.progress > float(r["best"]):
			r["best"] = a.progress
			r["best_phase"] = a.phase_reached
		_count(r, "died", str(a.phase_reached))
		if a.killed_by != "":
			_count(r, "killed_by", a.killed_by)
	add_style(r)
	add_sum(r, FightScore.of(a, Players.local()))
	save()


## You got past `phase` in `seconds`: its count and best (a fight the Lab changed sets no best).
static func add_cleared(r: Dictionary, phase: String, seconds: float) -> void:
	_count(r, "cleared", phase)
	var best: Dictionary = r.get("best_split", {})
	if Lab.tweaked().is_empty() and (not best.has(phase) or seconds < float(best[phase])):
		best[phase] = seconds
		r["best_split"] = best


## Your style this try (docs/style_meter.md, "Ranks"): the best rank you ever reached here and the best score.
static func add_style(r: Dictionary) -> void:
	var p := Players.local()
	if p == null or p.style == null or not p.style.on:
		return
	var s := p.style.fight_stats()
	if int(s["best_rank"]) > int(r.get("best_style", -1)):
		r["best_style"] = int(s["best_rank"])
		r["best_style_letter"] = String(s["best_letter"])
	r["best_style_score"] = maxf(float(r.get("best_style_score", 0.0)), roundf(float(s["score"])))


## The most points a try in it gave you at its end, and the letter they were (FightScore).
static func add_sum(r: Dictionary, score: FightScore) -> void:
	if score != null and score.sum > int(r.get("best_sum", 0)):
		r["best_sum"] = score.sum
		r["best_sum_letter"] = score.letter


# One more in one of its counts: r[what][key].
static func _count(r: Dictionary, what: String, key: String) -> void:
	var d: Dictionary = r.get(what, {})
	d[key] = int(d.get(key, 0)) + 1
	r[what] = d
