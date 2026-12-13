class_name RemotePlayer
extends Node3D
## A friend's player as you see it online. A suited figure in their own colour: helmet with
## a glowing visor (where they look), jointed arms and legs, a pack on the back, the grapple
## launcher on the left wrist, and in the right hand the weapon they're holding (rifle,
## shotgun, rail or sword, each in its own colours). Their name floats above, seen through
## walls so you can find each other.
## It moves the way they do: walks and runs with their speed, crouches, slides, hangs in the
## air, leans into wallruns and dashes, aims where they look, and plays their shots, cuts,
## punches and throws when their game says so (Net). Drawn a little behind real time
## (Net.smoothing, NetTracks) so a bumpy connection still looks smooth.
## A hitbox (layer FRIEND_LAYER, group "hittable") lets your weapons land on them when
## friendly fire is on; the hit goes to their game, which takes it like any other.

const HEIGHT := 1.8
const HEAD_BAND := 0.22   ## hits within this many metres above or below the middle of their helmet are head hits (it follows crouches, slides, leans)
const FRIEND_LAYER := 16   ## physics layer value of friends' hitboxes: guns look for it, nothing walks into it
const HOOK_LAYER := 32     ## physics layer value of friends' rope bodies: only the grappling hook looks for it

# What the frame from their game says (Net.pack_state's flags).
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
const G_ON_BOSS := 64  ## standing on the boss (ARGOSY's deck)
const G_ROPE_BOSS := 128   ## their grapple is hooked into the boss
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
var thrown: KitShot          ## their boomerang in flight here (its copy): their hand shows empty until it's back
var rope_point = null      ## where their grapple is (Vector3), or null

var _speed := 0.0          # smoothed ground speed (m/s), for the walk
var _vel := Vector3.ZERO
var _phase := 0.0
var _crawl_ph := 0.0       # down and crawling: where in the pull they are
var _low := 0.0            # 0 standing .. 1 crouched
var _slide := 0.0
var _air := 0.0
var _lean_side := 0.0      # wallrun roll
var _dash := 0.0
var _aim := 0.0
var _down := 0.0           # 0 standing .. 1 lying down (G_DOWN)
var _blink := 0.0          # seconds blinking (G_SAFE)
var _pitch := 0.0
var _act := ""             # the move playing: "swing", "punch", "throw", "kick"
var _act_t := 1.0
var _act_len := 0.25
var _swing_step := 0

var _root: Node3D          # turns with their yaw; the rest hangs off it
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_r: Array          # [shoulder, elbow, hand]
var _arm_l: Array
var _leg_r: Array          # [hip, knee]
var _leg_l: Array
var _grip: Node3D          # in the right hand: the weapons hang here
var _weapons: Array[WeaponModel] = []   # by slot (null: no model)
var _wrist: Node3D         # the grapple launcher (the rope starts here)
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
var _suit: StandardMaterial3D
var _dark: StandardMaterial3D
var _glow: StandardMaterial3D


func setup(their_name: String, id: int) -> void:
	shown_name = their_name
	peer_id = id
	colour = Color.from_hsv(fmod(float(id) * 0.618034 + 0.08, 1.0), 0.62, 0.92)
	add_to_group("remote_players")


func _ready() -> void:
	_suit = _mat(colour, 0.55)
	_dark = _mat(Color(0.13, 0.14, 0.18), 0.7)
	_glow = _mat(colour.lightened(0.55), 0.3)
	_glow.emission_enabled = true
	_glow.emission = colour.lightened(0.4)
	_glow.emission_energy_multiplier = 2.2
	_root = Node3D.new()
	add_child(_root)
	_build_body()
	_build_weapons()
	_build_rope()
	_build_tag()
	_build_hitbox()
	_sparks = (load("res://scenes/fx/slide_sparks.tscn") as PackedScene).instantiate()
	_sparks.position.y = 0.05
	add_child(_sparks)
	_dust = (load("res://scenes/fx/land_dust.tscn") as PackedScene).instantiate()
	_dust.position.y = 0.05
	add_child(_dust)
	_build_rope_body()
	visible = false   # until the first position arrives


# ---------------------------------------------------------------- the body

