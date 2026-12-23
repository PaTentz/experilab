class_name Ammo
extends PlayerPart
## Ammo (docs/weapons.md "Carrying"), in the Lab (section "Ammo"). `endless` (on): there is none: no magazines, no
## reloading, nothing about it on screen. Off: magazines, and what's beyond them is `mode`:
##   magazines only   reloads never run out
##   own reserve      each gun carries `reserve_mags` full magazines besides the one in it
##   shared pool      every gun reloads from one pool, `pool_mags` magazines' worth (a sniper
##                    magazine costs the same share as a rifle one)
## Counted in magazines, so any weapon with a magazine can use it, not only the Gun's guns.
## Refills: kit enemies you kill drop an ammo pickup (AmmoPickup), placed pickups, a slow
## trickle; a pickup tops up the emptiest gun first. Melee weapons need none. A respawn (and
## so a fight's retry) fills everything.

signal ran_dry(slot: int)   ## you tried to reload (or fire an empty gun) with nothing left
signal picked_up(share: float)   ## an ammo pickup gave this share of a full reserve

enum Mode { MAGAZINES, OWN_RESERVE, SHARED_POOL }
const PICKUP := preload("res://scenes/level_kit/gameplay/ammo_pickup.tscn")

@export_group("How it works")
## on: no gun ever runs out or reloads, and nothing on screen counts bullets (the perfect reload and its damage
## boost go with it). off: magazines and reloading, with the mode below.
@export var endless := true:
	set(v):
		endless = v
		TimeToKill.guns_reload = not v
		if is_node_ready():
			refill_all()
			if player != null and player.gun != null:
				player.gun.refill_magazines()
## magazines only: reloads never run out. own reserve per weapon: each gun has its own spare
## magazines. one shared pool: all guns reload from one pool, so using one drains the others.
@export_enum("magazines only", "own reserve per weapon", "one shared pool") var mode := 0:
	set(v):
		mode = v
		if is_node_ready():
			refill_all()
@export_range(0.0, 20.0, 0.5) var reserve_mags := 4.0   ## own reserve: full magazines each gun carries besides the one in it. More = you rotate less often
@export_range(0.0, 60.0, 0.5) var pool_mags := 12.0     ## shared pool: magazines' worth that all your guns share

@export_group("Refills")
@export var kills_drop := true        ## kit enemies you kill drop an ammo pickup (walk over it)
@export_range(0.0, 1.0, 0.05) var drop_share := 0.3   ## one pickup gives this share of a full reserve (own reserve: to the emptiest gun first, the rest to the next; pool: of the pool)
@export var drop_life := 25.0         ## seconds a dropped pickup waits before it's gone
@export_range(0.0, 0.1, 0.005) var trickle := 0.0     ## a slow refill: this share of a full reserve per second, always (0 = none)

var _reserve := {}   ## slot -> magazines left (own reserve)
var pool := 0.0      ## magazines left (shared pool)


func setup() -> void:
	TimeToKill.guns_reload = not endless
	refill_all()
	Fighters.events.died.connect(_on_fighter_died)   # (the fighter list says: no watching every node added)


func _on_fighter_died(f: Fighter) -> void:
	if not limited() or not kills_drop or not is_instance_valid(f) or not f.is_inside_tree():
		return
	var p: Node3D = PICKUP.instantiate()
	p.set("life", drop_life)
	f.get_parent().add_child(p)
	p.global_position = f.global_position + Vector3.UP * 0.4


func _physics_process(delta: float) -> void:
	if limited() and trickle > 0.0:
		give(trickle * delta, false)


## Can you run out of it? (not endless, and more to it than the magazines)
func limited() -> bool:
	return not endless and mode != Mode.MAGAZINES


## There's no ammo in the game right now (the words on screen leave it out).
static func none() -> bool:
	var p := Players.local()
	return p != null and p.ammo != null and p.ammo.endless


## Does this slot's weapon reload from here? (a weapon with a magazine, ammo on)
func uses(slot: int) -> bool:
	if not limited() or player == null or player.gun == null:
		return false
	var s: WeaponStats = player.arsenal.stats_of(slot)
	return s != null and s.magazine_enabled and Weapons.def(slot).costs_magazine() and player.gun.works(Weapons.def(slot))   # (its shot costs a magazine: its file; the Lab can turn the magazine off)


## Rounds this weapon can still reload (-1: no limit).
func rounds(slot: int) -> int:
	if not uses(slot):
		return -1
	return int(floor(_mags_left(slot) * float(_mag(slot)) + 0.001))


## Take up to `want` rounds for this weapon's reload; returns how many it got.
func take(slot: int, want: int) -> int:
	if not uses(slot):
		return want
	var got := mini(want, rounds(slot))
	var mags := float(got) / float(_mag(slot))
	if mode == Mode.OWN_RESERVE:
		_reserve[slot] = maxf(float(_reserve.get(slot, 0.0)) - mags, 0.0)
	else:
		pool = maxf(pool - mags, 0.0)
	return got


## How full this weapon's ammo is, 0..1 (own reserve: its own; pool: the pool).
func fullness(slot: int) -> float:
	if not uses(slot):
		return 1.0
	if mode == Mode.OWN_RESERVE:
		return float(_reserve.get(slot, 0.0)) / maxf(reserve_mags, 0.001)
	return pool / maxf(pool_mags, 0.001)


func refill_all() -> void:
	_reserve.clear()
	for i in Weapons.count():
		_reserve[i] = reserve_mags
	pool = pool_mags


## A pickup (or the trickle): `share` of a full reserve. Own reserve: the guns you carry, the
## emptiest first, each up to full, what's left to the next. Pool: of the pool.
func give(share: float, picked := true) -> void:
	if not limited() or share <= 0.0:
		return
	if picked:
		picked_up.emit(share)
	if mode == Mode.SHARED_POOL:
		pool = minf(pool + share * pool_mags, pool_mags)
		return
	var left := share * reserve_mags
	var guns: Array[int] = []
	for s in player.arsenal.loadout():
		if uses(s):
			guns.append(s)
	guns.sort_custom(func(a: int, b: int) -> bool: return fullness(a) < fullness(b))
	for s in guns:
		var room := reserve_mags - float(_reserve.get(s, 0.0))
		var add := minf(room, left)
		_reserve[s] = float(_reserve.get(s, 0.0)) + add
		left -= add
		if left <= 0.0:
			break


## Everything a pickup could fill is full (it stays on the ground).
func all_full() -> bool:
	if mode == Mode.SHARED_POOL:
		return pool >= pool_mags - 0.001
	for s in player.arsenal.loadout():
		if uses(s) and float(_reserve.get(s, 0.0)) < reserve_mags - 0.001:
			return false
	return true


func _mags_left(slot: int) -> float:
	return float(_reserve.get(slot, 0.0)) if mode == Mode.OWN_RESERVE else pool


func _mag(slot: int) -> int:
	return maxi(player.arsenal.stats_of(slot).magazine_size, 1)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func _init() -> void:
	lab_section = "Ammo"
	lab_tab = "Weapons"


## Nothing to set while ammo is endless; with magazines only, nothing about what's beyond them.
func lab_needs() -> Dictionary:
	var limits := {"endless": [false], "mode": [Mode.OWN_RESERVE, Mode.SHARED_POOL]}
	return {"mode": {"endless": [false]}, "reserve_mags": {"endless": [false], "mode": [Mode.OWN_RESERVE]}, "pool_mags": {"endless": [false], "mode": [Mode.SHARED_POOL]},
		"kills_drop": limits, "drop_share": limits, "trickle": limits, "drop_life": limits.merged({"kills_drop": [true]})}
