@tool
class_name Hazard
extends Node3D
## A level hazard (docs/hazards.md): something that hurts whoever touches it, you and enemies
## alike. One hazard is a kind of harm + what sets it off (+ a look); put it under a LevelMover to
## make it move (a moving saw, a swinging axe, a sweeping laser).
##
## Harm:
##   Touch  hurts what touches it (saw, blade, spikes, a crusher block)
##   Area   hurts over time while you're in it (fire)
##   Beam   a line that hurts what crosses it and stops at walls (laser, along its -Z)
##   Drop   falls from where it hangs and hurts what it lands on (rocks)
##   Blast  explodes: hurts around it, less at the edge, throws you, sets off other blasts (barrel)
## Set off by (trigger):
##   Always  always on (a Drop falls again each time it's back, a Blast goes off when back)
##   Timed   on for `on_time`, off for `off_time` (Drop and Blast: once every `every` s)
##   Near    someone comes within `near_radius` (a Drop: someone walks under it)
##   Shot    your hits set it off (a barrel); `toughness` is how much damage that takes
##   Event   a level event word (LevelEvents: an EventZone, an arena event)
## Fast things warn first (warning): a drop's shadow, a blast's blinking, a laser's thin line,
## spikes peeking out. Its hits speak the shared hit language (HitInfo): the dash's untouchable
## start gets you through, you can't parry a machine, fire and blasts can't be blocked.
## Lab > Hazards: all of them on/off, damage, warning times, whether they hurt enemies.

enum Harm { TOUCH, AREA, BEAM, DROP, BLAST }
enum Style { AUTO, SAW, BLADE, SPIKES, BLOCK, FIRE, LASER, ROCK, BARREL, MINE, NONE }
enum Trigger { ALWAYS, TIMED, NEAR, SHOT, EVENT }

const GROUP := "level_hazards"   ## (not "hazards": that one is the bosses' throwaway shots, cleared when a fight ends)

@export var on := true                 ## hazards hurt (off: they still move and show, but nothing hurts)
@export_range(0.0, 4.0, 0.05) var damage_scale := 1.0   ## every hazard's damage times this (0.5 = half)
@export var hurts_enemies := true      ## hazards hurt enemies too (lure them into a saw)
## What it builds up on whatever it hurts (fire: burning; docs/conditions.md). Empty: nothing.
@export var gives: ConditionDef
@export_range(0.0, 500.0, 5.0) var gives_amount := 60.0   ## how much each time it hurts (about 100 fills a meter on you; more = it starts sooner)
@export_range(0.0, 3.0, 0.05) var warning_scale := 1.0  ## every warning's time times this (more = more time to get out of the way)

@export_group("Placed")
## The kind of harm (see above).
@export var harm := Harm.TOUCH:
	set(v):
		harm = v
		_changed()
## What it looks like (Auto: the usual look for its harm: saw, fire, laser, rock, barrel).
@export var look := Style.AUTO:
	set(v):
		look = v
		_changed()
## Blade, spikes, block, fire, rock: its size (spikes and fire sit on their origin, the rest
## are centred on it).
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector3(1.0, 1.0, 1.0):
	set(v):
		size = v
		_changed()
## Saw: its radius. Blast: how far the explosion reaches.
@export_custom(PROPERTY_HINT_RANGE, "0.1,30,0.05,or_greater,suffix:m") var radius := 0.8:
	set(v):
		radius = v
		_changed()
## Beam: how far it reaches when nothing is in the way.
@export_custom(PROPERTY_HINT_RANGE, "1,200,0.5,or_greater,suffix:m") var length := 20.0:
	set(v):
		length = v
		_changed()
## Beam: how thick it is.
@export_custom(PROPERTY_HINT_RANGE, "0.02,2,0.01,suffix:m") var width := 0.15:
	set(v):
		width = v
		_changed()
## Damage per hit (Area and Beam: per tick, so per second = damage / hit_every).
@export_range(0.0, 500.0, 0.5, "or_greater") var damage := 20.0
## Seconds before it can hurt the same one again (Area and Beam: the tick).
@export_custom(PROPERTY_HINT_RANGE, "0.05,5,0.05,suffix:s") var hit_every := 0.5
## Extra shove away from it when it hurts, in m/s (a blast: how hard it throws you).
@export_range(0.0, 60.0, 0.5) var knockback := 6.0
## What got you, in words (the death screen, the recordings). Empty: the look's name.
@export var what := ""
## What the hit is, in the shared hit language ("melee", "fire", "explosive"...). Empty: the
## usual words for its harm.
@export var tags := PackedStringArray()
## What the hit allows. Fire and blasts are never blockable or parryable whatever this says.
@export_flags("Can't dodge", "Can't block", "Can't parry") var flags := 4
## What sets it off (see above).
@export var trigger := Trigger.ALWAYS:
	set(v):
		trigger = v
		_changed()
