class_name Arsenal
extends Node
## The holder of your weapons (weapons_plan 14f F, docs/weapons.md "The holder"): one
## WeaponInstance per weapon, which one is in your hands, switching (putting one away, raising
## the next), what you carry. It works no weapon itself: each weapon's handler (the Gun, the
## Sword, the next ones) is told when your hands change and does its own part. What you carry
## and the keys that switch are the Loadout's (player.loadout); this follows them.

## Your hands now hold `slot` (half-way through a switch, or at once). Weapons.def(slot) says
## which weapon.
signal swapped(slot: int)

# The weapon events (weapons_plan 14f G): whatever weapon it is, it tells these (WeaponHandler.tell_used
# and the rest), so enemies reading you, your state, recordings and the HUD hear every weapon the
# same way. `action` says which of the weapon's actions (&"fire", &"slash", &"guard", a sword move).
signal used(d: WeaponDef, action: StringName)       ## an action started: a shot left, a swing began
signal charging(d: WeaponDef, action: StringName)   ## a held action began charging (the rail)
signal released(d: WeaponDef, action: StringName)   ## a held action was let go: fired, or dropped
signal landed(d: WeaponDef, action: StringName, result: HitResult)   ## one of its hits landed (a projectile's too, later)
signal blocked(d: WeaponDef, action: StringName, perfect: bool)     ## it stopped a hit on you (a guard, a deflect)

@export_group("Swap time")
## Seconds to switch weapons (you can't use either meanwhile): the one in your hands goes down,
## the next comes up half-way. Less = snappier switches; more = a switch costs you time.
@export_range(0.0, 1.5, 0.01) var swap_time := 0.15

var player: Player
var weapon := 0          ## the slot in your hands (Weapons.def(weapon) is the weapon)
var last_weapon := 0     ## the one before (the controller's Triangle / Y goes back to it)
var swapping := false    ## a switch is under way
var swap_to := 0         ## (mid-switch) the slot coming up
var _swap_t := 0.0
var _instances: Array[WeaponInstance] = []
var _none := false       ## no weapon exists (every one is off): your hands are empty however you carry


func _ready() -> void:
	for i in Weapons.count():
		var d := Weapons.def(i)
		# Your own copy of its numbers (weapons_plan 14f F): the Lab edits it, later upgrades and mods
		# will; the file stays as it is (a friend's copy, the codex and a new run read the file).
		var own: WeaponStats = d.stats.duplicate() as WeaponStats if d.kind == WeaponDef.Kind.GUN and d.stats != null else null
		var inst := WeaponInstance.new(d, i, own)
		_instances.append(inst)
		if inst.stats != null and not inst.stats.loadout_changed.is_connected(loadout_changed):
			inst.stats.loadout_changed.connect(loadout_changed)
	weapon = Weapons.start_slot()   # (the roster's start weapon: the sword)
	last_weapon = weapon
	swap_to = weapon
	for h: WeaponHandler in _handlers():   # (your hands take up the first weapon: the Gun leaves its scene's numbers for your copy)
		h.hands_changed(weapon, weapon)


func _physics_process(delta: float) -> void:
	if not swapping:
		return
	_swap_t += delta
	if weapon != swap_to and _swap_t >= swap_time * 0.5:   # the old one is out of view: change it
		set_weapon(swap_to)
	if _swap_t >= swap_time:
		swapping = false


# ---------------------------------------------------------------- what you have

## The instance of a slot (null for a slot that doesn't exist).
func instance(slot: int) -> WeaponInstance:
	return _instances[slot] if slot >= 0 and slot < _instances.size() else null


## The instance in your hands (null while you carry nothing).
func held() -> WeaponInstance:
	return null if (_none or _carries_a_loadout()) and bare() else instance(weapon)


## A gun's numbers (null for weapons without gun numbers, or no such slot).
func stats_of(slot: int) -> WeaponStats:
	var inst := instance(slot)
	return inst.stats if inst != null else null


## Your own numbers of the gun in your hands (null: what you hold has no gun numbers, the sword).
func held_stats() -> WeaponStats:
	return stats_of(weapon)


## The weapon in your hands (null while you carry nothing: an empty loadout, or none exists).
func def() -> WeaponDef:
	return null if (_none or _carries_a_loadout()) and bare() else Weapons.def(weapon)


## The weapon in your hands, or the one coming up mid-switch.
func coming() -> int:
	return swap_to if swapping else weapon


## You carry nothing (a loadout with every slot empty, or no weapon exists): hands empty, only your punch.
func bare() -> bool:
	return loadout().is_empty()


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

## Start putting the weapon in your hands away and raising `w` (it has to be one you carry).
func switch_to(w: int) -> void:
	if not loadout().has(w) or w == coming():
		return
	for h in _handlers():
		h.putting_away(weapon)
	if swapping and w == weapon:   # changed your mind half-way: it just comes back up
		swapping = false
		for h in _handlers():
			h.kept(w)
		return
	swapping = true
	swap_to = w
	_swap_t = 0.0


## Change the weapon in your hands right now (no animation): every handler hears it.
func set_weapon(w: int) -> void:
	if w == weapon or instance(w) == null:
		return
	var old := weapon
	last_weapon = old
	weapon = w
	for h in _handlers():
		h.hands_changed(old, w)
	swapped.emit(w)


## How far along the switch is, 0..1 (the view drops one weapon and raises the other).
func swap_progress() -> float:
	return clampf(_swap_t / maxf(swap_time, 0.01), 0.0, 1.0)


## How far down out of view the weapon in your hands is for the switch: 0 -> 1 at the half-way
## change -> 0 (every weapon's view drops by this, so a switch looks the same for all).
func swap_pose() -> float:
	return 1.0 - absf(2.0 * swap_progress() - 1.0) if swapping else 0.0


## What you carry changed (a weapon turned on or off, the loadout edited): a switch to one you no
## longer carry stops; holding one, you go back to the first you still carry; with none left your hands are empty.
func loadout_changed() -> void:
	if not is_node_ready():
		return
	var owned := loadout()
	_none = weapons_on().is_empty()
	if swapping and not owned.has(swap_to):
		swapping = false
	if not owned.is_empty() and not owned.has(weapon):
		set_weapon(owned[0])
	if player != null and player.is_node_ready():
		player._sync_hands()   # (nothing left, or the first one back)


func _handlers() -> Array[WeaponHandler]:
	return player.handlers if player != null else ([] as Array[WeaponHandler])


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Switching"   ## its section in the Lab (F1)
var lab_tab := "Weapons"   ## the Lab tab that section sits in
