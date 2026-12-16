class_name Spinner
extends Node3D
## A fighter that spins threads (docs/boss_kit.md): put it under the fighter, named "Spinner". A move of its own whose hit
## names the shape "Thread" spits one across the way you're going, between two walls, or two spikes in the floor. It lies
## loose and glows for a moment, then the fighter pulls it tight and holds it for as long as the move's hit is on. Run
## into it and it cuts you. Cut it while it's held and the fighter falls.

signal spun(line: Tripline)
signal lost_its_hold(line: Tripline)   ## you cut it while it was held

const THREAD := &"Thread"     ## the hit shape a move's hit names

@export_group("Where it goes")
## It spins it where you'll be in this many seconds. Less = right in front of you; more = further along your way.
@export_range(0.1, 4.0, 0.05) var ahead := 1.3
## How high over the floor it's pulled tight, metres. Below 1 you can't slide under it any more; higher = harder to jump.
@export_range(0.2, 4.0, 0.05) var height := 1.2
## With no wall beside your way it stands on spikes this far to each side, metres. More = harder to run round.
@export_range(1.0, 30.0, 0.5) var half_width := 6.0
## A wall this near beside your way holds it instead, metres.
@export_range(1.0, 60.0, 0.5) var to_walls := 11.0
@export_group("The thread")
## Seconds it takes to get there.
@export_range(0.02, 2.0, 0.01) var flight := 0.18
## Seconds it lies there loose and glows before it cuts. Less = less time to see it.
@export_range(0.0, 5.0, 0.05) var loose := 0.55
## Seconds it stays tight after the fighter let go of it. Cut it then and nobody falls. 0 = it's gone at once.
@export_range(0.0, 60.0, 0.5) var stays := 6.0
## At most this many of its threads at once; one more, and the oldest comes loose.
@export_range(1, 20) var most := 3
## How fast you have to run into it for its whole damage, m/s.
@export_range(1.0, 60.0, 0.5) var full_speed := 20.0
## The share of it you get walking into it.
@export_range(0.0, 1.0, 0.05) var least := 0.3
## It snaps on you. Off = it stays and can cut you again.
@export var snaps := true
@export_group("Cut while it's held")
## It falls off its wall and lies there open for this many seconds. 0 = nothing happens.
@export_range(0.0, 15.0, 0.1) var falls_for := 3.5
@export_group("Look and sound")
## How thick the thread is, metres from its middle.
@export_range(0.005, 0.3, 0.005) var width := 0.03
## How bright it glows. 0 = you don't see it.
@export_range(0.0, 6.0, 0.05) var light := 1.0
## The sound of it being spat.
@export var spit_sound: SoundDef
## The sound of it pulled tight: from now on it cuts.
@export var tight_sound: SoundDef
## The sound of it cut.
@export var cut_sound: SoundDef

var line: Tripline                    ## the one it holds now (null: none)
var _lines: Array[Tripline] = []
var _f: Fighter
var _rig: KnotRig


func _ready() -> void:
	_f = get_parent() as Fighter
	process_physics_priority = 2
	for r in _f.find_children("Rig", "Node3D", true, false):
		_rig = r as KnotRig


func _thread_hit() -> HitDef:
	if _f.move != null:
		for h in _f.move.hits:
			if h != null and h.shape == THREAD:
				return h
	return null


func _physics_process(delta: float) -> void:
	var hit := _thread_hit()
	var telling := hit != null and _f.stage == Fighter.Stage.TELL
	var holding := hit != null and _f.stage == Fighter.Stage.STRIKE
	if holding and line == null and not _done:
		_done = true
		_spin(hit)
	elif not holding and line != null:   # (its move is over: it ties it off; something stopped it: it slips out of its hold)
		if hit != null and _f.stage == Fighter.Stage.RECOVER:
			line.lasts = stays
		else:
			line.go()
		line = null
	if not holding:
		_done = false
	if line != null:
		if line.state == Tripline.Is.GONE:   # (it snapped on you)
			line = null
		else:
			line.points[0] = global_position if _rig == null else _rig.mouth()
	if _rig != null:
		_rig.pull = move_toward(_rig.pull, (1.0 if line != null and line.tight() else 0.45) if line != null or telling else 0.0, delta * 7.0)
		if line != null:
			_rig.pull_to = line.points[1]
		elif telling:
			_rig.pull_to = _f.target.global_position if _f.target != null else _rig.pull_to
		var want := 0.3
		if _f.is_down():
			want = 2.2
		elif line != null:
			want = 1.4
		elif telling:
			want = 1.0
		_rig.lit = lerpf(_rig.lit, want, 1.0 - exp(-8.0 * delta))


var _done := false


