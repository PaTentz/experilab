class_name Arsenal
extends PlayerPart
## The holder of your weapons (docs/weapons.md "The holder"): one WeaponInstance per weapon, which
## one is in your hands, switching (putting one away, raising the next), what you carry. It works no
## weapon itself: each weapon's handler (the Gun, the Sword, the Swinger) is told when your hands
## change and does its own part. What you carry and the keys that switch are the Loadout's
## (player.loadout); this follows them.
## Two at once (Two Weapons): a blade and a gun go together, one in each hand. `weapon` stays the main one (the blade:
## enemies, recordings and the picture from behind go by it), `other` is the gun, main_side says which hand is which.
## What you want to know about one of the two you ask with its handler: slot_of, def_of, hand_of, changing.

## Your hands now hold `slot` (half-way through a switch, or at once). Weapons.def(slot) says
## which weapon. (Holding two: the one that changed.)
signal swapped(slot: int)

# The weapon events: whatever weapon it is, it tells these (WeaponHandler.tell_used
# and the rest), so enemies reading you, your state, recordings and the HUD hear every weapon the
# same way. `action` says which of the weapon's actions (&"fire", &"slash", &"guard", a sword move).
signal used(d: WeaponDef, action: StringName)       ## an action started: a shot left, a swing began
signal charging(d: WeaponDef, action: StringName)   ## a held action began charging (the rail)
signal released(d: WeaponDef, action: StringName)   ## a held action was let go: fired, or dropped
signal landed(d: WeaponDef, action: StringName, result: HitResult)   ## one of its hits landed (what it threw too)
signal blocked(d: WeaponDef, action: StringName, perfect: bool)     ## it stopped a hit on you (a guard, a deflect)

@export_group("Swap time")
## Seconds to switch weapons (you can't use either meanwhile): the one in your hands goes down,
## the next comes up half-way. Less = snappier switches; more = a switch costs you time.
@export_range(0.0, 1.5, 0.01) var swap_time := 0.15

@export_group("Two weapons at once")
## On: you hold the sword and a gun at the same time, one in each hand. Left click is your left hand, right click your right one. The guard moves to F and the buttons on the side of your mouse, B swaps your hands, R is the gun's other shot, the weapon wheel moves to the middle mouse button. You can't punch meanwhile. Off: one weapon at a time.
@export var two_weapons := false:
	set(v):
		two_weapons = v
		loadout_changed()

## Which hand a weapon is in (BOTH: it's the only one you hold).
enum { LEFT = -1, BOTH = 0, RIGHT = 1 }

## What you held when you left the last place (its WeaponDef id): it comes with you through doors, restarts and every
## other change of place. "" as the game starts: the roster's Start Weapon.
static var left_with := &""
## The hand your main weapon is in while you hold two (the other one is in the other). It stays so from place to place.
static var main_side: int = LEFT
static var _last_of := {}   ## WeaponDef.Kind -> the last slot of that kind you held (what goes with the next one you pick), from place to place too

var weapon := 0          ## the slot in your hands (Weapons.def(weapon) is the weapon)
var other := -1          ## the slot in your other hand while you hold two (-1: you don't)
var last_weapon := 0     ## the one before (the controller's Triangle / Y goes back to it)
var swapping := false    ## a switch is under way
var swap_to := 0         ## (mid-switch) the slot coming up
var other_to := -1       ## (mid-switch) ...and the one in your other hand
var _swap_t := 0.0
var _main_moves := true  ## (mid-switch) the main weapon's hand is part of it...
var _other_moves := false   ## ...and the other one
var _sides_change := false  ## (mid-switch) your two weapons are about to change hands

var _instances: Array[WeaponInstance] = []
var _brought := -1       ## the slot you came in with, until your hands change: held as soon as it's one you carry (the Lab turns weapons on a moment after you're in)
var _bare := false       ## you carry nothing (kept here: def() asks many times a frame)


