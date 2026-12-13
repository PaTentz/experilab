class_name Gloop
extends BossBase
## GLOOP - the splitter. A big jelly that splits when you hurt it enough: 1 big blob
## -> 2 -> 4 -> 8 small, fast ones, and the smallest pop. It's one health bar for
## the whole swarm (every size takes the same total: max_health / 4 per size).
## Small blobs that live too long pair up and crawl together (glowing white) to
## MERGE back into a bigger one - and that costs the bar some health back. Pop them!
## Hits on a blob's top (around the eyes) are crits. Slams hit every blob near you.
##   Spray - the biggest blobs swell, then spit goo spreads at you
##   Stomp - the biggest blob leaps high at you; the landing sends a shock ring (jump it)
##   Rally - every blob hops at you at once (red circles = where they land: get out)
## Blobs also crawl and hop at you on their own; landing on you hurts and knocks you back.
## Phase 2 (half health): faster hops and windups.
## This node is the brain and the health bar; the blobs are GloopBlob children. It
## follows the biggest blob (HUD arrow, pop words, sounds).

@export_group("Blobs")
@export var big_radius := 2.6   ## the size of the first, biggest blob (radius in metres)
@export var shrink := 0.68                 ## each split makes the blobs this much smaller (0.68 = 68% of the size)
@export var crit_mult := 1.5               ## damage on a blob's top, around the eyes (1.5 = 50% more)
@export var crawl_speed := 2.5             ## how fast the biggest blob crawls, in m/s (smaller blobs are faster)
@export var crawl_growth := 1.3   ## each smaller size crawls this much faster (1.3 = 30% faster)
@export var hop_interval := 2.6            ## seconds between the biggest blob's hops (smaller blobs hop more often)
@export var hop_shrink := 0.78   ## each smaller size waits this much less between hops (0.78 = 78% of the wait)
@export var hop_air_time := 0.75   ## how long a hop stays in the air, in seconds
@export var squash_damage := 16.0          ## damage when the biggest blob lands on you (smaller blobs do less)
@export var squash_push := 10.0   ## how hard a blob landing on you pushes you away
@export var split_fling := 7.0             ## how hard the two halves fly apart when a blob splits

@export_group("Merge")
@export var merge_enabled := true   ## small blobs that live too long pair up and merge back into a bigger one (which gives the boss health back)
@export var merge_delay := 14.0            ## seconds a blob lives before it looks for a partner to merge with
@export var merge_min_tier := 2            ## which sizes can merge: this size and smaller (0 = biggest, 3 = smallest)

@export_group("Spray")
@export var spray_windup := 0.6   ## seconds the blobs swell before spitting
@export var spray_blobs := 4               ## at most this many of the biggest blobs spit at once
@export var spray_shots := 3   ## how many globs each blob spits
@export var spray_spread_deg := 12.0   ## how far apart the globs spread, in degrees
@export var spray_speed := 16.0   ## how fast the globs fly, in m/s
@export var spray_damage := 8.0   ## damage of each glob

@export_group("Stomp")
@export var stomp_windup := 0.45   ## seconds before the biggest blob leaps at you
@export var stomp_air_time := 1.15   ## how long the stomp leap stays in the air, in seconds
@export var stomp_ring_speed := 14.0   ## how fast the stomp's shock ring rolls out, in m/s
@export var stomp_ring_damage := 18.0   ## damage of the shock ring
@export var stomp_ring_height := 0.6   ## how tall the shock ring is, in metres (jump higher than this to clear it)

@export_group("Rally")
@export var rally_windup := 0.5   ## seconds before every blob hops at you at once
@export var rally_air_time := 0.95   ## how long the rally hops stay in the air, in seconds
@export var rally_spread := 2.5            ## how far around you (metres) the landing spots scatter

const TIERS := 4
const ARENA_HALF := 43.0

var blobs: Array[GloopBlob] = []
var _merge_scan := 0.0
var _attackers: Array[GloopBlob] = []
var _stomper: GloopBlob
var _did_first_split_word := false


