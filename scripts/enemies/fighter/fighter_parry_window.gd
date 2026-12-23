class_name FighterParryWindow
extends RefCounted
## When you can parry the blow a fighter is winding up (Fighter.parry_window), and how it shows: the edge of what will hit you fills with
## light, and as the blow is close enough to be parried (Fighter.parry_lead: by your punch or your sword) it glints, once a move. Also the
## swings whose cut flies off the blade: there the cut is what hurts, and what you parry.

var f: Fighter
var open := false        ## the blow of the move it's doing is that close
var for_punch := false   ## ...and close enough for your punch (Fighter.punch_lead): one that reaches it parries it from now on
var blow: HitDef         ## that move's first blow you can parry (null: none)
var cut: ShotDef         ## its blade doesn't hurt: this does, flying off it (null: no such swing)
var cut_sent := false    ## ...and it left the blade
var timed_by := Callable()   ## what swings that blow by itself (a Doorway its arm) says how many seconds it still takes: set as the move starts
var light: EdgeLight     ## the light along the edge of what will hit you (null: not needed yet)
var _left := INF         # seconds until that blow is on you (INF: it isn't coming)
var _gap_was := -1.0     # in a leap: how far that blow was from you last tick (m)
var _light_full := -1.0  # seconds from the start of this wind-up to when that light is full; below 0: not measured yet
var _light_grew := 0.0   # how far it has come (0..1): never back again, however you run from a charge
var _light_after := 0.0  # seconds since it glinted or its cut left: the light goes


func _init(of: Fighter) -> void:
	f = of


## It starts this move.
func begin(m: MoveDef) -> void:
	begin_again()
	timed_by = Callable()
	blow = null
	cut = m.volleys[0].shot if _swings_a_cut(m) else null
	cut_sent = false
	_gap_was = -1.0
	for h in m.hits:
		if h != null and can_meet(h):
			blow = h
			return


## The same move swings once more: that's a blow of its own (Fighter.strike_again).
func begin_again() -> void:
	open = false
	for_punch = false
	_light_full = -1.0
	_light_grew = 0.0
	_light_after = 0.0


## Can you parry this hit: a body blow a perfect guard sends back?
static func can_meet(h: HitDef) -> bool:
	return h.tags.has("melee") and h.info(0.0, Vector3.ZERO, "").can_parry()


func tick(delta: float) -> void:
	if f.situation != &"move":   # (no blow of its own is on its way, so no light either)
		_left = INF
		if light != null:
			light.at = null
			light.grow = 0.0
			light.bright = 0.0
		return
	if Fighter.parry_lead > 0.0 and not (open and for_punch):
		if blow != null:
			_look_at_blow(delta)
		elif cut != null:
			_look_at_cut()
	_tick_light(delta)


# Does this move swing (strike_on) and send a shot off the blade, with no hit of its own? Then only the shot hurts.
func _swings_a_cut(m: MoveDef) -> bool:
	return m.hits.is_empty() and not m.volleys.is_empty() and m.volleys[0] != null and m.volleys[0].shot != null and f.timeline(m.id).calls.has(&"strike_on")


# Is its blow close now?
func _look_at_blow(delta: float) -> void:
	_left = INF
	if f.situation != &"move" or f.move == null or f.is_down() or f.stage == Fighter.Stage.RECOVER:
		return
	var hs := f.hit_shape(blow.shape)
	_left = _until_blow(hs, delta)
	_opens(hs, _left)


# Seconds until its blow is on you: when its animation says, or when what brings it to you gets there.
func _until_blow(hs: HitShape, delta: float) -> float:
	if timed_by.is_valid():
		return timed_by.call()
	var when := f.timeline(f.move.id)
	var left := f.time_to(when.reaches_at)
	if hs == null or not is_instance_valid(f.target):
		return left
	if f.flight != null and when.leap_time > 0.0:   # (flying at you: when it reaches you, not when it lands)
		return minf(left, _until_it_flies_into_you(hs, delta))
	if f.aim.charges_at(f.move) > 0.0:
		return _until_it_runs_into_you(hs, when)
	return left


func _until_it_flies_into_you(hs: HitShape, delta: float) -> float:
	var feet := f.target.global_position
	var at := hs.global_position
	var gap := at.distance_to(Vector3(feet.x, clampf(at.y, feet.y + 0.4, feet.y + 1.4), feet.z)) - hs.reach() - 0.45   # (to your body: a capsule)
	var left := INF
	if gap <= 0.0:
		left = 0.0
	elif _gap_was > 0.0 and delta > 0.0 and _gap_was > gap:
		left = gap / ((_gap_was - gap) / delta) - delta   # (a tick early: it's checked once a tick)
	_gap_was = gap
	return left


