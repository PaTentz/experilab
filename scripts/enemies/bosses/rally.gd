class_name Rally
extends RefCounted
## One fighter's rally with you (RallyDef): how many of your parries in a row it has answered, and the answers.

const FORGETS := 3.0   ## this long after its last answer is due (seconds), with no parry from you: that rally is over

var n := 0             ## your parries in a row so far
var answers := 0       ## (all it gave since it's here: tests)
var _swing := 0        # (the swing it answered with last: that one has to be parried)
var _till := -100.0    # (until then its next answer counts as the same rally)
var _had := 0          # (how far the one you just missed was)


## You parried it, or a cut you sent back reached it. True: it answers (it doesn't open). False: there's no rally now, or you just won it.
func takes(f: Fighter) -> bool:
	var d := _def(f)
	if d == null or not d.on or f.is_down() or f.health.is_dead or f.target == null or not is_instance_valid(f.target):
		return false
	if f._clock > _till:
		n = 0
	_had = 0
	n += 1
	if n >= d.parries:
		if n > 1:
			Telemetry.count("rallies_won")
		over()
		return false
	var near := f._dist() <= d.up_close
	if _on_its_way(f) and (n > 1 or near or not f._leap.is_empty()):   # (its blade is on its way to you already: that's the answer. From far it sends your first one back, then it comes)
		_swing = f._swing
		_till = f._clock + FORGETS
		_clash(f)
		return true
	var id := d.near_move if near else d.far_move
	var m := f._by_id.get(id) as MoveDef
	var ready_in: float = f.cooling.get(id, 0.0)
	if m == null or not f.start_move(m):
		over()
		return false
	f.cooling[id] = ready_in   # (what it answers with isn't used up: it picks its moves as often as ever)
	var falls_in := d.first_answer * pow(1.0 - d.faster_each_time, n - 1)
	f.hurry_to(falls_in)
	_swing = f._swing
	_till = f._clock + falls_in + FORGETS
	_clash(f)
	return true


## Its swing number `swing` hit you, went past you, or was only blocked: if that was its answer, you missed, and the next parry is the first again.
func missed(swing: int) -> void:
	if n > 0 and swing == _swing:
		_had = n
		over()


## Your fist came a moment late, and counts after all (Fist): that rally goes on.
func goes_on(f: Fighter) -> void:
	if n == 0 and _had > 0:
		n = _had
		_till = f._clock + FORGETS


func over() -> void:
	n = 0
	_swing = 0
	_till = -100.0


static func _def(f: Fighter) -> RallyDef:
	if f.phase < 2 or f.phase - 2 >= f.def.phases.size() or f.def.phases[f.phase - 2] == null:
		return null
	return f.def.phases[f.phase - 2].rally


# Is it leaping at you with a blow you can parry, not fallen yet (the rush behind its cut)?
static func _on_its_way(f: Fighter) -> bool:
	return f.situation == &"move" and f.move != null and f.stage != Fighter.Stage.RECOVER and not f._was_parried and not f._touched \
		and f._parry_hit != null and f.calls_of(f.move.id).has(&"leap_at_you")


# It catches it: steel on steel, a little higher each time.
func _clash(f: Fighter) -> void:
	answers += 1
	Telemetry.log_event("boss_rally", {"parry": n, "answer": f.move.id, "dist": snappedf(f._dist(), 0.1)})
	var way := (f.target.global_position - f.global_position).normalized()
	var at := f.global_position + Vector3.UP * 1.4 + way * 0.9
	Fx.impact(at, Color(1.0, 0.95, 0.85), 1.8)
	Fx.spray(Fx.parry_sparks, at, way, [Color.WHITE, Color(1.0, 0.8, 0.45)], 1.0, 22)
	Sfx.play("sword_clang", at, 1.0, 1.0 + 0.12 * (n - 1))
