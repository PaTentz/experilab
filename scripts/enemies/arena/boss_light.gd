class_name BossLight
extends OmniLight3D
## A light that falls only on a boss, from over your shoulder, so he stays the palest thing in a dark place (WallCuts, PitRoom). How bright it
## is (light_energy) is up to whoever made it.

const OVER_YOU := 5.0   ## metres over your eyes


## One for this boss, that reaches this far (metres): his meshes are on one more layer, and it lights only that one.
static func made_for(f: Fighter, reach: float) -> BossLight:
	for m: VisualInstance3D in f.find_children("*", "VisualInstance3D", true, false):
		if not m is Light3D:
			m.layers |= Layers.BOSS_LIGHT
	var l := BossLight.new()
	l.name = "OnTheBoss"
	l.light_cull_mask = Layers.BOSS_LIGHT
	l.light_color = Color(0.86, 0.9, 1.0)
	l.light_specular = 0.2
	l.light_energy = 0.0
	l.omni_range = reach
	l.omni_attenuation = 0.3   # (about as bright all over the place)
	l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return l


## Over your shoulder, now. False: nobody looks.
func follow() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	global_position = cam.global_position + Vector3.UP * OVER_YOU
	return true