func _build_body() -> void:
	_hips = _joint(_root, Vector3(0, 0.92, 0))
	_part(_hips, _cyl(0.17, 0.15, 0.16), _dark, Vector3(0, 0.02, 0), Vector3(1.15, 1, 0.85))   # belt
	_leg_r = _leg(Vector3(0.11, -0.04, 0))
	_leg_l = _leg(Vector3(-0.11, -0.04, 0))
	_torso = _joint(_hips, Vector3(0, 0.08, 0))
	_part(_torso, _capsule(0.19, 0.6), _suit, Vector3(0, 0.3, 0), Vector3(1.3, 1, 0.82))   # chest
	_part(_torso, _box(Vector3(0.3, 0.16, 0.03)), _dark, Vector3(0, 0.42, -0.155))   # chest plate
	_part(_torso, _box(Vector3(0.12, 0.03, 0.01)), _glow, Vector3(0, 0.45, -0.172))   # its light
	_part(_torso, _box(Vector3(0.3, 0.36, 0.14)), _dark, Vector3(0, 0.36, 0.2))       # pack
	_part(_torso, _box(Vector3(0.2, 0.03, 0.01)), _glow, Vector3(0, 0.44, 0.272))     # pack light
	_part(_torso, _cyl(0.06, 0.06, 0.08), _dark, Vector3(0, 0.62, 0))                # neck
	_head = _joint(_torso, Vector3(0, 0.66, 0))
	_part(_head, _sphere(0.165), _suit, Vector3(0, 0.12, 0), Vector3(1, 1.08, 1.06))    # helmet
	_part(_head, _box(Vector3(0.27, 0.085, 0.1)), _glow, Vector3(0, 0.13, -0.13))      # visor
	_part(_head, _box(Vector3(0.05, 0.12, 0.06)), _dark, Vector3(0.16, 0.11, 0))       # ear pieces
	_part(_head, _box(Vector3(0.05, 0.12, 0.06)), _dark, Vector3(-0.16, 0.11, 0))
	_arm_r = _arm(Vector3(0.29, 0.52, 0))
	_arm_l = _arm(Vector3(-0.29, 0.52, 0))
	_grip = _joint(_arm_r[2], Vector3(0, -0.02, 0))
	_wrist = _joint(_arm_l[1], Vector3(-0.045, -0.2, 0))
	_part(_wrist, _box(Vector3(0.07, 0.1, 0.12)), _dark, Vector3.ZERO)
	_part(_wrist, _box(Vector3(0.02, 0.03, 0.05)), _glow, Vector3(-0.04, 0, -0.03))


func _leg(at: Vector3) -> Array:
	var hip := _joint(_hips, at)
	_part(hip, _capsule(0.085, 0.48), _suit, Vector3(0, -0.22, 0))
	var knee := _joint(hip, Vector3(0, -0.44, 0))
	_part(knee, _sphere(0.075), _dark, Vector3.ZERO)
	_part(knee, _capsule(0.075, 0.44), _suit, Vector3(0, -0.2, 0))
	_part(knee, _box(Vector3(0.14, 0.1, 0.26)), _dark, Vector3(0, -0.42, -0.04))   # boot
	return [hip, knee]


func _arm(at: Vector3) -> Array:
	var shoulder := _joint(_torso, at)
	_part(shoulder, _sphere(0.095), _dark, Vector3.ZERO)
	_part(shoulder, _capsule(0.068, 0.32), _suit, Vector3(0, -0.15, 0))
	var elbow := _joint(shoulder, Vector3(0, -0.29, 0))
	_part(elbow, _capsule(0.062, 0.3), _suit, Vector3(0, -0.13, 0))
	var hand := _joint(elbow, Vector3(0, -0.29, 0))
	_part(hand, _sphere(0.062), _dark, Vector3.ZERO)
	return [shoulder, elbow, hand]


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
			_grip.add_child(m)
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
	var mat := StandardMaterial3D.new()   # (the same rope and hook as yours: Grapple's look)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Grapple.ROPE_COLOR
	_rope.material_override = mat
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.visible = false
	_rope.top_level = true
	add_child(_rope)
	var hm := SphereMesh.new()
	hm.radius = Grapple.HOOK_RADIUS
	hm.height = Grapple.HOOK_RADIUS * 2.0
	_hook = MeshInstance3D.new()
	_hook.mesh = hm
	var hmat := mat.duplicate() as StandardMaterial3D
	hmat.albedo_color = Grapple.HOOK_COLOR
	_hook.material_override = hmat
	_hook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	_hitbox.collision_layer = FRIEND_LAYER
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
	_rope_body.collision_layer = HOOK_LAYER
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


