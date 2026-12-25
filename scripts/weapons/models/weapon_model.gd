class_name WeaponModel
extends Node3D
## A weapon's model: one scene per weapon (scenes/weapons/models/), linked from its WeaponDef
## (hands_model). The same scene is in your hands and in a friend's hand
## (WeaponDef.make_friend_model). Everything about how it looks and moves lives in the scene,
## so a new weapon needs no code: open it in the editor, move blocks, edit the animations.
##
## What a weapon scene can hold (all optional, found by name):
##   - "Muzzle" (a Marker3D): where shots leave.
##   - "Eject" (a Marker3D): where its spent shells fly out. None: one place for every gun (gun.tscn, Model/Eject).
##   - "Grip": the part your hand holds.
##   - "FriendHand", "FriendHandLeft" (each a HandHold, anywhere in it): where a friend's right and left hand hold it, as
##     others see them. No FriendHand: "Hand", else the Grip. No FriendHandLeft: his left hand is free.
##   - "Shot" (an AnimationPlayer with one animation): plays after each shot (a pump racked,
##     a bolt worked, a recoiling bolt). Starts and ends at rest.
##   - "Reload" (an AnimationPlayer with one animation): plays through a reload, in step with it
##     (its start is the reload's start, its end the reload's end, whatever the reload time),
##     so keys line up with the reload sounds (WeaponDef.reload_cues: the same 0..1 shares of
##     the animation's length). Starts and ends at rest. A gun with one doesn't do the shared
##     reload dip, so its own reload shows.
##   - "Idle" (an AnimationPlayer with one animation): loops all the time (a lens shimmering).
##   - "Thrown" (a Node3D): the part that flies away when it's thrown (the boomerang): hidden while
##     it's out, back in the hand when it's caught (yours and the copy in a friend's hand).
##   - "Hold" (a Node3D, nothing under it): animate its position / rotation in "Shot" or
##     "Reload" to move the whole gun in your view (rolled over to work a bolt, turned to show
##     its side while reloading). Left at zero, it does nothing.
## Weapons that need more than this still get a script of their own on top (the rail's coils,
## the sword's edge and fire: SwordModel).

const IN_HANDS := &"in_your_hands"   ## the group of every mesh in your hands (how solid they are: Fx.weapon_opacity)
const IN_FRONT := &"drawn_in_front"   ## the group of everything drawn in front of the world (draw_in_front)
## How near it's drawn then: the engine squeezes its depth toward your eye this much (Z clip scale). As near 1 as
## still clears a wall beside you: lower upsets the shadows in corners (SSAO).
const FRONT := 0.7

static var hands_opacity := 1.0   ## how solid what's in your hands is (Fx.weapon_opacity sets it: the Lab)
static var in_front := true       ## what's in your hands is drawn in front of the world (Fx.weapon_in_front sets it: the Lab)
static var _front_copies := {}    ## a plain material from a file -> its copy for your hands (the world keeps the file's)

## The "Shot" animation stretches over the whole time between shots (so it follows the Lab's
## fire rate: the sniper's bolt). Off: it plays at its own length (the shotgun's pump).
@export var shot_fills_cycle := false

## Its own spent shell (a mesh lying along Z, and what it's made of). Empty: the plain block every gun throws out.
@export var casing: Mesh
@export var casing_material: Material

var stats: WeaponStats   ## the gun's numbers (set by whoever builds the model: timings that follow the Lab)

var _shot_t := -1.0      ## seconds since the last shot, while "Shot" plays (-1: resting)
var _reload_k := -1.0    ## how far through a reload, 0..1 (-1: not reloading)
var _idle_t := 0.0
var _resting := {}       ## channel name -> true once it was put back at rest
var _in_hand := false    ## a friend's copy, in their hand: it moves by what they do (`busy`), "Hold" turns it round their grip
var _hand_rest := Transform3D.IDENTITY
var _anims := {}         ## channel name -> its AnimationPlayer (or null), looked up once
var _lengths := {}       ## AnimationPlayer -> its animation's length, once
var _friend_hands := {}  ## left or not -> where a friend's hand holds it, looked up once


## Put everything under `n` on the view layer too (your own hands' models, not friends').
static func mark_view(n: Node) -> void:
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		_mark(g as GeometryInstance3D)
	if n is GeometryInstance3D:
		_mark(n as GeometryInstance3D)


static func _mark(g: GeometryInstance3D) -> void:
	g.layers |= Layers.HANDS
	g.add_to_group(IN_HANDS)
	see_through(g)
	draw_in_front(g)


