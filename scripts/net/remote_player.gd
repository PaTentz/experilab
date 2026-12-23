class_name RemotePlayer
extends Node3D
## A friend's player as you see it online: the hunter, all of him (WholeBody, scenes/player/body/whole_body.tscn), with his
## eyes, his lights and the inside of his coat in this friend's own colour. He moves the way they do: runs any way at their
## speed, crouches, slides, hangs in the air, runs along walls, dashes, looks where they look, holds what they hold as it's
## meant to be held (CarryPose), and plays their shots, cuts, guard and punches when their game says so (Net). Down in a
## fight, "DOWN" floats above, seen through walls. Drawn a little behind real time (Net.smoothing, NetTracks) so a bumpy
## connection still looks smooth.
## A hitbox (layer Layers.FRIEND, group "hittable") lets your weapons land on them when
## friendly fire is on; the hit goes to their game, which takes it like any other.

const HEIGHT := 1.8
const HEAD_BAND := 0.22   ## hits within this many metres above or below the middle of their head are head hits (it follows crouches, slides, leans)
## The friends' colours: each friend a different one, the same on everyone's screen. No red: red is what only a dodge gets you
## out of. (Green, sky, yellow, pink, blue, mint; the last two only when those are all taken: violet, orange.)
const COLOURS: Array[Color] = [Color(0.16, 1.0, 0.30), Color(0.20, 0.72, 1.0), Color(1.0, 0.82, 0.12), Color(1.0, 0.22, 0.80),
	Color(0.22, 0.34, 1.0), Color(0.10, 1.0, 0.82), Color(0.58, 0.26, 1.0), Color(1.0, 0.50, 0.08)]
const FIRST_COLOURS := 6

# What the frame from their game says (NetFrame).
const F_LOW := 1
const F_SLIDE := 2
const F_FLOOR := 4
const F_WALLRUN := 8
const F_DASH := 16
const F_AIM := 32
const F_ROPE := 64
const F_WALL_LEFT := 128
const G_CHARGE := 1
const G_GUARD := 2
const G_SPRINT := 4
const G_MANTLE := 8
const G_DOWN := 16     ## down in a fight together (NetDown): lying there, a friend can bring them back
const G_DEAD := 32     ## dead online in the hub (NetDeath): lying there until they come back; nobody can hit them
## (64 and 128 were "on the boss" and "roped to the boss", for the old bosses: legacy/. Free.)
const G_SAFE := 256    ## just came back (spawn protection): blinking, nobody can hit them
const G_STAGGER := 512 ## staggered (a hook punch): reeling, stars round their head
const G_COND_SHIFT := 10   ## bits 10..15: their conditions (ConditionDef.net_slot 0..5): burning, wet... shown on them

var peer_id := 0
var shown_name := ""
var colour := Color.WHITE
var travelled := 0.0       ## metres it has moved since it appeared (tests)
var health_share := 1.0     ## their health, 0..1 (their updates carry it: a partner's box shows it)
var partner := false       ## in your party: a marker over their head, seen through walls (NetParty)
var weapon := -1           ## the slot in their hands (Weapons.def(weapon) is the weapon)
var flags := 0
var flags2 := 0
var reload_k := -1.0         ## how far through a reload they are, 0..1 (-1: not reloading): their gun shows it
var using_item := &""   ## the item they're using right now (drinking a heal), &"" = none
var drinks_seen := 0       ## (tests) how many times they were seen starting to use one
var moves_seen := 0        ## (tests) swings of a swung weapon played on their model
var thrown: Shot          ## their boomerang in flight here (its copy): their hand shows empty until it's back
var rope_point: Variant = null      ## where their grapple is (Vector3), or null

var body: WholeBody        ## turns with their yaw; what they hold hangs in it

var _vel := Vector3.ZERO
var _crawl_ph := 0.0       # down and crawling: where in the pull they are
var _down := 0.0           # 0 standing .. 1 lying down (G_DOWN, G_DEAD)
var _blink := 0.0          # seconds blinking (G_SAFE)
var _pitch := 0.0
var _low := 0.0            # 0 standing .. 1 crouched (how high their body can be hit)
var _among := 0            # how many were here when they got their colour
var _state := WholeBody.State.new()   # what they do now, as their body is told it