## Timed: seconds on. Near, Shot, Event: seconds it stays on once set off (0 = for good).
@export_custom(PROPERTY_HINT_RANGE, "0,60,0.1,or_greater,suffix:s") var on_time := 2.0
## Timed: seconds off.
@export_custom(PROPERTY_HINT_RANGE, "0,60,0.1,or_greater,suffix:s") var off_time := 2.0
## Drop and Blast, Timed: it goes off once every this many seconds.
@export_custom(PROPERTY_HINT_RANGE, "0.5,120,0.1,or_greater,suffix:s") var every := 4.0
## Timed: seconds ahead or behind the others (stagger a row of them).
@export_custom(PROPERTY_HINT_RANGE, "0,60,0.05,or_greater,suffix:s") var delay := 0.0
## Near: how close (a Drop: how far to the side of the spot under it) sets it off.
@export_custom(PROPERTY_HINT_RANGE, "0.5,40,0.1,or_greater,suffix:m") var near_radius := 3.0:
	set(v):
		near_radius = v
		_changed()
## Shot: damage it takes to set it off (1 = any hit).
@export_range(1.0, 1000.0, 1.0, "or_greater") var toughness := 1.0
## Event: the level event word that sets it off.
@export var event := ""
## Seconds of warning before it goes off (less than 0: the usual for its kind: drop 0.8,
## blast 0.6, laser 0.5, spikes 0.4, others none).
@export_custom(PROPERTY_HINT_RANGE, "-1,10,0.05,or_greater,suffix:s") var warning := -1.0
## Drop and Blast: seconds until it's back after going off (0 = once only).
@export_custom(PROPERTY_HINT_RANGE, "0,120,0.5,or_greater,suffix:s") var rearm := 6.0
@export_group("")

enum State { OFF, WARN, ON, SPENT }

var state := State.OFF
var gone_off := 0          ## times it went off (Drop, Blast) or turned on (tests, recordings)
var hits_dealt := 0        ## how many hurts it dealt (tests)
var spare: Node            ## never hurts this one (what your own shot leaves: not you), set at run time
var by: Node               ## who it counts as (what your shot leaves: you, for credit and conditions it starts)
var harmless := false      ## looks only, hurts nobody (a friend's copy online: their game does the hurting)
var _t := 0.0              ## seconds in the current state
var _clock := 0.0          ## seconds since it started (Timed)
var _next_at := 0.0        ## Timed Drop and Blast: when it next goes off (on _clock)
var _shot := 0.0           ## damage taken toward toughness
var _cd := {}              ## instance id -> seconds before it can hurt that one again
var _prev_pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _look: Node3D
var _spin: Node3D          ## the part that turns or rises (saw disc, spikes)
var _beam: MeshInstance3D
var _beam_end: MeshInstance3D
var _flames: GPUParticles3D
var _sparks: GPUParticles3D
var _light: OmniLight3D
var _shadow: MeshInstance3D
var _rock: Node3D          ## Drop: what falls
var _rock_v := 0.0
var _ground := 0.0         ## Drop: where it lands (height, world)
var _body: StaticBody3D    ## Shot, or solid looks: what your hits find
var _rise := 0.0           ## spikes: 0 down .. 1 up
var _spin_speed := 0.0
var _helpers: MeshInstance3D


func _validate_property(p: Dictionary) -> void:
	var hide := false
	var lk := shown_look()
	match p["name"]:
		"size":
			hide = lk in [Style.SAW, Style.LASER, Style.BARREL, Style.MINE] or harm == Harm.BEAM
		"radius":
			hide = lk != Style.SAW and harm != Harm.BLAST
		"length", "width":
			hide = harm != Harm.BEAM
		"on_time":
			hide = trigger == Trigger.ALWAYS or harm == Harm.DROP or harm == Harm.BLAST
		"off_time":
			hide = trigger != Trigger.TIMED or harm == Harm.DROP or harm == Harm.BLAST
		"every":
			hide = trigger != Trigger.TIMED or (harm != Harm.DROP and harm != Harm.BLAST)
		"delay":
			hide = trigger != Trigger.TIMED
		"near_radius":
			hide = trigger != Trigger.NEAR
		"toughness":
			hide = trigger != Trigger.SHOT
		"event":
			hide = trigger != Trigger.EVENT
		"rearm":
			hide = harm != Harm.DROP and harm != Harm.BLAST
		"hit_every":
			hide = harm == Harm.BLAST
	if hide:
		p["usage"] = PROPERTY_USAGE_NO_EDITOR


## The look it shows (Auto picks by harm).
func shown_look() -> Style:
	if look != Style.AUTO:
		return look
	match harm:
		Harm.AREA:
			return Style.FIRE
		Harm.BEAM:
			return Style.LASER
		Harm.DROP:
			return Style.ROCK
		Harm.BLAST:
			return Style.BARREL
	return Style.SAW


## A one-time thing (it goes off, then is spent until it's back): Drop, Blast.
func one_shot() -> bool:
	return harm == Harm.DROP or harm == Harm.BLAST


func warning_time() -> float:
	var w := warning
	if w < 0.0:
		match harm:
			Harm.DROP:
				w = 0.8
			Harm.BLAST:
				w = 0.6
			Harm.BEAM:
				w = 0.5 if trigger != Trigger.ALWAYS else 0.0
			_:
				w = 0.4 if shown_look() == Style.SPIKES and trigger != Trigger.ALWAYS else 0.0
	return w * warning_scale


