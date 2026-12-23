class_name FighterAnswers
extends RefCounted
## What a fighter makes of what you do (Fighter.answers): its reflexes (Reflexes), the move made to answer how you got out of the last one
## (MoveDef.answers), and a second cut to the side you always dash to (MoveDef.at_your_dash). Each thing you do is answered or let be once.

const SIDE_LEAST := 3.0   ## a wall closer than this many metres on that side: you can't dash there, it doesn't cut there
const SIDE_WAIT := 0.08   ## the second cut leaves at least this long after the first (seconds): you see two
const TEMPO_LEAST := 0.6   ## a wind-up can be drawn out to this share of its speed, to fall as you land...
const TEMPO_MOST := 1.2    ## ...or hurried to this much

var f: Fighter
var _answered := -1      # the last dodge of yours it answered, or let be (LastDodge.n)
var _dashes_seen := -1   # how many dashes of yours it has seen (LastDodge.dashes); below 0: it didn't look yet
var _reader: ThreatReader


func _init(of: Fighter) -> void:
	f = of


## One of its reflexes, if what you do calls for it. Did it?
func reflex(d: float, delta: float) -> bool:
	if f.reflexes == null:
		return false
	if _reader == null or not is_instance_valid(_reader):
		_reader = ThreatReader.find(f.get_tree())
	var bits := _reader.read(f) if _reader != null else 0
	var r := f.reflexes.tick(bits, d, delta, f.rng)
	if r != null:
		if not f.blocked.has(r.move) and _may_do(r, d) and f.force_move(r.move):
			f.reflexed.emit(r.move)
			return true
		f.reflexes.give_back(r)   # (couldn't start: not counted against it)
	return false


# May it do this reflex now? One that waits its turn (ReflexDef.waits_turn) follows the rules of its own attacks: range,
# sight, cooldown, a ticket (its patience doesn't count: you gave it its moment).
func _may_do(r: ReflexDef, d: float) -> bool:
	if not r.waits_turn:
		return true
	var m := f.move_by_id(r.move)
	if not MovePicker.allowed(m, &"fight", f.phase, d, f.angle_to_target(), f.cooling, f.blocked_now(false), f.free_spots()):
		return false
	return not m.is_attack() or Fighters.take_ticket(f, m)


## The move made for the last thing you did to get out of the way, if it has one, saw it, it fits now, and it feels like it (null: none).
## Its guard comes before that.
func pick() -> MoveDef:
	var g := f.guard.wanted()
	if g != null:
		return g
	if not f.has_answers or f.def.answer_chance <= 0.0 or not f.target_alive():
		return null
	var d := LastDodge.of(f.target)
	if d.what == &"" or d.n == _answered or d.since() < f.def.answer_delay or d.since() > f.def.answer_within:
		return null
	for m in f.moves:
		if m == null or m.answers == "" or StringName(m.answers) != d.what or not f.has_animation(m.id):
			continue
		if not MovePicker.fits(m, &"fight", f.phase, f.distance(), f.angle_to_target(), f.cooling, f.blocked_now(false), {}):
			continue
		if m.answers == "slide" and f.target.get("sliding") != true:   # (you're up again: it would only hit the floor)
			continue
		if m.times_to_landing and landing_tempo(m) <= 0.0:   # (not yet, or too late: it looks again with its next one)
			continue
		_answered = d.n
		return m if f.rng.randf() < f.def.answer_chance else null
	return null


## How fast `m` has to go for its blow to fall as you land; 0 = it can't.
func landing_tempo(m: MoveDef) -> float:
	var t := Foresight.lands_in(f.target)
	if t <= 0.0:
		return 0.0
	var k := f.seconds_of(m, 0.0, f.timeline(m.id).acts_at) / t
	return k if k >= TEMPO_LEAST and k <= TEMPO_MOST else 0.0


## It keeps an eye on you: which side you dash to, and how far (Habits).
func watch_your_dashes() -> void:
	var d := LastDodge.of(f.target)
	if d.dashes == _dashes_seen:
		return
	if _dashes_seen >= 0 and f.situation != &"idle":
		var to := (f.global_position - d.from) * Vector3(1, 0, 1)
		var far := d.went * Vector3(1, 0, 1)
		if to.length() > 0.5:
			f.habits.dashed(far.dot(to.normalized().cross(Vector3.UP)), far.length(), d.took)
	_dashes_seen = d.dashes


## You always dash to the same side: a second cut goes to where that dash would end, there as it ends. `at`: where it leaves from.
func cut_your_side(v: VolleyDef, muzzle: Node3D, at: Vector3) -> void:
	var side := f.habits.dash_side(f.def.dash_habit_after)
	if side.is_empty() or v.shot == null:
		return
	var to := Volley.lead(v, at, f.target)
	var off := (-to * Vector3(1, 0, 1)).normalized().cross(Vector3.UP) * float(side[0])
	var chest := f.target.global_position + Vector3.UP * 0.9
	var wall := f.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + off, Layers.SOLID, [f.get_rid()]))
	if not wall.is_empty():
		off = off.normalized() * maxf((wall["position"] as Vector3).distance_to(chest) - 0.5, 0.0)
	if off.length() < SIDE_LEAST:
		return
	var pace_of := maxf(v.shot.speed * Shot.speed_scale, 1.0)
	var wait := clampf(float(side[1]) + (to.length() - (to + off).length()) / pace_of, SIDE_WAIT, 0.5)
	Volley.start(v, f, muzzle, f.target, f.arena, at, -f.global_basis.z, f.get_parent(), 0, {}, at + to + off, wait)
