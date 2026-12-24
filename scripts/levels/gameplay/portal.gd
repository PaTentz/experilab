@tool
class_name Portal
extends Area3D
## A door: walk up, press E (interact) and the screen fades to another place. In a hub level
## (VERTIGO) each boss has one, with a beam of light above it; in any other level a door takes
## you back to the hub you came from (a fight you leave is dropped: the boss is fresh next time).
## A gated door (a hard fight) stays locked until the fights in Progress.GATE_NEEDS are beaten once (none, for now;
## LevelTuning.doors_unlocked opens them all). A sealed door is a dark frame kept for a boss that doesn't
## exist yet: nothing happens.
## Its front is local +Z: you walk in from that side, and come back out facing that way.

signal entered_door(target_mode: int)

const MODES := "res://resources/modes/"
const GROUP := &"doors"   ## every door's group: in third person one that's between the camera and him isn't drawn (ThirdPersonSeeThrough)
const LOOK := preload("res://scenes/level_kit/looks/door.tscn")   ## its look (frame, pane, light, sign, pips, beam)

@export_group("Placed")
## A boss door: that fight's key ("blade", "beast": the files in resources/modes). Its target, colour, sign, gate, sky window,
## beam and "beaten" look all come from the mode's ModeInfo (the exports below are then set
## from it). Empty = a plain door, set by the exports. (A level part: scenes/level_kit/gameplay/boss_door.tscn.)
@export var mode_key := "":
	set(v):
		mode_key = v
		_preview()
## A plain door in a hub: the fight it leads to. In any other level every door takes you back to the hub you came from.
@export var target_mode := 0:
	set(v):
		target_mode = v
		update_configuration_warnings()
@export var color := Color(0.7, 0.45, 1.0):   ## the colour of the door
	set(v):
		color = v
		_preview()
## A boss door keeps the colour set here instead of its mode's (two doors side by side whose fights are the same red).
@export var own_color := false:
	set(v):
		own_color = v
		_preview()
@export var title := "":             ## the small text over the door
	set(v):
		title = v
		_preview()
@export var width := 2.4:    ## how wide this door is, in metres
	set(v):
		width = v
		_preview()
@export var height := 3.2:   ## how tall this door is, in metres
	set(v):
		height = v
		_preview()
@export var gated := false   ## the door only opens once the fights in Progress.GATE_NEEDS are beaten
@export var sealed := false:            ## a dark, closed frame kept for a future boss: it can't be used
	set(v):
		sealed = v
		_preview()
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var exit_distance := 3.0    ## when you come back, you appear this many metres in front of the door
@export var quiet_radius := 15.0       ## in a hub: no enemy should come in this close to the door (you come out here, often right after a fight). Nothing uses it yet: no enemies live in a hub
## Every door bigger or smaller (1 = as placed). The whole door grows: frame, window, sign,
## the space you walk into. For trying out how easy doors are to spot; one door's own size is
## its width and height (Inspector).
@export_range(0.5, 3.0, 0.05) var size := 1.0:
	set(v):
		size = v
		scale = Vector3.ONE * size

var beacon := false   ## a beam of light in the door's colour rises into the sky above it (hub doors: spot them from anywhere; Lab > World > Doors)
var world: SkyLook   ## the world behind the door: its pane is a window into that sky (Lab > World > Doors; null: a plain pane in the door's colour)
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
var _shown: Node3D                  ## (editor) the door as it'll look; not saved


func _get_configuration_warnings() -> PackedStringArray:
	if sealed:
		return PackedStringArray()
	if mode_key != "" and mode_named(mode_key) == null:
		return PackedStringArray(["There's no fight called \"%s\", so in the game this door is sealed: Mode Key is the key of a file in resources/modes." % mode_key])
	if mode_key == "" and target_mode == 0 and owner is HubLevel:
		return PackedStringArray(["It leads nowhere: write a fight's key in Mode Key (the files in resources/modes), or turn on Sealed."])
	if mode_key != "" and owner is Level and not owner is HubLevel:
		return PackedStringArray(["Only a hub's doors lead to a fight (a level whose top node is a HubLevel, like VERTIGO): here it takes you back to the hub you came from."])
	return PackedStringArray()


## The mode with this key, out of its file (null: none). For the editor, where Modes has no list.
static func mode_named(key: String) -> ModeInfo:
	for file in ResourceLoader.list_directory(MODES):
		var m := BackgroundReader.here(MODES + file) as ModeInfo
		if m != null and m.key == key:
			return m
	return null


## Everything you see of it but its beam: its frame, window, sign.
func pieces() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for n in get_children():
		if n is GeometryInstance3D and n != _beam:
			out.append(n)
	return out