func setup() -> void:
	for i in Weapons.count():
		var d := Weapons.def(i)
		# Your own copy of its numbers: the Lab edits it; the file stays as it is (a friend's copy, the
		# codex and a new run read the file).
		var own: WeaponStats = d.stats.duplicate() as WeaponStats if d.kind == WeaponDef.Kind.GUN and d.stats != null else null
		var inst := WeaponInstance.new(d, i, own)
		_instances.append(inst)
		if inst.stats != null and not inst.stats.loadout_changed.is_connected(loadout_changed):
			inst.stats.loadout_changed.connect(loadout_changed)
	_brought = Weapons.slot_of(left_with)
	weapon = _brought if _brought >= 0 else Weapons.start_slot()   # (what you came in with; as the game starts, the roster's start weapon: the sword)
	last_weapon = weapon
	swap_to = weapon
	for h: WeaponHandler in _handlers():   # (your hands take up the first weapon: the Gun reads your copy of its numbers from now on)
		h.hands_changed(weapon, weapon)
	if two_weapons:
		loadout_changed()
	for d: WeaponDef in Weapons.LIST:   # (what your weapons' shots leave on the floor: read ahead, ShotDef.warm)
		for a: WeaponAction in d.actions:
			if a != null and a.shot != null:
				a.shot.warm()


## Leaving this place (the player goes with it): the next one starts with what's in your hands now.
func _exit_tree() -> void:
	var d := Weapons.def(coming())
	if d != null:
		left_with = d.id
	if swapping:   # (the one on its way up counts)
		_last_of[_kind(other_to)] = other_to


func _physics_process(delta: float) -> void:
	if not swapping:
		return
	_swap_t += delta
	if _swap_t >= swap_time * 0.5:   # what goes is out of view: change it
		if _sides_change:
			_change_sides()
		if weapon != swap_to or other != other_to:
			_hold(swap_to, other_to)
	if _swap_t >= swap_time:
		swapping = false


# ---------------------------------------------------------------- what you have

## The instance of a slot (null for a slot that doesn't exist).
func instance(slot: int) -> WeaponInstance:
	return _instances[slot] if slot >= 0 and slot < _instances.size() else null


## The instance in your hands (null while you carry nothing).
func held() -> WeaponInstance:
	return null if _bare else instance(weapon)


## A gun's numbers (null for weapons without gun numbers, or no such slot).
func stats_of(slot: int) -> WeaponStats:
	var inst := instance(slot)
	return inst.stats if inst != null else null


## Your own numbers of the gun in your hands (null: what you hold has no gun numbers, the sword).
func held_stats() -> WeaponStats:
	return stats_of(weapon)


## The weapon in your hands (null while you carry nothing: an empty loadout, or none exists).
func def() -> WeaponDef:
	return null if _bare else Weapons.def(weapon)


## The weapon in your hands, or the one coming up mid-switch.
func coming() -> int:
	return swap_to if swapping else weapon


## You carry nothing (a loadout with every slot empty, or no weapon exists): hands empty, only your punch.
func bare() -> bool:
	return _bare


# ---------------------------------------------------------------- two at once

## You hold two weapons now.
func paired() -> bool:
	return other >= 0 and not _bare


## `slot` is in one of your hands...
func in_hands(slot: int) -> bool:
	return slot >= 0 and (slot == weapon or slot == other)


## ...or will be once the switch under way is done.
func will_hold(slot: int) -> bool:
	return slot >= 0 and (slot == coming() or slot == (other_to if swapping else other))


## The slot in your hands that `h` works (-1: none).
func slot_of(h: WeaponHandler) -> int:
	return -1 if _bare else _works_in(h, weapon, other)


## The weapon `h` works in your hands. Holding only one: that one, whoever works it.
func def_of(h: WeaponHandler) -> WeaponDef:
	return Weapons.def(slot_of(h)) if paired() else def()


## What `h` works once the switch under way is done (-1: nothing).
func coming_to(h: WeaponHandler) -> int:
	return _works_in(h, swap_to, other_to)


## The hand `h`'s weapon is in: LEFT or RIGHT, BOTH while it's the only one. `then`: once the switch under way is done.
func hand_of(h: WeaponHandler, then := false) -> int:
	var one := swap_to if then else weapon
	var two := other_to if then else other
	var at := _works_in(h, one, two)
	if _bare or two < 0 or at < 0:
		return BOTH
	var side := -main_side if then and _sides_change else main_side
	return side if at == one else -side