var _weapons: Array[WeaponModel] = []   # by slot (null: no model)
var _rope: MeshInstance3D
var _hook: MeshInstance3D   ## the hook at the rope's end
var _sparks: CPUParticles3D   ## sliding fast: the same sparks yours throw
var _dust: CPUParticles3D     ## a hard landing: the same dust as yours
var _was_floor := true
var _fall_vy := 0.0
var _tag: Label3D
var _stars: DizzyStars     # staggered (G_STAGGER): stars round their head
var _cond_look: ConditionLook   # their conditions (G_COND bits): flames, drips, ice... (docs/conditions.md)
var _mark: MeshInstance3D   ## the partner marker
var _hitbox: StaticBody3D
var _rope_body: FriendRopeBody


func setup(their_name: String, id: int) -> void:
	shown_name = their_name
	peer_id = id
	_among = Net.names.size()
	colour = colour_of(id, Net.names.keys())
	add_to_group("remote_players")


## The colour of player `id` among `everyone` (ids): their favourite one, or the next one free. Everyone's game works out the same.
static func colour_of(id: int, everyone: Array) -> Color:
	var ids := everyone.duplicate()
	if not ids.has(id):
		ids.append(id)
	ids.sort()
	var taken := {}
	for other: int in ids:
		var i := posmod(other, FIRST_COLOURS)
		while taken.has(i) and taken.size() < COLOURS.size():
			i = (i + 1) % COLOURS.size()
		taken[i] = true
		if other == id:
			return COLOURS[i]
	return COLOURS[0]


func _ready() -> void:
	body = BODY.instantiate() as WholeBody
	body.size = (HEIGHT - 0.2) / WholeBody.EYES   # (his eyes where theirs are)
	add_child(body)
	body.paint(colour)
	_build_weapons()
	_build_rope()
	_build_tag()
	_build_hitbox()
	_sparks = (BackgroundReader.here("res://scenes/fx/slide_sparks.tscn") as PackedScene).instantiate()
	_sparks.position.y = 0.05
	add_child(_sparks)
	_dust = (BackgroundReader.here("res://scenes/fx/land_dust.tscn") as PackedScene).instantiate()
	_dust.position.y = 0.05
	add_child(_dust)
	_build_rope_body()
	visible = false   # until the first position arrives


const BODY := preload("res://scenes/player/body/whole_body.tscn")


# ---------------------------------------------------------------- what they hold

## Each weapon in the hand, by slot: the same model you hold (WeaponDef.make_friend_model).
## A gun with no model of its own shows the first gun's.
func _build_weapons() -> void:
	var fallback: PackedScene = null
	for d in Weapons.LIST:
		if fallback == null and d.kind == WeaponDef.Kind.GUN:
			fallback = d.hands_model
	for d in Weapons.LIST:
		var m := d.make_friend_model(fallback)
		if m != null:
			m.visible = false
			body.held.add_child(m)
		_weapons.append(m)


## They fired (a shot event): the gun moves as yours does (the shotgun's pump) and throws its
## casing, as yours does.
func fired() -> void:
	var m := _held()
	if m == null or not is_inside_tree():
		return
	m.fired()
	if m.stats != null and m.stats.bolt_action:   # (the casing flies as their bolt comes back, as yours does)
		get_tree().create_timer(Gun.BOLT_PULL / maxf(m.stats.fire_rate, 0.05)).timeout.connect(func() -> void:
			if is_instance_valid(m) and m.is_inside_tree() and m.is_visible_in_tree():
				Fx.casing(m.global_position + m.global_basis.y * 0.05, m.global_basis.orthonormalized(), _vel))
		return
	Fx.casing(m.global_position + m.global_basis.y * 0.05, m.global_basis.orthonormalized(), _vel)


## The model in their hand right now (null: none).
func _held() -> WeaponModel:
	return _weapons[weapon] if weapon >= 0 and weapon < _weapons.size() else null


## Where their shots come out (the muzzle of what they hold, as drawn).
func muzzle() -> Vector3:
	var m := _held()
	if m != null and is_inside_tree():
		return m.muzzle().global_position
	return global_position + Vector3.UP * 1.4


func _build_rope() -> void:
	_rope = MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.015
	m.bottom_radius = 0.015
	m.height = 1.0
	m.radial_segments = 6
	_rope.mesh = m
	_rope.material_override = HookRope.MATERIAL   # (the same rope and hook as yours)
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.visible = false
	_rope.top_level = true
	add_child(_rope)
	_hook = HookRope.BALL.instantiate() as MeshInstance3D
	_hook.visible = false
	_hook.top_level = true
	add_child(_hook)


