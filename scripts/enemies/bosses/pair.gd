@icon("res://assets/editor_icons/arena.svg")
class_name Pair
extends Node
## Two fighters that are one boss (docs/bosses.md, "Two that are one boss"): a node called "Pair" in a FightArena takes its first two fighters. They keep you
## between them and share their strings (PairDef): one blow at a time, never two at the same moment. Parry one of them while the other
## stands behind it, seen from where you are, and your parry goes through into both: both are open. Out of line it only throws that one back.

enum Is { WAITS, TURNS, FIGHTS, LEAVES, GONE }

const ANSWERS_WITHIN := 0.8   ## seconds after you got past it, or it doesn't any more
const LINES_UP := 0.4         ## of those, how long it has to get into the line first
const BEHIND := 110.0         ## further apart than this, seen from you (degrees): one is behind you
const SEES := 62.0            ## degrees from the middle of your view that you still see one of them
const KEEPS := 1.0            ## the health phase 1 leaves each of them at least

signal turned                                   ## they turned round: it begins
signal string_began(s: PairString)
signal passed(who: Fighter, times: int)         ## you got past this one, this many times in a row now
signal went_through(near: Fighter, far: Fighter)   ## your parry went through both
signal threw_back(who: Fighter)                 ## it wasn't in line: it only threw this one back
signal leaving                                  ## phase 1 is over: they go
signal gone

@export var def: PairDef
## The way they go when the phase ends: its Marker3D children, in order (they walk along them side by side, from the first to the last).
## One called "Beside" is where each of them passes the altar first, the first on that side, the second on the other.
@export var way_out: NodePath
## The arena's event as they get there (a grille that opens).
@export var way_out_event := ""

var state := Is.WAITS
var both: Array[Fighter] = []    ## the first (his bar is the upper one), the second
var arena: FightArena
var near_one: Fighter            ## the one that stays in front of you: the other goes behind you
var strings := PairStrings.new(self)   ## what they strike with: the string they're in
var learned: Fighter             ## the one that holds its blow back now, because you always go past it
var going: PairWayOut            ## they're on their way out (null: not yet)

var clock := 0.0                 ## seconds since they came in
var dashed_at := -100.0          ## when you last dashed
var striker: Fighter             ## who the last blow comes from
var last_falls := -100.0         ## when that blow falls or fell

var _stands := PairStands.new(self)
var _t := 0.0                    # (seconds they've been turning round)
var _was_open := false
var _late := {}                  # fighter -> seconds it still stays in line

# Who you got past.
var _opposite := true            # (they were on opposite sides of you a moment ago)
var _went: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]   # (where you and the two of them were in the last ticks)
var _health := -1.0              # (yours: a blow that throws you past one of them isn't you getting past it)
var _thrown_at := -100.0
var _passed_at := -100.0
var _last_passed: Fighter
var _times := 0                  # (how often in a row)

# What they do about it.
var _answers: Fighter            # (you got past this one: it turns round and strikes)
var _answers_by := 0.0
var _held := 0.0                 # (seconds the one you always go past has held its blow back)
var _held_swing := -1
var _cuts := {}                  # fighter -> when you scratched it lately


## It takes these two. The arena calls it as they come in.
func begin(a: FightArena, two: Array[Fighter]) -> void:
	arena = a
	both = [two[0], two[1]]
	for i in 2:
		var f := both[i]
		f.pair = self
		f.brain_on = false
		f.add_collision_exception_with(both[1 - i])
		f.hit_taken.connect(_on_hit)
		_late[f] = 0.0
		_cuts[f] = []
	process_physics_priority = -1   # (before the two of them)
	hold_hands(true)
	_check_moves()


# A move they're asked for and don't have just never comes: say so.
func _check_moves() -> void:
	for f in both:
		_check_move(f, &"knocked", "parried out of line, nothing happens to it")   # (parried)
	if def == null:
		return
	for f in both:
		_check_move(f, answer_of(f), "it never strikes back when you get past it, or cut the other one")
	for s in def.strings:
		for b in s.beats if s != null else ([] as Array[PairBeat]):
			if strings.moves_of(b).is_empty():
				push_warning("a blow of the string \"%s\" names no move: it never comes" % s.label)
			for f in strings.who_does(b) if b.who != PairBeat.Who.NEAR else both:
				for id in strings.moves_of(b):
					_check_move(f, id, "that blow of the string \"%s\" never comes" % s.label)


static func _check_move(f: Fighter, id: StringName, so: String) -> void:
	if id != &"" and not f.move_names().has(id):
		push_warning("%s has no move \"%s\": %s" % [f.def.title, id, so])


func other(f: Fighter) -> Fighter:
	return both[1] if f == both[0] else both[0]


