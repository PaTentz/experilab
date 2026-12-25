class_name ParkWind
extends Node
## The weather's wind over the park: a breeze that comes and goes, a strong wind while the sky has its aurora storm, a storm while there's lightning. All that grows there reads it
## (assets/shaders/city/park_wind.gdshaderinc). Another weather only has to have its number here.

const SKY := {"aurora_storm": 0.6, "lightning": 1.0}   ## what the sky's rare events (Skies.EVENTS) do to it: 0 = still, 1 = a storm

var moves: Array[ShaderMaterial] = []   ## what it blows through
var hard := -1.0                        ## how hard it blows now (below 0: it hasn't started)
var _way := 0.6                         # which way (radians)
var _blown := 0.0                       # how many metres so far
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	hard = move_toward(hard, wants(), delta * 0.30) if hard >= 0.0 else wants()
	_way = 0.6 + 0.35 * sin(_t * 0.037)
	_blown += delta * (1.4 + 9.0 * hard)
	var wind := Vector4(cos(_way), hard, sin(_way), _blown)
	for m: ShaderMaterial in moves:
		m.set_shader_parameter(&"park_wind", wind)


## How hard it should blow.
func wants() -> float:
	return Look.park_wind * float(SKY.get(Skies.event, 0.25 + 0.10 * sin(_t * 0.11) + 0.06 * sin(_t * 0.29)))
