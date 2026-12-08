class_name NetLook
extends RefCounted
## Online: how something looks, copied from the game that runs it to everyone else's copy,
## with no code per boss (or per enemy, later). Every part of it is followed: where each
## piece is, its turn and size, whether it shows, its colour and glow, how faded it is, a
## light's strength. Parts the thing builds at the start exist on both sides (the copy runs
## the same setup), so they're matched by order; parts it makes later (a telegraph disc, a
## crack, a trail) are described once (mesh, material) and built on the copy too, and freed
## with the runner's. Only what changed is sent; the copy eases toward it (smooth at 20 a second).
## Props: things with their own script (a blob, a drone, the lava floor, a remora) are copied
## too: the copy holds a sleeping one (it doesn't think or hurt), posed and coloured from the
## runner's (its own NetLook), and a hit on it goes to the runner's (hit_copy, through
## Combat.strike). One it starts with needs nothing; one made mid-fight needs two small
## functions on its script: net_spawn() -> Dictionary (runner: what a copy needs) and
## static net_make(owner, d) -> Node3D (copy: build it the same way). Shots, shells and
## rings go their own way (Net SHOT); effects (Fx) are mirrored on their own.

# Each part's numbers, in this order (groups go out only when they changed):
const F_XFORM := 1   ## position, rotation, scale (9)
const F_VIS := 2     ## shown (1)
const F_ALBEDO := 4  ## colour rgba (4)
const F_GLOW := 8    ## glow rgb + strength (4)
const F_FADE := 16   ## GeometryInstance3D.transparency (1)
const F_LIGHT := 32  ## Light3D.light_energy (1)
const _SLICES := {F_XFORM: [0, 9], F_VIS: [9, 1], F_ALBEDO: [10, 4], F_GLOW: [14, 4], F_FADE: [18, 1], F_LIGHT: [19, 1]}
const SIZE := 20
const EPS := 0.002
const RESEND_MS := 300     ## a change goes out again for this long (lost updates)
const REFRESH := 6         ## parts that didn't change, sent again each update in turn (so everything settles)
const EASE := 18.0         ## how fast the copy follows (higher: snappier)
const STATE_EVERY_MS := 500  ## a thing's own state (net_state) goes again at least this often
## Meshes a new part may be made of (built on the copy from their numbers).
const MESHES := ["BoxMesh", "SphereMesh", "CylinderMesh", "CapsuleMesh", "TorusMesh", "PrismMesh", "PlaneMesh", "QuadMesh"]
const BASIC := [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_COLOR]

var owner: Node3D
var copy := false
var ready := false
var nodes: Array = [null]          ## id -> Node3D (0 unused)
var _ids := {}                     ## node instance id -> id
var _capturing := 0                ## > 0: parts added to the scene now are the owner's (made in its update)
var _last := {}                    ## runner: id -> last numbers seen; copy: id -> numbers to ease to
var _dirty := {}                   ## runner: id -> [mask, until msec]
var _snap := {}                    ## copy: ids to place at once (new)
var _rr := 1
var specs := {}                    ## runner: id -> description of a part made after the start (for late arrivals)
var _pending := {}                 ## runner: id -> where it hangs, for parts made since the last send
var gone_parts: Array = []         ## runner: ids to send (reliable)
var key := "boss"                  ## what it is to Net (hits on its props are sent with it)
var props := {}                    ## id -> the prop's own NetLook
var nested := false                ## a prop's own look: what it makes later isn't followed
var _state: Variant = null          ## (a prop's look, runner) its own state, last sent
var _state_next := 0


func _init(o: Node3D, is_copy: bool) -> void:
	owner = o
	copy = is_copy
	o.get_tree().node_added.connect(_on_added)
	o.tree_exiting.connect(stop, CONNECT_ONE_SHOT)   # (cleans up by itself: no owner has to remember)


## Wrap the owner's own update in these: what it adds to the scene meanwhile is a part of it.
func begin() -> void:
	_capturing += 1


func end() -> void:
	_capturing -= 1


