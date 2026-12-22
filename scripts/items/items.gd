class_name Items
extends Node
## Your belts: every item you carry (Item), built from KINDS. Two belts: throwables (G throws the selected one, T or
## D-pad left-right picks; no item is one yet) and consumables (X uses, hold Square on a pad; Z or D-pad up-down picks).
## It ticks them, answers what the HUD, the pause menu and the bosses ask about them, and refills them on a respawn and
## at a fight's start. The player builds it (player.items).

## Every kind of item, in belt order. The position is also its number online (both games
## run the same build): add new ones at the END.
const KINDS: Array[Script] = [
	preload("res://scripts/items/heal_flask.gd"),
]

static var _ids: Array[StringName] = []   ## each kind's id, in KINDS' order (id_of_number)

var player: Player
var _list: Array[Item] = []
var _selected := {Item.THROW: 0, Item.USE: 0}


func _ready() -> void:
	for kind in KINDS:
		var it: Item = kind.new()
		it.player = player
		it.name = String(it.id).capitalize().replace(" ", "")
		_list.append(it)
		add_child(it)


## Timers first, then the keys, then the uses in progress: a throw sees this tick's cooldown, a drink started now already
## counts this tick.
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


## What's on a belt right now: the items that are on and allowed by the rules (with the items set in your loadout: only
## the one you picked for this belt).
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


## On a friend's screen: play what their item sent (see Item.net_event / show_remote).
static func show_remote(id: StringName, kind: String, args: Array, r: Node3D, at: Vector3) -> void:
	for k in KINDS:
		var it: Item = k.new()
		if it.id == id:
			it.show_remote(kind, args, r, at)
		it.free()
