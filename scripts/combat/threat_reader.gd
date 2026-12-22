class_name ThreatReader
extends Node
## Reads what you're doing to each enemy, so enemies can see an attack coming and try to
## get out of the way. One lives on the player (built in Player._ready). Every physics
## frame it works out, for every enemy, which of your attacks point at it right now; an
## enemy's ThreatSense asks it with read(enemy) and decides what (if anything) to do.
## It only looks at what an enemy could plausibly see: where your crosshair is, a rail
## charging, a scope held on it, a shot or swing that just went off, you closing in, dashing
## or slamming.
## Kinds of threat (bit flags, an enemy watches a mix of them):
##   AIM     your crosshair has stayed on it for a moment (a gun in your hands)
##   WEAK    ...on its weak spot (a fighter's weak body part), same rule
##   CHARGE  a big shot lined up at it: a rail charging (no wait: it's loud), or a scope held
##           on it for aim_hold (a quick flick and shoot beats it)
##   SHOT    a shot just went off at it, or close past it, or one of your projectiles is about to
##           reach it (incoming(); a short flash)
##   CLOSING you're coming at it with a close weapon out (the sword), close and fast
##   SWING   a sword slash or a punch just started within reach of it (a short flash)
##   DASH    you're dashing at it
##   SLAM    you're slamming down and will land on or near it
##   HOOK    it's on the end of your grapple
##   HEAL    you're healing (drinking) within heal_range of it
##   ABOVE   you're over it (within above_range sideways, above_height over its top)
##   LOB     a slow projectile is coming down on it (an arrow, a boomerang: announce())
##   BLAST   an explosion is about to go off on it (announce())
##   BLINK   you just teleported near it (announce())
## You committing to something, whichever way it goes (a short flash, for what waits for its moment):
##   LAND    you just came down from a jump or a fall
##   DASHED  you just dashed, any way
##   HOOKED  your grapple just caught something, anything
## New weapons and abilities don't teach the reader their names: what they do is one of these
## kinds, and one-off ones (a lob, a blast, a blink) announce() themselves where they happen.

const WATCHERS := "threat_watchers"   ## the group of what reads you: join it to be read (Fighter with reflexes, the Consultant)

enum { AIM = 1, WEAK = 2, CHARGE = 4, SHOT = 8, CLOSING = 16, SWING = 32, DASH = 64, SLAM = 128, HOOK = 256,
	HEAL = 512, ABOVE = 1024, LOB = 2048, BLAST = 4096, BLINK = 8192, LAND = 16384, DASHED = 32768, HOOKED = 65536 }
const NAMES := {AIM: "aim", WEAK: "weak", CHARGE: "charge", SHOT: "shot", CLOSING: "closing", SWING: "swing",
	DASH: "dash", SLAM: "slam", HOOK: "hook", HEAL: "heal", ABOVE: "above", LOB: "lob", BLAST: "blast", BLINK: "blink",
	LAND: "land", DASHED: "dashed", HOOKED: "hooked"}
const LAND_FALL := 3.0   ## coming down slower than this (m/s: a step, a curb) isn't a landing

@export var enabled := true   ## enemies can see your attacks coming (off: no enemy reads you, whatever its own switch says)
@export var aim_hold := 0.35   ## seconds your crosshair must stay on an enemy before it counts as aiming at it (quick sweeps across don't count)
@export var aim_margin := 0.4   ## how far outside an enemy's body (metres) your crosshair can be and still count as on it
@export var aim_range := 90.0   ## aiming at enemies further than this many metres doesn't count
@export var near_miss := 1.2   ## a shot passing within this many metres of an enemy counts as shot at it
@export var melee_range := 7.0   ## with the sword out, coming at an enemy from this many metres or closer can count as closing in...
@export var closing_speed := 4.0   ## ...when you move toward it at least this fast (m/s; you run 9.5)
@export var dash_range := 12.0   ## a dash pointed at an enemy within this many metres counts
@export var slam_margin := 1.5   ## a slam counts for enemies within its blast plus this many metres of where you'll land
@export var flash_time := 0.3   ## a shot or a swing stays "seen" this many seconds: enemies slower than that to react miss it
@export var heal_range := 40.0   ## enemies within this many metres see you heal (drinking): the ones that punish heals come for you
@export var above_range := 5.0   ## you count as over an enemy within this many metres of it sideways...
@export var above_height := 2.0   ## ...and at least this many metres higher than the top of its body
@export var show_reads := false   ## a tag over each enemy that reads attacks: what it sees you doing now, and a flash when it reacts

