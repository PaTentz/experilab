class_name Lancer
extends Critter
## Sniper: stands on high ground, draws a laser on you that thickens while it charges.
## Just before it fires the aim LOCKS (the beam stops following you): sidestep or dash
## then and it misses. Breaking line of sight cancels the shot. Rail it back from range.

@export_group("Sniper")
@export var charge_time := 1.5          ## seconds the sniper's laser stays on you before it fires
@export var lock_time := 0.3            ## for the last this-many seconds of the charge, its aim freezes, so moving dodges the shot
@export var damage := 30.0   ## damage of a sniper shot
@export var cooldown := 2.2   ## seconds between shots
@export var shot_range := 140.0   ## it only shoots when you're within this many metres
@export var lose_sight_grace := 0.4     ## it keeps charging for this many seconds after you duck out of sight

enum S { IDLE, CHARGE, COOL }
var state := S.IDLE
var _t := 0.0
var _aim := Vector3.ZERO
var _unseen := 0.0
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D


func _init() -> void:
	kind = "lancer"
	coins = 3
	color = Color(0.62, 0.38, 1.0)
	body_radius = 0.42
	body_height = 2.3
	head_height = 1.85
	max_health = 22.0
	aggro_range = 80.0
	forget_range = 100.0


func _ready() -> void:
	super._ready()
	_beam = MeshInstance3D.new()
	_beam.mesh = Shapes.box(Vector3.ONE)   # (its material fades per lancer: its own)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.albedo_color = Color(1.0, 0.2, 0.35, 0.6)
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)


func _think(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	_t -= delta
	match state:
		S.IDLE:
			_beam.visible = false
			tell(0.0)
			if aggro:
				face(player.global_position, delta, 4.0)
				if sees:
					state = S.CHARGE
					_t = charge_time
					_unseen = 0.0
		S.CHARGE:
			face(player.global_position, delta, 8.0)
			_unseen = 0.0 if sees else _unseen + delta
			if _unseen > lose_sight_grace or not aggro:
				state = S.COOL
				_t = cooldown * 0.5
				_beam.visible = false
				return
			if _t > lock_time:
				_aim = player_chest()
			var k := 1.0 - clampf(_t / charge_time, 0.0, 1.0)
			tell(k)
			_draw_beam(_aim, 0.02 + k * 0.06, Color(1.0, 0.2, 0.35, 0.25 + k * 0.5) if _t > lock_time else Color(1.0, 1.0, 1.0, 0.9))
			if _t <= 0.0:
				_fire()
				state = S.COOL
				_t = cooldown
		S.COOL:
			tell(0.0)
			if _t < cooldown - 0.12:
				_beam.visible = false
			if _t <= 0.0:
				state = S.IDLE


func _fire() -> void:
	var from := eye_pos()
	var dir := (_aim - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * shot_range)
	q.collision_mask = 1 | 4
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := from + dir * shot_range
	if not hit.is_empty():
		end = hit["position"]
		if hit["collider"] == player:
			player.call("take_hit", damage, dir, "sniper")
		else:
			Fx.impact(end, Color(1.0, 0.4, 0.5), 1.6)
	_draw_beam(end, 0.14, Color(1.0, 0.9, 0.95, 1.0), true)
	Fx.shake(0.12)


func _draw_beam(to: Vector3, width: float, c: Color, exact := false) -> void:
	var from := eye_pos()
	var end := to
	if not exact:   # stop the laser at the first wall, like the shot would
		var q := PhysicsRayQueryParameters3D.create(from, from + (to - from).normalized() * shot_range)
		q.collision_mask = 1 | 4
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			end = hit["position"]
	var length := from.distance_to(end)
	if length < 0.1:
		return
	_beam.visible = true
	_beam_mat.albedo_color = c
	var mid := (from + end) * 0.5
	var bas := Basis.looking_at((end - from).normalized(), Vector3.UP if absf((end - from).normalized().y) < 0.99 else Vector3.RIGHT)
	_beam.global_transform = Transform3D(Basis(bas.x * width, bas.y * width, bas.z * length), mid)   # local scale: thin, long


func _on_death() -> void:
	state = S.IDLE
	_beam.visible = false
	tell(0.0)


## Its beam (aim line or shot) for friends' copies: shown?, then where it is and its colour.
func net_extra() -> PackedFloat32Array:
	if not _beam.visible:
		return PackedFloat32Array([0.0])
	var t := _beam.global_transform
	var c := _beam_mat.albedo_color
	return PackedFloat32Array([1.0, t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.x.y, t.basis.x.z,
		t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, c.r, c.g, c.b, c.a])


func net_show(extra: PackedFloat32Array) -> void:
	if extra.size() < 17 or extra[0] < 0.5:
		_beam.visible = false
		return
	_beam.visible = true
	_beam.global_transform = Transform3D(Basis(Vector3(extra[4], extra[5], extra[6]), Vector3(extra[7], extra[8], extra[9]),
		Vector3(extra[10], extra[11], extra[12])), Vector3(extra[1], extra[2], extra[3]))
	_beam_mat.albedo_color = Color(extra[13], extra[14], extra[15], extra[16])


## Staggered (a hook punch): the beam goes out; it has to charge up from nothing again.
func _on_stagger() -> void:
	state = S.IDLE
	_t = 0.0
	_beam.visible = false
