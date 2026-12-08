class_name LavaFloor
extends Node3D
## The arena floor as a grid of tiles that MOLTO heats up. Each tile is COOL, then
## WARN (a crust cracking open, glowing more and pulsing faster until it burns: get off
## it) and then HOT (molten lava). Drawn with Look's lava material: each tile tells the
## shader its own heat (0 -> 1 through the warning, 1 = molten) and gets a glowing rim, so
## you see which tiles are which (Lab > Look > lava_shader off: the old flat orange). Only the ground
## floor burns: ramps, towers, pillars, covers and vents above it are always safe.
## Touching lava hurts and pops you up in the air ("hot foot"), so you can always
## get out. No collision: it's a flat glow on the floor plus a height check.

signal player_burned

const COOL := 0
const WARN := 1
const HOT := 2

var grid := 12                 ## tiles per side
var arena_size := 92.0         ## the floor is arena_size x arena_size, centred on the origin
var damage := 14.0
var bounce := 10.0             ## upward kick when you touch lava
var burn_cooldown := 0.6
var floor_height := 0.45       ## feet below this (over a hot tile) = touching lava

var _warn_from := PackedFloat32Array()
var _hot_from := PackedFloat32Array()
var _hot_until := PackedFloat32Array()
var _tiles: Array[MeshInstance3D] = []
var _state := PackedByteArray()
var _clock := 0.0
var _burn_cd := 0.0
var _warn_mat: StandardMaterial3D
var _hot_mat: StandardMaterial3D
var _safe_mat: StandardMaterial3D
var _safe_until := PackedFloat32Array()   ## tiles shown as "safe" (cool blue) during a flood
var _beams: Array[MeshInstance3D] = []   ## tall green light over each safe tile, so you can find them from anywhere
var _beam_until := 0.0


func _ready() -> void:
	add_to_group("lava")
	top_level = true
	global_transform = Transform3D.IDENTITY
	var n := grid * grid
	for arr: PackedFloat32Array in [_warn_from, _hot_from, _hot_until, _safe_until]:
		arr.resize(n)
	_warn_from.fill(-1.0)
	_hot_from.fill(-1.0)
	_hot_until.fill(-1.0)
	_safe_until.fill(-1.0)
	_state.resize(n)
	_warn_mat = _mat(Color(1.0, 0.42, 0.0), Color(1.0, 0.4, 0.0), 1.0, true)
	_hot_mat = _mat(Color(1.0, 0.3, 0.05), Color(1.0, 0.35, 0.0), 3.0, false)
	_safe_mat = _mat(Color(0.3, 1.0, 0.35), Color(0.3, 1.0, 0.35), 1.2, false)
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.5
	beam_mesh.bottom_radius = 0.9
	beam_mesh.height = 14.0
	var beam_mat := _mat(Color(0.4, 1.0, 0.45), Color(0.4, 1.0, 0.45), 1.5, true)
	beam_mat.albedo_color.a = 0.3
	for i in 8:
		var b := MeshInstance3D.new()
		b.mesh = beam_mesh
		b.material_override = beam_mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.visible = false
		add_child(b)
		_beams.append(b)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (tile_size() - 0.25)
	for i in n:
		var m := MeshInstance3D.new()
		m.mesh = plane
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = tile_center(Vector2i(i % grid, i / grid)) + Vector3.UP * 0.03
		m.visible = false
		add_child(m)
		_tiles.append(m)


