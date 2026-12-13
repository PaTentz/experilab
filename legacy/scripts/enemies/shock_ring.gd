class_name ShockRing
extends Node3D
## Ground shockwave: an expanding ring that hurts the player once if they are
## standing in its band. Jump (or be on something higher) to let it pass under you.

var speed := 15.0
var max_radius := 45.0
var height := 0.6               ## clear it by having your feet higher than this above the ring's origin
var ring_below := 0.75          ## a player more than this BELOW the ring's floor (on a lower level) is safe
var spare_rising := true       ## never hit a player who is moving up (already jumped)
var width := 1.0
var damage := 20.0
var color := Color(1.0, 0.3, 0.55)
var label := "boss shockwave"   ## what hit the player, for the recording

var radius := 0.5
## Online: a copy of the fight runner's ring (it hurts nobody here; theirs does).
var cosmetic := false
var net_id := 0
var _hit: Array = []      ## who it already hit (once each)
var _passed: Array = []   ## who it already went past
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("hazards")
	var band := CylinderMesh.new()   # open-ended wall, 1 m radius, 1 m tall
	band.top_radius = 1.0
	band.bottom_radius = 1.0
	band.height = 1.0
	band.cap_top = false
	band.cap_bottom = false
	band.radial_segments = 64
	band.rings = 1
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = color
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh = MeshInstance3D.new()
	_mesh.mesh = band
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_apply()


func _physics_process(delta: float) -> void:
	radius += speed * delta
	if radius >= max_radius:
		queue_free()
		return
	_apply()
	if cosmetic:
		return
	var todo := Players.targets().filter(func(p: Node3D) -> bool: return not _hit.has(p))   # (online: friends too)
	if todo.is_empty():
		return
	Combat.zone_ring(global_position, radius - width * 0.5 - 0.4, radius + width * 0.5 + 0.4, global_position.y - ring_below, global_position.y + height)
	for player: Node3D in todo:
		_check_player(player)


func _check_player(player: Node3D) -> void:
	var flat := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z)
	var in_band := absf(flat.length() - radius) < width * 0.5 + 0.4
	var dy := player.global_position.y - global_position.y
	var low := dy < height and dy > -ring_below   # it rolls along ITS floor: not up in the air, not down a level
	var rising: bool = spare_rising and (player.get("velocity") as Vector3).y > 0.5
	if in_band and low and not rising:
		_hit.append(player)
		player.call("take_hit", damage, Vector3(flat.x, 0.0, flat.y).normalized(), label)
	elif not _passed.has(player) and radius > flat.length() + width * 0.5 + 0.4:
		_passed.append(player)   # it went past you without a hit
		if player is Player:
			Telemetry.log_event("ring_dodged", {"jumped": not (player as Player).is_on_floor()})


func _apply() -> void:
	_mesh.scale = Vector3(radius, height, radius)
	_mesh.position.y = height * 0.5
	_mat.albedo_color.a = clampf(1.0 - radius / max_radius, 0.15, 0.9)