func hit_tags() -> PackedStringArray:
	if not tags.is_empty():
		return tags
	match harm:
		Harm.AREA:
			return PackedStringArray(["hazard", "fire"])
		Harm.BEAM:
			return PackedStringArray(["hazard", "laser"])
		Harm.DROP:
			return PackedStringArray(["hazard", "heavy"])
		Harm.BLAST:
			return PackedStringArray(["hazard", "explosive"])
	return PackedStringArray(["hazard", "melee"])


func hit_flags() -> int:
	if harm == Harm.AREA or harm == Harm.BLAST:
		return flags | HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE
	return flags


func hit_name() -> String:
	if what != "":
		return what
	return {Style.SAW: "saw", Style.BLADE: "blade", Style.SPIKES: "spikes", Style.BLOCK: "crusher", Style.FIRE: "fire",
		Style.LASER: "laser", Style.ROCK: "falling rock", Style.BARREL: "explosion", Style.MINE: "mine"}.get(shown_look(), "hazard")


# ---------------------------------------------------------------- life

func _ready() -> void:
	_build_look()
	if Engine.is_editor_hint():
		return
	add_to_group(GROUP)
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	add_to_group(LevelEvents.GROUP)
	_prev_pos = global_position
	_next_at = delay + every
	if harm == Harm.DROP:   # (a moment later: the level it's in builds its floor after this)
		_find_ground.call_deferred()
	elif _shadow != null:
		_shadow.global_position = global_position + Vector3.UP * 0.04
	if trigger == Trigger.ALWAYS:
		if one_shot():
			set_off()
		else:
			_enter(State.ON)


func _changed() -> void:
	notify_property_list_changed()
	if Engine.is_editor_hint() and is_inside_tree():
		_build_look()


## Set it off (Near, Shot, Event, a chain, or by hand): its warning, then it goes. Already
## going or spent: nothing.
func set_off(warn := -1.0) -> void:
	if state == State.WARN or state == State.SPENT or (state == State.ON and not one_shot()):
		return
	if harm == Harm.DROP:   # (where it lands now: the floor under it may have been built or moved since)
		_find_ground()
	var w := warning_time() if warn < 0.0 else warn
	if w > 0.0:
		_enter(State.WARN)
		_t = -w   # (counts up to 0)
	else:
		_go()


## Your hits (HazardBody): enough of them sets it off.
func shot(amount: float) -> void:
	if trigger != Trigger.SHOT:
		return
	_shot += amount
	if _shot >= toughness:
		_shot = 0.0
		set_off()


func on_level_event(word: String) -> void:
	if trigger == Trigger.EVENT and word == event:
		set_off()


func _go() -> void:
	gone_off += 1
	match harm:
		Harm.BLAST:
			_explode()
			_enter(State.SPENT)
		Harm.DROP:
			_enter(State.ON)   # falling
			_rock_v = 0.0
		_:
			_enter(State.ON)


func _enter(s: State) -> void:
	state = s
	_t = 0.0
	if _body != null:
		_body.visible = not (harm == Harm.BLAST and s == State.SPENT)
		for c in _body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", harm == Harm.BLAST and s == State.SPENT)
	if _look != null and harm == Harm.BLAST:
		_look.visible = s != State.SPENT
	if _shadow != null:
		_shadow.visible = s == State.WARN or (harm == Harm.DROP and s == State.ON)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_vel = (global_position - _prev_pos) / maxf(delta, 0.0001)
	_prev_pos = global_position
	_clock += delta
	_t += delta
	for k: int in _cd.keys():
		_cd[k] -= delta
		if _cd[k] <= 0.0:
			_cd.erase(k)
	match state:
		State.OFF:
			_off_tick()
		State.WARN:
			if _t >= 0.0:
				_go()
		State.ON:
			_on_tick(delta)
		State.SPENT:
			if (rearm > 0.0 and _t >= rearm) or (trigger == Trigger.TIMED and _t >= 1.6):   # (Timed: its clock says when it goes next)
				_rearm()
	if Combat.zones_on and on and _harmful():
		_show_zone()


## Off: what sets it off.
func _off_tick() -> void:
	match trigger:
		Trigger.ALWAYS:
			set_off()
		Trigger.TIMED:
			if one_shot():
				if _clock >= _next_at - warning_time():
					while _next_at <= _clock + warning_time():   # (the next go after this one; any it missed are skipped)
						_next_at += every
					set_off()
			else:
				var cycle := maxf(on_time + off_time, 0.05)
				var u := fposmod(_clock + delay, cycle)
				if u < on_time:
					_go()
				elif u >= cycle - warning_time() and warning_time() > 0.0:
					set_off(cycle - u)
		Trigger.NEAR:
			if _someone_near():
				set_off()


## On: hurt what it touches; Timed / timed-out turns it off; a falling drop falls.
func _on_tick(delta: float) -> void:
	if harm == Harm.DROP:
		_fall(delta)
		return
	if trigger == Trigger.TIMED:
		var cycle := maxf(on_time + off_time, 0.05)
		if fposmod(_clock + delay, cycle) >= on_time:
			_enter(State.OFF)
			return
	elif trigger != Trigger.ALWAYS and on_time > 0.0 and _t >= on_time:
		_enter(State.OFF)
		return
	if not on or not _harmful():
		return
	_ends_now = _beam_ends() if harm == Harm.BEAM else []   # (once this tick, not once per target)
	var reach := (length if harm == Harm.BEAM else maxf(size.length(), radius * 2.0)) + 3.0   # (further off: can't touch it)
	for tg: Array in _targets():
		if _cd.has((tg[0] as Node).get_instance_id()):
			continue
		if (tg[1] as Vector3).distance_to(global_position) > reach:
			continue
		var at: Variant = _touch_point(tg[1], tg[2], tg[3])
		if at != null:
			_hurt(tg[0], at, damage, _push_dir(at))


