extends Greybox
## SHRIKE's arena, THE STACKS: a container port at night. Rows of shipping containers
## (one or two high) make lanes, cover and ledges; a few are hollow, so you can run through
## them. A control tower stands in the middle (ramps up on two sides, a cabin with low walls,
## a roof to hook). Floodlight masts in the corners, a gantry crane over the yard.
## The crane works during the fight: at phase 2 and 3 it lifts a container and stacks it on
## another (the spot it lands on pulses red first), so the maze changes twice.
## The layout is point-symmetric (x, z) -> (-x, -z): your side and SHRIKE's side match.
## Sizes: the yard is 84 x 84 m inside walls of containers three high (7.8 m). A container is
## 12 x 2.5 m and 2.6 m tall (jump + grab reaches its top; double jump + grab two high).

const HALF := 42.0            ## the walls' inner faces
const H := 2.6                ## one container's height
const WALL_STACK := 3         ## the yard's walls are this many containers high
const TOWER_Y := 6.0          ## the tower's platform
const ROOF_Y := 9.0
const CRANE_Y := 16.0         ## the gantry's beam (underside)
const CRANE_HOME_Z := 30.0

## Containers in the west half: [x0, z0, x1, z1, high, kind]. The east half is the same
## turned half round. kind: "" solid, "tunnel" hollow (open at both ends), "move" the one the
## crane lifts (west at phase 2, east at phase 3), "crate" a short one (a 2.5 m cube).
const WEST := [
	[-38, -31, -26, -28.5, 2, ""],
	[-38, -28.5, -26, -26, 1, ""],
	[-22, -37, -10, -34.5, 1, ""],
	[-15.5, -26, -13, -14, 2, ""],
	[-13, -26, -10.5, -14, 1, ""],
	[-38, -16, -26, -13.5, 1, "tunnel"],
	[-31, -6, -28.5, 6, 2, ""],
	[-28.5, -6, -26, 6, 1, ""],
	[-20, -6, -8, -3.5, 1, "move"],
	[-20, 8, -8, 10.5, 1, ""],
	[-38, 18, -26, 20.5, 1, ""],
	[-38, 20.5, -26, 23, 2, ""],
	[-18, 24, -6, 26.5, 1, "tunnel"],
	[-6, -20, -3.5, -17.5, 1, "crate"],
	[-22.5, -1.5, -20, 1, 1, "crate"],
	[-36, 30, -33.5, 32.5, 1, "crate"],
]
## Where each moving container ends up: on top of the container at this index of WEST.
const MOVE_ONTO := 9

const COLORS := [Color(0.62, 0.2, 0.14), Color(0.16, 0.34, 0.55), Color(0.13, 0.42, 0.4), Color(0.75, 0.55, 0.12), Color(0.42, 0.44, 0.48)]

const CONTAINER_SHADER := """
shader_type spatial;
render_mode diffuse_burley;
uniform vec3 tint : source_color = vec3(0.6, 0.2, 0.1);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = abs(wn);
	// corrugated sides: ribs every 0.3 m, running up the walls
	float coord = n.z > 0.5 ? wp.x : wp.z;
	float rib = 0.5 + 0.5 * sin(coord * 20.94);
	float top = step(0.5, n.y);
	vec3 c = tint * mix(0.78 + 0.22 * rib, 0.92, top);
	// a dark frame round each container (every 2.6 m up), grime toward the bottom
	float e = fract(wp.y / 2.6);
	c *= mix(1.0, 0.5, (1.0 - top) * (step(e, 0.045) + step(0.955, e)));
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.6, e) * (1.0 - top) + top);
	// faded paint streaks
	c *= 0.9 + 0.1 * sin(wp.x * 0.37 + wp.z * 0.23 + sin(wp.y * 1.7));
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.35, top);
	METALLIC = 0.35;
}
"""

var containers: Array[Dictionary] = []   ## {rect: Rect2, y: base, high, kind, body (moving only)}
var tower_top := Vector3(0, TOWER_Y, 0)
var moved := 0                           ## containers the crane has moved (tests)
var crane: AnimatableBody3D
var _trolley: Node3D
var _cable: MeshInstance3D
var _spreader: Node3D
var _mats: Array[ShaderMaterial] = []
var _warn: MeshInstance3D
var _env: Environment
var _env_was: Environment
var _sun_was := {}
var _alarm: Array[OmniLight3D] = []
var _beacons: Array[OmniLight3D] = []
var _busy := false
var _crane_queue: Array = []            ## crane moves waiting for the crane
var _alarm_lamps: Array[MeshInstance3D] = []   ## the red lamps on the walls (lit while the alarm is on)
var power := true                        ## the floodlights are on (phase 2 cuts them)
var _spots: Array[SpotLight3D] = []
var _heads: Array[MeshInstance3D] = []
var _lamps: Array = []                   ## [position, radius]: lamps on their own circuit (tunnels, the cabin)
var _lit_cache := {}


