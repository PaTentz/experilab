class_name HitMarker
extends HudWidget
## The small X on the crosshair when you hit something: white on a hit, orange on a weak spot, big and red on a kill, grey when it
## bounced off armour.

@export_group("Hit marker")
@export var hit_marker := true   ## a small X on the crosshair when you hit something (orange = weak spot, red = kill)
@export_range(0.0, 1.0, 0.05) var hit_marker_opacity := 1.0   ## how solid the X is: 1 = solid, 0 = gone
@export var hit_marker_color := Color(1.0, 1.0, 1.0)             ## the colour of the X on a normal hit
@export var hit_marker_weak_color := Color(1.0, 0.55, 0.1)       ## the colour of the X on a weak spot
@export var hit_marker_kill_color := Color(1.0, 0.15, 0.25)      ## the colour of the X on a kill
@export_range(0.2, 4.0, 0.05) var hit_marker_size := 1.0      ## how big the X is (1 = normal)
@export_range(0.0, 0.5, 0.01) var hit_marker_fade_in := 0.0   ## how long the X takes to appear, in seconds. 0 = at once (the snappiest)
@export_range(0.05, 1.0, 0.01) var hit_marker_time := 0.2     ## how long the X takes to fade, in seconds

const ARMOR_COLOR := Color(0.6, 0.7, 0.8, 0.8)
const CORNERS := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]

var flash := HudFlash.new()
var last: HitResult   ## the hit it shows


func setup() -> void:
	player.hit_confirmed.connect(func(result: HitResult) -> void:   # (every hit of yours: guns, the sword, punches, projectiles)
		last = result
		flash.start()
		queue_redraw())


func _process(delta: float) -> void:
	flash.tick(delta, hit_marker_fade_in, hit_marker_time)
	redraw_while(flash.left > 0.0 and hit_marker)


func draw_widget() -> void:
	if flash.left <= 0.0 or not hit_marker:
		return
	var col := hit_marker_color
	var long := 9.0
	var width := 3.0
	if last.armored:
		col = ARMOR_COLOR
		long = 5.0
		width = 2.0
	if last.crit:
		col = hit_marker_weak_color
		long = 12.0
	if last.killed:
		col = hit_marker_kill_color
		long = 16.0
		width = 4.0
	col.a = flash.left * col.a * flash.risen(hit_marker_fade_in) * hit_marker_opacity
	var edge := hud.crosshair.crosshair_edge_color
	edge.a *= hit_marker_opacity
	var r := 10.0 + (1.0 - flash.left) * 6.0
	draw_set_transform(middle(), 0.0, Vector2.ONE * hit_marker_size)
	for corner: Vector2 in CORNERS:
		var way := corner.normalized()
		draw_line(way * r, way * (r + long), edge, width + 2.0)
		draw_line(way * r, way * (r + long), col, width)
	draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {"hit_marker": [true]})