## A switch is under way in the hand `h`'s weapon is in: you can't use it meanwhile (the other hand goes on).
func changing(h: WeaponHandler) -> bool:
	if not swapping or (other < 0 and other_to < 0):
		return swapping
	var at := slot_of(h)
	return true if at < 0 else (_main_moves if at == weapon else _other_moves)


## Your two weapons change hands: both go down and come up on the other side.
func swap_hands() -> void:
	if not paired() or swapping:
		return
	for h in _handlers():
		if slot_of(h) >= 0:
			h.putting_away(slot_of(h))
	swap_to = weapon
	other_to = other
	_sides_change = true
	_start(true, true)


func _change_sides() -> void:
	_sides_change = false
	main_side = -main_side
	for h in _handlers():
		if slot_of(h) >= 0:
			h.changed_sides(slot_of(h))


## The one of these two slots that `h` works (-1: neither).
func _works_in(h: WeaponHandler, one: int, two: int) -> int:
	if h == null or player == null:
		return -1
	if player.handler_of(Weapons.def(one)) == h:
		return one
	return two if two >= 0 and player.handler_of(Weapons.def(two)) == h else -1


## What you hold once you pick `w`: [the main one, the other one]. With two weapons on, a blade and a gun go together: the
## one you don't pick stays (or it's the last you held, or the first you carry). Everything else you hold alone.
## (Just come in, what goes with it now may only be there until the Lab turns yours on: the last you held first.)
func _with(w: int) -> Array[int]:
	var kind := _kind(w)
	if two_weapons and kind == WeaponDef.Kind.BLADE:
		return [w, _partner(WeaponDef.Kind.GUN, other if _brought < 0 else -1)]
	if two_weapons and kind == WeaponDef.Kind.GUN:
		var blade := _partner(WeaponDef.Kind.BLADE, weapon)
		if blade >= 0:
			return [blade, w]
	return [w, -1]


func _partner(kind: int, now: int) -> int:
	var owned := loadout()
	for slot: int in [now, _last_of.get(kind, -1)] + owned:
		if _kind(slot) == kind and owned.has(slot):
			return slot
	return -1


func _kind(slot: int) -> int:
	var d := Weapons.def(slot)
	return d.kind if d != null else -1


## What you carry right now, in key order. Carrying everything: every weapon that's on
## (weapons_on). A loadout: what's in its slots (and on), in slot order.
func loadout() -> Array[int]:
	var on := weapons_on()
	if not _carries_a_loadout():
		return on
	var out: Array[int] = []
	for id in player.loadout.slot_ids():
		var s := Weapons.slot_of(id)
		if s >= 0 and on.has(s) and not out.has(s):
			out.append(s)
	return out


## Every weapon that's on, in key order (the weapon roster's key order): each one's handler says (a gun's own
## `in_loadout`, the Sword on/off). A handler that's exclusive() (the Sword's "sword only") leaves
## just what it works.
func weapons_on() -> Array[int]:
	var only: WeaponHandler = null
	for h: WeaponHandler in (player.handlers if player != null else []):
		if h.exclusive():
			only = h
			break
	var out: Array[int] = []
	for i in Weapons.ordered():
		var d := Weapons.def(i)
		var h: WeaponHandler = player.handler_of(d) if player != null else null
		if h == null or (only != null and h != only):
			continue
		if h.carries(d, i):
			out.append(i)
	return out


## The number key of a weapon you carry (0: none): the Loadout says.
func key_of(slot: int) -> int:
	return player.loadout.key_of(slot) if player != null and player.loadout != null else Weapons.key_of(slot)


func _carries_a_loadout() -> bool:
	return player != null and player.loadout != null and player.loadout.carry == Loadout.Carry.LOADOUT


# ---------------------------------------------------------------- switching

## Start putting the weapon in your hands away and raising `w` (it has to be one you carry). Holding two, only the hand
## `w` goes to switches.
func switch_to(w: int) -> void:
	if not loadout().has(w):
		return
	var to := _with(w)
	if to[0] == coming() and to[1] == (other_to if swapping else other):
		return
	var two := other >= 0 or to[1] >= 0
	for h in _handlers():
		if not two or slot_of(h) != _works_in(h, to[0], to[1]):
			h.putting_away(slot_of(h) if two else weapon)
	if swapping and not _sides_change and to[0] == weapon and to[1] == other:   # changed your mind half-way: it just comes back up
		swapping = false
		for h in _handlers():
			if not two or slot_of(h) >= 0:
				h.kept(w)
		return
	swap_to = to[0]
	other_to = to[1]
	_start(swap_to != weapon or _sides_change, other_to != other or _sides_change)


