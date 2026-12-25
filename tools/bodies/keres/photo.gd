extends SceneTree
## Keres in a studio: her body, hands, hair and cloth in a few still poses, pictures into a folder (her moves you see only in the game).
##   godot --path . --resolution 1600x900 -s res://tools/bodies/keres/photo.gd -- --lab-defaults --no-mouse out=<folder> [from=<folder of keres.sh>] [only=hero,sheet,bent,top,back,legs,feet,hands,game] [bare: no hair and cloth]
const HAIR := {"Hair": "head", "Sash": "pelvis"}   ## what hangs on which bone
const NAMES := ["pelvis", "waist", "chest", "head", "upper_r", "fore_r", "upper_l", "fore_l", "thigh_r", "shin_r", "foot_r", "shaft_r", "thigh_l", "shin_l", "foot_l", "shaft_l"]
const STAND := {"hips": Vector3(0, 1.03, 0), "wrists": [Vector3(.235, .93, -.02), Vector3(-.235, .93, -.02)], "ankles": [Vector3(.105, .1225, .02), Vector3(-.105, .1225, -.02)]}
var cam: Camera3D
var out := "."
var only := "hero,sheet,bent,top,back,legs,feet,hands,game"
var from := "res://assets/models/keres"
var bare := false
var skin: Material
var keres: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			only = a.substr(5)
		if a.begins_with("from="):
			from = a.substr(5)
		if a == "bare":
			bare = true
	skin = (load("res://assets/materials/keres/body.tres") as Material).duplicate()
	if not from.begins_with("res://"):
		var sheet := Image.load_from_file(from + "/body.png")
		sheet.generate_mipmaps()
		skin.set_shader_parameter(&"sheet", ImageTexture.create_from_image(sheet))
	keres = load("res://scenes/third_person/keres.tscn").instantiate()
	await process_frame
	root.scaling_3d_scale = 2.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.215, 0.27)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.80, 0.78, 0.80)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	_sun(Vector3(-34, 150, 0), 1.0, Color(1.0, 0.92, 0.82))
	_sun(Vector3(-42, -38, 0), 1.0, Color(0.95, 0.93, 0.96))
	_sun(Vector3(-6, 100, 0), 0.5, Color(0.6, 0.72, 1.0))
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	if only.contains("hero"):   # (as in the picture she was made from: from low down, her hair blown to one side)
		var stands := ({"hips": Vector3(.02, .955, 0), "lean": .10, "turn": .22, "wrists": [Vector3(.36, 1.00, .10), Vector3(-.34, 1.02, .16)], "ankles": [Vector3(.17, .1225, -.10), Vector3(-.13, .1225, .16)]})
		var h := make(stands)
		root.add_child(h)
		h.rotation.y = PI - .62
		_blown(h, Vector3(1.0, .1, .25))
		await _snap("face", Vector3(-.12, 1.60, 1.25), Vector3(0, 1.62, 0), 28.0)
		h.position.x = -.62
		_blown(h, Vector3(1.0, .1, .25))
		var b := make(stands)
		root.add_child(b)
		b.transform = Transform3D(Basis(Vector3.UP, .5), Vector3(.62, 0, 0))
		_blown(b, Vector3(1.0, .15, .3))
		await _snap("hero", Vector3(0, .42, 3.3), Vector3(0, .97, 0), 34.0)
		h.free()
		b.free()
	if only.contains("game"):   # (how big she is in the game, from behind)
		for k in 3:
			var h := make([{"hips": Vector3(0, .955, 0), "lean": -.12, "wrists": [Vector3(.30, 1.00, -.10), Vector3(-.30, 1.00, .12)], "ankles": [Vector3(.15, .1225, -.12), Vector3(-.14, .1225, .16)]},
				{"hips": Vector3(0, .90, 0), "lean": -.35, "wrists": [Vector3(.24, 1.20, -.34), Vector3(-.24, 1.0, .28)], "ankles": [Vector3(.07, .42, .52), Vector3(-.07, .20, -.40)], "toes": [-.9, .15]},
				{"hips": Vector3(0, .955, 0), "lean": 0.0, "wrists": [Vector3(.30, 1.00, -.10), Vector3(-.30, 1.00, .12)], "ankles": [Vector3(.15, .1225, -.12), Vector3(-.14, .1225, .16)]}][k])
			root.add_child(h)
			h.position.x = (k - 1) * 1.6
			h.rotation.y = [0.0, .35, PI - .5][k]
			_blown(h, [Vector3.ZERO, Vector3(0, 0, 1), Vector3(.5, 0, 0)][k])
		await _snap("game", Vector3(0, 1.7, 4.4), Vector3(0, 1.0, 0), 45.0)
		for h in root.get_children():
			if h.has_meta(&"her"):
				h.free()
	if only.contains("sheet") or only.contains("top") or only.contains("back") or only.contains("legs"):
		var all := Node3D.new()
		root.add_child(all)
		for k in 5:
			var h := make(STAND)
			h.transform = Transform3D(Basis(Vector3.UP, PI + [0.0, 0.7, PI * 0.5, PI + 0.6, PI][k]), Vector3((k - 2) * 0.86, 0, 0))
			all.add_child(h)
			_blown(h, Vector3.ZERO)
		if only.contains("sheet"):
			await _snap("sheet", Vector3(0, 1.05, 7.5), Vector3(0, .92, 0), 16.5)
		if only.contains("top"):
			await _snap("top", Vector3(-1.3, 1.55, 3.2), Vector3(-1.3, 1.42, 0), 17.0)
		if only.contains("back"):
			await _snap("back", Vector3(1.3, 1.45, 3.2), Vector3(1.3, 1.25, 0), 20.0)
		if only.contains("legs"):
			await _snap("legs", Vector3(-.45, .75, 4.2), Vector3(-.45, .45, 0), 17.0)
		all.free()
	if only.contains("feet"):   # (close: from in front, from outside, from behind and a little outside, as in the game; and how they bend)
		for k in 5:
			var h := make(STAND if k < 4 else {"hips": Vector3(0, .80, .1), "lean": -.4, "wrists": [Vector3(.30, 1.0, -.45), Vector3(-.30, .9, -.40)], "ankles": [Vector3(.10, .1225, -.16), Vector3(-.10, .19, .24)], "toes": [0.0, -.7]})
			h.transform = Transform3D(Basis(Vector3.UP, [PI - .5, PI * .5, .55, 0.0, PI * .5][k]), Vector3((k - 2) * .47, 0, 0))
			root.add_child(h)
		await _snap("feet", Vector3(0, .95, 5.0), Vector3(0, .20, 0), 13.5)
		for h in root.get_children():
			if h.has_meta(&"her"):
				h.free()
	if only.contains("bent"):
		var k := 0
		for p: Dictionary in [
			{"hips": Vector3(0, .90, 0), "lean": -.35, "wrists": [Vector3(.24, 1.20, -.34), Vector3(-.24, 1.0, .28)], "ankles": [Vector3(.07, .42, .52), Vector3(-.07, .20, -.40)], "toes": [-.9, .15]},
			{"hips": Vector3(0, .52, .1), "lean": -.5, "wrists": [Vector3(.30, .70, -.45), Vector3(-.30, .60, -.40)], "ankles": [Vector3(.12, .1225, .1), Vector3(-.12, .1225, -.28)], "toes": [0.0, 0.0]},
			{"hips": Vector3(0, .36, .2), "lean": .55, "wrists": [Vector3(.36, .75, -.25), Vector3(-.36, .25, .35)], "ankles": [Vector3(.08, .16, -.62), Vector3(-.10, .20, -.10)], "toes": [.4, .2]},
			{"hips": Vector3(0, .95, 0), "lean": -.1, "wrists": [Vector3(.16, 1.78, -.28), Vector3(-.12, 1.74, -.30)], "ankles": [Vector3(.16, .1225, .16), Vector3(-.16, .1225, -.22)], "toes": [0.0, 0.0]}]:
			for j in 2:
				var h := make(p)
				h.transform = Transform3D(Basis(Vector3.UP, [PI + .75, .55][j]), Vector3((k % 4 - 1.5) * 1.25, [1.3, -.85][j], 0))
				root.add_child(h)
			k += 1
		await _snap("bent", Vector3(0, 1.4, 9.5), Vector3(0, 1.10, 0), 23.0)
	if only.contains("hands"):
		var k := 0
		for n: String in ["hand_round_r", "hand_gun_r", "hand_open_r", "hand_round_l", "hand_fist_l"]:
			for j in 3:
				var m := MeshInstance3D.new()
				m.mesh = load(from + "/" + n + ".res")
				m.material_override = skin
				m.transform = Transform3D(Basis(Vector3.UP, [0.0, PI, PI * .5][j]), Vector3(20 + (k - 2) * .17, -j * .16, 0))
				root.add_child(m)
			k += 1
		await _snap("hands", Vector3(20, -.18, 2.0), Vector3(20, -.21, 0), 14.0)
	quit()


