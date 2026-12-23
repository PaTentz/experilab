class_name MoveTimeline
extends RefCounted
## When things happen in a move, read once from what its animation calls (its method tracks): when the wind-up is over, when the blow
## falls, when nothing can follow it any more. A Fighter plays and aims its moves by it (Fighter.timeline), the Lab says it over the
## move's settings (MoveDef.lab_readout). All in seconds from the animation's start, as it was made.

const CHARGE_FROM := 0.8   ## running at you this long or longer is a charge (seconds): it's aimed at where it meets you

## The calls that can hurt you, and the ones that take it off the ground: the first of them ends the wind-up.
const BLOWS: Array[StringName] = [&"strike_on", &"shoot", &"stab", &"leap_at_you", &"leap", &"take_off", &"land"]

var winds_until := 0.0   ## its wind-up is over: it steps into its blow, leaps, strikes or shoots. 0 = it has no blow
var acts_at := 0.0       ## its blow falls: it lands from its leap at you, it's in its swing, it shoots
var reaches_at := 0.0    ## when that can first be on you: the same, but as it strikes if a leap brought it right to you before that
var leap_time := 0.0     ## how long that leap at you takes. 0 = its blow doesn't come out of one
var runs_at := 0.0       ## how fast it steps at you for CHARGE_FROM or longer, m/s. 0 = it doesn't...
var runs_from := 0.0     ## ...and from when
var stops_at := 0.0      ## nothing followed it: from here on it only gets back from it
var ends_at := 0.0       ## the animation's end
var calls: Array[StringName] = []   ## everything it calls, each once

static var _read := {}   # Animation -> its MoveTimeline


## The timeline of `a` (null: an empty one).
static func of(a: Animation) -> MoveTimeline:
	var t := _read.get(a) as MoveTimeline
	if t == null:
		t = MoveTimeline.new(a)
		_read[a] = t
	return t


func _init(a: Animation = null) -> void:
	if a == null:
		return
	ends_at = a.length
	var all: Array[Call] = []   # (track by track)
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_METHOD:
			for k in a.track_get_key_count(i):
				all.append(Call.new(a, i, k))
	for c in all:
		if not calls.has(c.what):
			calls.append(c.what)
	_read_blow(all)
	_read_run(all)
	all.sort_custom(func(x: Call, y: Call) -> bool: return x.at < y.at)
	_read_wind_up(all)
	_read_stop(all)


# When its blow falls: in the middle of the first swing (a long one: a moment in), as it shoots, or as it lands from its leap.
func _read_blow(all: Array[Call]) -> void:
	var on := ends_at
	var off := ends_at
	var lands := 0.0
	var time := 0.0
	for c in all:
		match c.what:
			&"strike_on", &"shoot", &"stab":
				on = minf(on, c.at)
			&"strike_off":
				off = minf(off, c.at)
			&"leap_at_you":
				time = c.number
				lands = c.at + time
	acts_at = lands if lands > on else on + minf((off - on) * 0.5, 0.15)
	leap_time = time if lands > on else 0.0
	reaches_at = on if time > 0.0 and lands <= on else acts_at


# How fast its last long run is. (A step that stops sooner is only a step into the swing.)
func _read_run(all: Array[Call]) -> void:
	var since := 0.0
	var track := -1
	for c in all:
		if c.track != track:
			track = c.track
			since = 0.0
		if c.what == &"step":
			since = c.at
			runs_at = c.number
			runs_from = c.at
		elif c.what == &"stop" and c.at - since < CHARGE_FROM:
			runs_at = 0.0


# The first blow, or the step ahead that goes straight into it.
func _read_wind_up(all: Array[Call]) -> void:
	var steps := -1.0
	for c in all:
		if c.what == &"step":
			steps = c.at if c.number > 0.0 else -1.0
		elif c.what == &"stop":
			steps = -1.0
		elif c.what in BLOWS:
			winds_until = steps if steps > 0.0 else c.at
			return


func _read_stop(all: Array[Call]) -> void:
	stops_at = ends_at
	for c in all:
		if c.what == &"recover" or c.what == &"chain":
			stops_at = c.at


## One call of a method track.
class Call:
	var track := 0
	var at := 0.0
	var what := &""
	var number := 0.0   ## its first number (a step's speed, a leap's time)

	func _init(a: Animation, track_: int, key: int) -> void:
		track = track_
		at = a.track_get_key_time(track, key)
		what = a.method_track_get_name(track, key)
		var with := a.method_track_get_params(track, key)
		if not with.is_empty() and (with[0] is float or with[0] is int):
			number = float(with[0])
