class_name Portal
extends Area3D
## A door: walk up, press E (interact) and the screen fades to another fight. In a hub level
## (VERTIGO) each boss has one, with a beam of light above it; in a boss arena one takes
## you back to the hub you came from (that fight is dropped: the boss is fresh next time).
## A gated door (a hard fight) stays locked until the fights in Progress.GATE_NEEDS are beaten once (none, for now), or
## Lab > Game > doors_unlocked. A sealed door is a dark frame kept for a boss that doesn't
## exist yet: nothing happens.
## Its front is local +Z: you walk in from that side, and come back out facing that way.

signal entered_door(target_mode: int)

@export var exit_distance := 3.0    ## when you come back, you appear this many metres in front of the door
@export var quiet_radius := 15.0       ## in a hub, no enemy is sent in this close to the door (you come out here, often right after a fight)
## Every door bigger or smaller (1 = as placed). The whole door grows: frame, window, sign,
## the space you walk into. For trying out how easy doors are to spot; one door's own size is
## its width and height (Inspector).
@export_range(0.5, 3.0, 0.05) var size := 1.0:
	set(v):
		size = v
		scale = Vector3.ONE * size

## This door's own settings (Inspector; the Lab leaves these alone).
@export_group("Placed")
## A boss door: that mode's key ("pique", "dummy"). Its target, colour, sign, gate, sky window,
## beam and "beaten" look all come from the mode's ModeInfo (the exports below are then set
## from it). Empty = a plain door, set by the exports. (A level part: scenes/parts/boss_door.tscn.)
@export var mode_key := ""
@export var target_mode := 0        ## which fight this door leads to
@export var color := Color(0.7, 0.45, 1.0)   ## the colour of the door
@export var title := ""             ## the small text over the door
@export var width := 2.4    ## how wide this door is, in metres
@export var height := 3.2   ## how tall this door is, in metres
@export var gated := false   ## the door only opens once the fights in Progress.GATE_NEEDS are beaten
@export var sealed := false            ## a dark, closed frame kept for a future boss: it can't be used

var beacon := false   ## a beam of light in the door's colour rises into the sky above it (hub doors: spot them from anywhere; Lab > door_beacons)
var world: SkyLook   ## the world behind the door: its pane is a window into that sky (Lab > door_windows; null: a plain pane in the door's colour)
var cleared := false  ## that world's boss is beaten: the window shows its calm sky
var _sign: Label3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _pane_mat: StandardMaterial3D
var _pane: MeshInstance3D
var _window_mat: ShaderMaterial
var _pips: Array[MeshInstance3D] = []
var _armed := 0.6                   ## no entering in the first moments (you may spawn near one)
var _nope_t := 0.0
var _used := false

const BEAM_H := 70.0   ## the beam rises this high above the door (higher than anything in the hubs)


func _ready() -> void:
	if mode_key != "":
		_take_mode()
	if sealed:
		add_to_group("reserved_doors")
		_build_visual()
		return
	collision_layer = 0
	collision_mask = 4   # the player
	monitoring = true
	add_to_group("portals")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	add_to_group("interactables")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width - 0.3, height - 0.2, 0.8)
	cs.shape = box
	cs.position = Vector3(0, height * 0.5, 0)
	add_child(cs)
	body_entered.connect(_on_body)
	_build_visual()


## A boss door: everything from its mode (an unknown key: a sealed frame, and a warning).
func _take_mode() -> void:
	var m := Modes.get_mode(Modes.id_for_key(mode_key))
	if m == null or not m.is_boss():
		push_warning("Portal %s: no boss mode \"%s\": sealed" % [name, mode_key])
		sealed = true
		color = Color(0.5, 0.5, 0.6)
		return
	target_mode = m.id
	if title == "":
		title = m.key
	color = m.door_color
	gated = m.door_gate
	add_to_group("quiet_zones")   # nothing is sent in right by a door (quiet_radius)
	beacon = true   # a beam of light above it: findable from anywhere
	world = m.sky   # (a window into its world: that sky, through the door)
	cleared = Progress.has_beaten(m.boss)


