class_name ShrikeFlare
extends Node3D
## SHRIKE's flare: lobbed in an arc to where it thinks you hide. It lands sputtering red
## (the tell), bursts after `fuse` seconds (damage round it), then burns on for a while,
## lighting the spot up: while it burns, anyone near it is easy to see.

var velocity := Vector3.ZERO
var fuse := 0.9
var damage := 18.0
var radius := 3.5
var burn := 5.0                   ## seconds it lights the spot after the burst
var light_radius := 9.0
var landed := false
var burst := false
var _t := 0.0
var _light: OmniLight3D
var _core: MeshInstance3D
var _ring: MeshInstance3D


func _ready() -> void:
	add_to_group("shrike_flares")
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	_core.mesh = sm
	_core.material_override = Fx.unshaded(Color(1.0, 0.35, 0.25))
	add_child(_core)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.3, 0.2)
	_light.omni_range = 4.0
	_light.light_energy = 1.5
	add_child(_light)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.15
	tm.outer_radius = radius
	tm.rings = 32
	_ring.mesh = tm
	_ring.material_override = Fx.fading(Color(1.0, 0.2, 0.15, 0.5))
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _physics_process(delta: float) -> void:
	_t += delta
	if not landed:
		velocity.y -= 22.0 * delta
		var to := global_position + velocity * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, to)
		q.collision_mask = 1
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and not (hit["collider"] is Player):
			global_position = hit["position"] + (hit["normal"] as Vector3) * 0.15
			landed = true
			_t = 0.0
			_ring.visible = true
			_ring.global_rotation = Vector3.ZERO
			Sfx.play("flare", global_position)
		else:
			global_position = to
		if _t > 6.0:
			queue_free()
		return
	if not burst:
		var k := _t / fuse
		_light.light_energy = 1.5 + 2.5 * k + sin(_t * 40.0) * 0.8
		_light.omni_range = 4.0 + 3.0 * k
		_ring.scale = Vector3.ONE * (0.6 + 0.4 * k)
		if _t >= fuse:
			_burst()
		return
	# burning: a steady bright red light that fades at the end
	_light.light_energy = 5.0 * clampf((burn - _t) / 1.0, 0.0, 1.0) + sin(_t * 23.0) * 0.4
	if _t >= burn:
		queue_free()


func _burst() -> void:
	burst = true
	_t = 0.0
	_ring.visible = false
	_light.omni_range = light_radius
	Fx.shockwave(global_position + Vector3.UP * 0.1, radius, Color(1.0, 0.3, 0.2))
	Fx.kill_burst(global_position, Color(1.0, 0.45, 0.25), [Color(1.0, 0.3, 0.15), Color(1.0, 0.6, 0.2), Color(1.0, 0.9, 0.5)])   # sparks, not confetti
	Sfx.play("boss_shot", global_position, 1.2, 0.5)
	for p: Node3D in Players.targets():
		if p.global_position.distance_to(global_position) < radius + 0.4:
			p.take_hit(damage, (p.global_position - global_position).normalized(), "shrike flare")


## Is p lit up by this flare (burning or about to burst)?
func lights(p: Vector3) -> bool:
	return landed and p.distance_to(global_position) < (light_radius if burst else 5.0)


## Online: what the friends' games need to build their copy of this flare (NetLook props).
func net_spawn() -> Dictionary:
	return {radius = radius}


## Online: a friend's copy. It sleeps there; the runner's flare does the burning.
static func net_make(_o: Node3D, d: Dictionary) -> Node3D:
	var f := ShrikeFlare.new()
	f.radius = clampf(float(d.get("radius", 3.5)), 0.5, 20.0)
	return f
