extends SceneTree
## Makes the wind you hear at high speed (assets/sounds/wind_loop.res, the Wind node of player.tscn):
## godot --headless --path . -s tools/wind_loop.gd
## Soft noise with slow gusts, its end faded into its start so it loops unheard. The same every time (seed).

const OUT := "res://assets/sounds/wind_loop.res"
const RATE := 22050
const SECONDS := 3.0


func _initialize() -> void:
	print("%s: %s" % [OUT, error_string(ResourceSaver.save(_wind(), OUT))])
	quit()


func _wind() -> AudioStreamWAV:
	var n := int(RATE * SECONDS)
	@warning_ignore("integer_division")
	var fade := RATE / 4
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var low := 0.0
	var lower := 0.0
	var top := 0.001
	for i in n + fade:
		low += 0.16 * (rng.randf_range(-1.0, 1.0) - low)
		lower += 0.02 * (low - lower)
		var t := TAU * i / float(n)
		raw[i] = (low - lower) * (0.8 + 0.13 * sin(t * 2.0) + 0.07 * sin(t * 5.0))
		top = maxf(top, absf(raw[i]))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v := raw[i]
		if i < fade:
			var k := float(i) / fade
			v = v * sqrt(k) + raw[n + i] * sqrt(1.0 - k)
		bytes.encode_s16(i * 2, int(clampf(v / top, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w
