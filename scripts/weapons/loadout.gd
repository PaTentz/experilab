class_name Loadout
extends PlayerPart
## What you carry and how you switch, keyboard and mouse (docs/weapons.md "Carrying"). Every
## choice is a Lab switch (section "Carrying"; the section named "Loadout" is the Gun's, not this):
##   carry      everything (every weapon that exists, keys in the roster's order: 1 sword, 2 pistol...)
##              or a loadout of `slot_count` slots: keys 1, 2, 3... are the slots, a slot can be
##              empty, and you can carry nothing at all (only your punch)
##   switching  the number keys, the mouse wheel, and a radial while you hold B (or the mouse's
##              back side button): move the mouse toward a weapon, let go
##   items      cycled in fights (T, Z) or one throwable and one consumable set in your loadout
##   changing   anywhere / outside fights / only at a loadout rack; and on a fight's death screen
## Your slots and items are kept (Settings.keep); the switches are Lab knobs. The pause menu's
## LOADOUT page is where you set them. The controller switches its own way (Pad).

signal changed   ## the slots, the items or how you carry changed
signal switched(how: String)   ## you asked for a weapon: "key", "scroll" or "radial" (recordings)

enum Carry { EVERYTHING, LOADOUT }
enum Where { ANYWHERE, OUTSIDE_FIGHTS, AT_A_RACK }
enum ItemsMode { CYCLE, SET }

const MAX_SLOTS := 8

@export_group("What you carry")
## everything: every weapon that exists, on the number keys in their order. a loadout: only
## what you put in its slots (pause menu > LOADOUT); key 1 is the first slot, and so on.
@export_enum("everything", "a loadout") var carry := 0:
	set(v):
		carry = v
		_changed()
## How many slots a loadout has. Fewer = each choice matters more; more = more answers in a fight.
@export_range(1, 8) var slot_count := 4:
	set(v):
		slot_count = clampi(v, 1, MAX_SLOTS)
		_changed()

@export_group("Switching")
@export var number_keys := true      ## the number keys switch weapons (1 = the first)
@export var scroll_cycles := true    ## the mouse wheel steps through what you carry (down = the next one)
## Hold B (or the mouse's back side button): your weapons in a ring round the crosshair. Move
## the mouse toward one and let go to switch to it; let go without moving and nothing changes.
@export var radial := true
@export var radial_pick_px := 40.0   ## how far (pixels) you move the mouse before a weapon in the ring is picked: less = quicker but easier to pick by accident
@export_range(0.05, 1.0) var radial_time_scale := 1.0   ## game speed while the ring is open (1 = no slow-down, so picking costs real time)

@export_group("Items")
## cycle in fights: T and Z step through your throwables and consumables (as before). set in
## your loadout: one throwable and one consumable, picked on the LOADOUT page; no cycling.
@export_enum("cycle in fights", "set in your loadout") var items := 0:
	set(v):
		items = v
		_changed()

@export_group("Changing it")
## Where the LOADOUT page lets you change it: anywhere, outside fights (no fight on, no enemy
## after you), or only at a loadout rack (walk up to one and press E).
@export_enum("anywhere", "outside fights", "only at a rack") var change_where := 1
@export var change_on_retry := true   ## a fight's death screen: L opens the LOADOUT page, so you can change it before you try again

var at_rack := false   ## the LOADOUT page was opened at a rack (it says so; closing the menu ends it)
var radial_open := false
var radial_pick := -1   ## the weapon (its slot in Weapons) the mouse points at in the ring (-1: none)
var _radial_v := Vector2.ZERO
var _radial_by := &"weapon_radial"   # (the key it was opened with: letting go of that one closes it)
var _slots: Array[StringName] = []
var throwable: StringName = &""
var consumable: StringName = &""


func _ready() -> void:
	var kept: Array = Settings.get_kept("loadout_slots", [])
	_slots.clear()
	var first: Array = Weapons.ROSTER.default_loadout.map(func(d: WeaponDef) -> StringName: return d.id)   # (the roster says what a new player carries)
	for id: Variant in (kept if not kept.is_empty() else first):
		_slots.append(StringName(id))
	throwable = StringName(Settings.get_kept("loadout_throwable", ""))   # (none yet: the fire bow replaced the explosive)
	consumable = StringName(Settings.get_kept("loadout_consumable", "heal"))


func _changed() -> void:
	if is_node_ready():
		changed.emit()


# ---------------------------------------------------------------- the slots

## Your slots, `slot_count` of them, by weapon id (&"" = empty).
func slot_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for i in slot_count:
		out.append(_slots[i] if i < _slots.size() else &"")
	return out


