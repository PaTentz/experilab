class_name Swim
extends Ability
## Swimming (docs/liquids.md): in a swimming liquid (water) deeper than your chest you swim
## instead of running. You go where you look (look down and push forward to dive), jump
## rises, crouch sinks, and with no keys you drift up and float with your eyes just above
## the surface. Jump at the surface pushes you up out of it; swim into an edge to climb out
## (the ledge climb). Shallower water slows your walking (wading: the kind's wade_speed).
## Falling in is soft: the water takes most of your fall. Dashing still works (a burst), the
## hook pulls you out, the slam doesn't work in water. Under the surface the view takes the
## liquid's colour and sounds go muffled.

@export_group("Swimming")
@export var swim_enabled := true   ## swim in deep water (off: you sink and walk along the bottom, slowly)
@export var swim_speed := 5.5      ## how fast you swim, in m/s
@export var swim_accel := 14.0     ## how quickly you speed up and slow down in water (higher = snappier, lower = floatier and slidier)
@export var rise_speed := 4.0      ## holding jump rises / holding crouch sinks this fast, in m/s
@export var float_up := 1.6        ## with no keys held you drift up to the surface this fast, in m/s (0 = you hang where you are)
@export var look_steers := true    ## you swim where you look (look down and push forward to dive). Off: forward stays level, only jump and crouch go up and down
@export var leap_out := 9.5        ## jump at the surface: how hard you push up out of the water, in m/s (9.5 = your feet clear the surface by about half a metre, whatever your jump is set to; more = you clear higher edges)
@export var swim_depth := 1.3      ## how deep the water must be at you (metres over your feet) before you swim; shallower you wade
@export_range(0.0, 1.0, 0.05) var entry_soften := 0.35   ## falling in: how much of your fall speed is left when you hit the water (lower = softer stop)
@export var under_view := true     ## under the surface the view takes the liquid's colour and sounds go muffled

const FLOAT_SUBMERGE := 1.35   ## floating still: your feet this far under the surface (eyes just above it; an edge up to ~0.25 m over the water is in climbing reach)

var liquid: Liquid = null       ## the liquid you're in (feet under its surface), or null
var eyes_under: Liquid = null   ## the liquid your eyes are under, or null
var _swimming := false
var _leap_t := 0.0
var _feet_was_in := false
var _view: CanvasLayer
var _tint: ColorRect


func _init() -> void:
	id = &"swim"
	lab_section = "Swimming"


func state_flags() -> int:
	return PlayerState.SWIMMING if swimming() else 0


func active() -> bool:
	return _swimming


## Swimming right now (the water is deep enough; also while the hook pulls you or you leap out of it).
func swimming() -> bool:
	return _swimming


## (Swimming doesn't stop other moves: the ledge climb takes you out, a dash is a burst.)
func blocks_others() -> bool:
	return false


## How much deeper than your feet the surface is (0 when you're not in a liquid).
func submerged() -> float:
	return liquid.surface_y() - player.global_position.y if liquid != null else 0.0


func tick(delta: float, _on_floor: bool) -> void:
	_leap_t = maxf(_leap_t - delta, 0.0)
	var feet := player.global_position
	liquid = Liquid.under(feet)
	var was := _swimming
	var deep := submerged()
	if liquid == null or not liquid.kind.swim or not swim_enabled or player.is_down():
		_swimming = false
	elif deep > swim_depth - (0.15 if _swimming else 0.0):   # (a little give, so you don't flicker at the line)
		_swimming = true
	else:   # (just under the surface: swimming if the water here is deep enough, so a fall in is caught at once)
		_swimming = deep > 0.2 and _deep_here(feet)
	# Falling in: a splash (by how hard you hit), and the water takes most of your fall.
	var feet_in := liquid != null and liquid.kind.swim   # (lava splashes its own way: the burn)
	if feet_in and not _feet_was_in:
		var hard := clampf(-player.velocity.y / 12.0, 0.25, 1.0)
		var at := Vector3(feet.x, liquid.surface_y(), feet.z)
		liquid.splash(at, hard)
		net_event.emit("splash", [at, hard, liquid.kind.splash_color])
	_feet_was_in = feet_in
	if _swimming and not was:
		player.abilities.make_way_for(self)   # (a slam or a dash ends; a wall-run ends itself as the water moves you)
		player.slide.stop()
		if player.velocity.y < 0.0:
			player.velocity.y *= entry_soften
		player.refresh_air()   # (your air jumps are back when you come out)
	player.wade_mult = Liquid.wade_mult(feet) if liquid != null and not _swimming else 1.0