## Friendly fire on or off for this friend (Net decides from the host's switches).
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


func set_hittable(on: bool) -> void:
	if on and not is_in_group("hittable"):
		add_to_group("hittable")
	elif not on and is_in_group("hittable"):
		remove_from_group("hittable")
	_hitbox.collision_layer = FRIEND_LAYER if on else 0


func hittable() -> bool:
	return is_in_group("hittable")


## A hit here lands on their helmet (a head hit: the weapon's head bonus).
func is_head(at: Vector3) -> bool:
	if _head == null:
		return false
	var c := _head.global_transform * Vector3(0, 0.12, 0)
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
	r.crit = Combat.head_mult > 1.0 and is_head(at)   # (the weapon's head bonus: WeaponStats.head_mult)
	r.damage = amount * (Combat.head_mult if r.crit else 1.0)
	var from := at - (Players.local().global_position if Players.local() != null else at)
	Net.hit_friend(peer_id, r.damage, from, NetScore.weapon_name(), r.crit)
	return r


# ---------------------------------------------------------------- moving

## Where their eyes are and which way they look (the enemies' spawner keeps out of their sight).
func eye() -> Vector3:
	return global_position + Vector3.UP * (HEIGHT - 0.2)


func look() -> Vector3:
	return Basis.from_euler(Vector3(_pitch, _root.rotation.y, 0.0)) * Vector3.FORWARD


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
	_root.rotation.y = float(f[2])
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
	var w := -1 if int(f[7]) == Net.NO_WEAPON else int(f[7])   # (their hands empty: nothing shows)
	if w != weapon:
		weapon = w
		for i in _weapons.size():
			if _weapons[i] != null:
				_weapons[i].visible = i == weapon
	visible = true   # (hidden until the first one, so they never show at the origin)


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
func act(kind: String, power := 1.0, step := 0) -> void:
	_act = kind
	_act_t = 0.0
	_swing_step = step
	_act_len = {"swing": 0.26, "punch": 0.2, "throw": 0.32, "kick": 0.12}.get(kind, 0.25) * (1.25 if power > 1.5 else 1.0)
	for c: Node in get_children():   # their stand-in (where your game runs the place): bosses see the move
		if c.has_method("act"):
			c.call("act", kind, power, step)


func _process(delta: float) -> void:
	if not visible:
		return
	delta = minf(delta / maxf(Engine.time_scale, 0.01), 0.1)   # (real time: a hit freeze on your screen doesn't freeze them)
	var flat := Vector2(_vel.x, _vel.z).length()
	_speed = lerpf(_speed, flat, 1.0 - exp(-10.0 * delta))
	var k := 1.0 - exp(-14.0 * delta)
	_low = lerpf(_low, 1.0 if flags & F_LOW else 0.0, k)
	_slide = lerpf(_slide, 1.0 if flags & F_SLIDE else 0.0, k)
	_air = lerpf(_air, 0.0 if (flags & F_FLOOR or flags & F_WALLRUN) else 1.0, k)
	var side := (1.0 if flags & F_WALL_LEFT else -1.0) if flags & F_WALLRUN else 0.0
	_lean_side = lerpf(_lean_side, side, k)
	_dash = lerpf(_dash, 1.0 if flags & F_DASH else 0.0, 1.0 - exp(-20.0 * delta))
	_aim = lerpf(_aim, 1.0 if flags & F_AIM else 0.0, k)
	_act_t += delta
	_animate(delta)
	_down = lerpf(_down, 1.0 if flags2 & (G_DOWN | G_DEAD) else 0.0, 1.0 - exp(-8.0 * delta))   # down or dead: lying on their back
	_blink = _blink + delta if flags2 & G_SAFE else 0.0
	_root.visible = fmod(_blink, 0.24) < 0.16   # protected: blinking
	_root.rotation.x = -_down * 1.45   # (face down, head the way they face)
	_root.position.y = _down * 0.3
	_crawl_pose(delta)
	_tag.visible = flags2 & G_DOWN != 0   # (no names over heads; only a friend who is down says so, to be found and revived)
	_show_stagger(delta)
	_show_conditions()
	_draw_rope()
	_feet_fx()
	var held := _held()
	if held != null:   # the rail's coils burn while they charge, the sword's edge flares in a swing; their reload shows
		held.show_reload(reload_k >= 0.0, reload_k, delta)
		held.show_state(delta, 0.0, flags2 & G_CHARGE != 0 or (_act == "swing" and _act_t < _act_len))
		held.show_thrown(thrown != null and is_instance_valid(thrown) and not thrown.is_queued_for_deletion())