func _mat(albedo: Color, glow: Color, energy: float, see_through: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if see_through:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.6
	return m


func tile_size() -> float:
	return arena_size / grid


func tile_center(t: Vector2i) -> Vector3:
	var s := tile_size()
	return Vector3(-arena_size * 0.5 + (t.x + 0.5) * s, 0.0, -arena_size * 0.5 + (t.y + 0.5) * s)


func tile_at(p: Vector3) -> Vector2i:
	var s := tile_size()
	return Vector2i(clampi(int(floor((p.x + arena_size * 0.5) / s)), 0, grid - 1),
		clampi(int(floor((p.z + arena_size * 0.5) / s)), 0, grid - 1))


func all_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in grid:
		for x in grid:
			out.append(Vector2i(x, y))
	return out


## Heat these tiles: warn for warn_time (from `delay` seconds from now), then lava for hot_time.
func heat(tiles: Array, warn_time: float, hot_time: float, delay := 0.0) -> void:
	for t: Vector2i in tiles:
		var i := t.y * grid + t.x
		_warn_from[i] = _clock + delay
		_hot_from[i] = _clock + delay + warn_time
		_hot_until[i] = _clock + delay + warn_time + hot_time


## Show tiles as safe (cool blue) for a while - the islands in a flood.
func mark_safe(tiles: Array, time: float) -> void:
	for t: Vector2i in tiles:
		_safe_until[t.y * grid + t.x] = _clock + time
	_beam_until = _clock + time
	for i in _beams.size():
		_beams[i].visible = i < tiles.size()
		if i < tiles.size():
			_beams[i].position = tile_center(tiles[i]) + Vector3.UP * 7.0


## Everything cools right now (MOLTO stunned / dead).
func cool_all() -> void:
	_beam_until = 0.0
	_warn_from.fill(-1.0)
	_hot_from.fill(-1.0)
	_hot_until.fill(-1.0)
	_safe_until.fill(-1.0)


func state(t: Vector2i) -> int:
	return _state[t.y * grid + t.x]


## True while any tile is still warning or burning.
func busy() -> bool:
	for i in _hot_until.size():
		if _hot_until[i] > _clock:
			return true
	return false


## How far tile i is through its warning: 0 when it starts glowing, just under 1 when it
## burns (the shader opens the cracks wider and pulses faster as this rises).
func warn_progress(i: int) -> float:
	var span := _hot_from[i] - _warn_from[i]
	if span <= 0.0:
		return 0.99
	return clampf((_clock - _warn_from[i]) / span, 0.0, 0.99)


## 0 = fine, 1 = the floor under you is about to burn, 2 = it's lava (HUD warning).
func danger_under_player() -> int:
	var p := Players.local()   # the HUD warning: yours
	if p == null or p.global_position.y > 1.5:
		return 0
	return state(tile_at(p.global_position))


func count(s: int) -> int:
	var c := 0
	for v in _state:
		if v == s:
			c += 1
	return c


func _physics_process(delta: float) -> void:
	_clock += delta
	_burn_cd = maxf(_burn_cd - delta, 0.0)
	_glow(_clock)
	if _clock >= _beam_until:
		for b in _beams:
			b.visible = false
	var newly_hot := false
	for i in _tiles.size():
		var s := COOL
		if _clock >= _hot_from[i] and _clock < _hot_until[i]:
			s = HOT
		elif _clock >= _warn_from[i] and _clock < _hot_from[i]:
			s = WARN
		if s == HOT and _state[i] != HOT:
			newly_hot = true
		if s == HOT and Combat.zones_on:
			var ts := tile_size()
			Combat.zone_box(to_global(tile_center(Vector2i(i % grid, i / grid))) + Vector3.UP * floor_height * 0.5, Vector3(ts, floor_height, ts))
		var safe := s == COOL and _clock < _safe_until[i]
		_state[i] = s
		_draw(i, s, safe, warn_progress(i))
	if newly_hot:
		Sfx.play("sizzle")
	_burn_player()


## The warning and lava glow pulsing.
func _glow(t: float) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 14.0)
	_warn_mat.emission_energy_multiplier = 0.6 + pulse * 1.6
	_warn_mat.albedo_color.a = 0.6 + pulse * 0.35
	_hot_mat.emission_energy_multiplier = 2.6 + sin(t * 3.0) * 0.6


## Tile i as it is now: cool (hidden, or blue while safe), warning (how far: 0..1) or lava.
func _draw(i: int, s: int, safe: bool, progress: float) -> void:
	var m := _tiles[i]
	var show := s != COOL or safe
	if m.visible != show:
		m.visible = show
	if show:
		var want: Material = _hot_mat if s == HOT else (_warn_mat if s == WARN else _safe_mat)
		if s != COOL and Look.lava_shader:
			want = Look.lava_material()
			m.set_instance_shader_parameter("heat", 1.0 if s == HOT else progress)
			m.set_instance_shader_parameter("rim", 1.0)
		if m.material_override != want:
			m.material_override = want


## Online: the floor as friends see it, one byte a tile (state, safe, how far the warning is),
## then which tile each green beam stands on (255 = none).
func net_state() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_tiles.size() + _beams.size())
	for i in _tiles.size():
		var safe := _state[i] == COOL and _clock < _safe_until[i]
		var prog := int(warn_progress(i) * 15.0) if _state[i] == WARN else 0
		out[i] = _state[i] | (4 if safe else 0) | (prog << 3)
	for j in _beams.size():
		var b := _beams[j]
		out[_tiles.size() + j] = 255 if not b.visible else _tile_index(tile_at(b.position))
	return out


## Online (a friend's copy): draw what the runner's floor is.
func net_show(s: Variant) -> void:
	if not s is PackedByteArray or (s as PackedByteArray).size() != _tiles.size() + _beams.size():
		return
	var a: PackedByteArray = s
	_glow(Time.get_ticks_msec() * 0.001)
	var newly_hot := false
	for i in _tiles.size():
		var was := _state[i]
		_state[i] = clampi(a[i] & 3, COOL, HOT)
		newly_hot = newly_hot or (_state[i] == HOT and was != HOT)
		_draw(i, _state[i], (a[i] & 4) != 0, (a[i] >> 3) / 15.0)
	for j in _beams.size():
		var t := int(a[_tiles.size() + j])
		_beams[j].visible = t < _tiles.size()
		if t < _tiles.size():
			_beams[j].position = tile_center(Vector2i(t % grid, t / grid)) + Vector3.UP * 7.0
	if newly_hot:
		Sfx.play("sizzle")


func _tile_index(t: Vector2i) -> int:
	return t.y * grid + t.x


func _burn_player() -> void:
	if _burn_cd > 0.0:
		return
	for p: Node3D in Players.targets():   # everyone on a hot tile
		if p.global_position.y > floor_height or state(tile_at(p.global_position)) != HOT:
			continue
		_burn_cd = burn_cooldown
		p.take_hit(damage, Vector3.ZERO, "lava")
		p.velocity.y = maxf(p.velocity.y, bounce)
		Fx.kill_burst(p.global_position + Vector3.UP * 0.2, Color(1.0, 0.45, 0.1))
		player_burned.emit()