## The move this one answers you with (none: it doesn't).
func answer_of(f: Fighter) -> StringName:
	return def.first_answers if f == both[0] else def.second_answers


## What the two have lost together.
func lost() -> float:
	var out := 0.0
	for f in both:
		out += f.health.max_health - f.health.health
	return out


## The health no hit takes this one under: phase 1 ends there, however big the hit.
func stops_at(f: Fighter) -> float:
	return maxf(f.health.max_health - maxf(ends_at() - (lost() - (f.health.max_health - f.health.health)), 0.0), KEEPS)


## Phase 1 ends when the two have lost this much together: PairDef.ends_after, or all they can lose if that's less.
func ends_at() -> float:
	var most := 0.0
	for f in both:
		most += f.health.max_health - KEEPS
	return minf(def.ends_after, most)


## How far you are through phase 1 (0..1).
func progress() -> float:
	return clampf(lost() / maxf(ends_at(), 0.1), 0.0, 1.0)


func _on_hit(_hit: HitInfo, _r: HitResult) -> void:
	if state == Is.WAITS and not _over():
		_turn()


# You're dead, or they're beaten: a late shot or a burn begins nothing any more.
func _over() -> bool:
	return arena != null and (arena.lost or arena.won)


func _physics_process(delta: float) -> void:
	if both.size() < 2 or def == null or not is_instance_valid(both[0]) or not is_instance_valid(both[1]):
		return
	clock += delta
	match state:
		Is.WAITS:
			for f in both:
				f.brain_on = false
			var you := Players.nearest_target(both[0].global_position)
			if you != null and Run.current != null and Run.current.state == Run.State.WARMUP:
				return
			if you != null and (flat(you.global_position - _middle()).length() < def.turn_when_near or (arena != null and arena.again and def.turned_after_a_death)):
				_turn()
		Is.TURNS:
			_t += delta
			for f in both:
				var to := flat(you_for(f) - f.global_position)
				f.aim.turn_round(atan2(-to.x, -to.z), 230.0 / maxf(def.turn_time, 0.1), delta)
			if _t >= def.turn_time:
				_start()
		Is.FIGHTS:
			_fight(delta)
		Is.LEAVES:
			if going.goes(delta):
				_be_gone()


func _middle() -> Vector3:
	return (both[0].global_position + both[1].global_position) * 0.5


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Where you are, for this one (nobody there: a little in front of it).
func you_for(f: Fighter) -> Vector3:
	return f.target.global_position if f.target != null and is_instance_valid(f.target) else f.global_position - f.global_basis.z * 5.0


# They let go of each other and turn round.
func _turn() -> void:
	state = Is.TURNS
	_t = 0.0
	hold_hands(false)
	for f in both:
		f.notice()   # (their heads come first, their bars come up)
	turned.emit()


## At once, without the turning round (tests, practice).
func start_now() -> void:
	if state == Is.WAITS:
		_turn()
	if state == Is.TURNS:
		_start()


func _start() -> void:
	state = Is.FIGHTS
	hold_hands(false)
	for f in both:
		f.brain_on = true
		f.notice()
	near_one = both[0]
	strings.rest_for(0.4)
	_opposite = true


## Her hand with his still on it, back at the arm it was cut from (before it begins, and as they go).
func hold_hands(on: bool) -> void:
	var his := rig_of(both[0])
	var hers := rig_of(both[1])
	if his != null and hers != null:
		hers.takes_arm = his.stump() if on else null


static func rig_of(f: Fighter) -> VowRig:
	return f.get_node_or_null("Body/Rig") as VowRig


# ---------------------------------------------------------------- where they stand, seen from you

## Degrees between the two of them, seen from where you are.
func apart() -> float:
	var you := you_for(both[0])
	var a := flat(both[0].global_position - you)
	var b := flat(both[1].global_position - you)
	if a.length() < 0.2 or b.length() < 0.2:
		return 180.0
	return rad_to_deg(a.angle_to(b))


## How far the nearer one is from you, metres (seen from above).
func nearest() -> float:
	var you := you_for(both[0])
	return minf(flat(both[0].global_position - you).length(), flat(both[1].global_position - you).length())


## Do they stand in line for you now?
func in_line() -> bool:
	var you := you_for(both[0])
	return apart() <= def.line_width and both[0].global_position.distance_to(you) <= def.line_far and both[1].global_position.distance_to(you) <= def.line_far


## Does this one stand in line behind the other now, because you just got past that one (and not behind you)?
func keeps_in_line(f: Fighter) -> bool:
	return float(_late[f]) > 0.0


