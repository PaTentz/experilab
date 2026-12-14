class_name NetDeath
extends Node
## Dying online outside a fight (in the hub, where PvP is on). Offline, or in a fight together
## (NetDown: down, a friend can bring you back), nothing here happens.
## You drop: the view sinks to the floor and tips over, the screen goes dark red, and for
## Net.respawn_delay_here() seconds you can't move or shoot. The host names who took you out (NetScore):
## "Pal took you out" and the weapon, and your view turns to look at them. Then you're back, full
## health, at a random safe spot (one of the level's respawn_spots, away from the player who took
## you out, other players and enemies), and nothing can hurt you for Net.spawn_protection_here() seconds
## (shooting, swinging or punching ends that early). The others see you lying there (G_DEAD: they
## can't hit you) and blinking while you're protected (G_SAFE).
## The one who took you out gets the kill marker and sound, like an enemy kill, and "You took out
## NAME" under the crosshair.

const FALL_TIME := 0.7      ## seconds the view takes to drop to the floor
const POP_TIME := 2.2       ## seconds "You took out NAME" stays
const AWAY_FROM := 30.0     ## metres a respawn tries to keep from the one who took you out

var dead := false           ## you're down and waiting to come back
var killer := -1            ## who took you out (-1: nobody, or not known yet)
var safe_left := 0.0        ## seconds of spawn protection left
var deaths := 0             ## (tests) times you died here
var respawns := 0           ## (tests) times you came back
var last_spot := Vector3.INF   ## (tests) where you came back last
var took_out := 0           ## (tests) "You took out NAME" shown here
var looked := 0             ## (tests) deaths where the view turned to the one who took you out
var spot_gap := -1.0        ## (tests) metres from the one who took you out to where you came back (-1: unknown)
var _looked_now := false

var _left := 0.0
var _player: WeakRef
var _cam_rest: Transform3D
var _was_invulnerable := false
var _safe_links: Array = []   ## [signal, callable]: what ends spawn protection early
var _protecting := false     ## spawn protection is on (we set invulnerable: we give it back)

var _ui: CanvasLayer
var _shade: ColorRect
var _title: Label
var _sub: Label
var _count: Label
var _pop: Label
var _pop_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


# ---------------------------------------------------------------- dying

## Your player just died online (Player.take_hit, outside a fight).
func die(p: Player, cause: String) -> void:
	if dead:
		return
	dead = true
	deaths += 1
	killer = -1
	_looked_now = false
	_left = Net.respawn_delay_here()
	_player = weakref(p)
	_end_safe()
	if p.grapple != null:   # (your hook lets go: no hanging on, no pulling anyone in while you're down)
		p.grapple.release()
	Net.rope.cut()   # (and someone else's rope on you lets go: nobody drags you around while you're down)
	p.process_mode = Node.PROCESS_MODE_DISABLED   # lying where you fell: no moving, no shooting
	p.velocity = Vector3.ZERO
	_cam_rest = p.camera.transform
	_title.text = "You died"
	_sub.text = "" if cause == "" or cause == "unknown" else cause
	_shade.visible = true
	_title.visible = true
	_sub.visible = true
	_count.visible = true


## The host's verdict (NetScore): this player took you out, with this.
func killed_by(peer: int, weapon: String) -> void:
	if not dead or peer < 0:
		return
	killer = peer
	_title.text = "%s took you out" % String(Net.names.get(peer, "Someone"))
	_sub.text = weapon


## The host's verdict (NetScore): you took this player out.
func you_took_out(victim: int) -> void:
	took_out += 1
	_pop.text = "You took out %s" % String(Net.names.get(victim, "someone"))
	_pop.visible = true
	_pop_left = POP_TIME
	var p := Players.local()
	if p != null:
		var r := HitResult.new()   # (the same kill marker and sound as an enemy kill)
		r.killed = true
		r.player = true
		p.hit_confirmed.emit(r)


# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	if _pop_left > 0.0:
		_pop_left -= delta
		_pop.modulate.a = clampf(_pop_left / 0.5, 0.0, 1.0)
		_pop.visible = _pop_left > 0.0
	if safe_left > 0.0:
		safe_left -= delta
		if safe_left <= 0.0:
			_end_safe()
	if not dead:
		return
	var p: Player = _player.get_ref() if _player != null else null
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():   # (the scene changed under us)
		_clear()
		return
	_left -= delta
	var t := clampf((Net.respawn_delay_here() - _left) / FALL_TIME, 0.0, 1.0)
	var fall := 1.0 - (1.0 - t) * (1.0 - t)
	var fallen := _cam_rest
	fallen.origin = _cam_rest.origin + Vector3(0.0, -1.15, 0.0) * fall   # eyes near the floor
	fallen.basis = _cam_rest.basis * Basis(Vector3.FORWARD, 0.45 * fall)   # tipped over
	p.camera.transform = fallen
	var r: Variant = Net.remotes.get(killer)
	if r != null and is_instance_valid(r) and (r as Node3D).visible:   # look at who did it
		var to: Vector3 = (r as Node3D).global_position + Vector3.UP * 1.2 - p.head.global_position
		var k := 1.0 - exp(-5.0 * delta)
		p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z), k)
		p.head.rotation.x = lerpf(p.head.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), k)
		if not _looked_now:
			_looked_now = true
			looked += 1
	_count.text = "back in %d" % ceili(maxf(_left, 0.0))
	if _left <= 0.0:
		_come_back(p)