func _build_visual() -> void:
	var frame := StandardMaterial3D.new()
	frame.albedo_color = color.darkened(0.45)
	frame.emission_enabled = true
	frame.emission = color
	frame.emission_energy_multiplier = 0.6
	for part: Array in [[Vector3(-width * 0.5, height * 0.5, 0), Vector3(0.3, height, 0.4)], [Vector3(width * 0.5, height * 0.5, 0), Vector3(0.3, height, 0.4)],
			[Vector3(0, height + 0.15, 0), Vector3(width + 0.3, 0.3, 0.4)]]:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = part[1]
		mi.mesh = m
		mi.material_override = frame
		mi.position = part[0]
		add_child(mi)
	var pane := MeshInstance3D.new()
	_pane = pane
	var q := QuadMesh.new()
	q.size = Vector2(width - 0.3, height)
	pane.mesh = q
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pane_mat = StandardMaterial3D.new()
	_pane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.material_override = _pane_mat
	pane.position = Vector3(0, height * 0.5, 0)
	add_child(pane)
	if sealed:   # just the frame and a dark pane: no light, no sign
		_pane_mat.albedo_color = Color(0.06, 0.05, 0.09, 0.95)
		set_process(false)
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 7.0
	light.light_energy = 1.2
	light.position = Vector3(0, height * 0.5, 0.8)
	add_child(light)
	_sign = Label3D.new()
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.font_size = 40
	_sign.pixel_size = 0.006
	_sign.outline_size = 10
	_sign.position = Vector3(0, height + 0.75, 0)
	_sign.visibility_range_end = 45.0 if beacon else 18.0   # hub doors: read the name from across the plaza
	add_child(_sign)
	if gated:
		var orb := SphereMesh.new()
		orb.radius = 0.13
		orb.height = 0.26
		for i in Progress.GATE_NEEDS.size():
			var p := MeshInstance3D.new()
			p.mesh = orb
			p.material_override = StandardMaterial3D.new()
			p.position = Vector3(-0.6 + i * 0.4, height + 0.15, 0.25)
			add_child(p)
			_pips.append(p)
	refresh_window()
	if beacon:
		_build_beam()
	_refresh()



## (Re)draw the window into the door's world (its sky knobs changed: Skies calls this).
func refresh_window() -> void:
	if world == null or sealed or _pane == null:
		return
	_window_mat = SkyWindow.material(world, Vector3(0.1, 0.55, -1.0), color, cleared)   # (the moon up and to one side: clear of the prompt and your weapon)
	if _sign != null:
		_refresh()

## The beam: a glowing column from the door's top into the sky. Unshaded, see-through,
## no fog (it's for finding the door from far away), no shadows.
func _build_beam() -> void:
	_beam = MeshInstance3D.new()
	_beam.name = "Beam"
	var m := CylinderMesh.new()
	m.top_radius = 0.12
	m.bottom_radius = 0.12
	m.height = BEAM_H
	m.radial_segments = 8
	m.rings = 1
	m.cap_top = false
	m.cap_bottom = false
	_beam.mesh = m
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.disable_fog = true
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = Vector3(0, height + 0.4 + BEAM_H * 0.5, 0)
	add_child(_beam)


func locked() -> bool:
	if sealed:
		return true
	if not gated:
		return false
	if Lab.doors_unlocked:
		return false
	return Progress.gate_count() < Progress.GATE_NEEDS.size()


func _refresh() -> void:
	var shut := locked()
	_pane_mat.albedo_color = Color(0.25, 0.25, 0.3, 0.85) if shut else Color(color, 0.55)
	_pane.material_override = _window_mat if _window_mat != null and not shut and Lab.door_windows else _pane_mat
	_sign.text = ("%s · locked %d/%d" % [title, Progress.gate_count(), Progress.GATE_NEEDS.size()]) if shut else title
	_sign.modulate = Color(0.75, 0.75, 0.8) if shut else color.lightened(0.4)
	if _beam != null:
		_beam.visible = Lab.door_beacons
		_beam_mat.albedo_color = Color(0.55, 0.55, 0.6, Lab.door_beacon_strength * 0.6) if shut else Color(color.darkened(0.1), Lab.door_beacon_strength)
	for i in _pips.size():
		var on := Progress.has_beaten(Progress.GATE_NEEDS[i])
		var m := _pips[i].material_override as StandardMaterial3D
		m.albedo_color = color if on else Color(0.2, 0.2, 0.22)
		m.emission_enabled = on
		m.emission = color


func _process(delta: float) -> void:
	_armed -= delta
	_nope_t -= delta
	var t := Time.get_ticks_msec() * 0.001
	if not locked():
		_pane_mat.albedo_color.a = 0.45 + 0.15 * sin(t * 3.0)
	elif _nope_t > 0.0:
		_sign.modulate = Color(1.0, 0.4, 0.4)
	else:
		_sign.modulate = Color(0.75, 0.75, 0.8)


## Where you stand (and which way you face) coming back out of this door.
func exit_point() -> Vector3:
	return global_position + global_basis.z.normalized() * exit_distance + Vector3.UP * 0.1


func exit_yaw() -> float:
	var n := global_basis.z
	return atan2(-n.x, -n.z)


## Touching it: only opens it with Lab > Game > doors_on_touch (normally you press E).
func _on_body(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if Lab.doors_on_touch:
		interact(body)


# ---------------------------------------------------------------- interactable (E)

func interact_point() -> Vector3:
	return global_position + Vector3.UP * 1.6


func interact_prompt() -> String:
	if locked():
		return "%s · locked %d/%d" % [title, Progress.gate_count(), Progress.GATE_NEEDS.size()]
	return title if title.begins_with("back") else "enter " + title


func interact(_by: Node = null) -> void:
	if locked():
		if _nope_t <= 0.0:
			_nope_t = 0.8
			Fx.shake(0.15)
		return
	if _armed > 0.0 or _used:
		return
	if Transition.busy():
		return
	_used = true
	entered_door.emit(target_mode)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Doors"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
