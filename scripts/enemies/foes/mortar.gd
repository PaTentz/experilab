class_name Mortar
extends Critter
## Mortar: a squat gun that sits up high and lobs shells in slow arcs at where you're
## going. A red circle on the ground shows each landing spot: keep moving, or get under
## a roof. It can't hit what's right next to it (it shuffles away when you get close),
## so the answer is to close in: grapple up to its perch, then punch it, shoot it,
## slam it.

@export_group("Mortar")
@export var fire_interval := 2.6   ## seconds between shells
@export var windup := 0.6   ## seconds its barrel glows before each shell: your warning
@export var flight_time := 1.8   ## seconds a shell is in the air (longer = more time to get out of its circle)
@export var shell_damage := 25.0   ## damage in the middle of the blast (half at the edge)
@export var blast_radius := 3.5   ## how wide the blast is, in metres (the red circle)
@export var lead := 0.6   ## how much it aims ahead of where you're running (0 = at where you are, 1 = where you'll be when it lands)
@export var spread := 1.0   ## random miss, in metres, so standing still isn't the only thing that gets you hit
@export var min_range := 7.0   ## closer than this (metres) it can't fire at you and shuffles away
@export var max_range := 45.0   ## farther than this (metres) it doesn't fire
@export var memory := 2.0   ## it keeps firing this many seconds after losing sight of you (shells go over walls)

var shells := 0                      ## shells fired (tests)
var _t := 0.0
var _seen_t := 99.0
var _barrel: MeshInstance3D
var _barrel_mat: StandardMaterial3D
var _aim_pitch := 0.9


func _init() -> void:
	kind = "mortar"
	coins = 3
	color = Color(0.85, 0.6, 0.25)
	body_radius = 0.75
	body_height = 1.2
	head_height = 0.95
	max_health = 32.0
	aggro_range = 45.0
	forget_range = 60.0


func _ready() -> void:
	super._ready()
	_t = fire_interval * randf_range(0.4, 1.0)


func _build_visual() -> void:
	super._build_visual()
	_barrel_mat = StandardMaterial3D.new()
	_barrel_mat.albedo_color = Color(0.25, 0.22, 0.2)
	_barrel = MeshInstance3D.new()
	_barrel.mesh = Shapes.cylinder(0.22, 0.3, 1.1)   # (its material glows per mortar: its own)
	_barrel.material_override = _barrel_mat
	_barrel.position = Vector3(0, body_height * 0.85, 0)
	visual.add_child(_barrel)
	_set_pitch(_aim_pitch)


## Tilt the barrel: 0 = straight up, larger = leaning toward where it faces.
func _set_pitch(p: float) -> void:
	_aim_pitch = p
	_barrel.rotation = Vector3(-p, 0, 0)
	_barrel.position = Vector3(0, body_height * 0.85, 0) + Vector3(0, cos(p), -sin(p)) * 0.4


func _think(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	_seen_t = 0.0 if sees else _seen_t + delta
	if not aggro:
		tell(0.0)
		_glow(0.0)
		return
	var to := player.global_position - global_position
	var flat := Vector2(to.x, to.z).length()
	face(player.global_position, delta, 4.0)
	_set_pitch(lerpf(_aim_pitch, clampf(0.25 + flat / 60.0, 0.25, 0.8), 1.0 - exp(-4.0 * delta)))
	if flat < min_range:   # too close to lob at: shuffle away, and start the wind-up over
		var away := -Vector3(to.x, 0, to.z).normalized()
		walk_toward(global_position + away * 3.0, 3.0, delta)
		_t = maxf(_t, windup)
		_glow(0.0)
		return
	if flat > max_range or _seen_t > memory:
		_glow(0.0)
		return
	_t -= delta
	_glow(clampf(1.0 - _t / windup, 0.0, 1.0))
	if _t <= 0.0:
		_t = fire_interval
		_fire()


func _glow(k: float) -> void:
	tell(k * 0.6)
	_barrel_mat.emission_enabled = k > 0.0
	_barrel_mat.emission = MortarShell.COLOR
	_barrel_mat.emission_energy_multiplier = k * 3.0


## Where the shell should land: ahead of you by `lead` of your run during its flight,
## with a little random miss, dropped onto the floor below that point.
func landing_spot() -> Vector3:
	var run: Vector3 = player.get("velocity")
	run.y = 0.0
	var at := player.global_position + run * flight_time * lead
	var miss := Vector2.from_angle(randf() * TAU) * randf() * spread
	at += Vector3(miss.x, 0, miss.y)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 30.0)
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3(at.x, player.global_position.y, at.z)


func _fire() -> void:
	shells += 1
	var target := landing_spot()
	var from := global_position + Vector3.UP * (body_height + 0.6)
	var s := MortarShell.new()
	s.gravity = 20.0
	s.flight_time = flight_time
	s.damage = shell_damage
	s.blast_radius = blast_radius
	s.source = self
	# Reach `target` in flight_time under the shell's gravity.
	s.velocity = (target - from) / flight_time + Vector3.UP * 0.5 * s.gravity * flight_time
	get_tree().current_scene.add_child(s)
	s.global_position = from
	s.mark(target)
	visual.scale = Vector3(1.15, 0.8, 1.15)
	create_tween().tween_property(visual, "scale", Vector3.ONE, 0.2)
	Sfx.play("shotgun", from, 0.5, 0.55)


func _on_death() -> void:
	_glow(0.0)


func net_extra() -> PackedFloat32Array:
	return PackedFloat32Array([_aim_pitch])


func net_show(extra: PackedFloat32Array) -> void:
	if extra.size() >= 1 and absf(extra[0] - _aim_pitch) > 0.001:
		_set_pitch(extra[0])


## Staggered (a hook punch): the shell it was glowing up for is off; a full wait before the next.
func _on_stagger() -> void:
	_t = fire_interval
	_glow(0.0)
