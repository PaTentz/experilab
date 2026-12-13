extends Greybox
## ARGOSY's arena, THE SHOALS: floating rocks over a sea of clouds. No floor, no walls.
##   Perches - eight rocks in a loose ring (r 30-40, from 4 m below the spawn to 15 m above)
##             and four small stepping stones nearer the middle (r 17). Too far apart to
##             jump: you cross on the hook. Every rock hangs a gold hook stone under it,
##             so you can hook back up from below after a fall.
##   Spire   - a narrow rock needle in the middle, top at 26 m. ARGOSY never smashes it.
##   Clouds  - the sea of clouds 14 m below the spawn. Falling in doesn't kill you: it
##             burns (damage) and throws you back up toward the nearest rock.
##   Lifts   - four updrafts rising out of the clouds between the rocks.
## ARGOSY drives the rest: smash(i) breaks a rock it dives on (it's gone for the fight),
## strike(i) calls lightning on one (phase 2), set_storm() raises the clouds and swallows
## the two low rocks (phase 2), breach_warn() marks the clouds where it will burst up.
## Sizes: perches r 17-40, spire r 3, ARGOSY circles at r ~58, the sky haze hides r 200+.

const SEA_Y := -14.0          ## the clouds' surface at the start
const STORM_Y := -5.0         ## where the clouds rise to in the storm (phase 2)
const SPIRE_TOP := 26.0
const SPIRE_HALF := 2.2
const CLOUD_DAMAGE := 12.0
const CLOUD_UP := 26.0        ## upward speed (m/s) the clouds throw you back up with

## [angle (deg), radius, top height, half width]. The first is where you start.
const PERCHES := [
	[0.0, 30.0, 0.0, 5.5], [45.0, 37.0, 7.0, 4.0], [90.0, 31.0, -4.0, 4.5], [135.0, 40.0, 11.0, 3.5],
	[180.0, 33.0, 2.0, 5.0], [225.0, 39.0, 15.0, 3.5], [270.0, 31.0, -3.0, 4.5], [315.0, 37.0, 6.0, 4.0],
	[22.5, 17.0, 9.0, 2.5], [112.5, 18.0, 4.0, 2.5], [202.5, 17.0, 13.0, 2.5], [292.5, 18.0, 5.0, 2.5],
]
const LIFTS := [67.5, 157.5, 247.5, 337.5]   ## updraft angles (r 24)
const LIFT_R := 24.0
const LIFT_TOP := 12.0

## Each perch: {body, top (centre of its top face), half, alive, spire, meshes, mat}
var perches: Array[Dictionary] = []
var sea_y := SEA_Y
var storm := 0.0                 ## 0 = clear, 1 = full storm (the clouds' look)
var burns := 0                   ## times the clouds threw you back up (tests)

var _sea: MeshInstance3D
var _sea_low: MeshInstance3D
var _sea_mat: ShaderMaterial
var _low_mat: ShaderMaterial
var _cd := 0.0
var _flash := 0.0
var _warn := {}                  ## perch index -> seconds of warning left (a smash or strike coming)
var _rock: StandardMaterial3D
var _top: StandardMaterial3D
var _crystal: StandardMaterial3D
var _breach: MeshInstance3D
var _breach_t := 0.0