## Put weapon `id` (&"" = nothing) in slot `i`. Already in another slot: the two trade places.
func set_slot(i: int, id: StringName) -> void:
	if i < 0 or i >= MAX_SLOTS:
		return
	while _slots.size() < MAX_SLOTS:
		_slots.append(&"")
	var was := _slots.find(id) if id != &"" else -1
	if was >= 0 and was != i:
		_slots[was] = _slots[i]
	_slots[i] = id
	Settings.keep("loadout_slots", _slots.map(func(s: StringName) -> String: return String(s)))
	_changed()


## Slot `i` takes the next weapon you could carry (then empty), going round.
func cycle_slot(i: int, dir := 1) -> void:
	var options: Array[StringName] = []
	for s: int in player.arsenal.weapons_on():
		options.append(Weapons.def(s).id)
	options.append(&"")
	var now := slot_ids()[i] if i < slot_count else &""
	set_slot(i, options[posmod(options.find(now) + dir, options.size())])


## The weapon on number key `n` (1 = the first), -1 if none (an empty slot, nothing there).
func weapon_on_key(n: int) -> int:
	if n < 1:
		return -1
	if carry == Carry.EVERYTHING:
		var there := player.arsenal.loadout()   # (only what exists: no gaps)
		return there[n - 1] if n <= mini(there.size(), 9) else -1
	var ids := slot_ids()
	if n > ids.size():
		return -1
	var s := Weapons.slot_of(ids[n - 1])
	return s if player.arsenal.loadout().has(s) else -1


## The number key a weapon is on (0: none).
func key_of(slot: int) -> int:
	if carry == Carry.EVERYTHING:
		var k := player.arsenal.loadout().find(slot) + 1
		return k if k <= 9 else 0
	var d := Weapons.def(slot)
	return slot_ids().find(d.id) + 1 if d != null else 0


# ---------------------------------------------------------------- items

## Set mode: the one item of this kind you carry (&"" = none).
func set_item(kind: StringName, id: StringName) -> void:
	if kind == Item.THROW:
		throwable = id
		Settings.keep("loadout_throwable", String(id))
	else:
		consumable = id
		Settings.keep("loadout_consumable", String(id))
	_changed()


func item_of(kind: StringName) -> StringName:
	return throwable if kind == Item.THROW else consumable


## Set mode: the next item of this kind that's on (then none), going round.
func cycle_item(kind: StringName) -> void:
	var options: Array[StringName] = []
	for it: Item in player.items.all():
		if it.belt == kind and it.shown():
			options.append(it.id)
	options.append(&"")
	set_item(kind, options[posmod(options.find(item_of(kind)) + 1, options.size())])


# ---------------------------------------------------------------- changing it

## There is something to change on the LOADOUT page: your slots, or the items you set (carrying everything: nothing).
func changes_anything() -> bool:
	return carry == Carry.LOADOUT or items == ItemsMode.SET


## A fight's death screen offers it (L).
func offered_on_retry() -> bool:
	return change_on_retry and changes_anything()


## Can you change your loadout right now? (The LOADOUT page asks; why_not() says why not.)
func can_change() -> bool:
	return why_not() == ""


## "" when you can change it now, else why not, in plain words.
func why_not() -> String:
	if change_on_retry and _on_death_screen():
		return ""
	match change_where:
		Where.OUTSIDE_FIGHTS:
			if in_fight():
				return "you can't change it in a fight"
		Where.AT_A_RACK:
			if not at_rack:
				return "change it at a loadout rack"
			if in_fight():
				return "you can't change it in a fight"
	return ""


## A fight on: a boss fight running (or counting down), a kit fight going, or an enemy after you.
func in_fight() -> bool:
	var run := get_tree().get_first_node_in_group("run")
	if run != null and int(run.get("state")) in [Run.State.WARMUP, Run.State.FIGHT]:
		return true
	if Fighters.any_fighting():
		return true
	return false


func _on_death_screen() -> bool:
	for a: Node in get_tree().get_nodes_in_group("fight_arenas"):
		if a is FightArena and (a as FightArena).lost:
			return true
	return false


# ---------------------------------------------------------------- switching (keyboard and mouse)

func _unhandled_input(event: InputEvent) -> void:
	if player == null or player.gun == null or not Screens.game_has_mouse():
		return
	if not player.arsenal.can_process() and not player.arsenal.bare():   # (hands locked: no switching)
		return
	if player.dash.stops_all():
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and number_keys:
		var n := int(k.physical_keycode) - int(KEY_1) + 1
		if n >= 1 and n <= 9:
			var w := weapon_on_key(n)
			if w >= 0:
				_switch(w, "key")
				get_viewport().set_input_as_handled()
			return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and scroll_cycles and not radial_open \
			and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_scroll(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)


