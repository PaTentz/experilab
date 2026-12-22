class_name LoadoutPage
extends VBoxContainer
## The pause menu's LOADOUT page (Pause.loadout; its layout: scenes/ui/pause_menu.tscn, Loadout): what you carry.
## Carrying a loadout (Lab "Carrying"): your slots, keys 1, 2, 3... (press one: the next weapon you could carry goes in,
## then empty; a weapon already in another slot trades places), and with items set in your loadout, your throwable and
## consumable. Carrying everything: the controller's weapon wheel (8 slots, up then clockwise). Where you can change it is
## the Lab's rule (outside fights, at a rack...); the page says when you can't.

var slots: Array[Button] = []     ## your loadout's, one per Loadout.MAX_SLOTS
var wheel: Array[Button] = []     ## the controller's wheel, one per Pad.SLOTS, up then clockwise

@onready var back: Button = %LoadoutBack   ## (the pause menu wires it)
@onready var why: Label = %Why             ## why you can't change it, or what this is
@onready var carry_part: Control = %Carry
@onready var items_part: Control = %Items
@onready var throw_button: Button = %Throw
@onready var use_button: Button = %Use
@onready var _wheel_part: Control = %Wheel
@onready var _wheel_reset: Button = %DefaultWheel
@onready var _belts: Label = %Belts


func _ready() -> void:
	for b: Button in %Slots.get_children():
		b.pressed.connect(_cycle_slot.bind(slots.size()))
		slots.append(b)
	throw_button.pressed.connect(_cycle_item.bind(Item.THROW))
	use_button.pressed.connect(_cycle_item.bind(Item.USE))
	for b in %Ring.get_children():
		if b is Button:
			(b as Button).pressed.connect(cycle_wheel.bind(wheel.size()))
			wheel.append(b)
	(%WheelMid as Label).text = "hold %s" % Pad.button_for("pad_swap")
	_wheel_reset.pressed.connect(func() -> void:
		Settings.set_wheel([])
		refresh())


## Your player's loadout (null: no player yet).
static func yours() -> Loadout:
	var p := Players.local()
	return p.loadout if p != null else null


## The first button of whichever part shows (a controller's focus).
func first() -> Control:
	if carry_part.visible and slots[0].visible:
		return slots[0]
	if items_part.visible:
		return throw_button if throw_button.visible else use_button
	return wheel[0]


func _cycle_slot(i: int) -> void:
	var lo := yours()
	if lo != null and lo.can_change():
		lo.cycle_slot(i)
	refresh()


func _cycle_item(kind: StringName) -> void:
	var lo := yours()
	if lo != null and lo.can_change():
		lo.cycle_item(kind)
	refresh()


## Put the next weapon you carry (after the one there now; then empty) into slot "i" of the wheel's first page. The weapon
## leaves its old slot, and what was here takes that place.
func cycle_wheel(i: int) -> void:
	var player := Players.local()
	if player == null:
		return
	var there: Array = Pad.wheel_slots()
	var now: int = there[i]
	var options: Array = player.arsenal.loadout().duplicate()
	options.append(-1)
	var next: int = options[(options.find(now) + 1) % options.size()]
	var was := there.find(next) if next >= 0 else -1
	there[i] = next
	if was >= 0 and was != i:
		there[was] = now
	Settings.set_wheel(there)
	refresh()


## Everything as it is now.
func refresh() -> void:
	var player := Players.local()
	var lo := yours()
	var carrying := lo != null and lo.carry == Loadout.Carry.LOADOUT
	var set_items := lo != null and lo.items == Loadout.ItemsMode.SET
	var locked := lo.why_not() if lo != null else ""
	carry_part.visible = carrying or set_items
	_wheel_part.visible = not carrying
	_wheel_reset.visible = not carrying
	_say_why(lo, carrying, locked)
	_show_slots(player, lo, carrying, locked != "")
	items_part.visible = set_items
	if set_items:
		_show_items(player, lo, locked != "")
	for i in wheel.size():
		var w: int = Pad.wheel_weapon(i) if player != null else -1
		wheel[i].text = Weapons.title_of(w) if Weapons.def(w) != null else "—"
	_belts.visible = not set_items
	_show_belts(player.items if player != null else null)


func _say_why(lo: Loadout, carrying: bool, locked: String) -> void:
	why.text = locked
	why.visible = locked != "" and carry_part.visible
	if lo != null and not carrying and locked == "":   # (nothing to pick: say so, and where to change that)
		why.text = "you carry every weapon  ·  Lab > Weapons > switching and carrying: a loadout, to pick your own"
		why.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		why.visible = true
	elif lo != null and lo.at_rack and locked == "":
		why.text = "at a loadout rack"
		why.add_theme_color_override("font_color", Color(UiStyle.GOLD, 0.9))
		why.visible = true
	else:
		why.add_theme_color_override("font_color", UiStyle.DANGER)


func _show_slots(player: Player, lo: Loadout, carrying: bool, locked: bool) -> void:
	var ids: Array[StringName] = []
	if lo != null:
		ids = lo.slot_ids()
	for i in slots.size():
		var b := slots[i]
		b.visible = carrying and i < ids.size()
		if b.visible:
			var at := Weapons.slot_of(ids[i])
			var d := Weapons.def(at) if player.arsenal.weapons_on().has(at) else null   # (one that doesn't exist: an empty slot)
			b.text = "%d   %s" % [i + 1, d.title if d != null else "-"]
			b.disabled = locked


func _show_items(player: Player, lo: Loadout, locked: bool) -> void:
	var t := player.items.get_item(lo.throwable) if lo.throwable != &"" else null
	var u := player.items.get_item(lo.consumable) if lo.consumable != &"" else null
	throw_button.text = "throw (%s):  %s" % [_key("throw"), t.title if t != null else "none"]
	use_button.text = "use (%s):  %s" % [_key("heal"), u.title if u != null else "none"]
	throw_button.disabled = locked
	use_button.disabled = locked
	throw_button.visible = player.items.all().any(func(it: Item) -> bool: return it.belt == Item.THROW)   # (no throwable exists now)


func _key(action: String) -> String:
	return Keys.name_of(action, false, false)


# What is on your belts, and the keys for them.
func _show_belts(belts: Items) -> void:
	var thrown := ""   # (no throwables yet: their line stays hidden)
	var used := "none"
	if belts != null:
		if not belts.belt(Item.THROW).is_empty():
			thrown = " → ".join(belts.belt(Item.THROW).map(func(it: Item) -> String: return it.title))
		if not belts.belt(Item.USE).is_empty():
			used = " → ".join(belts.belt(Item.USE).map(func(it: Item) -> String: return "%s ×%d" % [it.title, int(it.charges)]))
	var line := ("THROWABLES  (%s cycles · %s throws):  %s\n" % ["D-pad left / right" if Pad.using_pad else _key("throwable_next"),
		Pad.button_for("throw") if Pad.using_pad else _key("throw"), thrown]) if thrown != "" else ""
	_belts.text = line + "CONSUMABLES  (%s cycles · hold %s to use):  %s" % [
		"D-pad up / down" if Pad.using_pad else _key("item_next"), Pad.button_for("pad_use") if Pad.using_pad else _key("heal"), used]