var _ends_now: Array = []   # (the beam's ends this tick)


## Can it hurt right now? (Spikes only once they're up.)
func _harmful() -> bool:
	if state != State.ON:
		return false
	if shown_look() == Style.SPIKES:
		return _rise > 0.6
	return true


## Who's around: [node, capsule bottom, capsule top, radius] for each player and (if it hurts
## them) each enemy.
func _targets() -> Array:
	if harmless:
		return []
	_build_targets(get_tree())
	var out: Array = _all_now if hurts_enemies else _players_now
	if spare != null:   # (rare: one player it leaves alone)
		out = out.filter(func(tg: Array) -> bool: return tg[0] != spare)
	return out


# Who's around, worked out once per physics tick for every hazard (not once per hazard). Keyed on
# the drawn frame too: freed things go at a frame's end, and a frame can pass with no tick.
static var _built_on := Vector2i(-1, -1)
static var _players_now: Array = []
static var _all_now: Array = []   ## players, then enemies


static func _build_targets(tree: SceneTree) -> void:
	var tick := Vector2i(Engine.get_physics_frames(), Engine.get_process_frames())
	if tick == _built_on:
		return
	_built_on = tick
	_players_now = []
	for p: Player in Players.all():
		if p.health > 0.0:
			_players_now.append([p, p.global_position + Vector3.UP * 0.4, p.global_position + Vector3.UP * 1.4, 0.4])
	_all_now = _players_now.duplicate()
	for e: Node in Combat.enemies(tree):
		if e is Node3D and Combat.can_hurt(e):
			var c := Combat.hit_capsule(e)
			_all_now.append([e, c[0], c[1], c[2]])


## Where it touches a capsule (a..b, radius r), or null.
func _touch_point(a: Vector3, b: Vector3, r: float) -> Variant:
	match harm:
		Harm.BEAM:
			var ends := _ends_now if not _ends_now.is_empty() else _beam_ends()
			var pts := Geometry3D.get_closest_points_between_segments(a, b, ends[0], ends[1])
			return pts[1] if pts[0].distance_to(pts[1]) <= width * 0.5 + r else null
	var xf := global_transform.orthonormalized()
	var inv := xf.affine_inverse()
	for i in 7:
		var p := a.lerp(b, i / 6.0)
		var l := inv * p
		if shown_look() == Style.SAW:
			var flat := Vector2(l.x, l.y)
			if flat.length() <= radius + r and absf(l.z) <= 0.06 + r:
				var rim := flat.limit_length(radius)
				return xf * Vector3(rim.x, rim.y, 0.0)
		else:
			var lo := -size * 0.5
			var hi := size * 0.5
			if shown_look() == Style.SPIKES or shown_look() == Style.FIRE:
				lo.y = 0.0
				hi.y = size.y
			var c := l.clamp(lo, hi)
			if c.distance_to(l) <= r:
				return xf * c
	return null


## Which way a hurt throws you: along its motion when it moves fast (a moving saw shoves you
## the way it goes), else away from it.
func _push_dir(at: Vector3) -> Vector3:
	if _vel.length() > 1.5:
		return _vel.normalized()
	var away := at - global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.05 else Vector3.UP


## Hurt one: a player through the shared hit language (dash, guard), an enemy through its own.
func _hurt(n: Node, at: Vector3, amount: float, dir: Vector3, push := -1.0) -> void:
	_cd[n.get_instance_id()] = hit_every
	if not on or amount * damage_scale <= 0.0:
		return
	var dmg := amount * damage_scale
	var shove := knockback if push < 0.0 else push
	var hit := HitInfo.make(dmg, dir, hit_name(), hit_flags(), hit_tags())
	hit.at = at
	hit.kind = &"hazard"
	if by != null and is_instance_valid(by):
		hit.by = by
	hits_dealt += 1
	if n is Player:
		var p := n as Player
		var before := p.health
		p.receive_hit(hit)
		if p.health < before and shove > 0.0:
			p.velocity += Vector3(dir.x, 0.0, dir.z).normalized() * shove + Vector3.UP * shove * 0.35
	elif n.has_method("receive_hit"):
		n.call("receive_hit", hit)
	elif n.has_method("take_hit"):
		n.call("take_hit", dmg, at)
	if gives != null:
		var c := Conditions.of(n)
		if c != null:
			c.build(gives, gives_amount)


func _someone_near() -> bool:
	for pl: Player in Players.all():   # (players only: no need to look through every enemy)
		if pl.health <= 0.0:
			continue
		var p := pl.global_position
		if harm == Harm.DROP:
			if Vector2(p.x - global_position.x, p.z - global_position.z).length() <= near_radius and p.y < global_position.y:
				return true
		elif p.distance_to(global_position) <= near_radius:
			return true
	return false