func _build() -> void:
	add_to_group("stacks")
	wants_nav = true   # SHRIKE walks the lanes and jumps onto containers on jump links
	spawn = Vector3(0, 0.1, 36)
	spawn_yaw = 0.0
	for c: Color in COLORS:
		var m := ShaderMaterial.new()
		m.shader = _shader()
		m.set_shader_parameter("tint", c)
		_mats.append(m)
	var asphalt := StandardMaterial3D.new()   # dark wet asphalt: the light pools show on it
	asphalt.albedo_color = Color(0.16, 0.165, 0.175)
	asphalt.roughness = 0.75
	block(-HALF - 2.0, -1, -HALF - 2.0, HALF + 2.0, 0, HALF + 2.0, asphalt)
	_walls()
	var i := 0
	for half: int in 2:
		for d: Array in WEST:
			var s := -1.0 if half == 1 else 1.0   # east = turned half round
			var r := Rect2(Vector2(minf(d[0] * s, d[2] * s), minf(d[1] * s, d[3] * s)), Vector2(absf(d[2] - d[0]), absf(d[3] - d[1])))
			_container(r, 0.0, int(d[4]), String(d[5]), i)
			i += 1
	_tower()
	_masts()
	_crane()
	_markings()
	_skyline()
	_build_warn()
	_rebuild_links()


func _ready() -> void:
	super._ready()
	_night()


func _shader() -> Shader:
	var sh := Shader.new()
	sh.code = CONTAINER_SHADER
	return sh


# ---------------------------------------------------------------- containers

## One container stack on the floor (or on another, at y). Solid ones go into the level's
## geometry; the crane's own one is a body of its own.
func _container(r: Rect2, y: float, high: int, kind: String, i: int) -> void:
	var mat: ShaderMaterial = _mats[(i * 7 + int(r.position.x * 3.0)) % _mats.size()]
	var tall := H * (1 if kind == "crate" else high)
	var entry := {"rect": r, "y": y, "high": high if kind != "crate" else 1, "kind": kind, "body": null}
	if kind == "move":
		var body := AnimatableBody3D.new()
		body.name = "Lifted%d" % containers.size()
		body.sync_to_physics = true
		add_child(body)
		body.position = Vector3(r.get_center().x, y, r.get_center().y)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(r.size.x, H, r.size.y)
		cs.shape = bs
		cs.position.y = H * 0.5
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.material_override = _mats[(containers.size() + 2) % _mats.size()]
		mi.position.y = H * 0.5
		body.add_child(mi)
		_add_doors(body, Vector3(r.size.x, H, r.size.y), Vector3(0, 0, 0))
		body.add_to_group(StringName("nav_src_%d" % get_instance_id()))
		entry["body"] = body
	elif kind == "tunnel":   # hollow: roof, two long walls, open ends
		var along_x := r.size.x > r.size.y
		var t := 0.2
		block(r.position.x, y + tall - t, r.position.y, r.end.x, y + tall, r.end.y, mat)
		if along_x:
			block(r.position.x, y, r.position.y, r.end.x, y + tall - t, r.position.y + t, mat)
			block(r.position.x, y, r.end.y - t, r.end.x, y + tall - t, r.end.y, mat)
		else:
			block(r.position.x, y, r.position.y, r.position.x + t, y + tall - t, r.end.y, mat)
			block(r.end.x - t, y, r.position.y, r.end.x, y + tall - t, r.end.y, mat)
		var lamp := OmniLight3D.new()   # a dim work lamp inside
		lamp.light_color = Color(1.0, 0.75, 0.4)
		lamp.omni_range = 7.0
		lamp.light_energy = 0.9
		lamp.position = Vector3(r.get_center().x, y + tall - 0.5, r.get_center().y)
		add_child(lamp)
		_lamps.append([lamp.position + Vector3.DOWN * 1.2, 4.5])
	else:
		for k in entry["high"]:
			block(r.position.x, y + H * k, r.position.y, r.end.x, y + H * (k + 1), r.end.y, mat if k == 0 else _mats[(i + k * 3) % _mats.size()])
		if kind != "crate":
			_add_doors(self, Vector3(r.size.x, H, r.size.y), Vector3(r.get_center().x, y, r.get_center().y))
	containers.append(entry)


