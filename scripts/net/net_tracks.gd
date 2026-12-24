class_name NetTracks
extends RefCounted
## Draws things that move on another PC smoothly (the way SPLICE does it): their recent
## frames are kept, each stamped with the sender's own clock, and drawn a little in the past
## (`delay`), sliding between the two frames around that moment. When frames are late it
## carries on along the last movement for a moment (`extrapolate`), then waits.
## Uses the sender's clock, not arrival time, so a bumpy connection doesn't make things
## jerk: a frame that arrives late still lands where it belongs.
## A frame is [sender time, position, yaw, pitch, rest...]; position, yaw and pitch slide,
## the rest comes from the nearer frame.

const KEEP := 32             ## frames kept per thing (about a second at 30 a second)
const SNAP_DISTANCE := 6.0   ## a jump this far between two frames is a teleport: jump, don't slide

var delay := 0.1         ## seconds things are drawn behind
var extrapolate := 0.15  ## seconds a thing keeps moving on its own when frames are late

var _tracks := {}    # key -> frames, oldest first
var _offsets := {}   # sender -> their clock minus ours (seconds)


static func now() -> float:
	return Fx.now()   # (real seconds in the game; in tests a 60th a frame, the same clock the fake friends' frames use)


## Keep a frame (frame[0] = the sender's clock when it was sent).
func file(key: Variant, sender: Variant, frame: Array) -> void:
	_heard_from(sender, float(frame[0]))
	var frames: Array = _tracks.get(key, [])
	if not frames.is_empty() and float(frames[-1][0]) >= float(frame[0]):
		return   # older than what we have (came late, out of order)
	frames.append(frame)
	while frames.size() > KEEP:
		frames.pop_front()
	_tracks[key] = frames


func forget(key: Variant) -> void:
	_tracks.erase(key)


func has(key: Variant) -> bool:
	return _tracks.has(key)


## The frame to draw now, or [] if nothing has arrived yet.
func sample(key: Variant, sender: Variant) -> Array:
	var frames: Array = _tracks.get(key, [])
	if frames.is_empty():
		return []
	var at := drawn_at(sender)
	var last: Array = frames[-1]
	if at >= float(last[0]):
		if frames.size() < 2:
			return last
		var before: Array = frames[-2]
		var span := float(last[0]) - float(before[0])
		var ahead := minf(at - float(last[0]), extrapolate)
		if span <= 0.0 or (last[1] as Vector3).distance_to(before[1]) > SNAP_DISTANCE:
			return last
		return _blend(before, last, 1.0 + ahead / span)
	if at <= float(frames[0][0]):
		return frames[0]
	for i in range(frames.size() - 1, 0, -1):
		var a: Array = frames[i - 1]
		if at >= float(a[0]):
			var b: Array = frames[i]
			if (b[1] as Vector3).distance_to(a[1]) > SNAP_DISTANCE:
				return b
			return _blend(a, b, (at - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001))
	return frames[0]


## What their clock says now, as far as this game can tell.
func clock_of(sender: Variant) -> float:
	return now() + float(_offsets.get(sender, 0.0))


## The moment on their clock that is drawn here now.
func drawn_at(sender: Variant) -> float:
	return now() + float(_offsets.get(sender, 0.0)) - delay


func _heard_from(sender: Variant, sent: float) -> void:
	var sample_offset := sent - now()
	if not _offsets.has(sender) or sample_offset > float(_offsets[sender]):
		_offsets[sender] = sample_offset   # the quickest arrival so far: the best guess of the clock gap
	else:
		_offsets[sender] = lerpf(float(_offsets[sender]), sample_offset, 0.01)   # follow a gap that grows, slowly


static func _blend(a: Array, b: Array, weight: float) -> Array:
	var out := (b if weight >= 0.5 else a).duplicate()
	out[1] = (a[1] as Vector3).lerp(b[1], weight)
	out[2] = lerp_angle(float(a[2]), float(b[2]), weight)
	out[3] = lerpf(float(a[3]), float(b[3]), clampf(weight, 0.0, 1.0))
	if a.size() > 11 and b.size() > 11 and float(a[11]) >= 0.0 and float(b[11]) >= float(a[11]):   # (a reload going on: smooth between updates)
		out[11] = lerpf(float(a[11]), float(b[11]), clampf(weight, 0.0, 1.0))
	return out