# ---------------------------------------------------------------- beam

## The beam's two ends (world): from it along its -Z, stopped by the first wall.
func _beam_ends() -> Array:
	var from := global_position
	var to := from - global_basis.z.normalized() * length
	if is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = 1
		var ex: Array[RID] = []
		for p: Player in Players.all():
			ex.append(p.get_rid())
		if _body != null:
			ex.append(_body.get_rid())
		var mover := _mover()
		if mover != null:
			ex.append(mover.get_rid())
		q.exclude = ex
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			to = hit["position"]
	return [from, to]


func _mover() -> CollisionObject3D:
	var n := get_parent()
	while n != null:
		if n is LevelMover:
			return n
		n = n.get_parent()
	return null


# ---------------------------------------------------------------- drop

func _find_ground() -> void:
	_ground = global_position.y - 60.0
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.DOWN * (size.y * 0.5 + 0.05), global_position + Vector3.DOWN * 80.0)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_ground = (hit["position"] as Vector3).y
	if _shadow != null:
		_shadow.global_position = Vector3(global_position.x, _ground + 0.04, global_position.z)


func _fall(delta: float) -> void:
	if _rock == null:
		_enter(State.SPENT)
		return
	_rock_v += 40.0 * delta
	var y := _rock.global_position.y - _rock_v * delta
	var bottom := _ground + size.y * 0.5
	var landed := y <= bottom
	_rock.global_position.y = maxf(y, bottom)
	if on:
		var xf := Transform3D(Basis(), _rock.global_position)
		for tg: Array in _targets():
			if _cd.has((tg[0] as Node).get_instance_id()):
				continue
			var a: Vector3 = tg[1]
			var b: Vector3 = tg[2]
			var r: float = tg[3]
			var top := b + Vector3.UP * r
			var l := xf.affine_inverse() * a.lerp(top, 0.5)
			var half := size * 0.5 + Vector3(r, 0.0, r)
			if absf(l.x) <= half.x and absf(l.z) <= half.z and top.y >= _rock.global_position.y - size.y * 0.5 and a.y - r <= _rock.global_position.y + size.y * 0.5:
				var away := Vector3(a.x - xf.origin.x, 0.0, a.z - xf.origin.z)
				_hurt(tg[0], a, damage, away.normalized() if away.length() > 0.05 else Vector3.FORWARD)
	if landed:
		var at := Vector3(_rock.global_position.x, _ground, _rock.global_position.z)
		Fx.shockwave(at + Vector3.UP * 0.05, maxf(size.x, size.z) * 1.2, Color(0.75, 0.7, 0.62, 0.6))
		_shake_near(at, 0.35)
		Sfx.play("blast", at, 0.35, 1.8)
		_enter(State.SPENT)
		var tw := _rock.create_tween()
		tw.tween_interval(1.2)
		tw.tween_property(_rock, "scale", Vector3.ONE * 0.01, 0.4)


## A spent hazard is back: the rock hangs where it started again, the barrel stands again.
func _rearm() -> void:
	_enter(State.OFF)
	if _rock != null:
		_rock.position = Vector3.ZERO
		_rock.scale = Vector3.ONE * 0.01
		_rock.create_tween().tween_property(_rock, "scale", Vector3.ONE, 0.3)


# ---------------------------------------------------------------- blast

func _explode() -> void:
	var center := global_position + global_basis.y * 0.5
	var space := get_world_3d().direct_space_state
	if on:
		for tg: Array in _targets():
			var a: Vector3 = tg[1]
			var b: Vector3 = tg[2]
			var r: float = tg[3]
			var c := Geometry3D.get_closest_point_to_segment(center, a, b)
			var d := maxf(c.distance_to(center) - r, 0.0)
			if d > radius:
				continue
			if Combat.level_between(space, center, c, tg[0]) and Combat.level_between(space, center, (a + b) * 0.5, tg[0]):   # (a wall between: it doesn't get through)
				continue
			var away := c - center
			away = away.normalized() if away.length() > 0.05 else Vector3.UP
			_hurt(tg[0], c, damage * lerpf(1.0, 0.35, d / radius), away, knockback * lerpf(1.0, 0.4, d / radius))
	for h: Node in get_tree().get_nodes_in_group(GROUP):   # other barrels in reach go up too, a beat later
		var hz := h as Hazard
		if hz != null and hz != self and hz.harm == Harm.BLAST and hz.state == State.OFF and hz.global_position.distance_to(center) <= radius + 0.5 \
				and not Combat.level_between(space, center, hz.global_position + hz.global_basis.y * 0.5, hz):
			hz.set_off(0.18)
	Fx.explosion(center, radius * 0.6, Color(1.0, 0.55, 0.2))
	_shake_near(center, 0.6)
	Sfx.play("blast", center)


func _shake_near(at: Vector3, most: float) -> void:
	var p := Players.local()
	if p != null:
		Fx.shake(most * clampf(1.0 - p.global_position.distance_to(at) / 25.0, 0.0, 1.0))