## As solid as the Lab says (Weapon Opacity).
static func see_through(g: GeometryInstance3D) -> void:
	g.transparency = 1.0 - hands_opacity
	g.set_instance_shader_parameter(&"fading", 1.0 - hands_opacity)   # (the inside of Keres's plates would shine through them)


## Up against a wall or an enemy, what's in your hands would sink into it. So it's drawn as if it were nearer than
## anything (FRONT); where it is and how it's lit don't change.
static func draw_in_front(g: GeometryInstance3D) -> void:
	g.add_to_group(IN_FRONT)
	if g.material_override == null and g is GPUParticles3D and (g as GPUParticles3D).draw_pass_1 != null:
		g.material_override = (g as GPUParticles3D).draw_pass_1.surface_get_material(0)
	if g.material_override != null:
		g.material_override = _yours(g.material_override)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		var m := g as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var was := m.get_active_material(i)
			if _yours(was) != was:
				m.set_surface_override_material(i, _yours(was))
	_set_front(g)


## How near what's in your hands is drawn now (1 = as everything else).
static func front() -> float:
	return FRONT if in_front else 1.0


## A plain material for your hands: one made in code is yours already, one from a file gets a copy.
static func _yours(m: Material) -> Material:
	if not m is BaseMaterial3D or m.resource_path == "":
		return m
	if not _front_copies.has(m):
		_front_copies[m] = m.duplicate()
	return _front_copies[m]


static func _set_front(g: GeometryInstance3D) -> void:
	g.set_instance_shader_parameter(&"in_front", front())   # (our own shaders)
	for m: Material in materials_of(g):
		var plain := m as BaseMaterial3D
		if plain != null:
			plain.z_clip_scale = FRONT
			plain.use_z_clip_scale = in_front