func stop() -> void:
	if owner != null and owner.is_inside_tree() and owner.get_tree().node_added.is_connected(_on_added):
		owner.get_tree().node_added.disconnect(_on_added)


func _on_added(n: Node) -> void:
	if not n is Node3D or n == owner or not is_instance_valid(owner):
		return
	if not ready:   # (its own parts are counted on the first frame)
		return
	if copy or nested:
		return
	var is_prop := n.get_script() != null and n.has_method("net_spawn") and not _shot(n)
	if not is_prop and not _takes(n):
		return
	var parent := n.get_parent()
	var pid := -1 if parent == owner else (-2 if parent == owner.get_tree().current_scene else int(_ids.get(parent.get_instance_id(), 0)))
	if pid == 0 or (pid == -2 and _capturing <= 0):
		return   # not the owner's
	if props.has(pid):
		return   # inside a prop: its own look follows it
	var id := _add_prop(n as Node3D) if is_prop else _add(n as Node3D)
	_pending[id] = pid   # (described when sent: by then it's where and how it's meant to be)


## A part we follow: a plain Node3D (no script of its own, not a collision shape), not inside
## something with a script (a blob, a drone: those are props), not an effect (Fx).
func _takes(n: Node) -> bool:
	if n is CollisionShape3D or n is CollisionPolygon3D or n.get_script() != null:
		return false
	var p := n.get_parent()
	while p != null and p != owner:
		if p.get_script() != null and p != owner.get_tree().current_scene:
			return false
		if p == owner.get_tree().current_scene:
			break
		p = p.get_parent()
	return true


func _add(n: Node3D) -> int:
	var id := nodes.size()
	nodes.append(n)
	_ids[n.get_instance_id()] = id
	if not copy:
		n.tree_exiting.connect(_on_gone.bind(id), CONNECT_ONE_SHOT)
	return id


func _on_gone(id: int) -> void:
	if id < nodes.size():
		nodes[id] = null
	props.erase(id)
	_last.erase(id)
	_dirty.erase(id)
	if _pending.has(id):   # gone before anyone heard of it
		_pending.erase(id)
	elif ready:
		specs.erase(id)
		gone_parts.append(id)


## The parts it starts with, the same on both sides: its own, in tree order.
## Called on the first frame (or by hand).
func start() -> void:
	if ready:
		return
	ready = true
	if nested and owner.has_method("net_show"):
		return   # it shows itself from its own state: its parts aren't followed
	var own: Array = []
	_collect(owner, own)
	var seen := {}
	for n: Node3D in own:
		if n.get_script() != null and n.has_method("net_spawn"):
			# Things it makes (blobs, drones) are always sent, never matched by order: the copy may
			# not have made its own yet, or made others. The copy keeps the place for the runner's.
			if copy:
				nodes.append(null)
				n.queue_free()
				continue
			var id := _add_prop(n)
			var par := n.get_parent()
			_pending[id] = -1 if par == owner else int(_ids.get(par.get_instance_id(), -1))
			continue
		if n.get_script() != null:   # part of how it's built (MOLTO's lava, ARGOSY's deck): same on both
			_add_prop(n)
			continue
		_add(n)
		var m := _mat(n)
		if copy and m != null:   # each part its own material here: the runner may tint parts that share one
			if seen.has(m.get_instance_id()):
				(n as GeometryInstance3D).material_override = m.duplicate()
			seen[m.get_instance_id()] = true


func _collect(n: Node, out: Array) -> void:
	for c: Node in n.get_children():
		if c is Node3D and c.get_script() != null and not _shot(c) and not nested:
			out.append(c)   # a prop (its own parts: its own look)
		elif c is Node3D and _takes(c):
			out.append(c)
			_collect(c, out)


# ---------------------------------------------------------------- runner: what changed