# ---------------------------------------------------------------- looks

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _look == null:
		return
	var lk := shown_look()
	var active := state == State.ON
	var warn := state == State.WARN
	match lk:
		Style.SAW:
			_spin_speed = move_toward(_spin_speed, 30.0 if active else (6.0 if warn else 0.0), delta * 40.0)
			if _spin != null:
				_spin.rotate_z(_spin_speed * delta)
		Style.SPIKES:
			_rise = move_toward(_rise, 1.0 if active else (0.25 if warn else 0.0), delta * (12.0 if active else 3.0))
			if _spin != null:
				_spin.position.y = (_rise - 1.0) * size.y
		Style.FIRE:
			if _flames != null:
				_flames.emitting = active
			if _sparks != null:
				_sparks.emitting = warn
			if _light != null:
				_light.light_energy = move_toward(_light.light_energy, 2.5 if active else 0.0, delta * 8.0)
		Style.BARREL, Style.MINE:
			if _light != null:
				_light.light_energy = (2.0 if fmod(_t * 10.0, 1.0) < 0.5 else 0.0) if warn else 0.0
	if harm == Harm.BEAM and _beam != null and not (active or warn):   # (off: hidden, no ray)
		_beam.visible = false
		_beam_end.visible = false
	elif harm == Harm.BEAM and _beam != null:
		var ends := _beam_ends()
		var reach := (ends[0] as Vector3).distance_to(ends[1])
		_beam.visible = active or warn
		_beam_end.visible = active
		var thick := 1.0 if active else 0.2
		_beam.scale = Vector3(thick, reach, thick)
		_beam.position = Vector3(0, 0, -reach * 0.5)
		_beam_end.position = Vector3(0, 0, -reach)
		(_beam.material_override as StandardMaterial3D).albedo_color.a = 0.95 if active else 0.4
	if harm == Harm.DROP and state == State.WARN and _rock != null:
		_rock.position = Vector3(randf_range(-0.04, 0.04), 0.0, randf_range(-0.04, 0.04))
	if _shadow != null and _shadow.visible:
		var f := 1.0 if state != State.WARN else clampf(1.0 + _t / maxf(warning_time(), 0.01), 0.0, 1.0)
		_shadow.scale = Vector3.ONE * lerpf(0.4, 1.0, f)
	if harm == Harm.BLAST and warn and _look != null:
		_look.scale = Vector3.ONE * (1.0 + 0.06 * sin(_t * 40.0))