## Down in a fight (NetDown), they crawl (Player.crawling): no weapon in hand, arms reaching
## ahead one after the other and legs pushing while they move, still when they stop.
func _crawl_pose(delta: float) -> void:
	var down := flags2 & G_DOWN != 0
	_grip.visible = not down
	if not down or _down < 0.5:
		return
	var moving := clampf(_speed / 1.0, 0.0, 1.0)
	_crawl_ph += delta * TAU * 0.9 * moving   # (a pull a little under every second, as on their screen)
	var s := sin(_crawl_ph) * moving
	(_arm_r[0] as Node3D).rotation = Vector3(2.5 + s * 0.45, 0.0, 0.15)
	(_arm_l[0] as Node3D).rotation = Vector3(2.5 - s * 0.45, 0.0, -0.15)
	(_arm_r[1] as Node3D).rotation = Vector3(0.3 + maxf(0.0, -s) * 0.6, 0.0, 0.0)
	(_arm_l[1] as Node3D).rotation = Vector3(0.3 + maxf(0.0, s) * 0.6, 0.0, 0.0)
	(_leg_r[0] as Node3D).rotation.x = -s * 0.25
	(_leg_l[0] as Node3D).rotation.x = s * 0.25
	(_leg_r[1] as Node3D).rotation.x = -maxf(0.0, s) * 0.5
	(_leg_l[1] as Node3D).rotation.x = -maxf(0.0, -s) * 0.5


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


