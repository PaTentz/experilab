class_name SkyWindow
extends RefCounted
## Windows into other worlds: a surface that shows a world's sky as if you looked through it
## (sky_window.gdshader, the same drawing as the sky itself). The hub's boss doors show the
## world behind them; a beaten boss's world shows calm (as its sky is once cleared).

const SHADER := preload("res://assets/shaders/sky_window.gdshader")


## A material showing `look` with its moon toward `moon_dir` (in the surface's own space), a thin `rim` glow
## in the edge colour, calm if `cleared`. Follows the sky detail setting (Skies.detail).
static func material(look: SkyLook, moon_dir: Vector3, rim: Color, cleared := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var v := look.values()
	if cleared:
		var c := SkyFight.calm(Skies.cleared_calm)
		for k: String in c:
			v[k] = v[k] * float(c[k])
	v["veins"] *= Skies.veins_scale * float(Skies.detail == 2)
	v["aurora"] *= float(Skies.detail == 2)
	v["cloud_sea"] *= float(Skies.detail == 2)
	v["stars"] *= Skies.stars_scale * float(Skies.detail >= 1)
	v["skyline"] = 0.0   # (a window shows the sky above, not that world's far city)
	v["moon"] *= Skies.moon_scale
	for k: String in SkyLook.SHADER_KEYS:
		m.set_shader_parameter(k, v[k])
	m.set_shader_parameter("noise", Skies.noise())
	m.set_shader_parameter("speed", float(v["speed"]) * Skies.speed_scale)
	m.set_shader_parameter("seed", Vector2(look.resource_path.hash() % 997, 13.0) * 0.05)
	m.set_shader_parameter("moon_dir", moon_dir.normalized())
	m.set_shader_parameter("rim_color", rim)
	return m
