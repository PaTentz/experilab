# Juice.gd — global "game feel" helpers (Autoload): hit-stop, particle bursts,
# screen flashes, and the shared glow texture. Single-line polish for any object.
extends Node

var home: Node = null   # where bursts and flashes go; null = the running scene (RageArcade sets it)

func hit_stop(duration: float = 0.08) -> void:
	var prior_scale: float = Engine.time_scale
	Engine.time_scale = 0.0
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = prior_scale

func spawn_burst(global_pos: Vector2, color: Color = Color.WHITE, amount: int = 12, speed: float = 110.0) -> void:
	# Guarded: the autoload can be called before it's in the tree (tests, early setup)
	if not is_inside_tree():
		return
	var scene := home if home != null else get_tree().current_scene
	if scene == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = max(1, amount)
	p.lifetime = 0.5
	p.local_coords = false
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, 320)
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	p.color = color
	p.z_index = 20
	scene.add_child(p)
	p.global_position = global_pos
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func flash_screen(color: Color = Color(1, 1, 1, 0.5), duration: float = 0.3) -> void:
	if not is_inside_tree():
		return
	var scene := home if home != null else get_tree().current_scene
	if scene == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 100
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	scene.add_child(layer)
	var tween := create_tween()
	tween.tween_property(rect, "modulate:a", 0.0, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(layer.queue_free)

var _glow_texture: ImageTexture

# Cached soft radial glow (white, quadratic falloff) shared by all 2D lights
func get_glow_texture() -> ImageTexture:
	if _glow_texture == null:
		var size := 64
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var c := size / 2.0
		for y in size:
			for x in size:
				var d: float = Vector2(x + 0.5 - c, y + 0.5 - c).length() / (c - 1.0)
				if d <= 1.0:
					img.set_pixel(x, y, Color(1, 1, 1, pow(1.0 - d, 2.0)))
		_glow_texture = ImageTexture.create_from_image(img)
	return _glow_texture

func apply_glow(light: PointLight2D) -> void:
	light.texture = get_glow_texture()
	light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func apply_glow_sprite(sprite: Sprite2D) -> void:
	sprite.texture = get_glow_texture()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