## Its look (in the editor too, so you see what you place), and the shootable body.
func _build_look() -> void:
	if _look != null:
		_look.queue_free()
	if _helpers != null:
		_helpers.queue_free()
		_helpers = null
	if _body != null and not Engine.is_editor_hint():
		_body.queue_free()
		_body = null
	_spin = null
	_beam = null
	_flames = null
	_sparks = null
	_light = null
	_shadow = null
	_rock = null
	_look = Node3D.new()
	_look.name = "Look"
	add_child(_look, false, Node.INTERNAL_MODE_BACK)
	var lk := shown_look()
	var metal := _mat("hz_metal", Color(0.55, 0.57, 0.6), 0.7)
	var warn_mat := _mat("hz_warn", Color(0.95, 0.75, 0.1), 0.0)
	match lk:
		Style.SAW:
			_spin = Node3D.new()
			_look.add_child(_spin)
			var disc := CylinderMesh.new()
			disc.top_radius = radius
			disc.bottom_radius = radius
			disc.height = 0.08
			disc.radial_segments = 24
			_add_mesh(_spin, disc, metal, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
			var hub := CylinderMesh.new()
			hub.top_radius = radius * 0.22
			hub.bottom_radius = radius * 0.22
			hub.height = 0.14
			_add_mesh(_spin, hub, warn_mat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
			var tooth := BoxMesh.new()
			tooth.size = Vector3(0.12, 0.16, 0.08)
			var n := clampi(int(radius * 14.0), 8, 40)
			for i in n:
				var a := TAU * i / n
				_add_mesh(_spin, tooth, metal, Transform3D(Basis(Vector3.BACK, a + 0.5), Vector3(cos(a), sin(a), 0.0) * radius))
		Style.BLADE:
			var bm := BoxMesh.new()
			bm.size = size
			_add_mesh(_look, bm, metal, Transform3D())
			var edge := BoxMesh.new()
			edge.size = Vector3(size.x * 1.01, minf(0.06, size.y * 0.1), size.z * 1.2)
			_add_mesh(_look, edge, _mat("hz_edge", Color(0.9, 0.92, 0.95), 0.9), Transform3D(Basis(), Vector3(0, -size.y * 0.5, 0)))
		Style.SPIKES:
			_spin = Node3D.new()
			_look.add_child(_spin)
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.12
			cone.height = size.y
			cone.radial_segments = 6
			var nx := maxi(int(size.x / 0.35), 1)
			var nz := maxi(int(size.z / 0.35), 1)
			for ix in nx:
				for iz in nz:
					var p := Vector3((ix + 0.5) / nx - 0.5, 0.0, (iz + 0.5) / nz - 0.5) * Vector3(size.x, 0, size.z)
					_add_mesh(_spin, cone, metal, Transform3D(Basis(), p + Vector3.UP * size.y * 0.5))
			var plate := BoxMesh.new()
			plate.size = Vector3(size.x, 0.04, size.z)
			_add_mesh(_look, plate, _mat("hz_dark", Color(0.18, 0.17, 0.17), 0.3), Transform3D(Basis(), Vector3.UP * 0.02))
			if not Engine.is_editor_hint():
				_spin.position.y = -size.y if trigger != Trigger.ALWAYS else 0.0
				_rise = 0.0 if trigger != Trigger.ALWAYS else 1.0
		Style.BLOCK:
			var bm := BoxMesh.new()
			bm.size = size
			_add_mesh(_look, bm, _mat("hz_block", Color(0.35, 0.33, 0.32), 0.4), Transform3D())
			var stripe := BoxMesh.new()
			stripe.size = Vector3(size.x * 1.01, size.y * 0.12, size.z * 1.01)
			_add_mesh(_look, stripe, warn_mat, Transform3D(Basis(), Vector3(0, -size.y * 0.4, 0)))
		Style.FIRE:
			var scorch := PlaneMesh.new()
			scorch.size = Vector2(size.x, size.z)
			_add_mesh(_look, scorch, _mat("hz_scorch", Color(0.08, 0.06, 0.05), 0.0), Transform3D(Basis(), Vector3.UP * 0.03))
			if not Engine.is_editor_hint():
				_flames = _fire_particles(false)
				_sparks = _fire_particles(true)
				_light = OmniLight3D.new()
				_light.light_color = Color(1.0, 0.55, 0.2)
				_light.omni_range = maxf(size.x, size.z) + 3.0
				_light.light_energy = 0.0
				_light.position = Vector3.UP * size.y * 0.5
				_look.add_child(_light)
			else:
				var glow := BoxMesh.new()
				glow.size = size
				_add_mesh(_look, glow, _mat("hz_fire_ghost", Color(1.0, 0.45, 0.1, 0.35), 0.0, true), Transform3D(Basis(), Vector3.UP * size.y * 0.5))
		Style.LASER:
			var box := BoxMesh.new()
			box.size = Vector3(0.35, 0.35, 0.35)
			_add_mesh(_look, box, _mat("hz_dark", Color(0.18, 0.17, 0.17), 0.3), Transform3D(Basis(), Vector3(0, 0, 0.18)))
			var lens := SphereMesh.new()
			lens.radius = 0.09
			lens.height = 0.18
			_add_mesh(_look, lens, _glow_mat(), Transform3D())
		Style.ROCK:
			_rock = Node3D.new()
			_look.add_child(_rock)
			var bm := BoxMesh.new()
			bm.size = size
			_add_mesh(_rock, bm, _mat("hz_rock", Color(0.32, 0.29, 0.26), 0.1), Transform3D(Basis.from_euler(Vector3(0.15, 0.4, -0.1)).orthonormalized(), Vector3.ZERO))
		Style.BARREL:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.45
			cyl.bottom_radius = 0.45
			cyl.height = 1.2
			_add_mesh(_look, cyl, _mat("hz_barrel", Color(0.75, 0.12, 0.08), 0.3), Transform3D(Basis(), Vector3.UP * 0.6))
			var band := CylinderMesh.new()
			band.top_radius = 0.46
			band.bottom_radius = 0.46
			band.height = 0.16
			_add_mesh(_look, band, warn_mat, Transform3D(Basis(), Vector3.UP * 0.7))
			_add_blink(Vector3.UP * 1.25)
		Style.MINE:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.4
			cyl.bottom_radius = 0.45
			cyl.height = 0.14
			_add_mesh(_look, cyl, _mat("hz_dark", Color(0.18, 0.17, 0.17), 0.3), Transform3D(Basis(), Vector3.UP * 0.07))
			var dot := SphereMesh.new()
			dot.radius = 0.07
			dot.height = 0.14
			_add_mesh(_look, dot, _glow_mat(), Transform3D(Basis(), Vector3.UP * 0.16))
			_add_blink(Vector3.UP * 0.3)
	if harm == Harm.BEAM:
		var cyl := CylinderMesh.new()
		cyl.top_radius = width * 0.5
		cyl.bottom_radius = width * 0.5
		cyl.height = 1.0
		cyl.radial_segments = 8
		_beam = MeshInstance3D.new()
		_beam.mesh = cyl
		var bmat := StandardMaterial3D.new()   # (own: its alpha changes with the warning)
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(1.0, 0.08, 0.06, 0.95)
		_beam.material_override = bmat
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.rotation = Vector3(PI * 0.5, 0, 0)
		_look.add_child(_beam)
		_beam.scale = Vector3(1.0, length, 1.0)
		_beam.position = Vector3(0, 0, -length * 0.5)
		_beam_end = MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = width * 1.2
		s.height = width * 2.4
		_beam_end.mesh = s
		_beam_end.material_override = bmat
		_look.add_child(_beam_end)
		_beam.visible = Engine.is_editor_hint()
		_beam_end.visible = false
	if harm == Harm.DROP or (harm == Harm.BLAST and lk == Style.NONE):
		_shadow = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		var rr := maxf(size.x, size.z) * 0.6 if harm == Harm.DROP else radius
		disc.top_radius = rr
		disc.bottom_radius = rr
		disc.height = 0.02
		_shadow.mesh = disc
		_shadow.material_override = _mat("hz_shadow", Color(0.0, 0.0, 0.0, 0.45), 0.0, true)
		_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shadow.top_level = true
		_look.add_child(_shadow)
		_shadow.visible = false
	if Engine.is_editor_hint():
		_draw_helpers()
	elif trigger == Trigger.SHOT or lk == Style.BARREL or lk == Style.MINE:
		_make_body(lk)


## Your hits need something to land on: a body the shape of its look (a barrel is solid,
## you can stand on it; a shootable saw only stops shots).
func _make_body(lk: Style) -> void:
	var hb := HazardBody.new()
	hb.hazard = self
	_body = hb
	_body.name = "Body"
	var solid := lk == Style.BARREL or lk == Style.MINE or lk == Style.BLOCK
	_body.collision_layer = 1 if solid else PartBox.LAYER
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	match lk:
		Style.BARREL:
			var c := CylinderShape3D.new()
			c.radius = 0.45
			c.height = 1.2
			cs.shape = c
			cs.position = Vector3.UP * 0.6
		Style.MINE:
			var c := CylinderShape3D.new()
			c.radius = 0.45
			c.height = 0.15
			cs.shape = c
			cs.position = Vector3.UP * 0.075
		Style.SAW:
			var c := CylinderShape3D.new()
			c.radius = radius
			c.height = 0.12
			cs.shape = c
			cs.rotation = Vector3(PI * 0.5, 0, 0)
		_:
			var b := BoxShape3D.new()
			b.size = size if harm != Harm.BEAM else Vector3(0.4, 0.4, 0.4)
			cs.shape = b
			if lk == Style.SPIKES or lk == Style.FIRE:
				cs.position = Vector3.UP * size.y * 0.5
	_body.add_child(cs)
	add_child(_body)


## A light that blinks while it's about to go off (barrels, mines).
func _add_blink(at: Vector3) -> void:
	if Engine.is_editor_hint():
		return
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.2, 0.1)
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	_light.position = at
	_look.add_child(_light)


func _fire_particles(sparks: bool) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.amount = clampi(int(size.x * size.z * (4.0 if sparks else 14.0)), 6, 220)
	e.lifetime = 0.5 if sparks else 0.7
	e.randomness = 0.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(size.x * 0.45, 0.05, size.z * 0.45)
	pm.direction = Vector3.UP
	pm.spread = 12.0 if not sparks else 30.0
	pm.initial_velocity_min = size.y * (1.0 if not sparks else 0.6)
	pm.initial_velocity_max = size.y * (1.8 if not sparks else 1.4)
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6 if not sparks else 0.3
	pm.scale_max = 1.4 if not sparks else 0.5
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.5, 0.12, 0.9))
	fade.set_color(1, Color(0.85, 0.12, 0.02, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	e.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.65, 0.65) if not sparks else Vector2(0.1, 0.1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _soft_dot()
	if sparks:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	e.draw_pass_1 = q
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-size.x, -0.5, -size.z), Vector3(size.x * 2.0, size.y * 3.0 + 1.0, size.z * 2.0))
	e.emitting = false
	_look.add_child(e)
	return e