## (Fighter) Between its attacks it goes where the two of them want it. True: it did.
func leads(f: Fighter, delta: float) -> bool:
	if state == Is.GONE:
		return false
	if state == Is.FIGHTS and f.target_alive():
		_stands.leads(f, delta)
	else:
		f.hold(delta)
	return true


## Can this one fight now (it isn't lying open, dead or out of it)?
static func fit(f: Fighter) -> bool:
	return not f.health.is_dead and not f.is_down()


# ---------------------------------------------------------------- the fight

func _fight(delta: float) -> void:
	if _over():
		return
	if lost() >= ends_at() - 0.001:   # (a sum of fractions can end up a hair under it)
		_leave()
		return
	if not both[0].target_alive() or not both[0].brain_on or not both[1].brain_on:
		return
	_watch_you(delta)
	_answer_you()
	_hold_blows(delta)
	strings.stop_rush()
	if both[0].is_down() or both[1].is_down():
		strings.drop()
		_answers = null
		_was_open = true
		return
	if _was_open:
		_was_open = false
		strings.rest_for(def.rest_after_open)
	strings.goes_on(delta)


## (PairStrings) Nothing else is about to fall, and one of them is near enough: the next string can begin.
func may_begin() -> bool:
	return _answers == null and (striker == null or striker.falls_in() < 0.0) and nearest() <= def.begins_within


## (PairStrings) One of them is about to answer you: the string waits.
func answering() -> bool:
	return _answers != null


# The one you got past turns round and strikes, unless its blow is on its way already.
func _answer_you() -> void:
	if _answers == null:
		return
	var f := _answers
	if clock > _answers_by or not fit(f) or f.falls_in() >= 0.0:
		_answers = null
		return
	if not can_strike(f):
		return
	if keeps_in_line(other(f)) and not in_line() and clock < _answers_by - ANSWERS_WITHIN + LINES_UP:   # (it steps into the line first)
		return
	var id := answer_of(f)
	if id == &"" or clock + f.takes(id) < last_falls + def.never_closer:
		return
	_answers = null
	strike(f, id, 1.0, true)


## Not in the middle of a blow: standing, or getting back from its last one.
static func can_strike(f: Fighter) -> bool:
	return f.situation == &"fight" or f.situation == &"move" and f.stage == Fighter.Stage.RECOVER and f.move != null and f.move.id != &"knocked"


# Who's near, who you got past, and how long the far one stays in line behind it.
func _watch_you(delta: float) -> void:
	var you := you_for(both[0])
	_remember(you)
	if in_line() or clock - _passed_at > LINES_UP + 0.3:   # (its time in line begins when they stand in line)
		for f in both:
			_late[f] = maxf(float(_late[f]) - delta, 0.0)
	var d0 := flat(both[0].global_position - you).length()
	var d1 := flat(both[1].global_position - you).length()
	_choose_near_one(d0, d1)
	var a := apart()
	if a > BEHIND and not keeps_in_line(both[0]) and not keeps_in_line(both[1]):   # (one that still steps into the line isn't behind you again)
		_opposite = true
	elif a < (95.0 if minf(d0, d1) < 3.0 else 70.0):   # (you stopped right beside it: past it as well)
		if _opposite and _you_did_it(0 if d0 < d1 else 1, you):
			_you_passed(both[0] if d0 < d1 else both[1])
		_opposite = false
	if a > 80.0 and minf(d0, d1) > 3.5:   # (closer than that it only stands at your side: it steps into the line)
		for f in both:
			_late[f] = 0.0


# Where you and they were in the last ticks, when you were last hurt, when you last dashed.
func _remember(you: Vector3) -> void:
	for i in 3:
		_went[i].append(you if i == 2 else both[i].global_position)
		if _went[i].size() > 50:
			_went[i].remove_at(0)
	var h := both[0].target as Player
	if h != null:
		if h.health < _health - 0.01:
			_thrown_at = clock
		_health = h.health
		if h.is_dashing():
			dashed_at = clock


# The one nearer to you is the near one, but not at every step: only once it's clearly nearer.
func _choose_near_one(d0: float, d1: float) -> void:
	if near_one == null or not fit(near_one):
		near_one = both[0] if fit(both[0]) else both[1]
	elif near_one == both[0] and d1 < d0 - 1.5 and fit(both[1]):
		near_one = both[1]
	elif near_one == both[1] and d0 < d1 - 1.5 and fit(both[0]):
		near_one = both[0]


# You went past this one, it didn't run past you, and no blow threw you there.
func _you_did_it(which: int, you: Vector3) -> bool:
	var yours := flat(you - _went[2][0]).length()
	return yours > 2.5 and yours > flat(both[which].global_position - _went[which][0]).length() and clock - strings.rushed_at > 0.6 and clock - _thrown_at > 0.6