## Door bars on a container's two short ends (looks only).
func _add_doors(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var along_x := size.x > size.z
	var bar := BoxMesh.new()
	bar.size = Vector3(0.06, H - 0.3, 0.06)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.2, 0.22)
	steel.metallic = 0.6
	steel.roughness = 0.4
	for end in [-1.0, 1.0]:
		for k in 4:
			var off := (float(k) - 1.5) * 0.55
			var mi := MeshInstance3D.new()
			mi.mesh = bar
			mi.material_override = steel
			if along_x:
				mi.position = at + Vector3(end * (size.x * 0.5 + 0.03), H * 0.5, off)
			else:
				mi.position = at + Vector3(off, H * 0.5, end * (size.z * 0.5 + 0.03))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


## The top of whatever stands at p (x/z): the highest container surface there, else 0.
func top_at(p: Vector3) -> float:
	var y := 0.0
	for c: Dictionary in containers:
		var r: Rect2 = c["rect"]
		if r.has_point(Vector2(p.x, p.z)):
			y = maxf(y, float(c["y"]) + H * int(c["high"]))
	return y


## Is p (x/z) inside any container (grown by `pad`)?
func blocked(p: Vector3, pad := 0.0) -> bool:
	for c: Dictionary in containers:
		if (c["rect"] as Rect2).grow(pad).has_point(Vector2(p.x, p.z)):
			return true
	if absf(p.x) < 4.5 + pad and absf(p.z) < 4.5 + pad:
		return true
	return false


## Jump links: from the floor beside each container's long side up onto it, and from a
## container's top up to a taller one beside it. Rebuilt when the crane moves one.
func _rebuild_links() -> void:
	for l: NavigationLink3D in jump_links:
		l.queue_free()
	jump_links.clear()
	for c: Dictionary in containers:
		var r: Rect2 = c["rect"]
		var top := float(c["y"]) + H * int(c["high"])
		var mid := r.get_center()
		var along_x := r.size.x >= r.size.y
		var up := Vector3(mid.x, top, mid.y)
		for side in [-1.0, 1.0]:
			var out := Vector2(0, side * (r.size.y * 0.5 + 1.6)) if along_x else Vector2(side * (r.size.x * 0.5 + 1.6), 0)
			var foot := Vector3(mid.x + out.x, 0.0, mid.y + out.y)
			if absf(foot.x) > HALF - 1.5 or absf(foot.z) > HALF - 1.5:
				continue
			var under := top_at(foot)
			if under >= top - 0.1 or (under == 0.0 and blocked(foot, 0.6)):
				continue
			if top - under > H * 1.05 + 0.1:
				continue   # two high from the floor: only from a step beside it
			foot.y = under
			jump_link(foot, up)


# ---------------------------------------------------------------- the yard

## Walls of containers three high all round, the stacks in alternating colours.
func _walls() -> void:
	var n := 0
	for side: int in 4:
		for k in 8:
			var a := -48.0 + k * 12.0
			for lvl in WALL_STACK:
				var m: ShaderMaterial = _mats[(n + lvl * 2) % _mats.size()]
				match side:
					0: block(a, H * lvl, -HALF - 2.5, a + 12.0, H * (lvl + 1), -HALF, m)
					1: block(a, H * lvl, HALF, a + 12.0, H * (lvl + 1), HALF + 2.5, m)
					2: block(-HALF - 2.5, H * lvl, a, -HALF, H * (lvl + 1), a + 12.0, m)
					3: block(HALF, H * lvl, a, HALF + 2.5, H * (lvl + 1), a + 12.0, m)
			n += 1