func _build_tag() -> void:
	_tag = Label3D.new()
	_tag.text = "DOWN"   # (shown only while they are down: no names over heads)
	_tag.visible = false
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.fixed_size = true
	_tag.pixel_size = 0.0035
	_tag.font_size = 24
	_tag.outline_size = 8
	_tag.modulate = colour.lightened(0.3)
	_tag.outline_modulate = Color(UiStyle.INK, 0.9)
	_tag.no_depth_test = true   # through walls: find each other
	_tag.position.y = 2.25
	add_child(_tag)


## What your weapons hit: a capsule the size of a player. Only guns look on its layer;
## you walk through friends, enemies' shots don't see it.
func _build_hitbox() -> void:
	_hitbox = RemoteHitbox.new()
	_hitbox.friend = self
	_hitbox.collision_layer = Layers.FRIEND
	_hitbox.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = HEIGHT
	shape.shape = cap
	shape.position.y = HEIGHT * 0.5
	_hitbox.add_child(shape)
	add_child(_hitbox)
	set_hittable(true)


## What your grappling hook catches on them (always, friendly fire or not): see FriendRopeBody.
func _build_rope_body() -> void:
	_rope_body = FriendRopeBody.new()
	_rope_body.friend = self
	_rope_body.sync_to_physics = false
	_rope_body.collision_layer = Layers.FRIEND_ROPE
	_rope_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = HEIGHT
	shape.shape = cap
	shape.position.y = HEIGHT * 0.5
	_rope_body.add_child(shape)
	add_child(_rope_body)


## Their speed over the ground (flat), as drawn here.
func ground_velocity() -> Vector3:
	return Vector3(_vel.x, 0.0, _vel.z)


## How fast they're moving over the ground (m/s), as drawn here.
func ground_speed() -> float:
	return Vector2(_vel.x, _vel.z).length()


## On the ground (not in the air, not on a wall), as their last update said.
func on_floor() -> bool:
	return flags & F_FLOOR != 0 and flags & F_WALLRUN == 0


## Sliding, as their last update said.
func sliding() -> bool:
	return flags & F_SLIDE != 0


## Down in a fight together (NetDown), as their last update said.
func is_down() -> bool:
	return flags2 & G_DOWN != 0


## Dead (in the hub, coming back soon) or just back and protected: nobody can hit them.
func out_of_it() -> bool:
	return flags2 & (G_DEAD | G_SAFE) != 0


## In your party or not (Net decides from NetParty): a partner wears a small downward arrow
## over their head in the party colour, seen through walls, so you always know who's with you.
func set_partner(on: bool) -> void:
	partner = on
	if on and _mark == null:
		_mark = MeshInstance3D.new()
		var m := ArrayMesh.new()   # (a flat arrowhead pointing down at them)
		var tri := [PackedVector3Array([Vector3(-0.015, 0.025, 0), Vector3(0.015, 0.025, 0), Vector3(0, 0, 0)])]   # (fixed size: ~14 pixels tall on screen)
		tri.resize(Mesh.ARRAY_MAX)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tri)
		_mark.mesh = m
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = NetParty.MARK_COLOUR
		mat.no_depth_test = true
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.fixed_size = true   # (the same size near and far)
		mat.render_priority = 10
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mark.material_override = mat
		_mark.position.y = 2.35
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mark)
	if _mark != null:
		_mark.visible = on


## Friendly fire on or off for this friend (Net decides from the host's switches).
func set_hittable(on: bool) -> void:
	if on and not is_in_group("hittable"):
		add_to_group("hittable")
	elif not on and is_in_group("hittable"):
		remove_from_group("hittable")
	_hitbox.collision_layer = Layers.FRIEND if on else 0


func hittable() -> bool:
	return is_in_group("hittable")


## A hit here lands on their head (the weapon's head bonus).
func is_head(at: Vector3) -> bool:
	if body == null:
		return false
	var c := body.head_at()
	# (shots land on the hit capsule's skin, 0.4 m out: the height decides, with a little room for a lean)
	return absf(at.y - c.y) <= HEAD_BAND and Vector2(at.x - c.x, at.z - c.z).length() <= 0.6


## Their body for punches, cuts and blasts (Combat): feet to head.
func get_hit_capsule() -> Array:
	var h := lerpf(HEIGHT, 1.1, _low)
	return [global_position + Vector3.UP * 0.4, global_position + Vector3.UP * (h - 0.4), 0.4]


## One of your weapons landed on them: their game takes the hit (Net sends it).
func take_hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if not hittable() or amount <= 0.0:
		return r
	r.crit = Combat.now.head_mult > 1.0 and is_head(at)   # (the weapon's head bonus: WeaponStats.head_mult)
	r.damage = amount * Combat.your_health_per_damage * (Combat.now.head_mult if r.crit else 1.0)   # (your numbers are counted for enemies: on a friend they're health, as before)
	var from := at - (Players.local().global_position if Players.local() != null else at)
	Net.hit_friend(peer_id, r.damage, from, NetScore.weapon_name(), r.crit)
	return r


