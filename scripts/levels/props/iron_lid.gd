@icon("res://assets/editor_icons/decor.svg")
class_name IronLid
extends Node3D
## The iron jump pad's plates (scenes/level_kit/looks/iron_pad.tscn): something is under them. It beats on them when
## you come near, and throws them open as it throws you. Plates: every node named Plate..., turned round their
## own X. Only the look: the pad it's on does the throwing (JumpPad.launched).

## How far the plates fly open as it throws you, in degrees.
@export_range(0.0, 120.0, 1.0) var opens_to := 72.0
## How long they take to fall shut again, in seconds.
@export_range(0.1, 3.0, 0.05) var shuts_in := 0.75
## How hard it beats on them from below while you're near, in degrees they jump. 0 = it keeps still.
@export_range(0.0, 30.0, 0.5) var beats := 7.0
## How near you have to be for that, in metres.
@export_range(0.0, 60.0, 1.0) var hears_you := 16.0

var _plates: Array[Node3D] = []
var _rest: Array[Basis] = []
var _up: PackedFloat32Array        # how far each is open now (degrees), and how fast it's going
var _speed: PackedFloat32Array
var _wait := 1.0
var _light: OmniLight3D
var _lit := 0.0
var _flare := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	for n in get_children():
		if n.name.begins_with("Plate"):
			_plates.append(n)
			_rest.append((n as Node3D).basis)
	_up.resize(_plates.size())
	_speed.resize(_plates.size())
	_light = get_node_or_null("Below") as OmniLight3D
	if _light != null:
		_lit = _light.light_energy
	_rng.seed = hash(global_position)
	_wait = _rng.randf_range(0.5, 3.0)
	var pad := get_parent() as JumpPad
	if pad != null and not Engine.is_editor_hint():
		pad.launched.connect(func(_who: Player) -> void: fly_open())
	set_process(not Engine.is_editor_hint())


func fly_open() -> void:
	_flare = 1.0
	for i in _plates.size():
		_up[i] = maxf(_up[i], opens_to * 0.55)
		_speed[i] = opens_to * _rng.randf_range(9.0, 13.0)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := cam.global_position.distance_to(global_position)
	var still := _flare <= 0.0
	_wait -= delta
	if _wait <= 0.0:
		_wait = _rng.randf_range(0.25, 0.5) if _rng.randf() < 0.45 else _rng.randf_range(1.2, 3.6)
		if near < hears_you and beats > 0.0 and still:   # (one fist: the plates next to each other jump, the others hardly)
			var hit := _rng.randf() * _plates.size()
			for i in _plates.size():
				var off := absf(wrapf(i - hit, -_plates.size() * 0.5, _plates.size() * 0.5))
				_speed[i] += beats * 22.0 * maxf(1.0 - off * 0.45, 0.08)
			_flare = 0.12
	_flare = maxf(_flare - delta * 2.2, 0.0)
	if _light != null:
		_light.light_energy = _lit * (1.0 + _flare * 5.0)
	var pull := opens_to * 7.0 / maxf(shuts_in * shuts_in, 0.01)   # (how hard they fall shut)
	for i in _plates.size():
		if _up[i] <= 0.0 and _speed[i] <= 0.0:
			continue
		_speed[i] -= pull * delta
		_up[i] += _speed[i] * delta
		if _up[i] > opens_to:
			_up[i] = opens_to
			_speed[i] = minf(_speed[i], 0.0)
		elif _up[i] < 0.0:   # (it clangs shut, with one small hop)
			_up[i] = 0.0
			_speed[i] = -_speed[i] * 0.22 if _speed[i] < -60.0 else 0.0
		_plates[i].basis = _rest[i] * Basis(Vector3.RIGHT, -deg_to_rad(_up[i]))