const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 top_col: source_color = vec3(0.17, 0.44, 0.36);    // (moonlit teal: the Drift's sky over it)
uniform vec3 low_col: source_color = vec3(0.03, 0.12, 0.1);
uniform vec3 storm_top: source_color = vec3(0.34, 0.06, 0.12);  // (the storm turns it crimson)
uniform vec3 storm_low: source_color = vec3(0.07, 0.01, 0.03);
uniform float storm = 0.0;
uniform float flash = 0.0;
uniform float speed = 0.012;
uniform float scale = 0.022;
uniform float dim = 1.0;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz * scale + vec2(TIME * speed, TIME * speed * 0.6);
	float n = fbm(p) * 0.65 + fbm(p * 2.7 - vec2(TIME * speed * 1.7)) * 0.35;
	vec3 clear = mix(low_col, top_col, smoothstep(0.32, 0.72, n));
	vec3 dark = mix(storm_low, storm_top, smoothstep(0.3, 0.75, n));
	vec3 c = mix(clear, dark, storm);
	c += vec3(0.75, 0.82, 1.0) * flash * smoothstep(0.35, 0.8, n);
	ALBEDO = c * dim;
}
"""


func _build() -> void:
	add_to_group("shoals")
	spawn = Vector3(0, 0.1, 30)
	spawn_yaw = 0.0
	_rock = (BLOCK as StandardMaterial3D).duplicate() as StandardMaterial3D
	_top = (PLATFORM as StandardMaterial3D).duplicate() as StandardMaterial3D
	_crystal = Fx.unshaded(Color(0.55, 0.95, 1.0))
	for i in PERCHES.size():
		var d: Array = PERCHES[i]
		var a := deg_to_rad(float(d[0]))
		var top := Vector3(sin(a) * float(d[1]), float(d[2]), cos(a) * float(d[1]))
		_perch(i, top, float(d[3]), false)
	_perch(PERCHES.size(), Vector3(0, SPIRE_TOP, 0), SPIRE_HALF, true)
	for a_deg: float in LIFTS:
		var a := deg_to_rad(a_deg)
		var u := Updraft.new()
		u.height = LIFT_TOP + 30.0
		u.radius = 1.8
		add_child(u)
		u.position = Vector3(sin(a) * LIFT_R, -30.0, cos(a) * LIFT_R)
	_build_sea()
	_build_horizon()
	_build_breach_mark()
	Look.use_fog(self)   # the far rocks melt into the sky


# ---------------------------------------------------------------- rocks

## One floating rock: a flat top you stand on, a craggy underside that narrows down to a
## gold hook stone. Its own body, so it can break alone.
func _perch(i: int, top: Vector3, half: float, spire: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "Spire" if spire else "Perch%d" % i
	add_child(body)
	body.position = top
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + i * 31
	var meshes: Array[MeshInstance3D] = []
	# [half width, height] of each layer, top to bottom
	var layers: Array = [[half, 1.2]]
	if spire:
		layers.append_array([[half * 0.75, 9.0], [half * 0.9, 12.0], [half * 1.05, 16.0], [half * 0.8, 14.0], [half * 0.5, 10.0]])
	else:
		layers.append_array([[half * 0.86, 2.4], [half * 0.62, 2.8], [half * 0.38, 3.2]])
	var y := 0.0
	for k in layers.size():
		var w: float = layers[k][0]
		var h: float = layers[k][1]
		var yaw := 0.0 if k == 0 else rng.randf_range(-0.6, 0.6)
		var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(rng.randf_range(-0.3, 0.3) * float(k > 0), y - h * 0.5, rng.randf_range(-0.3, 0.3) * float(k > 0)))
		meshes.append(_rock_box(body, xf, Vector3(w * 2.0, h, w * 2.0), _top if k == 0 else _rock))
		y -= h
	# the hook stone at the bottom (gold: hook here from below)
	var hs := 0.9 if not spire else 1.4
	meshes.append(_rock_box(body, Transform3D(Basis(Vector3(1, 1, 0).normalized(), 0.6), Vector3(0, y - hs * 0.5, 0)), Vector3.ONE * hs * 2.0, hook_mat))
	hook_points.append(top + Vector3(0, y - hs * 0.5, 0))
	if spire:   # a gold band near the top, to swing from
		meshes.append(_rock_box(body, Transform3D(Basis(), Vector3(0, -6.0, 0)), Vector3(half * 1.9, 0.7, half * 1.9), hook_mat))
		hook_points.append(top + Vector3(0, -6.0, 0))
	# glowing crystals growing out of the top (looks only)
	for c in (2 if not spire else 1):
		var cr := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.35, rng.randf_range(0.8, 1.6), 0.35)
		cr.mesh = pm
		cr.material_override = _crystal
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var edge := half - 0.5
		cr.position = Vector3(rng.randf_range(-edge, edge), pm.size.y * 0.4, edge * (1.0 if c == 0 else -1.0))
		cr.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf(), rng.randf_range(-0.3, 0.3))
		body.add_child(cr)
		meshes.append(cr)
	perches.append({"body": body, "top": top, "half": half, "alive": true, "spire": spire, "meshes": meshes})


func _rock_box(body: StaticBody3D, xf: Transform3D, size: Vector3, mat: Material) -> MeshInstance3D:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = xf
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = xf
	body.add_child(mi)
	return mi


## The rock you're standing on (index), or -1. Its top face, give or take.
func perch_under(p: Vector3) -> int:
	for i in perches.size():
		var pr: Dictionary = perches[i]
		if not pr["alive"]:
			continue
		var t: Vector3 = pr["top"]
		var h: float = pr["half"] + 0.6
		if absf(p.x - t.x) <= h and absf(p.z - t.z) <= h and p.y > t.y - 0.6 and p.y < t.y + 3.0:
			return i
	return -1


## Which rock this body is (index), or -1.
func perch_of(body: Object) -> int:
	for i in perches.size():
		if perches[i]["body"] == body and perches[i]["alive"]:
			return i
	return -1


## The live rock nearest to p (by its top), or -1.
func nearest_perch(p: Vector3, skip_spire := false) -> int:
	var best := -1
	var bd := INF
	for i in perches.size():
		var pr: Dictionary = perches[i]
		if not pr["alive"] or (skip_spire and pr["spire"]):
			continue
		var d := (pr["top"] as Vector3).distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best


func alive_count() -> int:
	return perches.filter(func(pr: Dictionary) -> bool: return pr["alive"] and not pr["spire"]).size()


## A rock pulses red: something is coming for it (a dive, lightning).
func warn(i: int, time: float, color := Color(1.0, 0.25, 0.2)) -> void:
	if i < 0 or not perches[i]["alive"]:
		return
	_warn[i] = time
	var mat := (_top.duplicate() as StandardMaterial3D)
	mat.emission_enabled = true
	mat.emission = color
	(perches[i]["meshes"][0] as MeshInstance3D).material_override = mat


func _unwarn(i: int) -> void:
	_warn.erase(i)
	if perches[i]["alive"]:
		(perches[i]["meshes"][0] as MeshInstance3D).material_override = _top


## ARGOSY dived through it: the rock breaks apart and falls into the clouds (for good).
func smash(i: int) -> void:
	if i < 0 or not perches[i]["alive"] or perches[i]["spire"]:
		return
	var pr: Dictionary = perches[i]
	pr["alive"] = false
	_unwarn(i)
	var body: StaticBody3D = pr["body"]
	for c in body.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	Fx.kill_burst(pr["top"], Color(0.85, 0.75, 0.6))
	Fx.shockwave(pr["top"] + Vector3.UP * 0.1, (pr["half"] as float) + 5.0, Color(1.0, 0.8, 0.5))
	Fx.shake(0.6)
	# the pieces tumble apart and sink
	for mi: MeshInstance3D in pr["meshes"]:
		var spin := Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
		var out := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * randf_range(2.0, 6.0)
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "position", mi.position + out + Vector3.DOWN * 30.0, 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(mi, "rotation", mi.rotation + spin, 2.2)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.4, 2.2)
	get_tree().create_timer(2.3, false).timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.visible = false)


## Is the player on this rock, or hanging on a rope hooked to it?
func player_on(i: int, p: Player) -> bool:
	if p == null or i < 0:
		return false
	if perch_under(p.global_position) == i:
		return true
	var g := p.grapple
	if g != null and g.state == Grapple.HOOKED:
		var pr: Dictionary = perches[i]
		var t: Vector3 = pr["top"]
		var h: float = pr["half"] + 1.0
		return absf(g.anchor.x - t.x) <= h and absf(g.anchor.z - t.z) <= h and g.anchor.y < t.y + 1.0
	return false


## Lightning on a rock: it flickers blue for `time`, then a bolt hits it. You take
## `damage` if you're on it or on a rope hooked to it then.
func strike(i: int, time: float, damage: float) -> void:
	if i < 0 or not perches[i]["alive"]:
		return
	warn(i, time, Color(0.45, 0.7, 1.0))
	Skies.flare(Color(0.45, 0.6, 1.0), time, 0.8, true)   # (the sky builds as the rock crackles, and flashes with the bolt)
	var t: Vector3 = perches[i]["top"]
	var crackle := OmniLight3D.new()
	crackle.light_color = Color(0.55, 0.75, 1.0)
	crackle.omni_range = 9.0
	add_child(crackle)
	crackle.global_position = t + Vector3.UP * 2.0
	var tw := crackle.create_tween().set_loops(int(time / 0.12))
	tw.tween_property(crackle, "light_energy", 3.0, 0.04)
	tw.tween_property(crackle, "light_energy", 0.2, 0.08)
	get_tree().create_timer(time, false).timeout.connect(func() -> void:
		crackle.queue_free()
		if not perches[i]["alive"]:
			return
		_unwarn(i)
		_bolt(t)
		for p: Player in Players.all():
			if player_on(i, p):
				p.take_hit(damage, Vector3.UP, "argosy lightning")
				if p.grapple != null and p.grapple.state == Grapple.HOOKED:
					p.grapple.release()
				p.launch(Vector3(p.velocity.x, 7.0, p.velocity.z)))


## A bolt of lightning from the sky down to `at`: a bright column, a flash on the clouds.
func _bolt(at: Vector3) -> void:
	var col := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 90.0, 0.5)
	col.mesh = bm
	var m := Fx.unshaded(Color(0.85, 0.92, 1.0))
	col.material_override = m
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(col)
	col.global_position = at + Vector3.UP * 45.0
	col.rotation = Vector3(randf_range(-0.04, 0.04), 0.0, randf_range(-0.04, 0.04))
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.85, 1.0)
	light.light_energy = 6.0
	light.omni_range = 30.0
	add_child(light)
	light.global_position = at + Vector3.UP * 4.0
	var tw := create_tween().set_parallel()
	tw.tween_property(col, "scale", Vector3(0.1, 1.0, 0.1), 0.25)
	tw.tween_property(light, "light_energy", 0.0, 0.3)
	tw.chain().tween_callback(func() -> void:
		col.queue_free()
		light.queue_free())
	Fx.kill_burst(at + Vector3.UP * 0.3, Color(0.6, 0.85, 1.0))
	Fx.shake(0.35)
	_flash = 1.0
	Sfx.play("thunder", at)


# ---------------------------------------------------------------- the clouds

func _build_sea() -> void:
	var sh := Shader.new()
	sh.code = CLOUD_SHADER
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = sh
	_sea = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	_sea.mesh = pm
	_sea.material_override = _sea_mat
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sea)
	# a second, darker layer below: the clouds have depth when you look down through gaps
	_low_mat = _sea_mat.duplicate() as ShaderMaterial
	_low_mat.set_shader_parameter("dim", 0.72)
	_low_mat.set_shader_parameter("scale", 0.012)
	_low_mat.set_shader_parameter("speed", -0.008)
	_sea_low = MeshInstance3D.new()
	_sea_low.mesh = pm
	_sea_low.material_override = _low_mat
	_sea_low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sea_low)
	_place_sea()


func _place_sea() -> void:
	_sea.position = Vector3(0, sea_y, 0)
	_sea_low.position = Vector3(0, sea_y - 7.0, 0)


## The storm (phase 2): the clouds darken and rise to STORM_Y over `time` seconds; the
## rocks whose tops would end up in them sink away first.
func set_storm(on: bool, time := 5.0) -> void:
	var to := STORM_Y if on else SEA_Y
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "sea_y", to, time).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "storm", 1.0 if on else 0.0, time)
	if not on:
		return
	for i in perches.size():
		var pr: Dictionary = perches[i]
		if pr["alive"] and not pr["spire"] and (pr["top"] as Vector3).y < STORM_Y + 2.5:
			_sink(i, time)


## The clouds swallow a rock: it sinks slowly, then it's gone.
func _sink(i: int, time: float) -> void:
	var pr: Dictionary = perches[i]
	var body: StaticBody3D = pr["body"]
	warn(i, time * 0.5, Color(0.5, 0.5, 0.8))
	var tw := body.create_tween()
	tw.tween_interval(time * 0.5)
	tw.tween_callback(func() -> void:
		pr["alive"] = false
		_unwarn(i)
		for c in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", true))
	tw.tween_property(body, "position:y", body.position.y - 20.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: body.visible = false)


func _physics_process(delta: float) -> void:
	_place_sea()
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_sea_mat.set_shader_parameter("storm", storm)
	_sea_mat.set_shader_parameter("flash", _flash)
	_low_mat.set_shader_parameter("storm", storm)
	for i: int in _warn.keys():
		_warn[i] = float(_warn[i]) - delta
		var m := (perches[i]["meshes"][0] as MeshInstance3D).material_override as StandardMaterial3D
		if m != _top:
			m.emission_energy_multiplier = 0.4 + 0.5 * sin(Time.get_ticks_msec() * 0.025)
		if float(_warn[i]) <= 0.0:
			_unwarn(i)
	if _breach_t > 0.0:
		_breach_t -= delta
		_breach.position.y = sea_y + 0.15
		var k := 1.0 - _breach_t / maxf(_breach.get_meta("time", 1.0), 0.01)
		_breach.scale = Vector3.ONE * lerpf(0.4, 1.0, k) * (1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.03))
		_breach.visible = _breach_t > 0.0
	_cd -= delta
	if _cd > 0.0:
		return
	for p: Player in Players.all():
		if p.global_position.y <= sea_y:
			_cd = 0.5
			_cloud_burn(p)


## In the clouds: it burns, and throws you back up toward the nearest rock.
func _cloud_burn(p: Player) -> void:
	burns += 1
	var boss := get_tree().get_first_node_in_group("boss") as BossBase
	var hurt := boss == null or not boss.health.is_dead
	if hurt:
		p.take_hit(CLOUD_DAMAGE, Vector3.UP, "clouds")
	if p.grapple != null and p.grapple.state == Grapple.HOOKED:
		p.grapple.release()
	var to := Vector3.ZERO
	var n := nearest_perch(p.global_position, true)
	if n >= 0:
		to = (perches[n]["top"] as Vector3) - p.global_position
		to.y = 0.0
		to = to.limit_length(to.length() / 1.8).limit_length(13.0)
	p.launch(Vector3(to.x, CLOUD_UP, to.z))
	p.refresh_air()
	Fx.kill_burst(p.global_position, Color(0.8, 0.85, 1.0))
	Sfx.play("gust", p.global_position)


## A glowing ring on the clouds where ARGOSY is about to burst up (phase 3).
func breach_warn(at: Vector3, time: float) -> void:
	_breach.position = Vector3(at.x, sea_y + 0.15, at.z)
	_breach.set_meta("time", time)
	_breach_t = time
	_breach.visible = true


func _build_breach_mark() -> void:
	_breach = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 6.5
	tm.outer_radius = 8.0
	tm.rings = 48
	_breach.mesh = tm
	_breach.material_override = Fx.unshaded(Color(1.0, 0.45, 0.3))
	_breach.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_breach.visible = false
	add_child(_breach)


# ---------------------------------------------------------------- the horizon

## Far rock needles all round (looks only): the haze fades them, so the sky has depth.
func _build_horizon() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := CylinderMesh.new()   # tapering needles
	bm.top_radius = 0.2
	bm.bottom_radius = 0.55
	bm.height = 1.0
	bm.radial_segments = 6
	bm.rings = 1
	mm.mesh = bm
	mm.instance_count = 46
	for i in mm.instance_count:
		var a := TAU * i / mm.instance_count + rng.randf_range(-0.05, 0.05)
		var r := rng.randf_range(150.0, 280.0)
		var h := rng.randf_range(30.0, 110.0)
		var w := rng.randf_range(6.0, 18.0)
		var top := rng.randf_range(-10.0, 45.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w * rng.randf_range(0.6, 1.0)))
		mm.set_instance_transform(i, Transform3D(b, Vector3(sin(a) * r, top - h * 0.5, cos(a) * r)))
	var far := StandardMaterial3D.new()   # plain, dark teal-grey: far rock, no grid (melts into the Drift's haze)
	far.albedo_color = Color(0.14, 0.22, 0.22)
	far.roughness = 1.0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = far
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