## The next weapon you carry that isn't in one of your hands, going round.
func _scroll(way: int) -> void:
	var ars := player.arsenal
	var owned := ars.loadout()
	var second := ars.other_to if ars.swapping else ars.other   # (two: the gun is what changes)
	var at := maxi(owned.find(second if second >= 0 else ars.coming()), 0)
	var with_a_gun := ars.two_weapons and second < 0 and owned.any(func(s: int) -> bool: return Weapons.def(s).kind == WeaponDef.Kind.GUN)
	for i in range(1, owned.size()):
		var w := owned[posmod(at + way * i, owned.size())]
		if with_a_gun and Weapons.def(w).kind == WeaponDef.Kind.BLADE:   # (from a hammer: the blade comes with the next gun anyway; by itself it brings the last one back, and you'd never get past it)
			continue
		if not ars.will_hold(w):
			_switch(w, "scroll")
			return


## The ring: opens while you hold its key (it eats the mouse, so the view stays put), picks
## with the mouse, switches when you let go.
func _input(event: InputEvent) -> void:
	if player == null or player.gun == null:
		return
	if radial_open:
		var mm := event as InputEventMouseMotion
		if mm != null:
			_radial_v = (_radial_v + mm.relative).limit_length(radial_pick_px * 3.0)
			radial_pick = _radial_point(_radial_v)
			get_viewport().set_input_as_handled()
			return
		if (event is InputEventKey or event is InputEventMouseButton) and event.is_action(_radial_by) and not event.is_pressed():
			close_radial(not player.dash.stops_all())   # (in such a dash it closes without switching, as the keys and the wheel do nothing)
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed() or event.is_echo() \
			or not Screens.game_has_mouse() or not player.arsenal.can_process() or player.dash.stops_all():
		return
	if player.arsenal.paired() and event.is_action("swap_hands"):   # (whatever else you hold: Ctrl is your slide, Shift your dash)
		player.arsenal.swap_hands()
		get_viewport().set_input_as_handled()
	elif radial and event.is_action(radial_action(), not player.arsenal.paired()) and _something_to_pick():
		_radial_by = radial_action()
		open_radial()
		get_viewport().set_input_as_handled()


## The key of the ring: another one while you hold two weapons (B swaps your hands then).
func radial_action() -> StringName:
	return &"weapon_radial_two" if player.arsenal.paired() else &"weapon_radial"


## You carry something that isn't in your hands.
func _something_to_pick() -> bool:
	return player.arsenal.loadout().any(func(w: int) -> bool: return not player.arsenal.in_hands(w))


## What sits round the ring, from the top clockwise: your slots (-1 = an empty one), or, when
## you carry everything, every weapon you carry in key order.
func radial_weapons() -> Array[int]:
	var out: Array[int] = []
	if carry == Carry.EVERYTHING:
		return player.arsenal.loadout()
	var owned := player.arsenal.loadout()
	for id in slot_ids():
		var s := Weapons.slot_of(id)
		out.append(s if owned.has(s) else -1)
	return out


func open_radial() -> void:
	radial_open = true
	radial_pick = -1
	_radial_v = Vector2.ZERO
	Fx.set_wheel_slow(radial_time_scale)


func close_radial(pick: bool) -> void:
	if not radial_open:
		return
	radial_open = false
	Fx.set_wheel_slow(1.0)
	if pick and radial_pick >= 0:
		_switch(radial_pick, "radial")
	radial_pick = -1


## The weapon the mouse points at (-1: not moved far enough, or an empty slot).
func _radial_point(v: Vector2) -> int:
	if v.length() < radial_pick_px:
		return -1
	var ring := radial_weapons()
	if ring.is_empty():
		return -1
	var a := atan2(v.x, -v.y)   # (0 = up, clockwise; screen y is down)
	return ring[posmod(roundi(a / (TAU / ring.size())), ring.size())]


func _switch(w: int, how: String) -> void:
	if player.arsenal.will_hold(w):
		return
	player.arsenal.switch_to(w)
	switched.emit(how)


func _process(_delta: float) -> void:
	if radial_open and (player == null or not player.arsenal.can_process() or not Screens.game_has_mouse()):
		close_radial(false)   # (hands locked, a menu opened: the ring goes without switching)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func _init() -> void:
	lab_section = "Carrying"
	lab_tab = "Weapons"


func lab_needs() -> Dictionary:
	var picked := {"carry": [Carry.LOADOUT]}
	var wheel := {"radial": [true]}
	return {"slot_count": picked, "change_where": picked, "change_on_retry": picked, "radial_pick_px": wheel, "radial_time_scale": wheel}


## Cycling or setting your items: there's only one, the heal flask. Back in with a second one.
func lab_leaves_out() -> Array:
	return ["items"]
