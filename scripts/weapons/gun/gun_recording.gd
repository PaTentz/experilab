class_name GunRecording
extends RefCounted
## What a run's recording (Telemetry) notes about your guns: shots, bursts and what they hit, reloads.
## Listens to the Gun's signals; the Gun calls bind once, for your own player only (bind_telemetry).

static func bind(gun: Gun) -> void:
	var arsenal := gun.player.arsenal
	gun.fired.connect(func() -> void:
		Telemetry.count("shots")
		Telemetry.count("shots_" + _name(arsenal.weapon))
		var b := Telemetry.burst_for(arsenal.weapon)
		b["shots"] += 1
		if gun.last_shot.second:
			b["second"] = int(b.get("second", 0)) + 1
		if gun.aim_amount > 0.5:
			b["aimed"] = int(b.get("aimed", 0)) + 1
		b["t"] = Telemetry.now())
	gun.shots_cleared.connect(func(n: int) -> void: Telemetry.count("shots_cleared", n))
	# What landed, from the holder: a bullet, and also what flies (an arrow, a bomb) and its blast, credited to
	# the weapon that fired it, even after a switch.
	arsenal.landed.connect(func(d: WeaponDef, _a: StringName, r: HitResult) -> void:
		var slot := Weapons.slot_of(d.id) if d != null else -1   # (-1: the Lab's test launcher, no gun of yours)
		if slot < 0 or r == null or d.kind != WeaponDef.Kind.GUN:
			return
		var b := Telemetry.burst_for(slot)
		b["hits"] += 1
		b["dmg"] += r.damage
		if r.killed:
			b["kills"] += 1
		Telemetry.count("gun_hits")
		Telemetry.count("gun_dmg", r.damage)
		if r.crit:
			Telemetry.count("gun_crits"))
	gun.hot_reloaded.connect(func(slot: int) -> void: Telemetry.log_event("hot_reload", {"w": _name(slot)}))
	gun.shot.connect(func(a: Vector3, b: Vector3, hit_target: bool, hit_world: bool) -> void:
		if hit_target:
			Telemetry.burst_for(arsenal.weapon)["dist"].append(a.distance_to(b))
			Telemetry.note("impact_target")
		elif hit_world:
			Telemetry.note("impact_world"))
	gun.reload_started.connect(func() -> void: Telemetry.note("reload_start"))
	gun.charge_started.connect(func() -> void: Telemetry.note("rail_charge"))
	gun.reloaded.connect(func(perfect: bool) -> void:
		Telemetry.count("reloads")
		if perfect:
			Telemetry.count("perfect_reloads"))


static func _name(slot: int) -> String:
	return String(Weapons.def(slot).id)