func pack(full := false) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if not ready:
		return out
	var now := Time.get_ticks_msec()
	var sent := {}
	for id in range(1, nodes.size()):
		var n: Variant = nodes[id]
		if n == null or not is_instance_valid(n):
			continue
		var cur := _read(n)
		var was: Variant = _last.get(id)
		var changed := 0
		if was == null:
			changed = F_XFORM | F_VIS | F_ALBEDO | F_GLOW | F_FADE | F_LIGHT
		else:
			for f: int in _SLICES:
				var s: Array = _SLICES[f]
				for i in range(s[0], s[0] + s[1]):
					if absf(cur[i] - (was as PackedFloat32Array)[i]) > EPS:
						changed |= f
						break
		_last[id] = cur
		if full:
			changed = F_XFORM | F_VIS | F_ALBEDO | F_GLOW | F_FADE | F_LIGHT
		if changed != 0:
			var d: Array = _dirty.get(id, [0, 0])
			_dirty[id] = [int(d[0]) | changed, now + RESEND_MS]
		var mask := 0
		if _dirty.has(id):
			if now > int(_dirty[id][1]):
				_dirty.erase(id)
			else:
				mask = int(_dirty[id][0])
		if mask != 0:
			_put(out, id, mask, cur)
			sent[id] = true
	# A few of the rest, in turn.
	var n_parts := nodes.size() - 1
	for k in mini(REFRESH, n_parts):
		_rr = _rr % n_parts + 1 if n_parts > 0 else 1
		if sent.has(_rr) or not _last.has(_rr):
			continue
		_put(out, _rr, F_XFORM | F_VIS | F_ALBEDO | F_GLOW | F_FADE | F_LIGHT, _last[_rr])
	return out


func _put(out: PackedFloat32Array, id: int, mask: int, v: PackedFloat32Array) -> void:
	out.append(id)
	out.append(mask)
	for f: int in _SLICES:
		if mask & f:
			var s: Array = _SLICES[f]
			out.append_array(v.slice(s[0], s[0] + s[1]))


static func _read(n: Node3D) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(SIZE)
	var p := n.position
	var r := n.rotation
	var s := n.scale
	v[0] = p.x; v[1] = p.y; v[2] = p.z
	v[3] = r.x; v[4] = r.y; v[5] = r.z
	v[6] = s.x; v[7] = s.y; v[8] = s.z
	v[9] = 1.0 if n.visible else 0.0
	var m := _mat(n)
	if m != null:
		var c := m.albedo_color
		v[10] = c.r; v[11] = c.g; v[12] = c.b; v[13] = c.a
		var e := m.emission
		v[14] = e.r; v[15] = e.g; v[16] = e.b; v[17] = m.emission_energy_multiplier
	if n is GeometryInstance3D:
		v[18] = (n as GeometryInstance3D).transparency
	if n is Light3D:
		v[19] = (n as Light3D).light_energy
	return v


static func _mat(n: Node3D) -> StandardMaterial3D:
	if n is GeometryInstance3D and (n as GeometryInstance3D).material_override is StandardMaterial3D:
		return (n as GeometryInstance3D).material_override as StandardMaterial3D
	return null


# ---------------------------------------------------------------- a part made later

## How to build it on the copy: kind, where it hangs, its mesh and material as plain numbers.
func _spec(n: Node3D, pid: int) -> Dictionary:
	var kind := "node"
	if n is MeshInstance3D:
		var mesh := (n as MeshInstance3D).mesh
		if mesh == null or not mesh.get_class() in MESHES:
			return {}   # (a hand-built mesh: nothing to describe it with)
		kind = "mesh"
	elif n is OmniLight3D:
		kind = "omni"
	elif n is Label3D:
		kind = "label"
	elif n.get_class() != "Node3D":
		return {}
	var spec := {k = kind, p = pid, top = n.top_level, v = _read(n)}
	if kind == "mesh":
		var mi := n as MeshInstance3D
		spec.mesh = [mi.mesh.get_class(), _basic(mi.mesh)]
		spec.shadow = int(mi.cast_shadow)
		var m := _mat(n)
		if m != null:
			spec.mat = _basic(m)
	elif kind == "omni":
		var l := n as OmniLight3D
		spec.light = [l.light_color, l.omni_range, l.shadow_enabled]
	elif kind == "label":
		var lb := n as Label3D
		spec.label = [lb.text, lb.font_size, lb.pixel_size, lb.modulate, int(lb.billboard), lb.no_depth_test]
	if n.top_level or pid == -2:
		spec.at = n.global_transform
	return spec