func _setup() -> void:
	stationary = true
	stun_stars = false
	remove_from_group("enemies")   # the blobs get hit, not this node
	health.max_health = max_health
	health.health = max_health
	visual.visible = false
	$CollisionShape3D.disabled = true
	pop_height = 5.0
	_spawn_first.call_deferred()


func _spawn_first() -> void:
	if not is_in_group("boss") or not blobs.is_empty():   # the run removed this boss
		return
	_spawn(0, global_position)


func _register_attacks() -> void:
	_add_state(&"spray", _spray_enter, _spray_update)
	_add_state(&"stomp", _stomp_enter, _stomp_update)
	_add_state(&"rally", _rally_enter, _rally_update)


func _attack_weights(_dist: float) -> Dictionary:
	var w := {&"spray": 1.0, &"rally": 0.9 if blobs.size() >= 2 else 0.3}
	var big := biggest()
	if big != null and big.tier <= 1:
		w[&"stomp"] = 1.0
	if phase == 2:
		w[&"rally"] += 0.4
	return w


# ---------------------------------------------------------------- blob helpers

func blob_radius(tier: int) -> float:
	return big_radius * pow(shrink, tier)


## Full health of one blob of this size (each size totals max_health / TIERS).
func blob_health(tier: int) -> float:
	return max_health / TIERS / pow(2.0, tier)


## Health-bar value of a blob: its own health plus all the blobs it will still split into.
func blob_value(tier: int, hp: float) -> float:
	return hp + (TIERS - 1 - tier) * blob_health(tier)


func crawl(tier: int) -> float:
	return crawl_speed * pow(crawl_growth, tier)


func hop_cooldown(tier: int) -> float:
	return hop_interval * pow(hop_shrink, tier)


func rate() -> float:
	return _speed()


func player_node() -> Node3D:
	return _player()


func clamp_arena(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -ARENA_HALF, ARENA_HALF), p.y, clampf(p.z, -ARENA_HALF, ARENA_HALF))


func biggest() -> GloopBlob:
	var best: GloopBlob = null
	var p := _player()
	for b in blobs:
		if best == null or b.tier < best.tier:
			best = b
		elif b.tier == best.tier and p != null \
				and b.global_position.distance_squared_to(p.global_position) < best.global_position.distance_squared_to(p.global_position):
			best = b
	return best


func _spawn(tier: int, at: Vector3) -> GloopBlob:
	var b := GloopBlob.new()
	b.name = "Blob"
	b.setup(self, tier)
	add_child(b)
	b.global_position = at
	for o in blobs:   # jelly passes through jelly: crowds never block each other's hops
		if is_instance_valid(o):
			b.add_collision_exception_with(o)
	blobs.append(b)
	return b


## Run UI line next to the boss bar.
func status_text() -> String:
	var live := blobs.filter(func(b: Variant) -> bool: return is_instance_valid(b))   # (a friend's copy: the runner's come and go)
	if live.size() <= 1 and not live.is_empty() and live[0].tier == 0:
		return "HURT IT — IT SPLITS"
	return "BLOBS ×%d — POP THEM BEFORE THEY MERGE" % live.size()


# ---------------------------------------------------------------- damage

func blob_hit(b: GloopBlob, amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead or not is_instance_valid(b) or b.hp <= 0.0:
		return r
	var mult := 1.0
	if at.y > b.global_position.y + b.radius * 1.0:
		r.crit = true
		mult = crit_mult
	r.damage = amount * mult
	var dealt := minf(r.damage, b.hp)
	b.hp -= r.damage
	b.flash()
	if b.hp <= 0.0:
		r.killed = true
		_split(b)
	health.take_damage(dealt, at, r.crit)
	if not health.is_dead and blobs.is_empty():   # rounding: the last blob is gone, so is GLOOP
		health.take_damage(health.health + 1.0, at, r.crit)
	if not health.is_dead and phase == 1 and health.health <= health.max_health * phase2_at:
		_enter_phase2()
	return r


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit, 1.3)