func _snap(n: String, eye: Vector3, to: Vector3, fov: float) -> void:
	cam.global_position = eye
	cam.look_at(to)
	cam.fov = fov
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.93)
	print("picture ", n)


func _sun(deg: Vector3, e: float, c: Color) -> void:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = deg
	s.light_energy = e
	s.light_color = c
	s.shadow_enabled = true
	s.directional_shadow_max_distance = 16.0
	root.add_child(s)


## Her, standing as `p` says: hips, lean (forward is minus), [right, left] wrists and ankles, how far her toes point up.
func make(p: Dictionary) -> Node3D:
	var h := Node3D.new()
	var bones := Skeleton3D.new()
	for n: String in NAMES:
		bones.add_bone(n)
	h.add_child(bones)
	h.set_meta(&"her", true)
	var m := MeshInstance3D.new()
	m.mesh = load(from + "/keres_body.res")
	m.material_override = skin
	bones.add_child(m)
	m.skeleton = NodePath("..")
	var lean := float(p.get("lean", 0.0))
	var pel := Transform3D(Basis(Vector3.UP, -float(p.get("turn", 0.0))) * Basis(Vector3.RIGHT, lean * .35), p.hips)
	var waist := pel * Transform3D(Basis(Vector3.UP, float(p.get("turn", 0.0)) * .8) * Basis(Vector3.RIGHT, lean * .3), Vector3(0, .175, 0))
	var chest := waist * Transform3D(Basis(Vector3.RIGHT, lean * .35), Vector3(0, .14, 0))
	var head := Transform3D(Basis(Vector3.RIGHT, lean * .2), chest * Vector3(0, .32, 0))
	var at := {"pelvis": pel * Transform3D(Basis(), Vector3(0, -.985, 0)), "waist": waist * Transform3D(Basis(), Vector3(0, -1.16, 0)), "chest": chest * Transform3D(Basis(), Vector3(0, -1.30, 0)), "head": head * Transform3D(Basis(), Vector3(0, -1.62, 0))}
	for i in 2:
		var g := 1.0 - 2.0 * i
		var s := "rl"[i]
		var hip := pel * Vector3(.066 * g, 0, 0)
		var ankle: Vector3 = p.ankles[i]
		var pole := Vector3(g * .12, .15, -1)
		pole -= (ankle - hip).normalized() * pole.dot((ankle - hip).normalized())   # (square to the leg: a raised thigh would turn round else)
		var knee := BodyArm.bent(hip, ankle, .455, .490, pole)
		at["thigh_" + s] = BodyArm.limb(hip, knee, pole, 1.0)
		at["shin_" + s] = BodyArm.limb(knee, ankle, pole, 1.0)
		at["shaft_" + s] = Transform3D((at["shin_" + s] as Transform3D).basis, ankle)
		at["foot_" + s] = Transform3D(Basis(Vector3.UP, -g * .16) * Basis(Vector3.RIGHT, (p.get("toes", [0.0, 0.0]) as Array)[i]), ankle)
		var sh := chest * Vector3(.142 * g, .235, .002)
		var wrist: Vector3 = p.wrists[i]
		var way := Vector3(g * .7, -.6, .4)
		var elbow := BodyArm.bent(sh, wrist, .30, .31, way)
		at["upper_" + s] = BodyArm.limb(sh, elbow, way, 1.0)
		var hand := MeshInstance3D.new()
		hand.mesh = load(from + ("/hand_round_r.res" if i == 0 else "/hand_round_l.res"))
		hand.material_override = skin
		var y := (elbow - wrist).normalized()
		var z := (Vector3(g, 0, 0) - y * y.x * g).normalized()
		hand.transform = Transform3D(Basis(y.cross(z), y, z), wrist)
		at["fore_" + s] = BodyArm.limb(elbow, wrist, z, 1.0)   # (turned as the hand is, like in the game)
		h.add_child(hand)
	for n: String in at:
		var i := NAMES.find(n)
		var t: Transform3D = at[n]
		bones.set_bone_pose_position(i, t.origin)
		bones.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())
	return h


