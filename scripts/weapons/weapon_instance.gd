class_name WeaponInstance
extends RefCounted
## One weapon as you have it (weapons_plan 14f F): its file, its slot, and its state that stays
## with it when you put it away (the magazine, its cooldown, a background reload). The holder
## (Arsenal) keeps one for every weapon in the Weapons list.

var def: WeaponDef         ## its file
var slot := 0              ## its place in the Weapons list (its number online and in tests)
var stats: WeaponStats     ## (guns) your own copy of its numbers (the Lab edits it; the file stays as it is); null for weapons without gun numbers

# Its magazine, kept while it's put away (a gun's; weapons_plan 14f D moves these into the cost model).
var ammo := 0              ## rounds in the magazine
var cooldown := 0.0        ## seconds before it can fire again (keeps cooling in the holster)
var second_cooldown := 0.0 ## seconds before its second shot (right mouse) can go again (keeps cooling in the holster)
var bg_reload := 0.0       ## seconds left on its background reload (hot swap), 0 = none
var bg_total := 1.0        ## how long that background reload takes in all
var tried := false         ## its active-reload try was used, when a swap cut its reload short
var jammed := false        ## its reload jammed, when a swap cut it short (the jam stays)


func _init(def_: WeaponDef, slot_: int, stats_: WeaponStats) -> void:
	def = def_
	slot = slot_
	stats = stats_
	ammo = stats.magazine_size if stats != null else 0