## In the editor: the reach you can't see in the game's look: a blast's radius, the Near
## distance, a drop's line to the ground.
func _draw_helpers() -> void:
	var im := ImmediateMesh.new()
	var any := false
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	if harm == Harm.BLAST:
		_ring(im, radius, Vector3.UP * 0.5)
		any = true
	if trigger == Trigger.NEAR:
		_ring(im, near_radius, Vector3.UP * 0.05)
		any = true
	if harm == Harm.DROP:
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.DOWN * 30.0)
		any = true
	if not any:
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()
	_helpers = MeshInstance3D.new()
	_helpers.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.35, 0.2)
	_helpers.material_override = m
	add_child(_helpers, false, Node.INTERNAL_MODE_BACK)


static func _ring(im: ImmediateMesh, r: float, at: Vector3) -> void:
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		im.surface_add_vertex(at + Vector3(cos(a), 0, sin(a)) * r)
		im.surface_add_vertex(at + Vector3(cos(b), 0, sin(b)) * r)


func _show_zone() -> void:
	match harm:
		Harm.BEAM:
			var e := _beam_ends()
			Combat.zone_cylinder(e[1], width, (e[1] as Vector3).y - width, (e[1] as Vector3).y + width)
		Harm.BLAST:
			pass
		_:
			if shown_look() == Style.SAW:
				Combat.zone_sphere(global_position, radius)
			else:
				Combat.zone_box(global_position + (Vector3.UP * size.y * 0.5 if shown_look() in [Style.SPIKES, Style.FIRE] else Vector3.ZERO), size)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)
	return mi


static func _mat(key: String, c: Color, metallic: float, see_through := false) -> Material:
	return Shapes.shared(key, func() -> Resource:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = metallic
		m.roughness = 0.45
		if see_through:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return m)


static func _glow_mat() -> Material:
	return Shapes.shared("hz_glow", func() -> Resource:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.2, 0.12)
		return m)


## A soft round blob (white in the middle, clear at the edge): flames and sparks.
static func _soft_dot() -> Texture2D:
	return Shapes.shared("hz_soft_dot", func() -> Resource:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		return t)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Hazards"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