# Her hair and her cloth on her, after the water has gone by for a while (which way: in her own space, metres a second).
func _blown(h: Node3D, way: Vector3) -> void:
	if bare:
		return
	var bones := h.get_child(0) as Skeleton3D
	for n: String in HAIR:
		var old := h.get_node_or_null(n)
		if old:
			old.free()
		var s := (keres.get_node(n) as FlowingStrands).duplicate() as FlowingStrands
		s.name = n
		h.add_child(s)
		var hold := h.global_transform * bones.get_bone_pose(NAMES.find(HAIR[n]))
		var chest := h.global_transform * bones.get_bone_pose(NAMES.find("chest"))
		var up := {"head": 1.62, "pelvis": .985, "chest": 1.30}   # (the bones carry what stands where it is in her; hair hangs from the joint itself)
		hold = hold * Transform3D(Basis(), Vector3(0, up[HAIR[n]], 0))
		chest = chest * Transform3D(Basis(), Vector3(0, up["chest"], 0))
		s.floor_at = 0.0
		var goes := h.global_basis * -way * 6.0 / 60.0
		var steps := 150
		s.flow(Transform3D(hold.basis, hold.origin - goes * steps), Transform3D(chest.basis, chest.origin - goes * steps), 0.0, true)
		for i in steps:
			var back := goes * (steps - 1 - i)
			s.flow(Transform3D(hold.basis, hold.origin - back), Transform3D(chest.basis, chest.origin - back), 1.0 / 60.0, false)
