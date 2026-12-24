class_name NetFoes
extends Node
## Online, what the enemies of a place do to the friends in it (Net.foes). One game runs a place and its enemies (Net.runs_here:
## the host, or whoever opened the fight's door). The others fly copies of its enemies' shots, which hurt nobody, and make the
## same effects and sounds. A friend stands there as a FriendTarget: what hits that is sent to their game, which takes it
## like any hit. The enemies' bodies are not sent (README.md: what is missing), but for a boss the others watch: he and all he does is NetWatch's.

var shots := {}          ## shot id -> the real one here, or our copy of it
var copied := 0          ## (tests) shots flown here as copies
var fx_shown := 0        ## (tests) effects and sounds made here
var _next_id := 1
var _new: Array[Projectile] = []   ## fired this frame (sent once they're placed)


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


## Each frame (Net).
func tick() -> void:
	if Net.runs_here():
		_send_new()


## Leaving: the copies go.
func reset() -> void:
	for s: Variant in shots.values():
		if is_instance_valid(s) and (s as Projectile).cosmetic:
			(s as Projectile).queue_free()
	shots.clear()
	_new.clear()


## An enemy hit a friend's stand-in here: their game takes it.
func hurt_friend(peer: int, amount: float, push_dir: Vector3, source: String, launch := Vector3.ZERO) -> void:
	if Net.runs_here() and Net.names.has(peer):
		Net.send_to(peer, [Net.Msg.FOE_HURT, amount, push_dir, source, launch])


## You parried a copy: ask the game that has the real one to parry that.
func parry_shot(id: int, direction: Vector3, speed_mult: float, damage_mult: float) -> void:
	if Net.online() and not Net.runs_here():
		Net.send_to(Net.authority(), [Net.Msg.PARRY, id, direction, speed_mult, damage_mult])


## Where this place runs on your game, its enemies chase and hit a friend through a stand-in at their figure; elsewhere none.
func stand_in(r: RemotePlayer, on: bool) -> void:
	var t: FriendTarget = null
	for c: Node in r.get_children():
		if c is FriendTarget and not c.is_queued_for_deletion():
			t = c
	if on and t == null:
		t = FriendTarget.new()
		t.friend = r
		r.add_child(t)
	elif not on and t != null:
		t.queue_free()


## A message about the enemies here.
func take(from: int, m: Array) -> void:
	if int(m[0]) == Net.Msg.PARRY and Net.runs_here():
		_take_parry(from, m)
		return
	if from != Net.authority() or Net.runs_here():
		return
	match int(m[0]):
		Net.Msg.SHOT:
			if m.size() >= 6:
				_copy(m)
		Net.Msg.SHOT_GONE:
			if m.size() >= 2 and m[1] is int:
				var s: Variant = shots.get(int(m[1]))
				if s != null and is_instance_valid(s):
					(s as Node).queue_free()
				shots.erase(int(m[1]))
		Net.Msg.PARRY:
			if m.size() >= 3 and m[1] is int and m[2] is Vector3:
				var c: Variant = shots.get(int(m[1]))
				if c is Projectile and is_instance_valid(c):
					(c as Projectile).show_parried(m[2])
		Net.Msg.FX:
			if m.size() >= 4 and m[1] is int and m[2] is String and m[3] is Array and int(m[1]) == Net.place() and Players.local() != null:
				_show_fx(m[2], m[3])


# ---------------------------------------------------------------- the game that runs the place

func _on_node_added(n: Node) -> void:
	if Net.runs_here() and n is Projectile and not (n as Projectile).cosmetic and not (n is Shot and (n as Shot).yours) \
			and not Net.fights.watched_place() and not Net.fights.shared_out():
		_new.append(n as Projectile)   # (your own are told as your move: Shot.fire_yours)


func _send_new() -> void:
	for p in _new:
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		var id := _next_id
		_next_id = _next_id % 2000000000 + 1
		p.net_id = id
		shots[id] = p
		p.tree_exiting.connect(func() -> void:
			shots.erase(id)
			if Net.runs_here():
				Net.send_all([Net.Msg.SHOT_GONE, id]))
		if Net.names.size() < 2:
			continue
		p.parried_shot.connect(func() -> void:
			if Net.runs_here():
				Net.send_all([Net.Msg.PARRY, id, p.velocity]))
		Net.send_all([Net.Msg.SHOT, id, Net.place(), p.global_position, p.velocity, p.radius])
	_new.clear()


# A friend parried their copy.
func _take_parry(from: int, m: Array) -> void:
	if Net.names.has(from) and m.size() >= 5 and m[1] is int and m[2] is Vector3:
		var p: Variant = shots.get(int(m[1]))
		if p is Projectile and is_instance_valid(p) and not (p as Projectile).is_parried:
			(p as Projectile).parry(m[2], clampf(float(m[3]), 0.5, 4.0), clampf(float(m[4]), 0.5, 10.0), null)


# ---------------------------------------------------------------- the others in it

# A copy of the runner's shot, flying the same way.
func _copy(m: Array) -> void:
	var me := Players.local()
	if me == null or not m[1] is int or int(m[2]) != Net.place() or not m[3] is Vector3 or not m[4] is Vector3 \
			or not (m[3] as Vector3).is_finite() or not (m[4] as Vector3).is_finite():
		return
	var id := int(m[1])
	var p := Projectile.new()
	p.cosmetic = true
	p.velocity = m[4]
	p.radius = clampf(float(m[5]), 0.05, 5.0)
	p.net_id = id
	me.get_parent().add_child(p)
	p.global_position = m[3]
	copied += 1
	shots[id] = p
	p.tree_exiting.connect(func() -> void: shots.erase(id))


func _show_fx(kind: String, a: Array) -> void:
	if a.is_empty() or not (a[0] is Vector3 or a[0] is String):
		return
	fx_shown += 1
	match kind:
		"impact":
			if a.size() >= 3 and a[1] is Color:
				Fx.impact(a[0], a[1], float(a[2]))
		"sky":   # [what, ...]: a boss's warning on the sky (Skies.flare / strike)
			if a[0] == "flare" and a.size() >= 4 and a[1] is Color:
				Skies.flare(a[1], clampf(float(a[2]), 0.0, 10.0), clampf(float(a[3]), 0.0, 3.0), a.size() >= 5 and a[4] is bool and a[4])
			elif a[0] == "strike" and a.size() >= 2:
				Skies.strike(clampf(float(a[1]), 0.0, 1.5))
		"tracer":
			if a.size() >= 5 and a[1] is Vector3 and a[2] is Color:
				Fx.tracer(a[0], a[1], a[2], float(a[3]), float(a[4]))
		"explosion":
			if a.size() >= 3 and a[2] is Color:
				Fx.explosion(a[0], float(a[1]), a[2])
		"shockwave":
			if a.size() >= 3 and a[2] is Color:
				Fx.shockwave(a[0], float(a[1]), a[2])
		"sound":
			if a.size() >= 4 and a[0] is String and a[1] is Vector3:
				Sfx.play(a[0], a[1], float(a[2]), float(a[3]))
