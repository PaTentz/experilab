class_name RunStats
extends RefCounted
## What happened in one run, for the recording's summary. Counts from the player's,
## weapons', melee's and hook's signals. Works with recording off (the
## recorder keeps its own counts for the files).

var shots := 0
var hits := 0            ## bullets and pellets that hit (a shotgun blast: each pellet)
var landed := 0          ## shots that hit something (a blast with any pellet on target: one)
var _shot_landed := false
var crits := 0           ## weak-spot hits (head, eye, core...)
var guarded := 0         ## hits that bounced off armor / a guard
var dmg_dealt := 0.0     ## damage your weapons dealt (every hit that landed, any weapon)
var hurt := {}           ## source -> [damage, times]
var moves := {}          ## "dashes", "grapples", "hook punches"... -> count

var _on := false


## Hook up to this run's player. Counting runs only while counting() is on.
func bind(player: Player) -> void:
	if player == null:
		return
	player.hurt.connect(func(amount: float) -> void:
		if not _on:
			return
		var src := String(player.last_hurt_source)
		var h: Array = hurt.get(src, [0.0, 0])
		hurt[src] = [float(h[0]) + amount, int(h[1]) + 1])
	_move(player, "dashed", "dashes")
	_move(player, "air_jumped", "air jumps")
	_move(player, "slammed", "slams")
	_move(player, "dodged", "dodges")
	var gun: Gun = player.gun
	if gun != null:
		gun.fired.connect(func() -> void:
			if _on:
				shots += 1
				_shot_landed = false)
		player.arsenal.landed.connect(func(d: WeaponDef, _a: StringName, r: HitResult) -> void:   # (a gun's bullets, flying shots and their blasts alike)
			if not _on or d == null or r == null or d.kind != WeaponDef.Kind.GUN:
				return
			hits += 1
			if not _shot_landed:
				landed += 1
				_shot_landed = true
			if r.crit:
				crits += 1
			if r.armored:
				guarded += 1)
	var melee: Melee = player.melee
	if melee != null:
		_move(melee, "punched", "punches")
		_move(melee, "parried", "parries")
		_move(melee, "hook_punched", "hook punches")
	_move(player.grapple, "attached", "grapples")
	if player.items != null:   # every item with a count ("heals"): when it takes effect
		for it: Item in player.items.all():
			if it.stat != "":
				_move(it, "finished", it.stat)
	player.arsenal.landed.connect(func(_d: WeaponDef, _a: StringName, r: HitResult) -> void:
		if _on and r != null:
			dmg_dealt += r.damage)


func counting(on: bool) -> void:
	_on = on


func reset() -> void:
	shots = 0
	hits = 0
	crits = 0
	guarded = 0
	dmg_dealt = 0.0
	hurt.clear()
	moves.clear()


func move_count(key: String) -> int:
	return int(moves.get(key, 0))


## What hurt you, most damage first: [[source, damage, times], ...]
func hurt_sorted() -> Array:
	var out := []
	for src: String in hurt:
		out.append([src, float(hurt[src][0]), int(hurt[src][1])])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


## One short, plain hint from the numbers ("" if nothing stands out).
func tip() -> String:
	if hits >= 20 and float(guarded) / hits > 0.5:
		return "most of your hits were blocked: aim for the weak spot, or shoot when it's open"
	if shots >= 40 and float(landed) / shots < 0.35:
		return "lots of misses: try aiming down sights (right mouse) at range"
	var hs := hurt_sorted()
	if not hs.is_empty() and int(hs[0][2]) >= 3:
		return "%s hit you %d times: check its tell in the codex (tab)" % [hs[0][0], hs[0][2]]
	return ""


func _move(node: Object, sig: String, key: String) -> void:
	if node == null or not node.has_signal(sig):
		return
	var args: int = node.get_signal_list().filter(func(s: Dictionary) -> bool: return s["name"] == sig)[0]["args"].size()
	var f := func() -> void:
		if _on:
			moves[key] = int(moves.get(key, 0)) + 1
	node.connect(sig, f.unbind(args) if args > 0 else f)