# ---------------------------------------------------------------- moving

## Where their eyes are and which way they look (the enemies' spawner keeps out of their sight).
func eye() -> Vector3:
	return global_position + Vector3.UP * (HEIGHT - 0.2)


func look() -> Vector3:
	return Basis.from_euler(Vector3(_pitch, body.rotation.y, 0.0)) * Vector3.FORWARD


## Where Net draws them now (already smoothed from their game's frames):
## [time, pos, yaw, pitch, mode, flags, flags2, weapon, rope point or null, item, health 0..1].
func place(f: Array) -> void:
	var pos: Vector3 = f[1]
	if visible and is_inside_tree():
		var step := pos - global_position
		travelled += step.length()
		var dt := maxf(get_process_delta_time(), 0.001)
		if step.length() < 6.0:
			_vel = _vel.lerp(step / dt, 0.25)
	global_position = pos
	body.rotation.y = float(f[2])
	_pitch = float(f[3])
	flags = int(f[5])
	flags2 = int(f[6])
	rope_point = f[8]
	var was_using := using_item
	using_item = Items.id_of_number(int(f[9])) if f.size() >= 10 else &""
	health_share = clampf(float(f[10]), 0.0, 1.0) if f.size() >= 11 else 1.0
	reload_k = float(f[11]) if f.size() >= 12 else -1.0
	if using_item != &"" and was_using == &"":
		drinks_seen += 1
	var w := -1 if int(f[7]) == NetFrame.NO_WEAPON else int(f[7])   # (their hands empty: nothing shows)
	if w != weapon:
		weapon = w
		for i in _weapons.size():
			if _weapons[i] != null:
				_weapons[i].visible = i == weapon
		body.hold(Weapons.def(weapon), _held())
	if _among != Net.names.size():   # somebody came or left: everyone's game works the colours out again
		_among = Net.names.size()
		var now := colour_of(peer_id, Net.names.keys())
		if now != colour:
			colour = now
			body.paint(colour)
	if not visible:   # (hidden until the first one, so they never show at the origin; from the first frame they stand and hold their weapon)
		visible = true
		_process(0.016)


## A swing of a swung weapon (the hammer, the whip, the chainsaw), id = its SwingDef's ("charge": a
## wind-up; &"": back to rest): the model in their hand
## plays the same animation (only the look: their game deals the hits), their arm swings, and their
## stand-in shows a swing to bosses. Only for the weapon in their hand.
func play_move(slot: int, id: StringName) -> void:
	if slot != weapon:
		return
	var m := _held() as SwungModel
	if m != null and m.play_look(id):
		moves_seen += 1
	if id == &"" or id == &"charge":   # (back to rest, a wind-up: no swing of the arm, no whoosh)
		return
	act("swing")
	Sfx.play("swing", global_position + Vector3.UP)


## A move their game made (Net passes on the event).
## `move`, `steer`: (the sword's swing) a cut of the combo steered by a flick, or a move's: SwordSwing's words for it.
func act(kind: String, power := 1.0, step := 0, move := "", steer := Vector3.ZERO) -> void:
	_state.act = kind
	_state.act_t = 0.0
	_state.act_length = {"swing": 0.26, "punch": 0.24, "kick": 0.14}.get(kind, 0.25)
	_state.swing = body.slash(step, move, steer) if kind == "swing" else null
	if _state.swing != null:   # (as long as theirs, and the way back to rest)
		_state.act_length = _state.swing.length + 0.16
	for c: Node in get_children():   # their stand-in (where your game runs the place): bosses see the move
		if c.has_method("act"):
			c.call("act", kind, power, step)