func _start(main_moves: bool, other_moves: bool) -> void:
	swapping = true
	_main_moves = main_moves
	_other_moves = other_moves
	_swap_t = 0.0


## Change the weapon in your hands right now (no animation): every handler hears it.
func set_weapon(w: int) -> void:
	if instance(w) == null:
		return
	var to := _with(w)
	if to[0] != weapon or to[1] != other:
		_hold(to[0], to[1])


## From now on your hands hold these (`two` -1: only the one). Holding two, a handler hears it only if its own weapon came
## or went: another gun in one hand doesn't stop the slash of the other.
func _hold(one: int, two: int) -> void:
	_brought = -1
	_bare = loadout().is_empty()   # (turned on this moment: loadout_changed is still to come)
	var was := weapon
	var other_was := other
	if one != was:
		last_weapon = was
	weapon = one
	other = two
	other_to = two
	_last_of[_kind(one)] = one
	_last_of[_kind(two)] = two
	for h in _handlers():
		if other_was < 0 and two < 0:
			h.hands_changed(was, one)
			continue
		var had := _works_in(h, was, other_was)
		var has := _works_in(h, one, two)
		if had != has:
			h.hands_changed(had if had >= 0 else was, has if has >= 0 else one)
	swapped.emit(one if one != was or two < 0 else two)

## How far along the switch is, 0..1 (the view drops one weapon and raises the other).
func swap_progress() -> float:
	return clampf(_swap_t / maxf(swap_time, 0.01), 0.0, 1.0)


## How far down out of view the weapon in your hands is for the switch: 0 -> 1 at the half-way
## change -> 0 (every weapon's view drops by this, so a switch looks the same for all).
func swap_pose() -> float:
	return 1.0 - absf(2.0 * swap_progress() - 1.0) if swapping else 0.0


## The same for `h`'s weapon: 0 while only your other hand switches.
func swap_pose_of(h: WeaponHandler) -> float:
	return swap_pose() if changing(h) else 0.0


## What you carry changed (a weapon turned on or off, the loadout edited): a switch to one you no
## longer carry stops; holding one, you go back to the first you still carry; with none left your hands are empty.
func loadout_changed() -> void:
	if not is_node_ready():
		return
	var owned := loadout()
	var came_from := _last_of.duplicate()
	_bare = owned.is_empty()   # (first: a weapon that comes up below asks what you hold)
	if swapping and not owned.has(swap_to):
		swapping = false
	if owned.has(_brought) and weapon != _brought:
		set_weapon(_brought)
	elif not owned.is_empty() and not owned.has(weapon):
		var came_with := _brought
		set_weapon(other if owned.has(other) else owned[0])   # (two: the one in your other hand stays)
		_brought = came_with   # (not your choice: what you came in with may still be turned on)
	_pair_up(owned)
	if _brought >= 0:   # (nor is any of this)
		_last_of = came_from
	if player != null and player.is_node_ready():
		player.sync_hands()   # (nothing left, or the first one back)


## What you carry, or Two Weapons, changed: your other hand takes what goes with the main weapon now, or nothing.
func _pair_up(owned: Array[int]) -> void:
	if swapping:
		if two_weapons and owned.has(other_to):
			return
		var then := _with(swap_to)
		if then[0] != swap_to or then[1] != other_to:
			swap_to = then[0]
			other_to = then[1]
			_start(swap_to != weapon, other_to != other)
		return
	var both: Array[int] = _with(weapon) if not _bare else ([weapon, -1] as Array[int])
	if both[0] != weapon or both[1] != other:
		var came_with := _brought
		_hold(both[0], both[1])
		_brought = came_with


func _handlers() -> Array[WeaponHandler]:
	return player.handlers if player != null else ([] as Array[WeaponHandler])


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func _init() -> void:
	lab_section = "Switching"
	lab_tab = "Weapons"