## The control tower: four legs, a platform at 6 m with low cabin walls (gaps to jump
## through), a roof on posts (hook its edge), ramps up from the east and west.
func _tower() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			block(sx * 4.0 - 0.4, 0, sz * 4.0 - 0.4, sx * 4.0 + 0.4, TOWER_Y, sz * 4.0 + 0.4, WALL)
			block(sx * 4.0 - 0.2, TOWER_Y + 0.5, sz * 4.0 - 0.2, sx * 4.0 + 0.2, ROOF_Y, sz * 4.0 + 0.2, WALL)
	block(-4.5, TOWER_Y - 0.5, -4.5, 4.5, TOWER_Y, 4.5, PLATFORM)
	# cabin: low walls (1.1 m) along the north and south edges, open over the ramps
	block(-4.5, TOWER_Y, -4.5, 2.0, TOWER_Y + 1.1, -4.2, WALL)
	block(-2.0, TOWER_Y, 4.2, 4.5, TOWER_Y + 1.1, 4.5, WALL)
	block(-4.5, ROOF_Y, -4.5, 4.5, ROOF_Y + 0.4, 4.5, hook_mat)
	hook_points.append(Vector3(0, ROOF_Y + 0.4, 0))
	# ramps: east one runs north up to a landing beside the platform; west one is the same turned round
	for s in [1.0, -1.0]:
		ramp(Vector3(6.0 * s, 0.0, 14.0 * s), Vector3(6.0 * s, TOWER_Y, 2.0 * s), 2.4)
		block(minf(4.5 * s, 7.5 * s), TOWER_Y - 0.5, minf(-3.0 * s, 2.0 * s), maxf(4.5 * s, 7.5 * s), TOWER_Y, maxf(-3.0 * s, 2.0 * s), PLATFORM)
	var lamp := OmniLight3D.new()   # the cabin's cold light
	lamp.light_color = Color(0.5, 0.85, 1.0)
	lamp.omni_range = 10.0
	lamp.light_energy = 1.6
	lamp.position = Vector3(0, ROOF_Y - 0.6, 0)
	add_child(lamp)
	_lamps.append([Vector3(0, TOWER_Y + 1.0, 0), 6.0])


## Floodlight masts in the four corners: tall posts (hook their tops), sodium lights
## pointing into the yard. They turn red when the alarm goes (phase 2).
func _masts() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var at := Vector3(sx * (HALF - 1.5), 0, sz * (HALF - 1.5))
			post(at.x, at.z, 18.0, 1.0)
			var head := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.4, 0.6, 0.8)
			head.mesh = bm
			head.material_override = Fx.unshaded(Color(1.0, 0.85, 0.55))
			var inward := Vector3(-sx, 0, -sz).normalized()
			head.position = at + inward * 1.6 + Vector3(0, 18.5, 0)   # on an arm off the mast (the mast would shadow its own light)
			head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var arm := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(0.25, 0.25, 2.0)
			arm.mesh = am
			arm.material_override = hook_mat
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(arm)
			arm.position = at + inward * 0.9 + Vector3(0, 18.5, 0)
			arm.rotation.y = atan2(-at.x, -at.z)
			head.rotation.y = atan2(-at.x, -at.z)
			add_child(head)
			var spot := SpotLight3D.new()
			spot.light_color = Color(1.0, 0.72, 0.38)
			spot.light_energy = 18.0
			spot.spot_range = 85.0
			spot.spot_angle = 34.0
			spot.spot_attenuation = 0.6
			spot.shadow_enabled = true
			add_child(spot)
			spot.global_position = at + inward * 2.2 + Vector3(0, 18.1, 0)
			spot.look_at(Vector3(sx * 16.0, 0.0, sz * 16.0))   # a pool in each quarter, dark lanes between
			_spots.append(spot)
			_heads.append(head)
			var red := OmniLight3D.new()   # the alarm (off until phase 2)
			red.light_color = Color(1.0, 0.15, 0.12)
			red.omni_range = 26.0
			red.light_energy = 0.0
			red.position = at + Vector3(0, 12.0, 0)
			add_child(red)
			_alarm.append(red)
	for mid: Vector3 in [Vector3(0, 7.0, HALF - 1.0), Vector3(0, 7.0, -HALF + 1.0), Vector3(HALF - 1.0, 7.0, 0), Vector3(-HALF + 1.0, 7.0, 0)]:   # alarm lamps on the walls' middles
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		lamp.mesh = sm
		lamp.material_override = Fx.unshaded(Color(0.25, 0.05, 0.05))
		lamp.position = mid
		add_child(lamp)
		_alarm_lamps.append(lamp)
		var r2 := OmniLight3D.new()
		r2.light_color = Color(1.0, 0.15, 0.12)
		r2.omni_range = 24.0
		r2.light_energy = 0.0
		r2.position = mid + (Vector3.ZERO - mid).normalized() * 1.5
		add_child(r2)
		_alarm.append(r2)