# In the editor: the door as it'll look in the game, in its fight's colour and with its name over it.
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	update_configuration_warnings()
	if _shown != null:
		_shown.queue_free()
	_shown = LookPart.make(LOOK, Vector3(width, height, 1.0))
	add_child(_shown, false, Node.INTERNAL_MODE_BACK)
	var m := mode_named(mode_key) if mode_key != "" and not sealed else null
	var its := m.door_color if m != null and not own_color else color
	var frame := LookPart.own_material(_shown, (_shown.get_node("Top") as MeshInstance3D).material_override) as StandardMaterial3D
	frame.albedo_color = its.darkened(0.45)
	frame.emission = its
	var pane := LookPart.own_material(_shown, (_shown.get_node("Pane") as MeshInstance3D).material_override) as StandardMaterial3D
	pane.albedo_color = Color(0.06, 0.05, 0.09, 0.95) if sealed else Color(its, 0.55)
	(_shown.get_node("Sign") as Label3D).text = "" if sealed else (title if title != "" else mode_key)
	(_shown.get_node("Light") as OmniLight3D).visible = not sealed
	(_shown.get_node("Light") as OmniLight3D).light_color = its
	for only_in_game: String in ["Pip", "Beam"]:
		_shown.get_node(only_in_game).free()


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		create_shape_owner(self)   # (its shape is made in the game: this stops Godot's warning that it has none)
		_preview()
		return
	if mode_key != "":
		_take_mode()
	if sealed:
		add_to_group("reserved_doors")
		add_to_group(GROUP)
		_build_visual()
		return
	collision_layer = 0
	collision_mask = Layers.PLAYER   # the player
	monitoring = true
	add_to_group("portals")
	add_to_group(GROUP)
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)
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
	if m == null or not m.has_a_door():
		push_warning("Portal %s: no fight \"%s\": sealed" % [name, mode_key])
		sealed = true
		color = Color(0.5, 0.5, 0.6)
		return
	target_mode = m.id
	if title == "":
		title = m.key
	if not own_color:
		color = m.door_color
	gated = m.door_gate
	add_to_group("quiet_zones")   # (quiet_radius)
	beacon = true   # a beam of light above it: findable from anywhere
	world = m.sky   # (a window into its world: that sky, through the door)
	cleared = Progress.has_beaten(m.boss)


## Its look: scenes/level_kit/looks/door.tscn (LookParts, made 1 m wide and 1 m tall) fitted to its
## width and height, its pieces straight on the door: PostLeft, PostRight, Top (the frame: one
## material, this door's own, in its colour), Pane (the window), Light, Sign, Pip (one per
## gate fight, side by side), Beam (a hub door's column of light into the sky).
func _build_visual() -> void:
	LookPart.add_to(self, LOOK, Vector3(width, height, 1.0))
	var top := get_node_or_null("Top") as MeshInstance3D
	if top != null:
		var frame := LookPart.own_material(self, top.material_override) as StandardMaterial3D
		frame.albedo_color = color.darkened(0.45)
		frame.emission = color
	_pane = get_node("Pane")
	_pane_mat = (_pane.material_override as StandardMaterial3D).duplicate()
	_pane.material_override = _pane_mat
	var light := get_node_or_null("Light") as OmniLight3D
	var pip := get_node_or_null("Pip") as MeshInstance3D
	_sign = get_node_or_null("Sign")
	_beam = get_node_or_null("Beam")
	if sealed:   # just the frame and a dark pane: no light, no sign
		for n: Node in [light, pip, _sign, _beam]:
			if n != null:
				n.free()
		_sign = null
		_beam = null
		_pane_mat.albedo_color = Color(0.06, 0.05, 0.09, 0.95)
		set_process(false)
		return
	if light != null:
		light.light_color = color
	_sign.visibility_range_end = 45.0 if beacon else 18.0   # hub doors: read the name from across the plaza
	if pip != null:
		if gated:
			for i in Progress.GATE_NEEDS.size():
				var p := pip.duplicate() as MeshInstance3D
				p.name = "Pip%d" % i
				p.material_override = pip.material_override.duplicate()   # (each lights up on its own)
				p.position.x += i * 0.4
				add_child(p)
				_pips.append(p)
		pip.free()
	if beacon and _beam != null:
		_beam_mat = (_beam.material_override as StandardMaterial3D).duplicate()
		_beam.material_override = _beam_mat
	elif _beam != null:
		_beam.free()
		_beam = null
	refresh_window()
	_refresh()



## (Re)draw the window into the door's world (its sky knobs changed: Skies calls this).
func refresh_window() -> void:
	if world == null or sealed or _pane == null:
		return
	_window_mat = SkyWindow.material(world, Vector3(0.1, 0.55, -1.0), color, cleared)   # (the moon up and to one side: clear of the prompt and your weapon)
	if _sign != null:
		_refresh()


func locked() -> bool:
	if sealed:
		return true
	if not gated:
		return false
	if Lab.level_tuning.doors_unlocked:
		return false
	return Progress.gate_count() < Progress.GATE_NEEDS.size()


func _refresh() -> void:
	var shut := locked()
	_pane_mat.albedo_color = Color(0.25, 0.25, 0.3, 0.85) if shut else Color(color, 0.55)
	_pane.material_override = _window_mat if _window_mat != null and not shut and Lab.level_tuning.door_windows else _pane_mat
	_sign.text = ("%s · locked %d/%d" % [title, Progress.gate_count(), Progress.GATE_NEEDS.size()]) if shut else title
	_sign.modulate = Color(0.75, 0.75, 0.8) if shut else color.lightened(0.4)
	if _beam != null:
		_beam.visible = Lab.level_tuning.door_beacons
		_beam_mat.albedo_color = Color(0.55, 0.55, 0.6, Lab.level_tuning.door_beacon_strength * 0.6) if shut else Color(color.darkened(0.1), Lab.level_tuning.door_beacon_strength)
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


## Touching it: only opens it with Lab > World > Doors > Doors Open On Touch (normally you press E).
func _on_body(body: Node3D) -> void:
	if not body is Player:
		return
	if Lab.level_tuning.doors_on_touch:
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


## Not in the Lab: nothing uses it yet.
func lab_leaves_out() -> Array:
	return ["quiet_radius"]
