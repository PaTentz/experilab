class_name DizzyStars
extends Node3D
## Little gold stars circling a head: something is stunned or staggered. One look for
## everything (bosses when stunned, enemies when a hook punch staggers them).
##   var s := DizzyStars.make(1.5, 0.38)   # ring radius, star size (metres)
##   head.add_child(s); then s.spin(delta) every frame it shows


static func make(radius := 1.5, star := 0.38) -> DizzyStars:
	var s := DizzyStars.new()
	s.name = "Stars"
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.9, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.1)
	m.emission_energy_multiplier = 2.0
	var box := BoxMesh.new()
	box.size = Vector3.ONE * star
	for i in 4:
		var one := Node3D.new()   # two crossed cubes = a sparkly star
		var a := TAU * i / 4.0
		one.position = Vector3(cos(a), 0.0, sin(a)) * radius
		for r: float in [0.0, PI / 4.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation.z = r
			one.add_child(mi)
		s.add_child(one)
	return s


## Round they go (and each one tumbles).
func spin(delta: float) -> void:
	rotation.y += delta * 5.0
	for one: Node3D in get_children():
		one.rotation += Vector3(delta * 4.0, delta * 6.0, delta * 5.0)
