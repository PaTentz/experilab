class_name Portal
extends Area3D
## A door: walk up, press E (interact) and the screen fades to another fight. In CIRCUIT each boss has
## one, tucked away somewhere; in a boss arena one takes you back to CIRCUIT (that fight
## is dropped: the boss is fresh next time). PIQUE's door stays locked until the other
## four bosses are beaten once (Progress), or Lab > Game > doors_unlocked.
## Its front is local +Z: you walk in from that side, and come back out facing that way.

signal entered_door(target_mode: int)

@export var target_mode := 0        ## Run.Mode to go to
@export var color := Color(0.7, 0.45, 1.0)
@export var title := ""             ## small text over the door
@export var exit_distance := 3.0    ## coming back: you stand this far in front of it
@export var needs_pique_four := false

var _sign: Label3D
var _pane_mat: StandardMaterial3D
var _pips: Array[MeshInstance3D] = []
var _armed := 0.6                   ## no entering in the first moments (you may spawn near one)
var _nope_t := 0.0
var _used := false

const W := 2.4
const H := 3.2


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4   # the player
	monitoring = true
	add_to_group("portals")
	add_to_group("interactables")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(W - 0.3, H - 0.2, 0.8)
	cs.shape = box
	cs.position = Vector3(0, H * 0.5, 0)
	add_child(cs)
	body_entered.connect(_on_body)
	_build_visual()


func _build_visual() -> void:
	var frame := StandardMaterial3D.new()
	frame.albedo_color = color.darkened(0.45)
	frame.emission_enabled = true
	frame.emission = color
	frame.emission_energy_multiplier = 0.6
	for part: Array in [[Vector3(-W * 0.5, H * 0.5, 0), Vector3(0.3, H, 0.4)], [Vector3(W * 0.5, H * 0.5, 0), Vector3(0.3, H, 0.4)],
			[Vector3(0, H + 0.15, 0), Vector3(W + 0.3, 0.3, 0.4)]]:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = part[1]
		mi.mesh = m
		mi.material_override = frame
		mi.position = part[0]
		add_child(mi)
	var pane := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(W - 0.3, H)
	pane.mesh = q
	_pane_mat = StandardMaterial3D.new()
	_pane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.material_override = _pane_mat
	pane.position = Vector3(0, H * 0.5, 0)
	add_child(pane)
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = 7.0
	light.light_energy = 1.2
	light.position = Vector3(0, H * 0.5, 0.8)
	add_child(light)
	_sign = Label3D.new()
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.font_size = 40
	_sign.pixel_size = 0.006
	_sign.outline_size = 10
	_sign.position = Vector3(0, H + 0.75, 0)
	_sign.visibility_range_end = 18.0   # read it when you're close: found, not advertised
	add_child(_sign)
	if needs_pique_four:
		var orb := SphereMesh.new()
		orb.radius = 0.13
		orb.height = 0.26
		for i in Progress.PIQUE_NEEDS.size():
			var p := MeshInstance3D.new()
			p.mesh = orb
			p.material_override = StandardMaterial3D.new()
			p.position = Vector3(-0.6 + i * 0.4, H + 0.15, 0.25)
			add_child(p)
			_pips.append(p)
	_refresh()


func locked() -> bool:
	if not needs_pique_four:
		return false
	var lab := get_node_or_null("/root/Lab")
	if lab != null and bool(lab.get("doors_unlocked")):
		return false
	return Progress.pique_count() < Progress.PIQUE_NEEDS.size()


func _refresh() -> void:
	var shut := locked()
	_pane_mat.albedo_color = Color(0.25, 0.25, 0.3, 0.85) if shut else Color(color, 0.55)
	_sign.text = ("%s · locked %d/%d" % [title, Progress.pique_count(), Progress.PIQUE_NEEDS.size()]) if shut else title
	_sign.modulate = Color(0.75, 0.75, 0.8) if shut else color.lightened(0.4)
	for i in _pips.size():
		var on := Progress.has_beaten(Progress.PIQUE_NEEDS[i])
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
	var lab := get_node_or_null("/root/Lab")
	if lab != null and bool(lab.get("doors_on_touch")):
		interact(body)


# ---------------------------------------------------------------- interactable (E)

func interact_point() -> Vector3:
	return global_position + Vector3.UP * 1.6


func interact_prompt() -> String:
	if locked():
		return "%s · locked %d/%d" % [title, Progress.pique_count(), Progress.PIQUE_NEEDS.size()]
	return title if title.begins_with("back") else "enter " + title


func interact(_by: Node = null) -> void:
	if locked():
		if _nope_t <= 0.0:
			_nope_t = 0.8
			var fx := get_node_or_null("/root/Fx")
			if fx != null:
				fx.call("shake", 0.15)
		return
	if _armed > 0.0 or _used:
		return
	var tr := get_node_or_null("/root/Transition")
	if tr != null and bool(tr.call("busy")):
		return
	_used = true
	entered_door.emit(target_mode)