func _split(b: GloopBlob) -> void:
	var at := b.global_position
	var tier := b.tier
	blobs.erase(b)
	_attackers.erase(b)
	if b.merging != null and is_instance_valid(b.merging):
		b.merging.merging = null
	Fx.kill_burst(at + Vector3.UP * b.radius, b._base_color)
	b.pop()
	if tier >= TIERS - 1:
		cue.emit(&"pop")
		_log("gloop_pop")
		return
	cue.emit(&"split")
	_log("gloop_split", {"tier": tier})
	Fx.shake(0.25 if tier > 0 else 0.5)
	var p := _player()
	var away := Vector3.RIGHT
	if p != null:
		var to := p.global_position - at
		to.y = 0.0
		if to.length_squared() > 0.01:
			away = to.normalized().cross(Vector3.UP)   # halves fly out sideways
	var r := blob_radius(tier + 1)
	for s in [-1.0, 1.0]:
		var side: Vector3 = away * s
		var c := _spawn(tier + 1, clamp_arena(at + side * r * 1.1 + Vector3.UP * 0.3))
		c.fling(side * split_fling + Vector3.UP * 7.0)
		c.reset_hop(1.2)
	if tier == 0 and not _did_first_split_word:
		_did_first_split_word = true
		pop_word("SPLIT! POP THEM ALL!", Color(0.5, 1.0, 0.5))


## Two same-size blobs touched: one bigger blob (the bar gets back what re-splitting it costs).
func _merge(a: GloopBlob, b: GloopBlob) -> void:
	var tier := a.tier - 1
	var at := (a.global_position + b.global_position) * 0.5
	var before := blob_value(a.tier, a.hp) + blob_value(b.tier, b.hp)
	var hp := minf(a.hp + b.hp, blob_health(tier))
	blobs.erase(a)
	blobs.erase(b)
	a.pop()
	b.pop()
	var m := _spawn(tier, at + Vector3.UP * 0.2)
	m.hp = hp
	m.reset_hop(1.0)
	health.health = minf(health.health + blob_value(tier, hp) - before, health.max_health)
	cue.emit(&"merge")
	_log("gloop_merge", {"tier": tier})
	Fx.kill_burst(at + Vector3.UP * m.radius, Color(1, 1, 1))
	Fx.shockwave(at + Vector3.UP * 0.05, m.radius + 2.0, Color(0.6, 1.0, 0.6))
	pop_word("MERGED!", Color(1.0, 0.5, 0.6))


func _scan_merges() -> void:
	if not merge_enabled:
		for b in blobs:
			b.merging = null
		return
	for a in blobs:
		if a.merging != null or a.tier < maxi(merge_min_tier, 1) or a.age < merge_delay:
			continue
		var best: GloopBlob = null
		for b in blobs:
			if b == a or b.merging != null or b.tier != a.tier or b.age < merge_delay:
				continue
			if best == null or a.global_position.distance_squared_to(b.global_position) < a.global_position.distance_squared_to(best.global_position):
				best = b
		if best != null:
			a.merging = best
			best.merging = a


func _check_merges() -> void:
	for a: GloopBlob in blobs.duplicate():
		var b: GloopBlob = a.merging
		if b == null or not is_instance_valid(b) or not blobs.has(a) or not blobs.has(b):
			continue
		if a.in_air() or b.in_air():
			continue
		var d := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
		if d < (a.radius + b.radius) * 1.0:
			_merge(a, b)


# ---------------------------------------------------------------- tick

func _tick(delta: float) -> void:
	super(delta)
	if health.is_dead:
		return
	for b: GloopBlob in blobs.duplicate():
		if not is_instance_valid(b):
			blobs.erase(b)
	var big := biggest()
	if big != null:
		global_position = big.global_position
	if not active:
		return
	_merge_scan -= delta
	if _merge_scan <= 0.0:
		_merge_scan = 0.25
		_scan_merges()
	_check_merges()


