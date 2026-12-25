class_name ConsultantBody
extends Node3D
## The Consultant as a real man, in his booth (Look.new_park; carved by tools/park/, his pieces are assets/models/park/consultant_*): hung on the joints of his scene, in the place of
## the boxes there, so all he does (leaning, ducking, flexing, the banana, boxing, his tie getting shorter) is Consultant's and ConsultantIdle's. His elbows are his own.
const ELBOW := Vector3(0.262, -0.36, 0.0)
const FIST := Vector3(-0.0228, -0.4217, 0.0)   # (what he holds, in the forearm's place: hands.js)

var him: Consultant
var skin := ParkLook.skin(2.2, 0.0, true)
var _body: Node3D
var _fore: Array[Node3D] = []
var _held: Array[Node3D] = []
var _sleeve: Array[Skeleton3D] = []
var _open: Array[Node3D] = []
var _fist: Array[Node3D] = []
var _box: CollisionShape3D   # what your shots hit: it lies down with him
var _box_at := Vector3.ZERO
var _down := 0.0             # push-ups: how far down on the floor he is, and how low in this one
var _low := 0.0
var _way := [Vector3(0, -0.5, -1), Vector3(0, -0.5, -1)]


func _piece(on: Node3D, what: String, mirrored := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = what.capitalize()
	m.mesh = him.models.of(what if what.contains("_") else "consultant_" + what)
	m.material_override = skin
	if mirrored:
		m.scale.x = -1.0
	on.add_child(m)
	return m


## Put him on the Consultant's scene.
func wear(c: Consultant) -> void:
	him = c
	_body = c.get_node("%Body")
	_box = c.get_node("%Hitbox")
	_box_at = _box.position
	for n: String in ["LegL", "LegR", "Jacket", "Shirt", "ArmL/Shoulder", "ArmL/Forearm", "ArmL/Hand", "ArmR/Shoulder", "ArmR/Forearm", "ArmR/Hand", "Head/Face", "Head/Hair", "Head/Shades"]:
		_body.get_node(n).free()
	for n: String in ["Desk", "DeskTop", "PostLeft", "PostRight", "SignBoard"]:   # (his booth; the words on its sign stay)
		c.get_node("Visual/" + n).free()
	for p: String in ["booth_desk", "booth_frame"]:
		_piece(c.get_node("Visual"), p).material_override = ParkLook.skin(2.2)   # (it's no part of him)
	_dress(c.get_node("%ArmL"), c.get_node("%ArmR"), c.get_node("%Head"))
	for p: Array in [["%Tie", "tie"], ["%Mirror", "mirror"], ["%Banana", "banana"]]:
		var m := c.get_node(p[0]) as MeshInstance3D
		m.mesh = him.models.of("consultant_" + p[1])
		m.material_override = skin
		if p[1] != "tie":
			_held.append(m)


func _dress(l: Node3D, r: Node3D, head: Node3D) -> void:
	_piece(_body, "jacket")
	_piece(_body, "legs")
	_piece(head, "head")
	for i in 2:
		var arm := [l, r][i] as Node3D
		var sk := Skeleton3D.new()   # (one sleeve, bent at the elbow: its second bone; the hand turns by itself at the cuff)
		if i == 0:
			sk.scale.x = -1.0
		arm.add_child(sk)
		sk.add_bone("upper")
		sk.add_bone("fore")
		sk.set_bone_parent(1, 0)
		sk.set_bone_rest(1, Transform3D(Basis(), ELBOW))
		sk.reset_bone_poses()
		var m := _piece(sk, "arm")
		m.skin = sk.create_skin_from_rest_transforms()
		m.skeleton = m.get_path_to(sk)
		_sleeve.append(sk)
		var f := Node3D.new()
		f.position = ELBOW * Vector3(-1 if i == 0 else 1, 1, 1)
		arm.add_child(f)
		_open.append(_piece(f, "open", i == 0))
		_fist.append(_piece(f, "fist", i == 0))
		_fore.append(f)


func _physics_process(delta: float) -> void:
	var doing := him.idle.act if not him.talking else ""
	_pushups(doing == "pushups", delta)
	var k := 1.0 - exp(-14.0 * delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var arm := _fore[i].get_parent() as Node3D
		# where each forearm points and where the front of the fist looks, seen from his body
		var closed: bool = doing in ["mirror", "boxing"] or (doing == "phone" and i == 1)
		_fist[i].visible = closed
		_open[i].visible = not closed
		var way := Vector3(-s * 0.16, -1.0, -0.42)
		var front := Vector3(-s * 0.55, 0.1, -1.0)
		match doing:
			"mirror":
				if i == 0:
					way = Vector3(0.62, 0.62, -0.10)      # the mirror up before his face
					front = Vector3(0.10, 1.0, 0.05)
				else:
					way = Vector3(-0.42, 1.0, -0.05)      # his arm bent, the muscle up
					front = Vector3(-1.0, -0.3, -0.3)
			"phone":
				if i == 1:
					var elbow := arm.transform * ELBOW
					way = Vector3(0.20, 1.60, -0.03) - elbow   # the banana to his ear
					front = Vector3(-0.15, 0.9, 0.45)
				else:
					way = Vector3(0.75, -0.25, -0.75)     # the other hand on his hip
					front = Vector3(0.3, 0.6, -0.6)
			"boxing":
				var out := clampf((arm.rotation.x - 0.3) / 1.4, 0.0, 1.0)
				way = Vector3(-s * 0.35, lerpf(0.9, 0.05, out), lerpf(-0.55, -1.0, out))
				front = Vector3(-s, 0.3, 0.0)
			"pushups":
				way = _way[i]
				front = Vector3(0, 1, 0)   # (fingers toward the desk, palms down)
			"nap":
				way = Vector3(-s * 0.85, -0.35, -0.55)    # arms crossed over his belly
				front = Vector3(0, 0.8, -0.6)
		var y := -way.normalized()
		var z := -(front - y * front.dot(y)).normalized()
		var want := arm.basis.orthonormalized().inverse() * Basis(y.cross(z), y, z)
		_fore[i].quaternion = _fore[i].quaternion.slerp(want.get_rotation_quaternion(), k)
		var down := _fore[i].basis * Vector3.DOWN
		_sleeve[i].set_bone_pose_rotation(1, Quaternion(Vector3.DOWN, (down * Vector3(s, 1, 1)).normalized()))
		if _held.size() == 2:
			var fist := _fore[i].transform * Transform3D(Basis.from_scale(Vector3(s, 1, 1)), FIST * Vector3(s, 1, 1))
			_held[i].transform = fist


## Push-ups: the game sinks him behind his desk and back up. Here he really does them, his feet behind him, his head still up over the desk at the top of each.
func _pushups(on: bool, delta: float) -> void:
	if not on and _down == 0.0:
		return
	if on:
		_low = move_toward(_low, clampf(inverse_lerp(-0.55, -1.5, _body.position.y), 0.0, 1.0) if _body.position.y > -1.6 else 1.1, delta * 5.0)
	_down = move_toward(_down, 1.0 if on else 0.0, delta * 3.5)
	var e := smoothstep(0.0, 1.0, _down)
	var lean := deg_to_rad(lerpf(33.0, 9.0, _low))   # (how high his body is off the floor)
	_body.position = Vector3(0.0, lerpf(_body.position.y, 0.10, e) if on else lerpf(0.0, 0.10, e), 1.98 * e)
	_body.rotation.x = (lean - PI / 2.0) * e
	him.words_over_head(e)
	if _down > 0.0:
		_box.transform = Transform3D(Basis(Vector3.RIGHT, _body.rotation.x), (_body.get_parent() as Node3D).transform * (_body.transform * Vector3(0, 1.05, 0)))
	else:
		_box.transform = Transform3D(Basis(), _box_at)
	if e < 0.5:
		return
	for i in 2:   # his hands flat on the floor under his shoulders, the elbows out
		var s := -1.0 if i == 0 else 1.0
		var arm := _fore[i].get_parent() as Node3D
		var on_floor := _body.get_parent() as Node3D
		var hand := _body.global_transform.affine_inverse() * (on_floor.global_transform * Vector3(s * 0.52, 0.10, 0.58))
		var to := hand - arm.position
		var a := ELBOW.length()
		var b := 0.40
		var d := clampf(to.length(), 0.12, (a + b) * 0.995)
		var x := to.normalized()
		var out := (Vector3(s, -0.5, 0.4) - x * Vector3(s, -0.5, 0.4).dot(x)).normalized()
		var c := (a * a + d * d - b * b) / (2.0 * d)
		var elbow := x * c + out * sqrt(maxf(a * a - c * c, 0.0))
		arm.quaternion = Quaternion((ELBOW * Vector3(s, 1, 1)).normalized(), elbow.normalized())
		_way[i] = to - elbow
