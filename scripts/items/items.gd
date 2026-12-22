class_name Items
extends PlayerPart
## Your belts: every item you carry (Item): the nodes under Items in player.tscn. Two belts: throwables (G throws
## the selected one, T / D-pad left-right picks; none yet: the fire bow replaced the explosive,
## so G is free) and consumables (X uses, hold Square on a pad; Z / D-pad up-down picks). It
## ticks them, answers what the HUD / D-pad / pause menu / bosses ask about them, and refills
## them on a respawn and at a fight's start.

## Every kind of item, in belt order (the nodes stand in the same order). The position is also its number online (both games
## run the same build): add new ones at the END, here and in player.tscn.
const KINDS: Array[Script] = [
	preload("res://scripts/items/heal_flask.gd"),
]

var _list: Array[Item] = []
var _selected := {Item.THROW: 0, Item.USE: 0}


func setup() -> void:
	for n in get_children():
		var it := n as Item
		if it != null:
			it.player = player
			_list.append(it)


## Timers first, then the keys, then the uses in progress: a throw sees this frame's
## cooldown, a drink started now already counts this frame.
func _physics_process(delta: float) -> void:
	for it in _list:
		it.tick_timers(delta)
	var free := not player.dash.stops_all()
	if free and InputMap.has_action("throw") and Input.is_action_just_pressed("throw"):
		use(Item.THROW)
	if free and InputMap.has_action("heal") and Input.is_action_just_pressed("heal"):
		use(Item.USE)
	for it in _list:
		it.tick_use(delta)


## Every item, shown or not (the Lab, the online hookup, the recorder).
func all() -> Array[Item]:
	return _list


func get_item(id: StringName) -> Item:
	for it in _list:
		if it.id == id:
			return it
	return null


## Items set in your loadout (Loadout.items): only the one you picked of this kind.
## What's on a belt right now (only items that are on and allowed by the rules).
func belt(kind: StringName) -> Array[Item]:
	var out: Array[Item] = []
	var lo: Loadout = player.loadout if player != null else null
	var only: StringName = lo.item_of(kind) if lo != null and lo.items == Loadout.ItemsMode.SET else &"-"
	for it in _list:
		if it.belt == kind and it.shown() and (only == &"-" or it.id == only):
			out.append(it)
	return out


## The selected one on a belt (null: the belt is empty).
func current(kind: StringName) -> Item:
	var b := belt(kind)
	if b.is_empty():
		return null
	return b[posmod(int(_selected.get(kind, 0)), b.size())]


func cycle(kind: StringName, dir: int) -> void:
	var n := belt(kind).size()
	if n > 0:
		_selected[kind] = posmod(int(_selected.get(kind, 0)) + dir, n)


## Use the selected one on a belt. False if there's none or it can't be used now.
func use(kind: StringName) -> bool:
	var it := current(kind)
	return it != null and it.use()


## The item being used right now (drinking), or null.
func busy() -> Item:
	for it in _list:
		if it.in_use():
			return it
	return null


## How fast you can move now (an item in use slows you).
func move_mult() -> float:
	var it := busy()
	return it.use_move_mult if it != null else 1.0


## You got hit (a hit can waste what you're drinking).
func hurt() -> void:
	for it in _list:
		it.hurt()


func refill_all() -> void:
	for it in _list:
		it.refill()


## Online: an item's number (0 = none) and back.
static func number_of(it: Item) -> int:
	return KINDS.find(it.get_script()) + 1 if it != null else 0


static func id_of_number(n: int) -> StringName:
	if n < 1 or n > KINDS.size():
		return &""
	if _ids.is_empty():   # (read once: every friend's update asks)
		for k in KINDS:
			var it: Item = k.new()
			_ids.append(it.id)
			it.free()
	return _ids[n - 1]


static var _ids: Array[StringName] = []


## On a friend's screen: play what their item sent (see Item.net_event / show_remote).
static func show_remote(id: StringName, kind: String, args: Array, r: Node3D, at: Vector3) -> void:
	for k in KINDS:
		var it: Item = k.new()
		if it.id == id:
			it.show_remote(kind, args, r, at)
			it.free()
			return
		it.free()
