extends Area2D

# Summit goal: win by touching the flag or crossing the goal line (the summit
# marker at local Y -320 — the HUD meter's tower top). The line check uses the
# player's ORIGIN so a pure trigger-area doesn't fire early.

# Local Y of the win line. The rage tower moves it (its flag stands on a ledge, not a chunk top).
@export var goal_line_local_y := -320.0
var _won := false

# Fired once on a win, for scenes that have no GameManager (the rage tower).
signal reached

@onready var flag_sprite: Sprite2D = $FlagSprite
@onready var flag_light: PointLight2D = get_node_or_null("FlagLight")
@onready var flag_glow: Sprite2D = get_node_or_null("FlagGlow")

func _ready() -> void:
	flag_sprite.texture = _make_flag_texture()
	if flag_light:
		RageArcade.juice.apply_glow(flag_light)
	if flag_glow:
		RageArcade.juice.apply_glow_sprite(flag_glow)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(Groups.PLAYER):
		_win()

func _physics_process(_delta: float) -> void:
	if _won:
		return
	var player = get_tree().get_first_node_in_group(Groups.PLAYER)
	if player == null:
		return
	# Up is negative: at or above the line = reached the top
	if player.global_position.y <= global_position.y + goal_line_local_y:
		_win()

func _win() -> void:
	if _won:
		return
	_won = true
	set_physics_process(false)
	reached.emit()
	# Typed, not duck-typed: has_method("victory") would silently skip the win screen if the
	# method were renamed; the cast is compile-checked.
	var game_manager: Variant = null
	if game_manager != null:
		game_manager.victory()

# Victory flag drawn in code (pole, gold knob, red pennant with gold trim)
func _make_flag_texture() -> ImageTexture:
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pole := Color(0.33, 0.21, 0.12)
	var pole_dark := Color(0.22, 0.14, 0.08)
	var gold := Color(1.0, 0.78, 0.2)
	var red := Color(0.82, 0.16, 0.14)
	var red_light := Color(0.95, 0.34, 0.26)
	var red_dark := Color(0.58, 0.1, 0.1)
	img.fill_rect(Rect2i(2, 1, 1, 30), pole)
	img.fill_rect(Rect2i(3, 1, 1, 30), pole_dark)
	img.fill_rect(Rect2i(1, 0, 4, 1), gold)
	img.fill_rect(Rect2i(4, 2, 12, 1), Color.BLACK)
	img.fill_rect(Rect2i(4, 3, 12, 1), gold)
	img.fill_rect(Rect2i(5, 4, 11, 1), red_light)
	img.fill_rect(Rect2i(5, 5, 11, 5), red)
	img.fill_rect(Rect2i(5, 10, 11, 2), red_dark)
	img.fill_rect(Rect2i(4, 12, 12, 1), Color.BLACK)
	img.fill_rect(Rect2i(4, 2, 1, 11), Color.BLACK)
	img.fill_rect(Rect2i(15, 2, 1, 11), Color.BLACK)
	return ImageTexture.create_from_image(img)
