extends RefCounted
## Fire, the way it was done: every pixel takes the heat of the one below it, a little cooler and a little to the side.
## shape 0: a wall of fire. 1: one flame, hot in the middle of the foot. 2: letters on fire (feed it a picture).

const HEAT := ["00000000", "14050600", "280608", "4a0800", "6e1000", "981a00", "c02c00", "e04400", "f06000", "ff8a0a", "ffa81c", "ffcc3c", "ffe27a", "fffbd0"]
const COLD := ["00000000", "04060c00", "0c1d0c", "1f3f1a", "2c5520", "3f6b28", "55822e", "6f9c3a", "8db24b", "adc95c", "c2d97c", "d5e790", "e8f5a8", "ffffff"]

var w: int
var h: int
var tex: ImageTexture
var cool := 2.0          # higher: lower flames
var strong := 1.0        # 0: out
var shape := 0
var _heat := PackedByteArray()
var _raw := PackedByteArray()
var _cols := PackedInt64Array()
var _feed := PackedInt32Array()
var _t := 0.0
var _seed := 77


func _init(w_: int, h_: int, shape_ := 0, cool_ := 2.0, cold := false) -> void:
	w = w_
	h = h_
	shape = shape_
	cool = cool_
	_heat.resize(w * h)
	_raw.resize(w * h * 4)
	for c: String in (COLD if cold else HEAT):
		_cols.append(Color(c).to_abgr32() if c.length() == 6 else 0)
	if shape != 2:
		for i in h:
			_burn()
	_show()


## Letters: burns where the picture is solid. One pixel of fire is `by` pixels of picture. `up`: rows of air above them.
func feed(img: Image, up: int, by := 2) -> void:
	_feed = PackedInt32Array()
	for y in h - up:
		for x in w:
			var p := Vector2i(x * by, y * by)
			if p.x < img.get_width() and p.y < img.get_height() and img.get_pixelv(p).a > 0.5:
				_feed.append((y + up) * w + x)


func tick(dt: float) -> void:
	_t += dt
	if _t < 0.055:
		return
	_t = fmod(_t, 0.055)
	_burn()
	_show()


func _burn() -> void:
	if shape == 2:
		for i in _feed:
			_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
			if (_seed >> 12) & 3 == 0:
				_heat[i] = int(13.0 * strong)
	else:
		var foot := (h - 1) * w
		for x in w:
			var v := 13.0 * strong
			if shape == 1:
				var d := absf(x - w * 0.5 + 0.5) / (w * 0.5)
				v *= clampf(1.45 - d * 1.75, 0.0, 1.0)
			_heat[foot + x] = int(v)
	var chance := int(cool * 64.0)
	for y in h - 1:
		var row := y * w
		for x in w:
			var v := _heat[row + w + x]
			if v == 0:
				_heat[row + x] = 0
				continue
			_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
			var r := _seed >> 12
			if (r & 127) < chance:
				v -= 1
			if chance > 128 and (r >> 7 & 127) < chance - 128:
				v -= 1
			var to := x + ((r >> 14) % 3) - 1
			if to < 0:
				to += w
			elif to >= w:
				to -= w
			_heat[row + to] = maxi(0, v)


func _show() -> void:
	for i in _heat.size():
		_raw.encode_u32(i * 4, _cols[_heat[i]])
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, _raw)
	if tex == null:
		tex = ImageTexture.create_from_image(img)
	else:
		tex.update(img)
