class_name SwordRecording
extends RefCounted
## What a run's recording (Telemetry) notes about your sword: slashes, hits, movement attacks, blocks and perfect guards.
## Listens to the Sword's signals; the Sword calls bind once, for your own player only (bind_telemetry). (Each hit's own
## line, "sword_hit", is written where it lands: SwordHits.)


static func bind(sword: Sword) -> void:
	sword.swung.connect(func(_step: int, _power: float) -> void: Telemetry.count("sword_swings"))
	sword.slashed.connect(func(r: HitResult) -> void:
		Telemetry.count("sword_hits")
		Telemetry.count("sword_dmg", r.damage))
	sword.lunged.connect(func() -> void: Telemetry.count("lunges"))
	sword.special.connect(func(kind: String) -> void:
		Telemetry.count("sword_" + kind)
		Telemetry.log_event("sword_move", {"kind": kind}))
	sword.deflected.connect(func(n: int, perfect: bool) -> void:
		Telemetry.count("deflects", n)
		if perfect:
			Telemetry.count("perfect_guards")
			Telemetry.log_event("perfect_guard", {"shots": n}))
	sword.blocked.connect(func(perfect: bool) -> void:
		Telemetry.count("perfect_guards" if perfect else "blocks")
		if perfect:
			Telemetry.log_event("perfect_guard", {"shots": 0}))
	sword.guard_broken.connect(func() -> void:
		Telemetry.count("guard_breaks")
		Telemetry.log_event("guard_break", {}))