func _come_back(p: Player) -> void:
	dead = false
	respawns += 1
	p.camera.transform = _cam_rest
	p.process_mode = Node.PROCESS_MODE_INHERIT
	var spot := pick_spot(p)
	last_spot = spot.origin
	p.respawn(spot)
	_hide_screen()
	if Net.spawn_protection_here() > 0.0:
		_was_invulnerable = p.invulnerable
		p.invulnerable = true
		_protecting = true
		safe_left = Net.spawn_protection_here()
		for link: Array in _attack_signals(p):
			var cb: Callable = _end_safe if int(link[1]) == 0 else _end_safe.unbind(int(link[1]))
			if link.size() > 2:   # (one named moment only)
				var only: StringName = link[2]
				cb = func(what: StringName) -> void:
					if what == only:
						_end_safe()
			var s: Signal = link[0]
			s.connect(cb)
			_safe_links.append([link[0], cb])


## Any weapon's action (a shot, a swing, a throw: the holder's `used`) or a punch ends spawn
## protection: [signal, how many arguments it sends, (a named moment: only that one)].
func _attack_signals(p: Player) -> Array:
	var out: Array = []
	if p.arsenal != null:
		out.append([p.arsenal.used, 2])
	out.append([p.did, 1, &"punched"])
	return out


func _end_safe() -> void:
	var had := _protecting
	_protecting = false
	safe_left = 0.0
	for link: Array in _safe_links:
		var s: Signal = link[0]
		if s.is_connected(link[1]):
			s.disconnect(link[1])
	_safe_links.clear()
	var p: Player = _player.get_ref() if _player != null else null
	if had and p != null and is_instance_valid(p):
		p.invulnerable = _was_invulnerable


## Is your player protected right now (just back)?
func protected() -> bool:
	return safe_left > 0.0


# ---------------------------------------------------------------- where you come back

## A random safe place to come back: one of the level's respawn spots, as far as it can be from
## the one who took you out (AWAY_FROM metres or more), the other players outside your party and
## the enemies; picked at random among the safest few. No spots here: the start.
func pick_spot(p: Player) -> Transform3D:
	var spots: Array[Vector3] = []
	for level: Node in get_tree().get_nodes_in_group("respawn_spots"):
		spots.append_array(level.call("respawn_spots"))
	if spots.is_empty():
		return p._spawn
	var threats: Array[Vector3] = []
	var killer_at := Vector3.INF
	for id: int in Net.remotes:
		var r: Node3D = Net.remotes[id]
		if is_instance_valid(r) and r.visible and not Net.party.partner(id):
			threats.append(r.global_position)
			if id == killer:
				killer_at = r.global_position
	for e: Node in Combat.enemies(get_tree()):
		if e is Node3D and Combat.is_alive(e):
			threats.append((e as Node3D).global_position)
	var at := choose(spots, threats, killer_at)
	spot_gap = at.distance_to(killer_at) if killer_at.is_finite() else -1.0
	var face := Vector3(-at.x, 0.0, -at.z)   # (facing the middle of the map)
	var yaw := atan2(-face.x, -face.z) if face.length() > 1.0 else p._spawn.basis.get_euler().y
	return Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.1)


## The choice itself: spots far enough from the killer first; among them the ones farthest from
## any threat; one of the best quarter at random.
static func choose(spots: Array[Vector3], threats: Array[Vector3], killer_at: Vector3) -> Vector3:
	var pool: Array[Vector3] = spots.duplicate()
	if killer_at.is_finite():
		var far := spots.filter(func(s: Vector3) -> bool: return s.distance_to(killer_at) >= AWAY_FROM)
		if not far.is_empty():
			pool.assign(far)
	var scored: Array = []
	for s: Vector3 in pool:
		var near := INF
		for t: Vector3 in threats:
			near = minf(near, s.distance_to(t))
		scored.append([near, s])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var best := maxi(1, scored.size() / 4)
	return scored[randi() % best][1]


# ---------------------------------------------------------------- the screen

func _hide_screen() -> void:
	_shade.visible = false
	_title.visible = false
	_sub.visible = false
	_count.visible = false


func _clear() -> void:
	dead = false
	killer = -1
	_hide_screen()


## Leaving the session: everything back as it was (a player still down gets up where they are).
func reset() -> void:
	var p: Player = _player.get_ref() if _player != null else null
	if dead and p != null and is_instance_valid(p):
		p.camera.transform = _cam_rest
		p.process_mode = Node.PROCESS_MODE_INHERIT
		p.respawn()
	_end_safe()
	_clear()
	_pop_left = 0.0
	_pop.visible = false


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.35, 0.0, 0.04, 0.35)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_shade)
	_title = _label(40, Color(1.0, 0.82, 0.8), -60)
	_sub = _label(20, Color(1, 1, 1, 0.8), -8)
	_count = _label(16, Color(1, 1, 1, 0.6), 26)
	_pop = _label(20, UiStyle.GOLD, 70)   # (under the crosshair, under the aimed-at name)
	_hide_screen()
	_pop.visible = false


func _label(size: int, colour: Color, y: float) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.size = Vector2(900, size + 14)
	l.position = Vector2(-450, y)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_outline_color", Color(UiStyle.INK, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(l)
	return l