## The gantry crane: legs on rails along the east and west walls, a beam across the yard at
## 16 m (hook it), a trolley with a cable and a spreader that grabs containers.
func _crane() -> void:
	crane = AnimatableBody3D.new()
	crane.name = "Crane"
	crane.sync_to_physics = true
	add_child(crane)
	crane.position = Vector3(0, 0, CRANE_HOME_Z)
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color(0.95, 0.68, 0.1)
	yellow.roughness = 0.5
	yellow.metallic = 0.3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.15, 0.18)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_crane_box(Vector3(sx * 40.0, CRANE_Y * 0.5 + 0.5, sz * 3.0), Vector3(1.0, CRANE_Y - 1.0, 1.0), yellow)
		_crane_box(Vector3(sx * 40.0, 0.5, 0), Vector3(1.6, 1.0, 8.0), dark)   # the bogie on the rail
		_crane_box(Vector3(sx * 40.0, CRANE_Y * 0.55, 0), Vector3(0.6, 0.6, 6.0), yellow)   # cross brace
	for sz in [-1.0, 1.0]:
		_crane_box(Vector3(0, CRANE_Y + 0.6, sz * 1.4), Vector3(82.0, 1.2, 0.9), yellow)
	_crane_box(Vector3(-37.0, CRANE_Y + 2.4, 0), Vector3(4.0, 2.4, 3.6), dark)   # the cab
	var cab_light := OmniLight3D.new()
	cab_light.light_color = Color(1.0, 0.3, 0.2)
	cab_light.omni_range = 8.0
	cab_light.light_energy = 1.2
	cab_light.position = Vector3(-37.0, CRANE_Y + 4.0, 0)
	crane.add_child(cab_light)
	_beacons.append(cab_light)
	_trolley = Node3D.new()
	_trolley.name = "Trolley"
	crane.add_child(_trolley)
	_trolley.position = Vector3(20.0, CRANE_Y, 0)
	var tb := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(3.0, 1.0, 3.6)
	tb.mesh = tm
	tb.material_override = dark
	_trolley.add_child(tb)
	_cable = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.08, 1.0, 0.08)
	_cable.mesh = cm
	_cable.material_override = dark
	_trolley.add_child(_cable)
	_spreader = Node3D.new()
	_trolley.add_child(_spreader)
	var sm := BoxMesh.new()
	sm.size = Vector3(12.2, 0.35, 2.6)
	var sp := MeshInstance3D.new()
	sp.mesh = sm
	sp.material_override = yellow
	_spreader.add_child(sp)
	_set_cable(8.0)
	# rails along the walls (looks)
	for sx in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.3, 0.12, HALF * 2.0)
		rail.mesh = rm
		rail.material_override = dark
		rail.position = Vector3(sx * 40.0, 0.06, 0)
		add_child(rail)
	hook_points.append(Vector3(0, CRANE_Y + 1.2, CRANE_HOME_Z))


func _crane_box(at: Vector3, size: Vector3, mat: Material) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = at
	crane.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	crane.add_child(mi)


## The spreader hangs `drop` metres under the trolley.
func _set_cable(drop: float) -> void:
	_cable.scale.y = maxf(drop, 0.1)
	_cable.position.y = -drop * 0.5
	_spreader.position.y = -drop