## Is the water at `feet` deeper than swim_depth (nothing solid that close under its surface)?
func _deep_here(feet: Vector3) -> bool:
	var top := Vector3(feet.x, liquid.surface_y() - swim_depth, feet.z)
	var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.1, top, Layers.SOLID, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## While swimming it moves you (not while the hook pulls you or right after a leap).
func drives() -> bool:
	return _swimming and _leap_t <= 0.0 and not player.grapple.is_pulling()


func drive(delta: float, _hvel: Vector3, wish: Vector3) -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir: Vector3
	if look_steers:
		var hb := player.head.global_basis
		dir = -hb.z * -input.y + hb.x * input.x
	else:
		dir = wish
	var up := 0.0
	if Input.is_action_pressed("jump"):
		up += 1.0
	if Input.is_action_pressed("slide"):
		up -= 1.0
	var speed := swim_speed * liquid.kind.swim_speed
	var want := dir.limit_length(1.0) * speed
	want.y += up * rise_speed
	var rest := liquid.surface_y() - FLOAT_SUBMERGE   # where your feet float
	var feet := player.global_position.y
	if up == 0.0 and input == Vector2.ZERO:
		want.y = clampf((rest - feet) * 3.0, -float_up, float_up)   # drift up and float
	elif want.y > 0.0 and feet > rest - 0.3:
		want.y = minf(want.y, maxf(rest - feet, 0.0) * 4.0)   # you can't swim up out of it (jump does that)
	var v := player.velocity.move_toward(want, swim_accel * delta)
	player.velocity.y = v.y
	# At the surface, a jump press pushes you up out of the water.
	if Input.is_action_just_pressed("jump") and feet > rest - 0.4:
		player.velocity.y = player.fit_throw(Vector3.UP * leap_out).y   # (as high whatever your jump's gravity is)
		_leap_t = 0.35
		player.jump_done()
	return Vector3(v.x, 0.0, v.z)


func give_way() -> void:
	_leap_t = maxf(_leap_t, 0.3)   # (thrown: a jump pad, lava's kick; let the throw happen)


func reset() -> void:
	_swimming = false
	_leap_t = 0.0
	_feet_was_in = false
	liquid = null
	player.wade_mult = 1.0


## Every drawn frame: the view under the surface (only on your own screen).
func frame(_delta: float) -> void:
	var cam := player.get_viewport().get_camera_3d() if player.is_inside_tree() else null
	eyes_under = null
	if cam != null and player == Players.local():
		var l := Liquid.under(cam.global_position)
		if l != null and l.kind.swim:
			eyes_under = l
	_show_under(eyes_under if under_view else null)


func _show_under(l: Liquid) -> void:
	if l == null:
		if _view != null:
			_view.visible = false
		_set_muffle(false)
		return
	if _view == null:
		_view = CanvasLayer.new()
		_view.name = "UnderLiquid"
		_view.layer = UiLayers.UNDER_LIQUID
		_tint = ColorRect.new()
		_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view.add_child(_tint)
		add_child(_view)
	_view.visible = true
	_tint.color = l.kind.under_color
	_set_muffle(true)


## Sounds go muffled under the surface: one low-pass on the master bus, shared by every
## Swim (added the first time, found again by itself: never a second one).
static var _muffle_fx: AudioEffectLowPassFilter


func _set_muffle(on_: bool) -> void:
	var i := _muffle_index()
	if i < 0:
		if not on_:
			return
		if _muffle_fx == null:
			_muffle_fx = AudioEffectLowPassFilter.new()
			_muffle_fx.cutoff_hz = 900.0
		AudioServer.add_bus_effect(0, _muffle_fx)
		i = AudioServer.get_bus_effect_count(0) - 1
	AudioServer.set_bus_effect_enabled(0, i, on_)


static func _muffle_index() -> int:
	if _muffle_fx == null:
		return -1
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _muffle_fx:
			return i
	return -1


func _exit_tree() -> void:
	_set_muffle(false)


# Paused (the pause menu, the Lab, the arcade): menus sound normal; the next frame after
# un-pausing puts it back if you're still under.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_set_muffle(false)


## With swimming off, only the look under the surface is left.
func lab_needs() -> Dictionary:
	return needs_all("swim_enabled", ["under_view"])


## (Online) A friend fell into a liquid: their splash.
func show_remote(kind: String, args: Array, r: Node3D, _at: Vector3) -> void:
	if kind == "splash" and args.size() >= 3:
		Liquid.splash_fx(r, args[0], float(args[1]), args[2])


## (Tests) The under-the-surface view is showing.
func _view_visible() -> bool:
	return _view != null and _view.visible


## (Tests) Sounds are muffled right now.
func _muffled() -> bool:
	var i := _muffle_index()
	return i >= 0 and AudioServer.is_bus_effect_enabled(0, i)