var player: Player

var _mask := {}     ## enemy id -> threat bits this frame
var _dir := {}      ## enemy id -> flat direction the threat travels (from you toward it)
var _aim_t := {}    ## enemy id -> seconds the crosshair has been on it
var _scope_t := {}  ## enemy id -> seconds a scope has been on it
var _weak_t := {}   ## enemy id -> seconds the crosshair has been on its weak spot
var _flash := {}    ## enemy id -> {bit: seconds left} for SHOT / SWING


func _ready() -> void:
	add_to_group("threat_reader")
	player = get_parent() as Player
	process_physics_priority = -10   # read the frame before enemies think on it
	if player.arsenal != null:   # (any weapon: a close one's swing within its reach, a ranged one's shot down your aim)
		player.arsenal.used.connect(_on_used)
	player.did.connect(func(what: StringName) -> void:   # (a punch: the fist's reach)
		if what == &"punched" and player.fist != null:
			_on_strike(player.fist.reach + 1.0)
		elif what == &"hooked":
			announce(HOOKED, player.global_position, heal_range))
	player.landed.connect(func(fall: float) -> void:
		if fall >= LAND_FALL:
			announce(LAND, player.global_position, heal_range))
	player.dashed.connect(func() -> void: announce(DASHED, player.global_position, heal_range))


## The reader in the scene (null if there's no player yet).
static func find(tree: SceneTree) -> ThreatReader:
	return tree.get_first_node_in_group("threat_reader") as ThreatReader


## Threat bits pointing at `enemy` right now (0 when off).
func read(enemy: Node) -> int:
	return int(_mask.get(enemy.get_instance_id(), 0)) if enabled else 0


## The flat direction the threat on `enemy` travels: from you toward it (a dash: your dash's way).
func travel_dir(enemy: Node3D) -> Vector3:
	var d: Variant = _dir.get(enemy.get_instance_id())
	if d != null:
		return d
	return flat(enemy.global_position - player.global_position)


static func names_of(bits: int) -> PackedStringArray:
	var out := PackedStringArray()
	for b: int in NAMES:
		if bits & b:
			out.append(NAMES[b])
	return out