## Joint angles. Limbs hang down, so a positive turn about X swings them forward; the torso
## and head point up, so a positive turn leans them back (and the head looks up).
func _animate(delta: float) -> void:
	var run := clampf(_speed / 8.0, 0.0, 1.0) * (1.0 - _air) * (1.0 - _slide)
	if run > 0.05:
		_phase = fmod(_phase + delta * lerpf(5.0, 11.0, run), TAU)
	var s := sin(_phase)
	var crouch := _low * (1.0 - _slide)
	# Hips: lower when crouched or sliding; bob with the stride.
	_hips.position.y = 0.92 - 0.3 * maxf(_low, _slide) + absf(s) * 0.04 * run
	_root.rotation.z = lerpf(_root.rotation.z, _lean_side * 0.35, 1.0 - exp(-12.0 * delta))
	# Torso: lean into speed and dashes, back in a slide, a little with the look.
	_torso.rotation.x = -0.18 * run - 0.45 * _dash + 0.5 * _slide - 0.25 * crouch + _pitch * 0.2
	_head.rotation.x = _pitch - _torso.rotation.x   # the visor looks where they look
	var up := _pitch - _torso.rotation.x            # the look, seen from the shoulders
	# Legs: swing with the stride; tuck in the air; one forward in a slide; bent when crouched.
	var swing := s * 0.75 * run
	(_leg_r[0] as Node3D).rotation.x = swing + 0.55 * _air + 0.9 * crouch + 1.2 * _slide
	(_leg_l[0] as Node3D).rotation.x = -swing + 0.35 * _air + 0.9 * crouch + 0.3 * _slide
	(_leg_r[1] as Node3D).rotation.x = -(maxf(0.0, sin(_phase + 1.2)) * 1.1 * run + 0.9 * _air + 1.6 * crouch + 0.1 * _slide)
	(_leg_l[1] as Node3D).rotation.x = -(maxf(0.0, sin(_phase + PI + 1.2)) * 1.1 * run + 0.6 * _air + 1.6 * crouch + 1.1 * _slide)
	var a := clampf(_act_t / _act_len, 0.0, 1.0)
	var acting := _act_t < _act_len
	var sh_r: Node3D = _arm_r[0]
	var el_r: Node3D = _arm_r[1]
	var sh_l: Node3D = _arm_l[0]
	var el_l: Node3D = _arm_l[1]
	if _holds_blade():   # a blade: fist low in front, blade trailing back and down
		sh_r.rotation = Vector3(0.5 + 0.3 * run, 0.0, 0.15)
		el_r.rotation = Vector3(0.6, 0.0, 0.0)
		_grip.rotation = Vector3(1.3, 0.0, 0.0)
		if acting and _act == "swing":   # a sweep across the front, from the side of the combo step
			var dir := -1.0 if _swing_step % 2 == 0 else 1.0
			var t := ease(a, 0.4)
			sh_r.rotation = Vector3(1.4 + up * 0.5, lerpf(0.9, -0.9, t) * dir, 0.0)
			el_r.rotation = Vector3(0.2, 0.0, 0.0)
			_grip.rotation = Vector3(-PI / 2.0 - 1.6, 0.0, 0.0)   # blade straight out ahead
		sh_l.rotation = Vector3(-swing * 0.8, 0.0, -0.12)
		el_l.rotation = Vector3(0.4, 0.0, 0.0)
	else:   # a gun: held up in both hands along the look; aiming brings it in tight
		var inward := 0.2 + 0.1 * _aim   # the right arm comes in toward the middle...
		sh_r.rotation = Vector3(PI / 2.0 + up - 0.35 + 0.15 * _aim, inward, 0.0)
		el_r.rotation = Vector3(0.35 - 0.15 * _aim, 0.0, 0.0)
		_grip.basis = Basis(Vector3(0, 0, 1), inward) * Basis(Vector3(1, 0, 0), -PI / 2.0)   # ...and the gun turns back to point straight ahead
		if acting and _act == "kick":   # recoil
			sh_r.rotation.x += 0.2 * (1.0 - a)
		sh_l.rotation = Vector3(PI / 2.0 + up - 0.5, -0.55, 0.0)   # the left hand reaches across to the gun
		el_l.rotation = Vector3(0.6, 0.0, 0.0)
	if acting and _act == "punch":   # left jab
		var j := sin(a * PI)
		sh_l.rotation = Vector3(lerpf(0.3, PI / 2.0 + up, j), 0.1, 0.0)
		el_l.rotation = Vector3(0.9 * (1.0 - j), 0.0, 0.0)
	elif acting and _act == "throw":   # left arm over the top
		sh_l.rotation = Vector3(lerpf(-2.8, 1.0, ease(a, 0.5)), 0.0, -0.1)
		el_l.rotation = Vector3(lerpf(1.2, 0.0, a), 0.0, 0.0)
	elif flags & F_ROPE and rope_point is Vector3:   # left arm points at the hook
		var v: Vector3 = _torso.global_basis.inverse() * ((rope_point as Vector3) - sh_l.global_position)
		sh_l.rotation = Vector3(atan2(-v.z, -v.y), 0.0, atan2(v.x, Vector2(v.y, v.z).length()))
		el_l.rotation = Vector3.ZERO
	if flags2 & G_MANTLE:   # both hands up on the ledge
		sh_l.rotation = Vector3(2.7, 0.0, 0.0)
		el_l.rotation = Vector3(0.3, 0.0, 0.0)
		if _holds_blade():
			sh_r.rotation = Vector3(2.7, 0.0, 0.0)


## What they hold is held like a blade (its file: friend_hold), not up in both hands like a gun.
func _holds_blade() -> bool:
	var d := Weapons.def(weapon)
	return d != null and d.friend_hold == 1


func _draw_rope() -> void:
	var on := flags & F_ROPE and rope_point is Vector3
	_rope.visible = on
	_hook.visible = on
	if on:
		_hook.global_position = rope_point
	if not on:
		return
	var a := _wrist.global_position
	var b: Vector3 = rope_point
	var d := a.distance_to(b)
	if d < 0.05:
		_rope.visible = false
		return
	_rope.global_position = (a + b) * 0.5
	var y := (b - a) / d
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	_rope.global_basis = Basis(x, y * d, x.cross(y).normalized())


# ---------------------------------------------------------------- building blocks

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, scale_by := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.scale = scale_by
	m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(m)
	return m


static func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 16
	m.rings = 6
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 12
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


## Staggered (a hook punch, G_STAGGER): stars circle their head and they rock a little.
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
	if on:   # (over their lean while it lasts; the lean eases back after)
		_root.rotation.z = sin(Time.get_ticks_msec() * 0.018) * 0.12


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
