class_name HudWidget
extends Control
## One piece of the HUD (scenes/ui/hud.tscn): what they all have in common. Each is a node of its own over the whole screen, drawn
## from the middle or the edges of it: hide it with its eye, or move it, in the scene, where its text also says which place of the Lab (F1)
## its settings are in. (The Lab keeps them all in one section, "HUD"; lab_layout.gd says which group shows where.)
##
## A new one: a script that extends this (draw_widget: what it looks like; _process: when it's drawn again), a node with it in
## hud.tscn, where the order of the nodes is what lies over what, and a line in hud.gd if something else asks it things.

const WAITING_DIM := 0.4   ## how bright your dashes are while you can't dash again yet (Dash Cooldown)

var hud: Hud         ## the HUD it's in: its fades, its other widgets
var player: Player   ## whose HUD it is

var lab_section := "HUD"   ## in the Lab (LabKnobs)
var lab_tab := "HUD & screen"

var _was_on := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(LabKnobs.GROUP)
	add_to_group(&"pop_ups")   # (drawn again when the Lab changes a setting, paused too)
	process_mode = Node.PROCESS_MODE_PAUSABLE   # (the Hud itself goes on while paused)
	hud = get_parent() as Hud
	player = hud.player if hud != null else null
	set_process(player != null)   # (the scene opened by itself: nothing to show)
	set_process_unhandled_input(player != null)
	if player != null:
		setup()


## Once, as the game starts: listen to the player here.
func setup() -> void:
	pass


## What it looks like now. Only called while there's a player.
func draw_widget() -> void:
	pass


func _draw() -> void:
	if is_instance_valid(player):
		draw_widget()


## Drawn again this frame while it's `on`, and once more as it ends, to wipe it.
func redraw_while(on: bool) -> void:
	if on or _was_on:
		queue_redraw()
	_was_on = on


## The middle of the screen: where the crosshair is.
func middle() -> Vector2:
	return size * 0.5