## Its plain settings (numbers, switches, colours) that differ from a new one's.
static func _basic(o: Object) -> Dictionary:
	var out := {}
	var fresh: Object = ClassDB.instantiate(o.get_class())
	for p: Dictionary in o.get_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE and int(p["type"]) in BASIC:
			var v: Variant = o.get(p["name"])
			if fresh == null or fresh.get(p["name"]) != v:
				out[p["name"]] = v
	return out


static func _set_basic(o: Object, d: Dictionary) -> void:
	var ok := {}
	for p: Dictionary in o.get_property_list():
		if p["usage"] & PROPERTY_USAGE_STORAGE and int(p["type"]) in BASIC:
			ok[p["name"]] = int(p["type"])
	for k: Variant in d:
		if k is String and ok.has(k) and typeof(d[k]) == ok[k]:
			o.set(k, d[k])


# ---------------------------------------------------------------- copy

## (copy) A part the runner made: build it.
func make(id: int, spec: Dictionary) -> void:
	if id <= 0 or id > 100000 or not spec.get("k") is String or not spec.get("v") is PackedFloat32Array:
		return
	while nodes.size() <= id:
		nodes.append(null)
	if nodes[id] != null and is_instance_valid(nodes[id]):
		return
	var n: Node3D
	match String(spec.k):
		"mesh":
			var mi := MeshInstance3D.new()
			var md: Variant = spec.get("mesh")
			if not md is Array or (md as Array).size() < 2 or not md[0] is String or not String(md[0]) in MESHES or not md[1] is Dictionary:
				return
			var mesh := ClassDB.instantiate(String(md[0])) as Mesh
			_set_basic(mesh, md[1])
			mi.mesh = mesh
			mi.cast_shadow = int(spec.get("shadow", 0)) as GeometryInstance3D.ShadowCastingSetting
			if spec.get("mat") is Dictionary:
				var m := StandardMaterial3D.new()
				_set_basic(m, spec.mat)
				mi.material_override = m
			n = mi
		"omni":
			var l := OmniLight3D.new()
			var a: Variant = spec.get("light")
			if a is Array and (a as Array).size() >= 3 and a[0] is Color:
				l.light_color = a[0]
				l.omni_range = clampf(float(a[1]), 0.0, 200.0)
				l.shadow_enabled = bool(a[2])
			n = l
		"label":
			var lb := Label3D.new()
			var a: Variant = spec.get("label")
			if a is Array and (a as Array).size() >= 6 and a[0] is String and a[3] is Color:
				lb.text = String(a[0]).left(200)
				lb.font_size = clampi(int(a[1]), 1, 512)
				lb.pixel_size = clampf(float(a[2]), 0.0001, 1.0)
				lb.modulate = a[3]
				lb.billboard = clampi(int(a[4]), 0, 2) as BaseMaterial3D.BillboardMode
				lb.no_depth_test = bool(a[5])
			n = lb
		"prop":
			n = _make_prop(id, spec)
			if n == null:
				return
		_:
			n = Node3D.new()
	var pid := int(spec.get("p", -2))
	var parent: Node = owner if pid == -1 else owner.get_tree().current_scene
	if pid > 0 and pid < nodes.size() and nodes[pid] != null and is_instance_valid(nodes[pid]):
		parent = nodes[pid]
	n.top_level = bool(spec.get("top", false))
	parent.add_child(n)
	if spec.get("at") is Transform3D:
		n.global_transform = spec.at
	nodes[id] = n
	_ids[n.get_instance_id()] = id
	if String(spec.k) == "prop":
		var pl := NetLook.new(n, true)
		pl.nested = true
		props[id] = pl
		_sleep(n, id)
	_last[id] = spec.v
	_snap[id] = true
	_write(n, spec.v, 1.0)


## (copy) The runner freed it.
func drop(id: int) -> void:
	if id > 0 and id < nodes.size() and nodes[id] != null:
		props.erase(id)
		if is_instance_valid(nodes[id]):
			(nodes[id] as Node).queue_free()
		nodes[id] = null
		_last.erase(id)


