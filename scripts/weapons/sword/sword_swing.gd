class_name SwordSwing
extends RefCounted
## One slash of the sword, from your click to the blade being free again: which cut it is, how far through it is, what it
## carries (your speed's damage, a riposte, the pull toward an enemy) and what it has cut so far. A dive (plunge) is one
## too: no swing, only the landing. The Sword makes a new one for each, so nothing of the last slash is left in the next,
## and moves it on every tick (Sword.swing); the last one stays there to be read until then.

var move := ""                      ## "" (a combo slash), "dash", "sweep", "grapple" or "plunge"
var step := 0                       ## which slash of the combo (0 = its start); a move leaves the combo where it was
var steered := false                ## it follows a mouse flick...
var steer := Vector3.RIGHT          ## ...starting on this side; the blade goes the other way
var time := -1.0                    ## seconds into it (-1 = over)
var length := 0.3                   ## seconds it takes
var windup := 0.0                   ## extra seconds to reach a far cut start (Quick Cut)
var power := 1.0                    ## the damage your speed gives it, locked in as it starts
var heat := 0.0                     ## 0..1: how fast you were as it started (Speed Swing: faster = wider, more turn of the view)
var riposte := false                ## the slash after a perfect guard
var riposte_told := false           ## the style meter has heard of it (once a slash, however many it cuts)
var from: BladePose                 ## how the blade was held as it began
var diving := false                 ## a plunge on its way down: the hit lands with the slam
var dash: DashCut                   ## a slash in a dash: its own part of it (null: not one)

var lunge_to: Node                  ## what it pulls you to
var lunge_left := 0.0               ## seconds of that still to go
var step_left := 0.0                ## metres of its step forward still to go (Slash Step)

var cut_already: Array[Node] = []   ## what it has cut (each body once a slash)
var hits := 0
var cut_dead := false               ## it went through a dead body (no hit, but it wasn't the air either)
var biting := 0.0                   ## seconds the blade is still slowed by a body it cuts through (Blade Drag)
var wall_checked := false           ## it has looked whether it met only a wall
var gave_cut_freeze := false        ## Clear Freezes: one freeze for a cut, a longer one for a kill, each once a slash
var gave_kill_freeze := false
var standing: BladeCut.Together     ## what it killed stands, shaking, until its freeze ends

var _path: SwordPath


func _init(path: SwordPath, move_ := "", step_ := 0) -> void:
	_path = path
	move = move_
	step = step_


func on() -> bool:
	return time >= 0.0 and time < length


## It stops here and now: the blade is free, nothing pulls you on.
func stop() -> void:
	if dash != null:
		dash.end_slow()
		dash.drawn = false
	time = -1.0
	diving = false
	lunge_left = 0.0
	step_left = 0.0


## The next one is about to start: time runs at full speed again and what this one killed falls now.
func finish() -> void:
	if dash != null:
		dash.end_slow()
	if standing != null:
		standing.now()
	standing = null


# ---------------------------------------------------------------- which one it is

func cut() -> SwordPath.Cut:
	match move:
		"sweep":
			return SwordPath.Cut.SWEEP
		"dash":
			return SwordPath.Cut.DASH
		"grapple":
			return SwordPath.Cut.GRAPPLE
	if steered:
		return SwordPath.Cut.FLICK
	if is_finisher():
		return SwordPath.Cut.FINISHER
	return SwordPath.Cut.RIGHT if step % 2 == 0 else SwordPath.Cut.LEFT


## The combo's big last slash (a combo of one has none).
func is_finisher() -> bool:
	return move == "" and _path.st.combo_hits > 1 and step == _path.st.combo_hits - 1


## The finisher or a movement attack (sounds, freezes, shakes).
func is_big() -> bool:
	return is_finisher() or move != ""


## What the shared weapon events call it (WeaponHandler.tell_used...).
func action() -> StringName:
	return StringName(move) if move != "" else &"slash"


## What the recording calls it.
func label() -> String:
	if move != "":
		return move
	return "overhead" if is_finisher() else ("right" if step % 2 == 0 else "left")


# ---------------------------------------------------------------- how far through it is

## Seconds in, when the blade starts cutting (Quick Cut: at once, or after the way to a far start)...
func cuts_from() -> float:
	return _path.st.first_hit() * _tempo() + (windup if _path.st.quick_cut else 0.0)


## ...and when it stops.
func cuts_till() -> float:
	var st := _path.st
	if _path.lines():   # the blade cuts for as long as it sweeps (Cut Time), never past the slash
		return cuts_from() + minf(st.cut_time, st.swing_time * 0.9) * _tempo()
	return (minf(st.hit_end, 0.11) if st.quick_cut else st.hit_end) * _tempo() + (windup if st.quick_cut else 0.0)


## How much longer it takes than a plain slash (the settings' times are a plain slash's).
func _tempo() -> float:
	return length / _path.st.swing_time


## How far through its cut the blade is: 0..1, as SwordPath.pose() counts.
func along() -> float:
	var start := cuts_from()
	return _path.eased(clampf((time - start) / maxf(cuts_till() - start, 0.001), 0.0, 1.0))


## A dash cut with the blade still drawn (or on its way through with you): the swing itself hasn't begun.
func held_back() -> bool:
	return dash != null and dash.drawn


## A dash cut with the blade going through with you (Dash Slash Style).
func goes_through() -> bool:
	return dash != null and dash.through
