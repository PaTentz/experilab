extends "res://tests/helpers/fight_suite.gd"
## ComicSuite: a suite about one of the ten enemies drawn as a comic (docs/comic_enemies.md). The same as a fight suite, with a big bare floor, you running over it
## at your own speed, and what every one of them has to do: come at you, hit you, die and leave its body.

const HERE := Vector3(0, 2400, 0)   ## the middle of the floor, on top of it
const RUN := 15.0                   ## how fast you run (metres per second)

var _floor: Node


## The floor (200 m each way), you on it with your sword in your hand, nobody else.
func _start(player, feet := HERE) -> void:
	Volley.clear_all(tree)
	root.get_node("Fx").clear()
	if not is_instance_valid(_floor):
		_floor = _test_box(HERE + Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	player.respawn()
	player.invulnerable = false
	_put(player, feet)
	player.rotation.y = 0.0
	await _hold_weapon(player, Weapons.slot_of(&"sword"))
	await _frames(5)


func _over(player) -> void:
	Volley.clear_all(tree)
	root.get_node("Fx").clear()
	if is_instance_valid(_floor):
		_floor.queue_free()
	player.respawn()
	await _frames(3)


## One of them `gap` metres in front of you, that has seen you. `thinks`: it does what it likes (else only what you tell it: _does).
func _meet(player, scene: String, gap: float, thinks := false, def_values := {}):
	player.health = player.max_health
	var f = _spawn_fighter(player.global_position - player.global_basis.z * gap, def_values, scene)
	f.rng.seed = 7
	f.target = player
	f.look_at(Vector3(player.global_position.x, f.global_position.y, player.global_position.z))
	await _frames(2)
	f.brain_on = true
	f.notice()
	if not thinks:
		for m in f.moves:
			f.blocked[m.id] = true
	await _frames(2)
	return f


## It does this move now (one that doesn't think for itself: _meet). False: it can't.
func _does(f, id: StringName) -> bool:
	var was: bool = f.blocked.has(id)
	f.blocked.erase(id)
	var did: bool = f.force_move(id)
	if was:
		f.blocked[id] = true
	return did


## You run `way` at `pace` m/s for `seconds`, holding the key (a speed that is only set is eaten by the floor); `each` is called every tick (with how many
## went by). Back: how fast you really got on, metres per second.
func _run(player, way: Vector3, seconds: float, pace := RUN, each := Callable()) -> float:
	way = way.normalized()
	var yours: float = player.run_speed
	var from: Vector3 = player.global_position
	var ticks := maxi(int(seconds * 60.0), 1)
	if pace > 0.0:   # (0 = you only stand there, looking that way)
		player.run_speed = pace
		Input.action_press("move_forward")
	for i in ticks:
		player.velocity = Vector3(way.x * pace, player.velocity.y, way.z * pace)
		player.rotation.y = atan2(-way.x, -way.z)
		if each.is_valid():
			each.call(i)
		await physics_frame
	Input.action_release("move_forward")
	player.run_speed = yours
	return Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length() * 60.0 / ticks


## Where `f` is, seen from you going `way`: x = to your right, y = up, z = ahead of you (metres).
func _seen(player, f, way: Vector3) -> Vector3:
	var d: Vector3 = f.global_position - player.global_position
	way = way.normalized()
	return Vector3(d.dot(way.cross(Vector3.UP)), d.y, d.dot(way))


## Left alone with you standing still: does it come and hurt you within `seconds`? [what you lost, after how many seconds]
func _comes_and_hits(player, f, seconds := 8.0) -> Array:
	player.health = player.max_health
	var t := 0
	while t < seconds * 60.0 and player.health >= player.max_health:
		await physics_frame
		t += 1
	return [snappedf(player.max_health - player.health, 0.1), snappedf(t / 60.0, 0.1)]


## Killed by `kind` (a shot, a cut, a punch, an explosion): its body stays, and hitting it goes on till it bursts. Null: no body.
func _body_of(player, f, kind := &"shot"):
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var before: int = bodies.all.size()
	var at: Vector3 = _combat().center(f)
	f.health.health = 0.05
	_combat().strike(f, kind, 10.0, at)
	await _until(func() -> bool: return f.health.is_dead, 30)
	await _until(func() -> bool: return bodies.all.size() > before, 60)
	return bodies.all.back() if bodies.all.size() > before else null


## Shots at a dead body until it bursts, `most` at the most: how many it took (0: it never did).
func _shot_to_bits(player, b, most := 20) -> int:
	for i in most:
		var p = b.pieces.filter(func(x) -> bool: return x.on == null and is_instance_valid(x))[0]
		var from: Vector3 = p.middle() + Vector3(0.2, 2.0, 0.2)
		_fire_bullet(player, from, from.direction_to(p.middle()), 10.0)
		await _frames(8)
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			return i + 1
	return 0