## (copy) What changed on the runner: the numbers to ease to.
func take(data: PackedFloat32Array) -> void:
	if not ready:
		start()
	var i := 0
	while i + 2 <= data.size():
		var id := int(data[i])
		var mask := int(data[i + 1])
		i += 2
		var cur: PackedFloat32Array = _last.get(id, PackedFloat32Array())
		var fresh := cur.size() != SIZE
		if fresh:
			cur = PackedFloat32Array()
			cur.resize(SIZE)
		for f: int in _SLICES:
			if mask & f:
				var s: Array = _SLICES[f]
				if i + int(s[1]) > data.size():
					return
				for k in int(s[1]):
					cur[int(s[0]) + k] = data[i + k]
				i += int(s[1])
		if id > 0 and id < nodes.size() and nodes[id] != null:
			if fresh:   # never seen: read its own numbers for what wasn't sent
				var own := _read(nodes[id])
				for f: int in _SLICES:
					if not mask & f:
						var s: Array = _SLICES[f]
						for k in int(s[1]):
							cur[int(s[0]) + k] = own[int(s[0]) + k]
				_snap[id] = true
			_last[id] = cur


## (copy) Each frame: every part eases toward the runner's.
func tick(delta: float) -> void:
	if not ready:
		start()
	var k := 1.0 - exp(-EASE * delta)
	for id: int in _last:
		if id <= 0 or id >= nodes.size():
			continue
		var n: Variant = nodes[id]
		if n == null or not is_instance_valid(n):
			continue
		_write(n, _last[id], 1.0 if _snap.has(id) else k)
	_snap.clear()
	for id: int in props:
		var pl: NetLook = props[id]
		if is_instance_valid(pl.owner) and pl.owner.is_inside_tree():
			pl.tick(delta)


static func _write(n: Node3D, v: PackedFloat32Array, k: float) -> void:
	if v.size() < SIZE:
		return
	n.position = n.position.lerp(Vector3(v[0], v[1], v[2]), k)
	var r := n.rotation
	n.rotation = Vector3(lerp_angle(r.x, v[3], k), lerp_angle(r.y, v[4], k), lerp_angle(r.z, v[5], k))
	var s := Vector3(v[6], v[7], v[8])
	if absf(s.x) > 0.0001 and absf(s.y) > 0.0001 and absf(s.z) > 0.0001:
		n.scale = n.scale.lerp(s, k)
	n.visible = v[9] > 0.5
	var m := _mat(n)
	if m != null:
		m.albedo_color = m.albedo_color.lerp(Color(v[10], v[11], v[12], v[13]), k)
		m.emission = m.emission.lerp(Color(v[14], v[15], v[16]), k)
		m.emission_energy_multiplier = lerpf(m.emission_energy_multiplier, v[17], k)
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).transparency = lerpf((n as GeometryInstance3D).transparency, v[18], k)
	if n is Light3D:
		(n as Light3D).light_energy = lerpf((n as Light3D).light_energy, v[19], k)


## (runner) The parts made since the last call, described for the copies: [[id, spec]...].
func flush_new() -> Array:
	var out: Array = []
	for id: int in _pending:
		var n: Variant = nodes[id] if id < nodes.size() else null
		if n == null or not is_instance_valid(n):
			continue
		var spec := _prop_spec(n, int(_pending[id])) if props.has(id) else _spec(n, int(_pending[id]))
		if not spec.is_empty():
			specs[id] = spec
			out.append([id, spec])
	_pending.clear()
	return out


# ---------------------------------------------------------------- props (things with a script)

const _SHOTS := ["res://scripts/enemies/projectile.gd", "res://scripts/enemies/circuit/mortar_shell.gd", "res://scripts/enemies/shock_ring.gd"]


## Shots, shells, rings: the online shot system sends those, not the look. (By path: this file
## can't name scripts that use autoloads.)
static func _shot(n: Node) -> bool:
	var sc: Variant = n.get_script()
	while sc is Script:
		if (sc as Script).resource_path in _SHOTS:
			return true
		sc = (sc as Script).get_base_script()
	return false