## A blob came down from a hop: squash the player under it, stomps send a ring.
func blob_landed(b: GloopBlob, kind: StringName) -> void:
	cue.emit(&"boss_land" if kind == &"stomp" else &"squish")
	Fx.shockwave(b.global_position + Vector3.UP * 0.05, b.radius + 1.0, Color(0.5, 1.0, 0.55))
	Combat.zone_cylinder(b.global_position, b.radius + 0.7, b.global_position.y - 0.5, b.global_position.y + b.radius * 1.6, Combat.ZONE_HOLD)
	var p := _player()
	if p != null:
		var to := p.global_position - b.global_position
		var flat := Vector2(to.x, to.z).length()
		if flat < b.radius + 0.7 and to.y < b.radius * 1.6 and to.y > -0.5:
			var out := Vector3(to.x, 0.0, to.z)
			out = out.normalized() if out.length_squared() > 0.01 else Vector3.BACK
			p.take_hit(squash_damage * pow(0.7, b.tier), out, "gloop squash")
			p.launch(out * squash_push + Vector3.UP * 6.0)
	if kind == &"stomp":
		Fx.shake(0.6)
		var r := ShockRing.new()
		r.speed = stomp_ring_speed * _speed()
		r.height = stomp_ring_height
		r.damage = stomp_ring_damage
		r.color = Color(0.4, 1.0, 0.45)
		r.label = "gloop stomp ring"
		r.radius = b.radius
		get_tree().current_scene.add_child(r)
		r.global_position = b.global_position + Vector3.UP * 0.02


# ---------------------------------------------------------------- attacks

func _spray_enter() -> void:
	_begin_attack(&"spray")
	_attackers.clear()
	var sorted := blobs.duplicate()
	sorted.sort_custom(func(a: GloopBlob, b: GloopBlob) -> bool: return a.tier < b.tier)
	for b: GloopBlob in sorted.slice(0, spray_blobs):
		if not b.in_air():
			b.hold = spray_windup / _speed() + 0.1
			_attackers.append(b)


func _spray_update(delta: float) -> void:
	_t += delta
	if _step == 0 and _t >= spray_windup / _speed():
		_step = 1
		var p := _player()
		for b in _attackers:
			if not is_instance_valid(b) or p == null:
				continue
			var from := b.global_position + Vector3.UP * (b.radius * 1.6 + 0.5)
			var aim := (p.global_position + Vector3.UP * 0.9 - from).normalized()
			for i in spray_shots:
				var off := (float(i) - float(spray_shots - 1) * 0.5) * deg_to_rad(spray_spread_deg)
				shoot(from, aim.rotated(Vector3.UP, off) * spray_speed, spray_damage, 0.4, i == 0)
			b._pulse(Vector3(1.2, 0.8, 1.2))
	if _t >= spray_windup / _speed() + 0.4:
		_go(&"recover")


func _stomp_enter() -> void:
	_begin_attack(&"stomp")
	_stomper = biggest()
	if _stomper != null:
		_stomper.hold = stomp_windup / _speed() + 0.05


func _stomp_update(delta: float) -> void:
	_t += delta
	if _stomper == null or not is_instance_valid(_stomper):
		_go(&"recover")
		return
	if _step == 0 and _t >= stomp_windup / _speed():
		_step = 1
		var p := _player()
		var target := p.global_position if p != null else _stomper.global_position
		_stomper.hop_to(clamp_arena(target), stomp_air_time, &"stomp")
		_stomper.reset_hop(hop_cooldown(_stomper.tier))
	elif _step == 1 and not _stomper.in_air():
		_go(&"recover")
	elif _t > 4.0:
		_go(&"recover")


func _rally_enter() -> void:
	_begin_attack(&"rally")
	_attackers.clear()
	for b in blobs:
		if not b.in_air() and b.merging == null:
			b.hold = rally_windup / _speed() + 0.05
			_attackers.append(b)


func _rally_update(delta: float) -> void:
	_t += delta
	if _step == 0 and _t >= rally_windup / _speed():
		_step = 1
		var p := _player()
		for b in _attackers:
			if not is_instance_valid(b) or p == null:
				continue
			var off := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * rally_spread
			b.hop_to(clamp_arena(p.global_position + off), rally_air_time, &"rally")
			b.reset_hop(hop_cooldown(b.tier) + 0.5)
	if _t >= rally_windup / _speed() + rally_air_time + 0.3:
		_go(&"recover")


func _on_died(crit: bool) -> void:
	for b in blobs:
		if is_instance_valid(b):
			Fx.kill_burst(b.global_position + Vector3.UP * b.radius, b._base_color)
			b.pop()
	blobs.clear()
	super(crit)