## Yellow lane lines and bay numbers on the floor (looks).
func _markings() -> void:
	var paint := Fx.unshaded(Color(0.85, 0.7, 0.2))
	var line := BoxMesh.new()
	line.size = Vector3(0.18, 0.02, 1.6)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = line
	var spots: Array[Transform3D] = []
	for x: float in [-23.0, 23.0, -34.0, 34.0]:
		for k in 30:
			var z := -40.0 + k * 2.8
			var p := Vector3(x, 0.012, z)
			if not blocked(p, 0.3):
				spots.append(Transform3D(Basis(), p))
	for z: float in [-23.0, 23.0]:
		for k in 30:
			var x := -40.0 + k * 2.8
			var p := Vector3(x, 0.012, z)
			if not blocked(p, 0.3):
				spots.append(Transform3D(Basis(Vector3.UP, PI * 0.5), p))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = paint
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Beyond the walls: dark cranes and stacks against the sky, red lights blinking on top.
func _skyline() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.06, 0.09)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 14:
		var a := TAU * i / 14.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(85.0, 130.0)
		var at := Vector3(sin(a) * r, 0, cos(a) * r)
		var tall := rng.randf_range(22.0, 46.0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(3.0, 7.0), tall, rng.randf_range(3.0, 7.0))
		mi.mesh = bm
		mi.material_override = dark
		mi.position = at + Vector3(0, tall * 0.5, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if i % 2 == 0:   # a crane jib on top
			var jib := MeshInstance3D.new()
			var jm := BoxMesh.new()
			jm.size = Vector3(1.2, 1.2, rng.randf_range(18.0, 30.0))
			jib.mesh = jm
			jib.material_override = dark
			jib.position = at + Vector3(0, tall, 0)
			jib.rotation.y = rng.randf_range(0.0, TAU)
			jib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(jib)
		var blink := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.6
		sm.height = 1.2
		blink.mesh = sm
		blink.material_override = Fx.unshaded(Color(1.0, 0.2, 0.15))
		blink.position = at + Vector3(0, tall + 1.0, 0)
		blink.set_meta("phase", rng.randf() * TAU)
		blink.add_to_group("stacks_blink")
		add_child(blink)


# ---------------------------------------------------------------- night

## Night over the yard: a deep blue sky, a cold moon for the sun, a low blue haze. The
## main scene's environment and sun come back when the level goes.
func _night() -> void:
	var we: WorldEnvironment = null
	for n: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		we = n as WorldEnvironment
		break
	if we != null and we.environment != null:
		_env_was = we.environment
		_env = _env_was.duplicate(true) as Environment
		var sky := _env.sky.sky_material as ProceduralSkyMaterial if _env.sky != null else null
		if sky != null:
			sky.sky_top_color = Color(0.015, 0.025, 0.07)
			sky.sky_horizon_color = Color(0.13, 0.12, 0.2)
			sky.ground_horizon_color = Color(0.13, 0.12, 0.2)
			sky.ground_bottom_color = Color(0.02, 0.02, 0.04)
			sky.sun_angle_max = 8.0
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.3, 0.36, 0.55)
		_env.ambient_light_energy = 0.4
		_env.fog_enabled = true
		_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		_env.fog_density = 0.006
		_env.fog_light_color = Color(0.1, 0.12, 0.2)
		_env.fog_sky_affect = 0.0
		_env.glow_intensity = 0.9
		we.environment = _env
	var sun := get_tree().root.find_child("Sun", true, false) as DirectionalLight3D
	if sun != null:
		_sun_was = {"node": sun, "energy": sun.light_energy, "color": sun.light_color}
		sun.light_energy = 0.32
		sun.light_color = Color(0.55, 0.65, 1.0)
	tree_exiting.connect(_day, CONNECT_ONE_SHOT)


func _day() -> void:
	for n: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we.environment == _env and _env_was != null:
			we.environment = _env_was
	if _sun_was.has("node") and is_instance_valid(_sun_was["node"]):
		var sun := _sun_was["node"] as DirectionalLight3D
		sun.light_energy = _sun_was["energy"]
		sun.light_color = _sun_was["color"]


## The alarm (phase 2 on): red lights on the masts, slowly pulsing.
func alarm(on: bool) -> void:
	for l: OmniLight3D in _alarm:
		l.set_meta("on", on)
	for m: MeshInstance3D in _alarm_lamps:
		m.material_override = Fx.unshaded(Color(1.0, 0.2, 0.15) if on else Color(0.25, 0.05, 0.05))


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for l: OmniLight3D in _alarm:
		var want := (2.8 + 1.6 * sin(t * 4.0)) if l.get_meta("on", false) else 0.0
		l.light_energy = lerpf(l.light_energy, want, 1.0 - exp(-6.0 * delta))
	for b: OmniLight3D in _beacons:
		b.light_energy = 1.2 if fmod(t, 1.4) < 0.2 else 0.15
	for n: Node in get_tree().get_nodes_in_group("stacks_blink"):
		(n as Node3D).visible = sin(t * 2.0 + float(n.get_meta("phase"))) > 0.3
	if _warn.visible:
		(_warn.material_override as StandardMaterial3D).albedo_color.a = 0.25 + 0.2 * sin(t * 18.0)


# ---------------------------------------------------------------- the crane at work

