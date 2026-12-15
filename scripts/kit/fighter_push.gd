class_name FighterPush
extends RefCounted
## How hits move a fighter, split out of fighter.gd: a push or pull rides on top of its own
## movement and fades (Fighter.shove_fade), a lift throws it up as it next moves; heavy ones
## (Fighter.too_heavy) don't move at all.

const PULL_STOP := 1.5   ## a pull brings it to you and stops this far (metres) in front of you, never past


## A hit that pushes, lifts or pulls moves it (HitPayload): less the heavier it is (heaviness),
## not at all at the Lab's too_heavy or more (the result says too_heavy).
static func move_by(f: Fighter, hit: HitInfo, r: HitResult = null) -> void:
	if hit.push <= 0.0 and hit.lift <= 0.0 and hit.pull <= 0.0:
		return
	var heavy := f.heaviness()
	if heavy >= Fighter.too_heavy or Fighter.moved_scale <= 0.0:
		if r != null:
			r.too_heavy = heavy >= Fighter.too_heavy
		return
	var k := Fighter.moved_scale / maxf(heavy, 0.1)
	var flat := Vector3(hit.from_dir.x, 0.0, hit.from_dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.ZERO
	var pull_v := hit.pull * k
	var puller := hit.by as Node3D
	if pull_v > 0.0 and puller != null and is_instance_valid(puller):   # (a pull brings it to you, never past: it stops PULL_STOP in front)
		var gap := Vector2(puller.global_position.x - f.global_position.x, puller.global_position.z - f.global_position.z).length() - PULL_STOP
		pull_v = minf(pull_v, sqrt(2.0 * Fighter.shove_fade * maxf(gap, 0.0)))
	var v := flat * (hit.push * k - pull_v)
	f._shove += v
	if hit.lift > 0.0:
		f._lift_now = maxf(f._lift_now, hit.lift * k)
	if r != null:
		r.moved = v + Vector3.UP * hit.lift * k


## Its step: its own movement plus what hits gave it (the shove is taken back off after, so its
## own speed is left as its moves set it; a wall stops the part going into it).
static func step(f: Fighter, delta: float) -> void:
	if f._lift_now > 0.0:
		f.velocity.y = f._lift_now
		f.thrown_up.emit(f._lift_now)
		f._lift_now = 0.0
	if f._shove == Vector3.ZERO:
		f.move_and_slide()
		return
	var own := Vector3(f.velocity.x, 0.0, f.velocity.z)
	f.velocity.x += f._shove.x
	f.velocity.z += f._shove.z
	f.move_and_slide()
	for i in f.get_slide_collision_count():
		var n := f.get_slide_collision(i).get_normal()
		if absf(n.y) < 0.7:   # (a wall: neither part goes on into it)
			var wall := Vector3(n.x, 0.0, n.z).normalized()
			if f._shove.dot(wall) < 0.0:
				f._shove = f._shove.slide(wall)
			if own.dot(wall) < 0.0:
				own = own.slide(wall)
	f.velocity.x = own.x   # (its own speed back, as its moves set it)
	f.velocity.z = own.z
	f._shove = f._shove.move_toward(Vector3.ZERO, Fighter.shove_fade * delta)
