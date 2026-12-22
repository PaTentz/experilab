class_name WeaponInstance
extends RefCounted
## One weapon as you have it: its file, its slot, your own copy of its numbers, and its state, which stays
## with it when you put it away (the magazine, its cooldowns, a background reload, its heat). The holder
## (Arsenal) keeps one for every weapon in the Weapons list; a gun's state lives only here (Gun.inst).

var def: WeaponDef         ## its file
var slot := 0              ## its place in the Weapons list (its number online and in tests)
var stats: WeaponStats     ## (guns) your own copy of its numbers (the Lab edits it; the file stays as it is); null for weapons without gun numbers

# Its magazine and cooldowns.
var ammo := 0              ## rounds in the magazine
var cooldown := 0.0        ## seconds before it can fire again (keeps cooling in the holster)
var second_cooldown := 0.0 ## seconds before its second shot (right mouse) can go again (keeps cooling in the holster)
var tried := false         ## the active-reload try of its reload was used
var jammed := false        ## ... and missed: that reload is slow to its end
var bg_reload := 0.0       ## seconds left on its background reload (hot swap), 0 = none
var bg_total := 1.0        ## how long that background reload takes in all
var thrown: Shot           ## what it threw that comes back, once it's out (the boomerang: one at a time); it may be gone (Gun.thrown)

# Its heat (WeaponStats heat_shots: the AR; GunHeat works it).
var heat := 0.0            ## 0 cold, 1 overheated
var heat_idle := 99.0      ## seconds since its last bullet
var overheat_t := 0.0      ## seconds it still can't fire, after overheating
var burn_t := 0.0          ## seconds left of a Burn Out (0: none)
var burn_len := 1.0        ## how long that Burn Out lasts in all
var burn_from := 0.0       ## the heat it started with


func _init(def_: WeaponDef, slot_: int, stats_: WeaponStats) -> void:
	def = def_
	slot = slot_
	stats = stats_
	ammo = stats.magazine_size if stats != null else 0