func _build_warn() -> void:
	_warn = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 0.05, 1)
	_warn.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.15, 0.1, 0.4)
	m.no_depth_test = false
	_warn.material_override = m
	_warn.visible = false
	_warn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_warn)


## The moving containers, in the order the crane lifts them (west, then east).
func movers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in containers:
		if c["kind"] == "move":
			out.append(c)
	return out


## Where mover k lands: on top of its half's MOVE_ONTO container.
func move_target(k: int) -> Dictionary:
	return containers[MOVE_ONTO + k * WEST.size()]


## The crane lifts mover k and stacks it on its target, over `time` seconds. The landing
## spot pulses red for the last part; anyone on it when it lands is hurt and knocked off.
## Calls done() at the end.
func crane_move(k: int, time := 9.0, damage := 30.0, done := Callable()) -> void:
	var list := movers()
	if k >= list.size() or list[k]["y"] > 0.0:
		return
	if _busy:   # still carrying the last one: this one goes next
		_crane_queue.append([k, time, damage, done])
		return
	_busy = true
	var c: Dictionary = list[k]
	var body: AnimatableBody3D = c["body"]
	var to: Dictionary = move_target(k)
	var to_r: Rect2 = to["rect"]
	var to_y: float = float(to["y"]) + H * int(to["high"])
	var from := body.position
	var dest := Vector3(to_r.get_center().x, to_y, to_r.get_center().y)
	var lift_y := 9.0
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var leg := time / 6.0
	# roll the gantry over it and run the trolley out, lower the spreader
	tw.tween_property(crane, "position:z", from.z, leg).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_trolley, "position:x", from.x, leg).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_set_cable, 8.0, CRANE_Y - H - 0.2, leg * 0.6)
	tw.tween_callback(func() -> void: Sfx.play("clang", body.global_position, 0.8, 0.7))
	# lift it, carry it over its target (the target pulses red), lower it
	tw.tween_method(func(y: float) -> void:
		body.position.y = y
		_set_cable(CRANE_Y - H - 0.2 - y), 0.0, lift_y, leg * 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _show_warn(to_r, to_y, leg * 2.4))
	tw.tween_method(func(f: float) -> void:
		crane.position.z = lerpf(from.z, dest.z, f)
		_trolley.position.x = lerpf(from.x, dest.x, f)
		body.position.x = lerpf(from.x, dest.x, f)
		body.position.z = lerpf(from.z, dest.z, f), 0.0, 1.0, leg * 1.6).set_trans(Tween.TRANS_SINE)
	var size: Vector2 = (c["rect"] as Rect2).size
	var drop_r := Rect2(Vector2(dest.x, dest.z) - size * 0.5, size)
	var hit: Array[Player] = []   # each player is hit once per drop
	tw.tween_method(func(y: float) -> void:
		body.position.y = y
		_crush(drop_r, y, damage, hit)   # it comes down on you: hit as it reaches you, not after it has shoved you into the box below
		_set_cable(CRANE_Y - H - 0.2 - y), lift_y, to_y, leg * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_land(c, to, dest, damage, hit)
		if done.is_valid():
			done.call())
	tw.tween_method(_set_cable, CRANE_Y - H - 0.2 - to_y, 8.0, leg * 0.6)
	tw.tween_callback(func() -> void:
		_busy = false
		if not _crane_queue.is_empty():
			var q: Array = _crane_queue.pop_front()
			crane_move(q[0], q[1], q[2], q[3]))


func _show_warn(r: Rect2, y: float, time: float) -> void:
	_warn.scale = Vector3(r.size.x + 0.4, 1, r.size.y + 0.4)
	_warn.position = Vector3(r.get_center().x, y + 0.04, r.get_center().y)
	_warn.visible = true
	get_tree().create_timer(time, true, true).timeout.connect(func() -> void: _warn.visible = false)


func _land(c: Dictionary, onto: Dictionary, at: Vector3, damage: float, hit: Array[Player] = []) -> void:
	_warn.visible = false
	c["rect"] = Rect2(Vector2(at.x, at.z) - (c["rect"] as Rect2).size * 0.5, (c["rect"] as Rect2).size)
	c["y"] = at.y
	onto["covered"] = true
	moved += 1
	Fx.shake(0.6)
	Sfx.play("boss_land", at)
	Fx.shockwave(at + Vector3.UP * 0.2, 8.0, Color(1.0, 0.6, 0.2))
	_crush(c["rect"], at.y, damage, hit)   # anyone who stepped in at the last moment
	_rebuild_links()
	if nav_region != null:   # the lanes changed: bake again (on a thread)
		nav_region.bake_navigation_mesh(true)


