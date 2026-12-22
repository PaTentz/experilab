class_name GunSounds
extends RefCounted
## The sounds of your guns: each gun's own bang (its WeaponDef's shot_sounds), a charge's climbing hum and
## the ping when it's full, the reload (step by step for a gun with its own reload sounds, the rest click
## and beep), a jam. Listens to the Gun's signals; the Gun calls bind once.

static func bind(gun: Gun) -> void:
	gun.fired.connect(func() -> void:
		var s := gun.last_shot
		if not (s.second and s.throws() and s.action.shot.fire_sound != null):   # (its own sound plays as it leaves)
			Sfx.play_shot(gun.def(), gun.charge))
	var hum := [""]   # (the one playing, to stop it: the weapon may change mid-charge)
	gun.charge_started.connect(func() -> void:
		var d := gun.def()
		hum[0] = d.charge_sound if d != null else ""
		if hum[0] != "":
			Sfx.play(hum[0], null, 1.0, 0.8 / maxf(gun.stats.charged_time if gun.second_charging else gun.stats.charge_time, 0.05)))
	gun.charge_full.connect(func() -> void:
		var d := gun.def()
		if d != null and d.charge_full_sound != "":
			Sfx.play(d.charge_full_sound))
	gun.charge_ended.connect(func() -> void:
		if hum[0] != "":
			Sfx.stop(hum[0])
		hum[0] = "")
	gun.reload_started.connect(func() -> void:
		if gun.def() == null or gun.def().reload_sounds.is_empty():
			Sfx.play("reload"))
	gun.reload_cue.connect(func(sound: String) -> void: Sfx.play(sound))
	gun.reloaded.connect(func(perfect: bool) -> void:
		if perfect:
			Sfx.play("perfect")
		elif gun.def() == null or gun.def().reload_sounds.is_empty():
			Sfx.play("reloaded"))
	gun.hot_reloaded.connect(func(_slot: int) -> void: Sfx.play("reloaded", null, 0.45, 1.15))   # quiet: it happened in the holster
	gun.jammed.connect(func() -> void: Sfx.play("jam"))
