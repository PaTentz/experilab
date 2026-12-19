extends ColorRect
# The castle stone beside the rage tower (wide windows): RageHud's left and right panels. Solid, and fixed to the
# tower's walls. Only a picture: no nodes per stone, no collisions.

const STONE := preload("res://prototypes/tower/scripts/rage/rage_stone.gdshader")

var _mat := ShaderMaterial.new()


func setup(tower_on_right: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_priority = 1000   # after the camera has moved, or the stone would trail the walls by a frame
	_mat.shader = STONE
	_mat.set_shader_parameter("tower_on_right", tower_on_right)
	material = _mat
	resized.connect(func(): _mat.set_shader_parameter("size", size))


func _process(_delta: float) -> void:
	if visible:
		_mat.set_shader_parameter("scroll", top_of_screen())


# The tower's y at the top edge of the screen (shake and all), as the walls are drawn this frame. The sides never
# zoom: zoomed in, they keep their size and follow the middle of the view.
func top_of_screen() -> float:
	var half := get_viewport().get_visible_rect().size * 0.5
	return (get_viewport().canvas_transform.affine_inverse() * half).y - half.y