# A charge: from wherever you are, as fast as the two of you close in on each other. Still winding up: from when it runs, at its full speed.
func _until_it_runs_into_you(hs: HitShape, when: MoveTimeline) -> float:
	var feet := f.target.global_position
	var gap := hs.gap_to([feet + Vector3.UP * 0.4, feet + Vector3.UP * 1.4, 0.4])
	var way := f.flat_to_target()
	var away := (f.target as CharacterBody3D).velocity.dot(way) if f.target is CharacterBody3D else 0.0
	var starts := maxf(f.time_to(when.runs_from), 0.0)
	var closes := (f.top_speed(when.runs_at) if starts > 0.0 else f.velocity.dot(way)) - away
	gap = maxf(gap + away * starts, 0.0)   # (what it'll be as it starts to run)
	if gap <= 0.0:
		return starts
	return starts + gap / closes if closes > 0.1 else INF


# Its cut will be on you that soon and hasn't left the blade yet: the blade glints. (Further off, the cut itself glints: Shot.)
func _look_at_cut() -> void:
	if f.situation != &"move" or f.move == null or f.is_down() or cut_sent or f.stage == Fighter.Stage.RECOVER or not f.target_alive() \
			or cut.flags & HitInfo.UNPARRYABLE:
		return
	var left := f.time_to_blow() + _flight_of(cut)
	var most := f.move.volleys[0].most_coming
	if not open and most > 0 and f.shots_coming() >= most:
		return
	_opens(f.first_hit_shape(), left)


# Its blow comes in `left` seconds: close enough for your punch, or for any parry of yours (it glints, once)?
func _opens(at: Node3D, left: float) -> void:
	if left <= Fighter.punch_lead and Fighter.punch_lead > 0.0:
		for_punch = true
	if open or left > Fighter.parry_lead:
		return
	open = true
	if Fighter.glint_on:
		Fighters.events.glint.emit(f, at if at != null else f, maxf(left, 0.0))


# How long that cut takes from the blade to you.
func _flight_of(shot: ShotDef) -> float:
	return maxf(f.distance() - 1.5, 0.0) / maxf(shot.speed * Shot.speed_scale, 1.0)


# ---------------------------------------------------------------- the light along its edge

## How far the light along its edge has come (0..1) and how bright it is (0..1): what the player sees of the wind-up of a blow they can parry.
func edge_light() -> Vector2:
	return Vector2(light.grow, light.bright) if light != null and light.visible else Vector2.ZERO


## The light goes out (it died).
func goes_dark() -> void:
	if light != null:
		light.bright = 0.0


# A blow you can parry winds up at you: the edge of what will hit you fills with light, from its root out, brighter as it goes, and is full as
# it glints (EdgeLight, AttackColors.edge_light). A cut off a swing: full as it leaves the blade (then the cut glints itself, as ever). Never on
# one you can only dodge (that one burns red), nor at anybody else.
func _tick_light(delta: float) -> void:
	var sends := _cut_it_sends()
	var shape := _what_lights_up(sends)
	var grow := 0.0
	var bright := 0.0
	if shape != null and (open or cut_sent):
		_light_after += delta
		grow = 1.0
		bright = 1.0 - _light_after / EdgeLight.FADE
	elif shape != null:
		var left := _left - Fighter.parry_lead
		if sends != null:   # (full as it leaves the blade, or as it glints if that comes first: you're close)
			var leaves := f.time_to_blow()
			left = minf(leaves, leaves + _flight_of(sends) - Fighter.parry_lead)
		if _light_full < 0.0 and left < INF:
			_light_full = left
		if _light_full > 0.05:
			_light_grew = clampf(1.0 - left / _light_full, _light_grew, 1.0)
			grow = _light_grew
			bright = grow
	if light == null:
		if bright <= 0.0:
			return
		light = EdgeLight.new()
		light.name = "EdgeLight"
		f.add_child(light)
	light.at = shape
	light.near = f.global_position + Vector3.UP * (1.0 * f.size)
	light.grow = grow
	light.bright = maxf(bright, 0.0)


# The cut its move sends at you: off a swing, or a long one cut from far (null: none).
func _cut_it_sends() -> ShotDef:
	if cut != null or f.move == null or not f.move.hits.is_empty() or f.move.volleys.is_empty() or f.move.volleys[0] == null:
		return cut
	var shot := f.move.volleys[0].shot
	return shot if shot != null and shot.long > 0.0 else null


# The hit shape whose edge fills with light now (null: nothing does).
func _what_lights_up(sends: ShotDef) -> HitShape:
	if not AttackColors.LOOK.edge_light or not Fighter.glint_on or Fighter.parry_lead <= 0.0:
		return null
	if f.situation != &"move" or f.move == null or f.is_down() or (f.stage != Fighter.Stage.TELL and f.stage != Fighter.Stage.STRIKE):
		return null
	if blow == null and (sends == null or sends.flags & HitInfo.UNPARRYABLE) or f.move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE):
		return null
	if not f.target is Player:
		return null
	return f.hit_shape(blow.shape) if blow != null else f.first_hit_shape()