## What it's drawn with.
static func materials_of(g: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if g.material_override != null:
		out.append(g.material_override)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			out.append((g as MeshInstance3D).get_active_material(i))
	return out


## On or off for everything in your hands, now.
static func set_in_front(on: bool, tree: SceneTree) -> void:
	in_front = on
	if tree != null:
		for n: Node in tree.get_nodes_in_group(IN_FRONT):
			_set_front(n as GeometryInstance3D)


## Where shots leave: the Muzzle marker (the model's own origin if it has none).
func muzzle() -> Node3D:
	var m := get_node_or_null("Muzzle") as Node3D
	return m if m != null else self


## Where its spent shells fly out: its Eject marker, or `shared` if it has none.
func eject_port(shared: Node3D) -> Node3D:
	var m := get_node_or_null("Eject") as Node3D
	return m if m != null else shared


## A shot just left: "Shot" plays from the start.
func fired() -> void:
	if _anim("Shot") != null:
		_shot_t = 0.0


## Back in your hands part-way through what a shot set going (`progress` 0..1 of the time
## between shots; -1: nothing).
func resume(progress: float) -> void:
	_shot_t = progress * cycle() if progress >= 0.0 and _anim("Shot") != null else -1.0


## The time between shots right now.
func cycle() -> float:
	return 1.0 / maxf(stats.fire_rate, 0.05) if stats != null else 1.2


## How long "Shot" lasts, seconds.
func shot_length() -> float:
	var p := _anim("Shot")
	if p == null:
		return 0.0
	return cycle() if shot_fills_cycle else _anim_length(p)


## How far through "Shot" (0..1; -1: resting).
func shot_phase() -> float:
	return clampf(_shot_t / maxf(shot_length(), 0.001), 0.0, 1.0) if _shot_t >= 0.0 else -1.0


## "Shot" or "Reload" is playing.
func playing() -> bool:
	return _shot_t >= 0.0 or _reload_k >= 0.0


## Whether this gun shows its own reload (it has a "Reload" animation).
func has_own_reload() -> bool:
	return _anim("Reload") != null


## Every frame: `charge` 0..1 (yours, on a charge gun), `busy` (a friend charging or swinging).
## Plays the scene's animations.
func show_state(delta: float, _charge: float, _busy: bool) -> void:
	animate(delta)


## How many rounds are in it (`left` of `full`): nothing here; a gun that shows them on itself has its own
## (HandCannonModel's cells). A friend's copy is never told: it stays full.
func show_rounds(_left: int, _full: int) -> void:
	pass


## How far its second shot (right mouse) has rested: 1 = ready. Nothing here; a gun that shows it has its own
## (RifleModel's lights).
func show_second(_rested: float) -> void:
	pass


## A gun that heats (WeaponStats heat_shots): its heat 0..1, `stopped` while it's overheated and can't fire,
## `burning` during a Burn Out. Nothing here; a gun that shows it has its own (RifleModel's engine). A friend's copy
## is never told: it stays cold.
func show_heat(_heat: float, _stopped: bool, _burning: bool) -> void:
	pass


## The thrown part (a node named "Thrown") is out (`out`: hidden) or back in the hand.
func show_thrown(out: bool) -> void:
	var t := get_node_or_null("Thrown") as Node3D
	if t != null:
		t.visible = not out


## Reloading (`on`), `k` 0..1 through it.
func show_reload(on: bool, k: float, _delta: float) -> void:
	_reload_k = clampf(k, 0.0, 1.0) if on else -1.0


## How the hands move the whole gun right now (in your view): [offset, tilt in radians], from
## the "Hold" node the animations move.
func hold_pose() -> Array:
	var h := get_node_or_null("Hold") as Node3D
	return [h.position, h.rotation] if h != null else [Vector3.ZERO, Vector3.ZERO]


## Where a friend's hand holds it: a HandHold, or its Grip (right), or null (nothing to hold there).
func friend_hand(left: bool) -> Node3D:
	if not _friend_hands.has(left):
		var h: Node3D = find_child("FriendHandLeft" if left else "FriendHand") as HandHold
		if h == null and not left:
			h = get_node_or_null("Hand") as HandHold
			if h == null:
				h = get_node_or_null("Grip") as Node3D
			if h == null:   # (a swung weapon: its handle moves with its swings)
				h = find_child("Handle") as Node3D
			if h == null:
				h = self
		_friend_hands[left] = h
	return _friend_hands[left]


## That place in the model (his left hand's if `left` and it has one), standing still.
func friend_anchor(left: bool) -> Vector3:
	var n := friend_hand(left)
	if n == null:
		n = friend_hand(false)
	var at := Vector3.ZERO
	while n != null and n != self:
		at = n.transform * at
		n = n.get_parent() as Node3D
	return at


## This copy is in a friend's hand (placed where it rests): from now on its "Hold" turns it
## there, round the grip, the way the same gun turns in your view.
func held_in_hand() -> void:
	_in_hand = true
	_hand_rest = transform


## Moves the animations on by `delta` and shows them. Later channels win where two move the same
## part (reload over shot).
func animate(delta: float) -> void:
	var idle := _anim("Idle")
	if idle != null:
		_idle_t += delta
		_show(idle, fmod(_idle_t, maxf(_anim_length(idle), 0.001)))
	if _shot_t >= 0.0:
		_shot_t += delta
		if _shot_t >= shot_length():
			_shot_t = -1.0
	_channel("Shot", shot_phase())
	_channel("Reload", _reload_k)
	if _in_hand:
		var h := get_node_or_null("Hold") as Node3D
		if h != null:
			var g := get_node_or_null("Grip") as Node3D
			var pivot := g.position if g != null else Vector3.ZERO
			transform = _hand_rest * Transform3D(Basis.from_euler(h.rotation), pivot) * Transform3D(Basis.IDENTITY, -pivot)


## One channel: at `k` (0..1) while it plays, put back at rest once when it stops (k < 0).
func _channel(channel: String, k: float) -> void:
	var p := _anim(channel)
	if p == null:
		return
	if k >= 0.0:
		_show(p, k * _anim_length(p))
		_resting[channel] = false
	elif not _resting.get(channel, false):
		_show(p, 0.0)
		_resting[channel] = true


func _anim(channel: String) -> AnimationPlayer:
	if not _anims.has(channel):
		_anims[channel] = get_node_or_null(channel) as AnimationPlayer
	var p: AnimationPlayer = _anims[channel]
	return p if is_instance_valid(p) else null


func _anim_length(p: AnimationPlayer) -> float:
	if not _lengths.has(p):
		var names := p.get_animation_list()
		_lengths[p] = p.get_animation(names[0]).length if not names.is_empty() else 0.0
	return _lengths[p]


## Shows `p`'s animation at `t` seconds (the model drives the time itself, so it never runs
## ahead on its own).
static func _show(p: AnimationPlayer, t: float) -> void:
	var names := p.get_animation_list()
	if names.is_empty():
		return
	p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if p.current_animation != names[0]:
		p.play(names[0])
	p.seek(t, true)