func _add_prop(n: Node3D) -> int:
	var id := _add(n)
	var pl := NetLook.new(n, copy)
	pl.nested = true
	props[id] = pl
	if copy:
		_sleep(n, id)
	return id


## (copy) It stays as it is: no thinking, no hurting; the runner's poses it, hits go there.
## Only its script stops: it stays solid (you stand on ARGOSY's deck, your shots hit a blob).
func _sleep(n: Node, id: int) -> void:
	n.set_process(false)
	n.set_physics_process(false)
	n.set_process_input(false)
	n.set_process_unhandled_input(false)
	if n is AnimatableBody3D:   # a platform (ARGOSY's deck): moved straight by the look, still carries you
		(n as AnimatableBody3D).sync_to_physics = false
	n.set_meta(&"net_copy", true)
	n.set_meta(&"net_look", self)
	n.set_meta(&"net_id", id)


## (runner) Each prop's own look: [[id, numbers, its own state]...]. A thing that shows itself
## (net_state -> net_show: MOLTO's lava swaps materials) sends its state when it changes, and
## again now and then (updates can be lost).
func pack_props(full := false) -> Array:
	var out: Array = []
	var now := Time.get_ticks_msec()
	for id: int in props:
		var n: Variant = nodes[id] if id < nodes.size() else null
		if n == null or not is_instance_valid(n) or _pending.has(id):
			continue
		var pl: NetLook = props[id]
		if not pl.ready:
			pl.start()
		var d := pl.pack(full)
		var e: Array = [id, d]
		if (n as Node).has_method("net_state"):
			var s: Variant = (n as Node).call("net_state")
			if full or s != pl._state or now >= pl._state_next:
				pl._state = s
				pl._state_next = now + STATE_EVERY_MS
				e.append(s)
		if not d.is_empty() or e.size() > 2:
			out.append(e)
	return out


## (copy) The runner's props' looks.
func take_props(a: Array) -> void:
	for e: Variant in a:
		if e is Array and (e as Array).size() >= 2 and e[0] is int and e[1] is PackedFloat32Array and props.has(int(e[0])):
			var pl: NetLook = props[int(e[0])]
			pl.take(e[1])
			if (e as Array).size() >= 3 and is_instance_valid(pl.owner) and pl.owner.has_method("net_show"):
				pl.owner.call("net_show", e[2])


## A hit on a sleeping copy (Combat.strike): it shows here, the runner's takes it.
static func hit_copy(t: Node, kind: StringName, amount: float, at: Vector3, extra: int) -> HitResult:
	var r := HitResult.new()
	r.damage = amount
	if t.has_method("flash"):
		t.call("flash")
	var lk: Variant = t.get_meta(&"net_look", null)
	if lk is NetLook:
		var net := t.get_node_or_null(^"/root/Net")   # (by path: this file can't name autoloads)
		if net != null:
			net.call("hit_prop", (lk as NetLook).key, int(t.get_meta(&"net_id", 0)), String(kind), amount, at, extra)
	return r


func _prop_spec(n: Node3D, pid: int) -> Dictionary:
	var sc: Variant = n.get_script()
	if not sc is Script or not (sc as Script).resource_path.begins_with("res://scripts/"):
		return {}
	var d: Variant = n.call("net_spawn")
	return {k = "prop", s = (sc as Script).resource_path, d = d if d is Dictionary else {}, p = pid, v = _read(n), at = n.global_transform}


## (copy) A prop the runner made: built by its own script the same way, then put to sleep.
func _make_prop(id: int, spec: Dictionary) -> Node3D:
	var path: Variant = spec.get("s")
	if not path is String or not String(path).begins_with("res://scripts/") or not String(path).ends_with(".gd") or not ResourceLoader.exists(path):
		return null
	var sc := load(path) as GDScript
	if sc == null or not spec.get("d") is Dictionary:
		return null
	var has_make := false
	for m: Dictionary in sc.get_script_method_list():
		if m["name"] == "net_make":
			has_make = true
	if not has_make:
		return null
	var n: Variant = sc.call("net_make", owner, spec.d)
	return n if n is Node3D else null
