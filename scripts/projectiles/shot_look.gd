class_name ShotLook
extends RefCounted
## What one shot looks like as it flies (each Shot has one): the mesh of its body (ShotBody) in its colour, two of them for a cross, turned
## along its flight, and for a long one what its shader needs to know. A shot with a look scene of its own (ShotDef.look) hides the mesh.

const DRAWN_BY := 0.7   ## (one that's drawn first) all of it is there after this share of its time; the rest it hangs, whole

static var _mats := {}   # colour -> its glowing material, shared by every shot in it

var strokes: Array[MeshInstance3D] = []   ## what it's drawn with: one, or a cross's two
var color := Color.WHITE                  ## its colour now: yours once you sent it back
var body: ShotBody
var _shot: Shot


## The look of `shot`, its meshes added to it.
func _init(shot: Shot) -> void:
	_shot = shot
	body = shot.def.body_now()
	for i in ShotShape.CROSS.size() if shot.def.long > 0.0 and shot.def.shape == ShotDef.Shape.CROSS else 1:
		var m := MeshInstance3D.new()
		m.mesh = body.mesh   # (one mesh per body file, shared by every shot with it)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = shot.def.look == null
		shot.add_child(m)
		strokes.append(m)
	tint(shot.shown_color())


## Its colour, on its body's own material or the plain glowing one.
func tint(c: Color) -> void:
	color = c
	for m in strokes:
		if body.material != null:
			m.material_override = body.material
			m.set_instance_shader_parameter(&"colour", c)
		else:
			m.material_override = plain(c)
			if m.is_inside_tree():   # (sent back: in the comic too)
				ComicLook.fit(m)


## (A long one) what its shader needs: how much of each cut is drawn, and whether it goes round.
func show_drawn() -> void:
	var def := _shot.def
	if def.long <= 0.0 or body.material == null:
		return
	var ring := def.shape == ShotDef.Shape.RING
	var done := _shot.age / maxf(def.draws * DRAWN_BY, 0.01) * strokes.size() if _shot.drawing() else INF
	for i in strokes.size():
		strokes[i].set_instance_shader_parameter(&"drawn", clampf(done - i, 0.0, 1.0))
		strokes[i].set_instance_shader_parameter(&"ring", body.size.y * _shot.radius * 2.0 / _shot.long if ring else 0.0)
		strokes[i].set_instance_shader_parameter(&"grain", maxf(_shot.long * (3.0 if ring else 1.0) / 9.0, 1.0))


## It follows its flight: it spins or tumbles, a bolt points along it, a long one lies across it.
func fit() -> void:
	var def := _shot.def
	if def.spin != 0.0:   # (it turns flat round its up: the look and the disc with it)
		_shot.rotation.y = deg_to_rad(def.spin) * _shot.age
	if def is TossDef:
		_shot.rotation.x = -deg_to_rad((def as TossDef).tumble) * _shot.age
	var size := body.size * (_shot.radius * 2.0 * ShotStay.swell(_shot.waking))
	strokes[0].scale = size
	if not body.along_flight or not (_shot.velocity.length() > 0.1 or _shot.way_kept != Vector3.ZERO):
		return
	_turn(_shot.way(), size)


## Its body lies that way, till it flies.
func lie(way: Vector3) -> void:
	if body.along_flight:
		_turn(way, body.size * (_shot.radius * 2.0))


func _turn(way: Vector3, size: Vector3) -> void:
	var def := _shot.def
	var up := Vector3.UP if absf(way.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	if def.long > 0.0:
		size.x = _shot.long
		if def.shape == ShotDef.Shape.RING:   # (its shader bends it round)
			size.y = _shot.long
	var lies := Basis.looking_at(way, up) * Basis.from_scale(size)
	for i in strokes.size():
		strokes[i].global_basis = Basis(way, deg_to_rad(def.slant + (ShotShape.CROSS[i] if strokes.size() > 1 else 0.0))) * lies


## The plain glowing material in this colour, shared by all that have it.
static func plain(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _mats.has(key):
		_mats[key] = Projectile.glowing(c)
	return _mats[key]
