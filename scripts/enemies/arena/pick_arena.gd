class_name PickArena
extends FightArena
## A hall where you choose who you fight: one line-up after the other (Lineups), with Page Down and Page Up, Home for the same one again.
## It never ends by winning: the bodies stay, and you call the next ones when you like. Dying and starting over brings the same ones.
## They come in at its SPAWN spots, in order, the ones there's no spot left for in rings round them.

## Who you can fight here, in this order. Each is a file (EnemyLineup): a name and who comes.
@export var lineups: Array[EnemyLineup] = []
## Seconds until they know where you are, after they come in. More = a longer calm; less = they come at once.
@export_range(0.05, 10.0, 0.05) var they_find_you_after := 0.6

static var chosen := 0   ## which one is up now (stays over a retry)

const WRITES_AT := Vector2(24, 74)   # who they are: top left, under your kills and coins (scenes/ui/hud.tscn)

var _label: Label


func _ready() -> void:
	super()
	_write_label()
	bring(chosen)


## Whoever is here goes, and line-up number `which` comes in (round again past the last).
func bring(which: int) -> void:
	if lineups.is_empty():
		return
	chosen = posmod(which, lineups.size())
	Volley.clear_all(get_tree(), all_fighters())
	for f in find_children("*", "Fighter", true, false):
		f.get_parent().remove_child(f)
		f.queue_free()
	Fx.clear_dead()
	var at := spots(ArenaSpot.Kind.SPAWN)
	var line := lineups[chosen]
	Fighters.fight_on(self, line.at_once if line.at_once > 0 else at_once)
	var n := 0
	for e in line.who:
		if e == null or e.fighter == null:
			continue
		for i in e.count:
			var f := e.fighter.instantiate() as Fighter
			if e.def != null:
				f.def = e.def
			add_child(f)
			f.place_at(_place_of(n, at))
			f.rotation.y = at[n % at.size()].global_rotation.y
			f.reset_physics_interpolation()
			_hook(f)
			get_tree().create_timer(they_find_you_after, false, true).timeout.connect(f.notice_if_idle)
			n += 1
	_tell()


# The spots first, one each; then rings of them round the spots, a little further out each time round.
func _place_of(i: int, at: Array[ArenaSpot]) -> Vector3:
	if at.is_empty():
		return global_position
	@warning_ignore("integer_division")
	var ring := i / at.size()
	var spot := at[i % at.size()].global_position
	if ring == 0:
		return spot
	@warning_ignore("integer_division")
	return spot + Vector3.RIGHT.rotated(Vector3.UP, ring * 2.4) * (1.6 + 0.9 * sqrt(float(ring)))


func _on_fighter_died() -> void:
	_tell.call_deferred()   # (nothing ends here: the next ones come when you call them)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or lost:
		return
	var to := {KEY_PAGEDOWN: chosen + 1, KEY_PAGEUP: chosen - 1, KEY_HOME: chosen}
	if to.has(key.physical_keycode):
		get_viewport().set_input_as_handled()
		bring(to[key.physical_keycode])


func _write_label() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Who"
	layer.layer = 3   # (under the menus)
	_label = Label.new()
	_label.position = WRITES_AT
	_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_label)
	add_child(layer)


func _tell() -> void:
	if _label == null or lineups.is_empty():
		return
	var line := lineups[chosen]
	_label.text = "%d of %d: %s\n%s\nPage Down: next   Page Up: the one before   Home: again" % [chosen + 1, lineups.size(), line.title, line.about]