func _physics_process(delta: float) -> void:
	_mask.clear()
	_dir.clear()
	if not enabled or player == null or player.health <= 0.0:
		_aim_t.clear()
		_scope_t.clear()
		_weak_t.clear()
		_flash.clear()
		return
	var cam := player.camera
	var eye := cam.global_position
	var look := -cam.global_basis.z
	var held: WeaponDef = player.arsenal.def() if player.gun != null else null
	var gun_out := held != null and not held.is_melee()   # (a ranged weapon in your hands: they watch your crosshair)
	var sword_out := held != null and held.is_melee()   # (a close one: they watch you closing in)
	var flat_vel := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var hooked: Node3D = player.grapple.hooked_enemy() if player.grapple != null else null
	var healing := player.is_using_item()
	var space := player.get_world_3d().direct_space_state
	var seen := {}
	var reach := maxf(maxf(aim_range, heal_range), maxf(dash_range, melee_range)) + 2.0   # (further: nothing here can count)
	for e: Node in _targets():
		if not (e is Node3D) or not Combat.is_alive(e):
			continue
		var id := e.get_instance_id()
		seen[id] = true
		var bits := 0
		var c := Combat.hit_capsule(e)   # (once per enemy: some bodies work it out each call)
		var dist := Geometry3D.get_closest_point_to_segment(eye, c[0], c[1]).distance_to(eye) - float(c[2])
		if dist > reach and not _flash.has(id):
			_aim_t.erase(id)
			_scope_t.erase(id)
			_weak_t.erase(id)
			continue
		var to := flat((c[0] + c[1]) * 0.5 - player.global_position)
		# Crosshair on it (held), on its weak spot (held), a rail charge at it.
		var on_body := gun_out and _ray_on(eye, look, c[0], c[1], float(c[2]) + aim_margin, e)
		_aim_t[id] = float(_aim_t.get(id, 0.0)) + delta if on_body else 0.0
		if _aim_t[id] >= aim_hold:
			bits |= AIM
		var scoped: bool = on_body and player.scoped()
		_scope_t[id] = float(_scope_t.get(id, 0.0)) + delta if scoped else 0.0
		if on_body and (player.gun.charging or _scope_t[id] >= aim_hold):
			bits |= CHARGE
		var on_weak := false
		if gun_out and e.has_method("get_weak_spot"):
			var w: Array = e.call("get_weak_spot")
			on_weak = not w.is_empty() and _faces(w[0], c, eye) and _ray_on(eye, look, w[0], w[0], float(w[1]) + aim_margin * 0.5, e)
		_weak_t[id] = float(_weak_t.get(id, 0.0)) + delta if on_weak else 0.0
		if _weak_t[id] >= aim_hold:
			bits |= WEAK
		# Closing in with the sword, dashing at it, slamming onto it, hooked.
		if sword_out and dist <= melee_range and look.dot(to) > 0.5 and flat_vel.dot(to) >= closing_speed:
			bits |= CLOSING
		if player.is_dashing() and dist <= dash_range and flat_vel.length() > 0.1 and flat_vel.normalized().dot(to) > 0.8:
			bits |= DASH
			_dir[id] = flat_vel.normalized()
		if player.slam.active() and player.global_position.y > (e as Node3D).global_position.y + 0.5:
			var flat_d := Vector2(e.global_position.x - player.global_position.x, e.global_position.z - player.global_position.z).length()
			if flat_d <= player.slam.slam_radius + slam_margin:
				bits |= SLAM
		if hooked == e:
			bits |= HOOK
		if healing and dist <= heal_range:
			bits |= HEAL
		var top := maxf((c[0] as Vector3).y, (c[1] as Vector3).y) + float(c[2])
		var side := Vector2(player.global_position.x - (e as Node3D).global_position.x, player.global_position.z - (e as Node3D).global_position.z).length()
		if side <= above_range and player.global_position.y >= top + above_height:
			bits |= ABOVE
		# What it would only see (closing in, a dash, a heal): not through a wall.
		var sight_bits := CLOSING | DASH | HEAL
		if bits & sight_bits and Combat.level_between(space, eye, (c[0] + c[1]) * 0.5, e):
			bits &= ~sight_bits
		# Flashes (shots, swings) still running.
		var f: Dictionary = _flash.get(id, {})
		for b: int in f.keys():
			f[b] = float(f[b]) - delta
			if f[b] <= 0.0:
				f.erase(b)
			else:
				bits |= b
		if bits != 0:
			_mask[id] = bits
	for d: Dictionary in [_aim_t, _scope_t, _weak_t, _flash]:
		for id: int in d.keys():
			if not seen.has(id):
				d.erase(id)


## A shot went off: every enemy on or close to its line sees it.
## One of your weapons was used: a close one (a swing, a sword move) reads as a strike within its
## reach; a hitscan gun as a shot down your aim. (Projectiles are read in flight: incoming.)
func _on_used(d: WeaponDef, _action: StringName) -> void:
	if d == null:
		return
	var h := player.handler_of(d)
	if d.is_melee() and h != null and h.reach_of(d) > 0.0:
		_on_strike(h.reach_of(d) + 1.5)
	elif d.delivery() == WeaponAction.Delivery.HITSCAN:   # (its shot's delivery: its file)
		_on_fired()


