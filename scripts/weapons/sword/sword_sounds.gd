class_name SwordSounds
## The sword's own sounds, each on one of its signals: the whoosh pitched by your speed (faster = lower, heavier), a
## meaty hit (a kill rings out; each extra body in one slash pitches up), metal on walls, the guard: up, each block
## its own sound, a low meter straining, the break. The Sword calls bind() once as it starts.

const STRAINING := 0.35   ## the guard meter left (0..1) under which a block sounds strained


static func bind(sword: Sword) -> void:
	sword.swung.connect(func(_step: int, power: float) -> void:
		Sfx.play("swing_big" if sword.swing.is_big() else "swing", null, clampf(0.7 + power * 0.25, 0.6, 1.3), lerpf(1.15, 0.85, clampf((power - 0.6) / 1.4, 0.0, 1.0))))
	sword.slashed.connect(func(r: HitResult) -> void:
		var top := sword.top_heat(sword.swing.power)   # top speed: louder, deeper
		Sfx.play("sword_kill" if r.killed else "sword_hit", null, 1.0 + 0.3 * top, (1.0 + 0.1 * clampi(sword.swing.hits - 1, 0, 5)) * lerpf(1.0, 0.8, top)))
	sword.clanged.connect(func() -> void: Sfx.play("sword_clang"))
	sword.guard_raised.connect(func() -> void: Sfx.play("guard_up"))
	sword.deflected.connect(func(_n: int, perfect: bool) -> void:
		if perfect:
			Sfx.play("parry"))
	sword.blocked.connect(func(perfect: bool) -> void:
		if perfect:
			Sfx.play("parry"))
	sword.block_landed.connect(func(kind: String, meter_left: float) -> void:
		Sfx.play("block_" + kind, null, 1.0, randf_range(0.94, 1.06))
		if meter_left < STRAINING:
			Sfx.play("guard_strain", null, 1.0, lerpf(1.0, 1.4, 1.0 - meter_left / STRAINING)))
	sword.guard_broken.connect(func() -> void: Sfx.play("guard_break"))
