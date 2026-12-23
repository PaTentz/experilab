class_name HitNumbers
extends CanvasLayer
## The damage numbers and words that pop up over what you hit (Fx.damage_number, Fx.word). They're drawn on the
## screen over the spot, so they read the same near and far. How they look is set on Fx (the Lab's section FX).

const SAME_BLOW := 0.06   ## hits this close together (seconds) are one blow, a shotgun's pellets: one number, whatever Number Join says
const SAME_SPOT := 3.0    ## ...when they're no further apart than this (metres)
const ABOVE := Vector3.UP * 0.3   ## a number starts this far over the hit

## Everything that's up now, the oldest first.
var shown: Array[HitNumber] = []
## The damage number the next hit may still add to (null: none).
var last: HitNumber


## One number or word on the screen.
class HitNumber:
	var label: Label
	var at := Vector3.ZERO        ## what it's pinned over (world)
	var offset := Vector2.ZERO    ## how far from there on the screen, in pixels
	var is_word := false
	var amount := 0.0             ## all the damage in it
	var crit := false
	var scale_mult := 1.0
	var made_at_size := 1.0       ## its size setting when it was made
	var age := 0.0                ## seconds of its life gone (a hit adding up gives it a new one)
	var up_for := 0.0             ## seconds since it came (adding up doesn't fade it in again)
	var hit_at := 0.0             ## Fx.now() of the last hit in it


func _init() -> void:
	name = "DamageNumbers"
	layer = UiLayers.HIT_NUMBERS


func _process(delta: float) -> void:
	step(0.0 if get_tree().paused else delta)


## The whole damage a hit did (head bonus included). Crits are bigger, orange, with "!". Hits landing together on one
## spot (pellets, head and body alike) add up into ONE number; it turns critical if any of them was a head hit.
func add_damage(at: Vector3, amount: float, crit: bool, scale_mult: float) -> void:
	if _joins_last(at):
		_add_to_last(at, amount, crit)
		return
	var n := HitNumber.new()
	n.at = at + ABOVE
	n.amount = amount
	n.crit = crit
	n.scale_mult = scale_mult
	n.made_at_size = Fx.number_size * Fx.pop_size
	n.hit_at = Fx.now()
	var look := LabelSettings.new()
	_style_damage(look, crit, scale_mult)
	_put_up(n, _damage_text(n), look)
	n.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-0.5, 0.25)) * Fx.number_scatter * px()
	last = n


## A word rising from a spot (a condition starting, a reaction: "SHATTER"), in its colour.
func add_word(at: Vector3, text: String, color: Color) -> void:
	var size_px := Fx.word_size * Fx.pop_size * px()
	var look := LabelSettings.new()
	look.font_size = maxi(int(size_px), 6)
	look.font_color = color.lightened(0.1)
	look.outline_size = maxi(int(size_px * 0.22), 2)
	look.outline_color = Color(0.05, 0.03, 0.08)
	var n := HitNumber.new()
	n.is_word = true
	n.at = at
	n.made_at_size = Fx.word_size * Fx.pop_size
	n.offset = Vector2(0.0, -10.0 * px())
	_put_up(n, text, look)


## Pins each one over its spot, floats it up, pops it, fades it.
func step(delta: float) -> void:
	if shown.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var pixel := px()
	for i in range(shown.size() - 1, -1, -1):
		var n := shown[i]
		n.age += delta
		n.up_for += delta
		var life := n.age / maxf(Fx.word_time if n.is_word else Fx.number_time, 0.05)
		if life >= 1.0:
			n.label.queue_free()
			shown.remove_at(i)
		elif cam == null or cam.is_position_behind(n.at):
			n.label.visible = false
		else:
			_place(n, life, cam, pixel)


## All gone at once (a restart).
func clear() -> void:
	for n in shown:
		n.label.queue_free()
	shown.clear()
	last = null


## Screen pixels per 1080p pixel (they keep their look at any resolution).
func px() -> float:
	return maxf(get_viewport().get_visible_rect().size.y, 1.0) / 1080.0


func _joins_last(at: Vector3) -> bool:
	return shown.has(last) and Fx.now() - last.hit_at < maxf(Fx.number_join, SAME_BLOW) and last.at.distance_to(at + ABOVE) < SAME_SPOT


func _add_to_last(at: Vector3, amount: float, crit: bool) -> void:
	last.amount += amount
	if Fx.number_join > SAME_BLOW:   # (a running total: it stays with the hits and pops on each)
		last.hit_at = Fx.now()
		last.at = at + ABOVE
		last.age = 0.0
	if crit and not last.crit:
		last.crit = true
		_style_damage(last.label.label_settings, true, last.scale_mult)
	last.label.text = _damage_text(last)
	last.label.size = last.label.get_minimum_size()


func _put_up(n: HitNumber, text: String, look: LabelSettings) -> void:
	n.label = Label.new()
	n.label.label_settings = look
	n.label.text = text
	n.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.label.visible = false   # placed on the next frame
	add_child(n.label)
	n.label.size = n.label.get_minimum_size()
	shown.append(n)


func _place(n: HitNumber, life: float, cam: Camera3D, pixel: float) -> void:
	var rise := (Fx.word_rise if n.is_word else Fx.number_rise) * pixel * (1.0 - (1.0 - life) * (1.0 - life))   # ease out
	var from := Fx.word_pop if n.is_word else Fx.number_pop * (1.1 if n.crit and Fx.number_pop > 1.0 else 1.0)
	var pop := lerpf(from, 1.0, clampf(n.age / 0.1, 0.0, 1.0))
	var size_now := (Fx.word_size if n.is_word else Fx.number_size) * Fx.pop_size
	n.label.pivot_offset = n.label.size * 0.5
	n.label.scale = Vector2.ONE * pop * (size_now / maxf(n.made_at_size, 0.01))   # (changed in the Lab while it's up: it follows)
	n.label.position = cam.unproject_position(n.at) + n.offset - n.label.size * 0.5 + Vector2(0.0, -rise)
	n.label.modulate.a = _opacity(n, life)
	n.label.visible = true


func _opacity(n: HitNumber, life: float) -> float:
	var fade_in := Fx.word_fade_in if n.is_word else Fx.number_fade_in
	var from := Fx.word_fade_from if n.is_word else Fx.number_fade_from
	var out := (1.0 - clampf((life - from) / (1.0 - from), 0.0, 1.0)) * (Fx.word_opacity if n.is_word else Fx.number_opacity) * Fx.pop_opacity
	return out * clampf(n.up_for / fade_in, 0.0, 1.0) if fade_in > 0.0 else out


func _damage_text(n: HitNumber) -> String:
	return TimeToKill.text(n.amount) + ("!" if n.crit else "")


func _style_damage(look: LabelSettings, crit: bool, scale_mult: float) -> void:
	var size_px := Fx.number_size * Fx.pop_size * (Fx.number_crit_scale if crit else 1.0) * scale_mult * px()
	look.font_size = maxi(int(size_px), 6)
	look.font_color = Fx.number_crit_color if crit else Fx.number_color
	look.outline_size = int(size_px * Fx.number_outline)
	look.outline_color = Color(0.15, 0.05, 0.2)