func _spin(hit: HitDef) -> void:
	var ends := places()
	if ends.is_empty():   # (nowhere to put it)
		_f.break_off.call_deferred()
		return
	var l := Tripline.new()
	var from := global_position if _rig == null else _rig.mouth()
	l.points = PackedVector3Array([from] + (ends["points"] as Array))
	l.spikes = [Vector3.INF] + (ends["spikes"] as Array)
	l.set_meta("floor", ends["floor"])
	l.hit = hit
	l.by = _f
	l.flight = flight
	l.loose_for = loose
	l.width = width
	l.light = light
	l.full_speed = full_speed
	l.least = least
	l.snaps = snaps
	l.tight_sound = tight_sound
	l.cut_sound = cut_sound
	_f.get_parent().add_child(l)
	l.was_cut.connect(_on_cut.bind(l))
	line = l
	_lines = _lines.filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Tripline).state != Tripline.Is.GONE)
	_lines.append(l)
	while _lines.size() > most:
		(_lines.pop_front() as Tripline).go()
	Sfx.play_def(spit_sound, from, 1.0, _f.voice)
	spun.emit(l)


func _on_cut(_at: Vector3, l: Tripline) -> void:
	if l != line:
		return
	line = null
	lost_its_hold.emit(l)
	if falls_for > 0.0:
		_f.fall_open(falls_for)


## Where a thread across your way would go now: {points: its two ends, spikes: the floor under an end that has no wall
## (else INF), floor: how high the floor is there}. Empty: there's nowhere.
func places() -> Dictionary:
	var who := _f.target
	if who == null:
		return {}
	var v := (who as CharacterBody3D).velocity if who is CharacterBody3D else Vector3.ZERO
	var way := Foresight.way(_f, who)
	for k: float in [1.0, 0.75, 0.5, 1.3, 0.25]:
		var i := clampf(ahead * k / Foresight.WAY_STEP, 0.0, way.size() - 2.0)
		var at := way[int(i)].lerp(way[int(i) + 1], i - int(i))
		var go := way[mini(int(i) + 1, way.size() - 1)] - way[maxi(int(i) - 1, 0)]
		go.y = 0.0
		if go.length() < 0.3:
			go = Vector3(v.x, 0.0, v.z)
		if go.length() < 2.0 and Vector2(v.x, v.z).length() < 3.0:   # (standing about: in front of their eyes)
			go = FighterSenses.way_of_view(who)
			go.y = 0.0
			at = who.global_position + go.normalized() * 3.0
		if go.length() < 0.05:
			go = Vector3.FORWARD
		for wide: float in [1.0, 0.45]:   # (from wall to wall; can't it get it there, on spikes nearer in)
			var found := _across(at, go.normalized(), wide)
			if not found.is_empty():
				return found
	return {}


func _across(at: Vector3, go: Vector3, wide: float) -> Dictionary:
	var space := _f.get_world_3d().direct_space_state
	var side := go.cross(Vector3.UP)
	var under := FighterLeaps.level_hit(_f, space, at + Vector3.UP * 0.6, at + Vector3.DOWN * 3.5)
	var mid := at + Vector3.UP * 0.9
	if not under.is_empty() and (under["normal"] as Vector3).y > 0.5:
		mid = (under["position"] as Vector3) + Vector3.UP * height
	var ends: Array = []
	var feet: Array = []
	for s: float in [1.0, -1.0]:
		var wall := FighterLeaps.level_hit(_f, space, mid, mid + side * s * (to_walls if wide >= 1.0 else half_width * wide))
		if not wall.is_empty():
			ends.append(wall["position"])
			feet.append(Vector3.INF)
			continue
		if under.is_empty():
			continue
		var out := mid + side * s * half_width * wide
		var down := FighterLeaps.level_hit(_f, space, out + Vector3.UP * 1.5, out + Vector3.DOWN * 4.0)
		if down.is_empty():   # (an edge: nearer in)
			out = mid + side * s * half_width * 0.45
			down = FighterLeaps.level_hit(_f, space, out + Vector3.UP * 1.5, out + Vector3.DOWN * 4.0)
		if not down.is_empty():
			ends.append((down["position"] as Vector3) + Vector3.UP * height)
			feet.append(down["position"])
	var me := _f.global_position
	if ends.size() == 2:
		if (ends[1] as Vector3).distance_squared_to(me) < (ends[0] as Vector3).distance_squared_to(me):
			ends.reverse()
			feet.reverse()
		if FighterLeaps.hits_level(_f, space, me, (ends[0] as Vector3).lerp(ends[1], 0.06)):   # (it can't get it there: the other end?)
			if FighterLeaps.hits_level(_f, space, me, (ends[1] as Vector3).lerp(ends[0], 0.06)):
				return {}
			ends.reverse()
			feet.reverse()
		return {"points": ends, "spikes": feet, "floor": mid.y - height if not under.is_empty() else -INF}
	# In the air, nothing beside you: straight from itself through your way, if that crosses it.
	var d := mid - me
	if d.length() < 2.0 or absf(d.normalized().dot(go)) > 0.9 or FighterLeaps.hits_level(_f, space, me, mid):
		return {}
	var far := FighterLeaps.level_hit(_f, space, mid, mid + d.normalized() * 45.0)
	if far.is_empty():
		return {}
	return {"points": [far["position"]], "spikes": [Vector3.INF], "floor": -INF}