func _process(delta: float) -> void:
	if not visible:
		return
	delta = minf(delta / maxf(Engine.time_scale, 0.01), 0.1)   # (real time: a hit freeze on your screen doesn't freeze them)
	_state.act_t += delta
	_what_they_do(delta)
	_down = lerpf(_down, 1.0 if _state.lying else 0.0, 1.0 - exp(-8.0 * delta))   # face down, his middle where they are
	_blink = _blink + delta if flags2 & G_SAFE else 0.0
	body.visible = fmod(_blink, 0.24) < 0.16   # protected: blinking
	body.rotation.x = -_down * 1.45
	body.position = Basis(Vector3.UP, body.rotation.y) * Vector3(0.0, 0.0, 0.95) * _down
	_tag.visible = flags2 & G_DOWN != 0 and not Net.fights.watched_place()   # (no names over heads; only a friend who is down says so, to be found and revived)
	_show_stagger(delta)
	body.stand(_state, delta)
	var held := _held()
	if held != null:   # the rail's coils burn while they charge, the sword's edge flares in a cut; their reload shows
		held.show_reload(reload_k >= 0.0, reload_k, delta)
		held.show_state(delta, 0.0, flags2 & G_CHARGE != 0 or _cutting())
		held.show_thrown(thrown != null and is_instance_valid(thrown) and not thrown.is_queued_for_deletion())
	body.reach(delta)
	_show_conditions()
	_draw_rope()
	_feet_fx()


## What they do now, from their last update, for their body.
func _what_they_do(delta: float) -> void:
	var s := _state
	s.velocity = _vel
	s.pitch = _pitch
	s.on_floor = flags & F_FLOOR != 0
	s.low = flags & F_LOW != 0
	_low = lerpf(_low, 1.0 if s.low else 0.0, 1.0 - exp(-14.0 * delta))
	s.sliding = flags & F_SLIDE != 0
	s.dash = lerpf(s.dash, 1.0 if flags & F_DASH else 0.0, 1.0 - exp(-20.0 * delta))
	s.wall = 0.0 if flags & F_WALLRUN == 0 else (-1.0 if flags & F_WALL_LEFT else 1.0)
	s.lying = flags2 & (G_DOWN | G_DEAD) != 0
	s.mantle = flags2 & G_MANTLE != 0
	s.aim = 1.0 if flags & F_AIM else 0.0
	s.guard = flags2 & G_GUARD != 0
	s.drinking = using_item != &""
	s.rope = rope_point if flags & F_ROPE else null
	var pulls := clampf(ground_speed(), 0.0, 1.0) if flags2 & G_DOWN else 0.0   # (down, they crawl: Player.crawling, a pull a little under every second)
	s.crawls = pulls > 0.1
	_crawl_ph = fmod(_crawl_ph + delta * TAU * 0.9 * pulls, TAU)
	s.crawl = _crawl_ph


## In the middle of a cut: the blade flares and leaves its arc.
func _cutting() -> bool:
	if _state.act != "swing" or _state.act_t >= _state.act_length:
		return false
	return _state.swing == null or _state.act_t <= _state.swing.cuts_till() + 0.04


## Sliding fast throws sparks; a hard landing kicks up dust (as Player does it for you).
func _feet_fx() -> void:
	var on_ground := flags & F_FLOOR != 0
	_sparks.emitting = flags & F_SLIDE != 0 and on_ground and ground_speed() > 5.0
	if not on_ground:
		_fall_vy = minf(_vel.y, 0.0) if _was_floor else minf(_fall_vy, _vel.y)
	elif not _was_floor and -_fall_vy > 9.0:
		_dust.restart()
		_dust.emitting = true
	_was_floor = on_ground


func _draw_rope() -> void:
	var on := flags & F_ROPE and rope_point is Vector3
	_rope.visible = on
	_hook.visible = on
	if on:
		_hook.global_position = rope_point
	if not on:
		return
	var a := body.rope_from()
	var b: Vector3 = rope_point
	var d := a.distance_to(b)
	if d < 0.05:
		_rope.visible = false
		return
	_rope.global_position = (a + b) * 0.5
	var y := (b - a) / d
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	_rope.global_basis = Basis(x, y * d, x.cross(y).normalized())


## Staggered (a hook punch, G_STAGGER): stars circle their head and they reel.
func _show_stagger(delta: float) -> void:
	var on := flags2 & G_STAGGER != 0
	if on and _stars == null:
		_stars = DizzyStars.make(0.45, 0.11)
		_stars.position = Vector3.UP * (HEIGHT + 0.3)
		add_child(_stars)
	if _stars != null:
		_stars.visible = on
		if on:
			_stars.spin(delta)
	body.rotation.z = sin(Time.get_ticks_msec() * 0.018) * 0.12 if on else lerpf(body.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))


## Their conditions (bits 10..15 of flags2): the same look a kit enemy has, from the files.
func _show_conditions() -> void:
	var bits := (flags2 >> G_COND_SHIFT) & 63
	if bits == 0 and _cond_look == null:
		return
	if _cond_look == null:
		_cond_look = ConditionLook.new()
		_cond_look.height = HEIGHT
		_cond_look.radius = 0.4
		add_child(_cond_look)
	_cond_look.show_bits(bits)