func _you_passed(f: Fighter) -> void:
	_times = _times + 1 if _last_passed == f else 1
	_last_passed = f
	if learned != null and learned != f:
		learned = null
	near_one = f
	_passed_at = clock
	var o := other(f)
	_late[o] = 0.0 if learned == f else (def.first_stays if o == both[0] else def.second_stays)
	if def.strikes_when_passed:
		_answers = f
		_answers_by = clock + ANSWERS_WITHIN
	passed.emit(f, _times)
	if def.learns_after > 0 and _times >= def.learns_after:
		learned = f


# The one you always go past: it stands there wound up until the other is behind you again.
func _hold_blows(delta: float) -> void:
	for f in both:
		if f.holds_back:
			_held += delta
			if apart() > BEHIND or _held >= def.holds_most or f != learned:
				f.holds_back = false
	if learned == null or learned.holds_back or learned.move == null or learned.move.parry_down <= 0.0 or learned.swing == _held_swing or _opposite or _times <= def.learns_after:
		return
	var soon := learned.falls_in()
	if soon > Fighter.parry_lead + 0.06 and soon < Fighter.parry_lead + 0.34:
		learned.holds_back = true
		_held = 0.0
		_held_swing = learned.swing


## Can you see this one (about where you look)?
func seen(f: Fighter) -> bool:
	var t := f.target
	if t == null:
		return true
	var look := flat(-t.global_basis.z)
	var to := flat(f.global_position - t.global_position)
	return to.length() < 0.5 or look.length() < 0.01 or rad_to_deg(look.angle_to(to)) < SEES


## This one strikes now: `more` = its wind-up takes this many times as long, `looks` = you can see it.
func strike(f: Fighter, id: StringName, more: float, looks: bool) -> void:
	if not f.force_move(id):
		return
	f.winds_more = more
	striker = f
	last_falls = clock + f.falls_in()
	if not looks:
		strings.struck_unseen()


## Both strike at the same moment (they run past each other).
func strike_together(id: StringName) -> void:
	for f in both:
		f.force_move(id)
	striker = both[0]
	last_falls = clock + striker.falls_in()


## (PairStrings) The last blow is still on its way: when it falls, as it stands now (it can be held back).
func keep_last() -> void:
	if striker != null and striker.falls_in() >= 0.0:
		last_falls = clock + striker.falls_in()


# ---------------------------------------------------------------- your parry

## (Fighter) You parried this one, and it would lie open for `time` seconds. True: it doesn't, it's only thrown back.
func parried(f: Fighter, time: float) -> bool:
	var o := other(f)
	if state != Is.FIGHTS or o.health.is_dead:
		return false
	if in_line():
		var you := you_for(f)
		var near := f if f.global_position.distance_to(you) <= o.global_position.distance_to(you) else o
		o.knock_down(time)
		if def.through_light and arena != null:
			var from := near.global_position + Vector3.UP * 2.0
			var to := other(near).global_position + Vector3.UP * 2.0
			ThroughLight.show_it(arena, [from, to, to + (to - from).normalized() * 4.0], def.through_time)
		strings.drop()
		went_through.emit(near, other(near))
		return false
	var away := flat(f.global_position - you_for(f))
	f.force_move(&"knocked")
	f.push.drag(away, def.thrown_back)
	threw_back.emit(f)
	return true


## (Fighter) You cut this one without having opened it: the other one doesn't stand and watch.
func scratched(f: Fighter) -> void:
	if state != Is.FIGHTS or def.scratches <= 0 or _over():
		return
	var cuts: Array = _cuts[f]
	cuts.append(clock)
	while not cuts.is_empty() and clock - float(cuts[0]) > def.scratches_within:
		cuts.pop_front()
	if cuts.size() < def.scratches:
		return
	var o := other(f)
	var id := answer_of(o)
	if id == &"" or not (o.situation == &"fight" or o.situation == &"move" and o.stage == Fighter.Stage.RECOVER) or last_falls > clock:
		return
	cuts.clear()
	var looks := seen(o)
	strike(o, id, 1.0 if looks else def.unseen_winds_up, looks)


# ---------------------------------------------------------------- the end of the phase

func _leave() -> void:
	state = Is.LEAVES
	strings.drop()
	learned = null
	if arena != null:
		arena.begin_interlude(self)
	for f in both:
		f.cancel_move()
		f.break_off()
		f.steps_out()
		f.stand_pose()
	going = PairWayOut.new(self)
	leaving.emit()
	if not going.is_there():
		_be_gone()


func _be_gone() -> void:
	state = Is.GONE
	for f in both:
		f.visible = false
	gone.emit()
	if arena != null:
		arena.phase_over()