func _on_fired() -> void:
	var cam := player.camera
	var eye := cam.global_position
	var look := -cam.global_basis.z
	for e: Node in _targets():
		if e is Node3D and Combat.is_alive(e):
			var c := Combat.hit_capsule(e)
			if _ray_on(eye, look, c[0], c[1], float(c[2]) + near_miss, e):
				_add_flash(e, SHOT)


## One of your projectiles at `at` flying `vel` (radius `r`): enemies it would reach in the next
## moment (flash_time, at least 0.4 s) see it coming, like a shot that went off at them.
func incoming(at: Vector3, vel: Vector3, r: float) -> void:
	var ahead := at + vel * maxf(flash_time, 0.4)
	for e: Node in _targets():
		if e is Node3D and Combat.is_alive(e):
			var c := Combat.hit_capsule(e)
			var pts := Geometry3D.get_closest_points_between_segments(at, ahead, c[0], c[1])
			if (pts[0] as Vector3).distance_to(pts[1]) <= r + float(c[2]) + near_miss:
				_add_flash(e, SHOT)


## A slash or punch started: enemies in front of you within `reach` see it.
func _on_strike(reach: float) -> void:
	var cam := player.camera
	var eye := cam.global_position
	var look := -cam.global_basis.z
	for e: Node in _targets():
		if e is Node3D and Combat.is_alive(e) and Combat.surface_distance(e, eye) <= reach:
			if look.dot((Combat.center(e) - eye).normalized()) > 0.2:
				_add_flash(e, SWING)


## Something one-off is happening at `at` (a lob coming down, a blast about to go off, a blink):
## every enemy within `radius` of it sees `kind` for `time` seconds (flash_time if < 0). New
## weapons and abilities call this; the reader never needs to know them.
func announce(kind: int, at: Vector3, radius: float, time := -1.0) -> void:
	for e: Node in _targets():
		if e is Node3D and Combat.is_alive(e) and Combat.surface_distance(e, at) <= radius:
			_add_flash(e, kind, time)


func _add_flash(e: Node, bit: int, time := -1.0) -> void:
	var id := e.get_instance_id()
	var f: Dictionary = _flash.get(id, {})
	f[bit] = time if time >= 0.0 else flash_time
	_flash[id] = f


## Does the ray from `eye` along `look` pass within `r` of the segment a-b, in range and
## with nothing solid in between?
func _ray_on(eye: Vector3, look: Vector3, a: Vector3, b: Vector3, r: float, e: Node) -> bool:
	var pts := Geometry3D.get_closest_points_between_segments(eye, eye + look * aim_range, a, b)
	var on_ray: Vector3 = pts[0]
	if on_ray.distance_to(pts[1]) > r or on_ray.distance_to(eye) < 0.05:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, pts[1])
	q.collision_mask = Layers.SOLID
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit["collider"] == e


## A spot on the body's side away from you (a weak back seen from the front) is hidden by the
## body itself (its own collider doesn't block the line of sight). A spot on its middle (a head on
## top) faces every way.
static func _faces(spot: Vector3, cap: Array, eye: Vector3) -> bool:
	var axis := Geometry3D.get_closest_point_to_segment(spot, cap[0], cap[1])
	var out := spot - axis
	out.y = 0.0
	if out.length() < 0.15:
		return true
	var to_eye := eye - spot
	to_eye.y = 0.0
	return out.dot(to_eye) > 0.0


static func flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length() > 0.001 else Vector3.FORWARD


## What it reads: only what asks (group WATCHERS: a fighter with reflexes, an NPC that flinches).
## Working out every enemy's threats each tick cost ~7 us an enemy, read or not.
func _targets() -> Array[Node]:
	return get_tree().get_nodes_in_group(WATCHERS)


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Reading you"   ## its section in the Lab (F1)
var lab_tab := "Enemies"   ## the Lab tab that section sits in