## Anyone the container (bottom at `bottom_y`, over `r`) overlaps: hit once, put on top
## of it and thrown clear, away from its middle.
func _crush(r: Rect2, bottom_y: float, damage: float, hit: Array[Player]) -> void:
	for p: Player in Players.all():
		var lp := p.global_position
		if hit.has(p) or not r.grow(0.4).has_point(Vector2(lp.x, lp.z)):
			continue
		if lp.y + p.stand_height <= bottom_y or lp.y >= bottom_y + H + 0.5:
			continue   # above it or below it: not in the way
		hit.append(p)
		p.take_hit(damage, Vector3.UP, "crane")
		var off := Vector3(lp.x - r.get_center().x, 0, lp.z - r.get_center().y)
		off = off.normalized() if off.length() > 0.1 else Vector3.RIGHT
		p.global_position = Vector3(lp.x, bottom_y + H + 0.1, lp.z)
		p.launch(off * 12.0 + Vector3.UP * 7.0)


## Cover spots for SHRIKE to drink behind: beside every container, on the floor.
func cover_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c: Dictionary in containers:
		if float(c["y"]) > 0.0 or c["kind"] == "move" and float(c["y"]) > 0.0:
			continue
		var r: Rect2 = c["rect"]
		var mid := r.get_center()
		for d: Vector2 in [Vector2(r.size.x * 0.5 + 1.2, 0), Vector2(-r.size.x * 0.5 - 1.2, 0), Vector2(0, r.size.y * 0.5 + 1.2), Vector2(0, -r.size.y * 0.5 - 1.2)]:
			var p := Vector3(mid.x + d.x, 0.0, mid.y + d.y)
			if absf(p.x) < HALF - 1.5 and absf(p.z) < HALF - 1.5 and not blocked(p, 0.5):
				out.append(p)
	return out


# ---------------------------------------------------------------- light (what SHRIKE can see)

## Is p lit up? In a floodlight's cone with nothing between it and the light (a container's
## shadow hides you), near a lamp (tunnels, the cabin: they stay on), or near a flare.
## Checked a few times a second per point (cached), so it's cheap.
func is_lit(p: Vector3) -> bool:
	var key := Vector3i(roundi(p.x), roundi(p.y), roundi(p.z))
	var now := Time.get_ticks_msec()
	if _lit_cache.has(key) and now - int(_lit_cache[key][1]) < 250:
		return _lit_cache[key][0]
	var lit := _light_at(p)
	if _lit_cache.size() > 256:
		_lit_cache.clear()
	_lit_cache[key] = [lit, now]
	return lit


func _light_at(p: Vector3) -> bool:
	for f: Node in get_tree().get_nodes_in_group("shrike_flares"):
		if (f as ShrikeFlare).lights(p):
			return true
	for l: Array in _lamps:
		if p.distance_to(l[0]) < float(l[1]):
			return true
	if not power:
		return false
	var space := get_world_3d().direct_space_state
	for s: SpotLight3D in _spots:
		var v := p - s.global_position
		if v.length() > s.spot_range:
			continue
		if rad_to_deg(v.angle_to(-s.global_basis.z)) > s.spot_angle * 0.9:
			continue
		var q := PhysicsRayQueryParameters3D.create(s.global_position, p)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit["collider"] is Player or (hit["position"] as Vector3).distance_to(p) < 0.6:
			return true
	return false


## Phase 2: the power fails. The floodlights flicker and die, the alarm lights come on.
## The lamps in the tunnels and the cabin stay lit (their own circuit).
func power_off() -> void:
	if not power:
		return
	power = false
	_lit_cache.clear()
	alarm(true)
	var tw := create_tween()
	for k in 4:
		tw.tween_callback(func() -> void: _set_masts(k % 2 == 1))
		tw.tween_interval(0.08 + 0.06 * k)
	tw.tween_callback(func() -> void: _set_masts(false))
	Sfx.play("phase2", Vector3(0, 10, 0))


func _set_masts(on: bool) -> void:
	for s: SpotLight3D in _spots:
		s.visible = on
	for h: MeshInstance3D in _heads:
		h.material_override = Fx.unshaded(Color(1.0, 0.85, 0.55) if on else Color(0.08, 0.08, 0.1))
