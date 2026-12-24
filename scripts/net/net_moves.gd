class_name NetMoves
extends Node
## Online, what players do besides moving: shots, cuts, punches, dashes, items (Net.moves). Here: your player's own signals,
## told to the others (Net.send_event), and a friend's moves, played on their body (RemotePlayer) and where they are. Most
## moves need nothing here: an ability, an item or a weapon emits net_event(kind, args) and shows it on a friend's screen
## in its own show_remote().

var shown := 0             ## (tests) friends' moves played here
var items_shown := 0       ## (tests) ... of their items
var abilities_shown := 0   ## (tests) ... of their abilities

var _player: Player        ## whose moves are told
var _ends := PackedVector3Array()   ## this frame's bullets (a shotgun blast is one message)
var _hits := PackedByteArray()      ## each one's end: 0 nothing, 1 the world, 2 something hit
var _weapon := 0
var _charge := 0.0
var _boosted := false
var _thrown := {}          ## friend (id) -> the copy of their boomerang in flight (their recall turns it)


## Each frame (Net).
func tick() -> void:
	bind()
	_tell_bullets()


func reset() -> void:
	_ends.clear()
	_hits.clear()
	_thrown.clear()


# ---------------------------------------------------------------- yours

## Hook into your player's moves once per scene (a new scene = a new player).
func bind() -> void:
	var p := Players.local()
	if p == null or p == _player:
		return
	_player = p
	p.jumped.connect(func() -> void: Net.send_event("jump", [not p.is_on_floor() and p.wallrun.last_wall_normal != Vector3.ZERO]))
	p.double_jumped.connect(func() -> void: Net.send_event("double_jump", [p.global_position]))
	p.air_jumped.connect(func() -> void: Net.send_event("air_jump", []))
	p.mantled.connect(func() -> void: Net.send_event("climb", [p.mantle.edge, p.mantle.takes()]))
	p.hurt.connect(func(amount: float) -> void:
		if amount > 0.0 and not p.last_hit_soft:   # (a burn ticking doesn't throw anybody)
			Net.send_event("hurt", [p.last_hurt_from, amount]))
	if p.abilities != null:
		for a: Ability in p.abilities.all():
			_tell(a.net_event, "ability", String(a.id))
	if p.gun != null:
		p.gun.shot.connect(func(_from: Vector3, to: Vector3, t: bool, wall: bool) -> void:
			_weapon = p.arsenal.weapon
			_charge = p.gun.charge
			_boosted = p.gun.last_boosted
			_hits.append(2 if t else (1 if wall else 0))
			_ends.append(to))
	for s: Node in p.event_sources():   # (the weapon handlers; the fist and the hook are abilities)
		_tell(Signal(s, "net_event"), "held", String(s.get("event_id")))
	if p.items != null:
		for it: Item in p.items.all():
			_tell(it.net_event, "item", String(it.id))


func _tell(net_event: Signal, kind: String, whose: String) -> void:
	net_event.connect(func(what: String, args: Array) -> void: Net.send_event(kind, [whose, what] + args))


# One shot's bullets (all a shotgun's pellets) go out as one message.
func _tell_bullets() -> void:
	if _ends.is_empty():
		return
	var ends := _ends
	var hits := _hits
	_ends = PackedVector3Array()
	_hits = PackedByteArray()
	Net.send_event("shot", [_weapon, ends.slice(0, 32), _charge, hits.slice(0, 32), _boosted])


# ---------------------------------------------------------------- a friend's

## A friend's move: their body plays it and the effects happen where they are.
func show(whose: int, kind: String, args: Array) -> void:
	var v: Variant = Net.remotes.get(whose)
	var r := v as RemotePlayer if is_instance_valid(v) else null
	if r == null or not r.visible:
		return   # not here (another place, or not seen yet)
	var at := r.global_position + Vector3.UP
	shown += 1
	match kind:
		"shot":
			_show_bullets(r, args)
		"your_shot":
			_show_thrown(whose, r, args)
		"recall":   # []: their boomerang turns round now
			var back: Variant = _thrown.get(whose)
			if back != null and is_instance_valid(back):
				(back as Shot).come_back()
		"held":   # [source id, what, ...]: your own weapon handler of that id plays it on their copy (show_remote)
			var me := Players.local()
			if me != null and args.size() >= 2 and args[0] is String and args[1] is String:
				for s: Node in me.event_sources():
					if String(s.get("event_id")) == args[0]:
						s.call("show_remote", args[1], args.slice(2), r, at)
						break
		"item":   # [item id, what, ...]: the item plays it (Item.show_remote)
			if args.size() >= 2 and args[0] is String and args[1] is String:
				Items.show_remote(StringName(args[0]), args[1], args.slice(2), r, at)
				items_shown += 1
		"jump":   # [off a wall]
			Sfx.play("jump", at, 0.8)
			if args.size() >= 1 and args[0] is bool:
				r.jumps(args[0])
		"double_jump":
			Fx.shockwave(r.global_position, 1.2, Color(0.75, 0.95, 1.0), Fx.double_jump_ring)
			Sfx.play("jump", at, 0.7, 1.45)
			r.turns_over()
		"air_jump":
			r.turns_over()
		"climb":   # [the edge of the ledge (X along it, Z out of its wall), seconds]
			if args.size() >= 2 and args[0] is Transform3D and (args[0] as Transform3D).is_finite() and args[1] is float and is_finite(args[1]):
				r.climbs(args[0], args[1])
		"hurt":   # [toward what hit them (flat; zero: from nowhere), how much]
			if args.size() >= 2 and args[0] is Vector3 and (args[0] as Vector3).is_finite() and args[1] is float and is_finite(args[1]):
				r.struck((args[0] as Vector3).limit_length(1.0), args[1])
		"ability":   # [ability id, what, ...]: the move plays it (Ability.show_remote)
			if args.size() >= 2 and args[0] is String and args[1] is String:
				if Abilities.show_remote(StringName(args[0]), args[1], args.slice(2), r, at):
					abilities_shown += 1
		"rope":   # [what, who, ...]: a rope between friends (NetRope)
			Net.rope.on_event(whose, args)


# [weapon, where each bullet ended, charge, what each hit, boosted]: the same effects their game made (Gun._fire_ray).
func _show_bullets(r: RemotePlayer, args: Array) -> void:
	if args.size() < 3 or not args[1] is PackedVector3Array:
		return
	var d := Weapons.def(int(args[0]))
	if d == null or d.kind != WeaponDef.Kind.GUN:   # (tracers are the Gun's; other weapons send their own)
		return
	var charge := clampf(float(args[2]), 0.0, 1.0)
	var hits: PackedByteArray = args[3] if args.size() >= 4 and args[3] is PackedByteArray else PackedByteArray()
	var boosted: bool = args.size() >= 5 and args[4] is bool and args[4]
	r.act("kick")
	r.fired()
	var me := Players.local()
	var numbers := me.arsenal.stats_of(int(args[0])) if me != null else d.stats   # (the host's drop numbers are on your own copy: its streak bends like the shot did)
	var ends: PackedVector3Array = args[1]
	for i in ends.size():
		var end := ends[i]
		if not end.is_finite() or end.distance_to(r.global_position) > 600.0:
			continue
		if d.streak_now().by_charge:
			GunBullets.draw_streak(r.muzzle(), end, d, numbers, charge)
		else:
			GunBullets.draw_streak(r.muzzle(), end, d, numbers, 0.0, boosted)
		var hit := int(hits[i]) if i < hits.size() else 1
		if hit == 2:   # (hit something)
			Fx.impact(end, Color(1.0, 0.85, 0.4), 1.5 if d.stats == null or d.stats.pellets <= 1 else 0.8)
		elif hit == 1:   # (the world: a spark and a bullet hole)
			Fx.impact(end)
			var n: Variant = _surface_normal(r.eye(), end)
			if n is Vector3:
				Fx.bullet_hole(end, n)
	Sfx.play_shot(d, charge, r.global_position + Vector3.UP)


# [shot file, from, velocity, speed]: a projectile of theirs (Shot.fire_yours). The same one flies here, hurting nobody.
func _show_thrown(whose: int, r: RemotePlayer, args: Array) -> void:
	if args.size() < 4 or not args[0] is String or not args[1] is Vector3 or not args[2] is Vector3:
		return
	var path := String(args[0])
	if not path.begins_with("res://resources/") or not path.ends_with(".tres") or not ResourceLoader.exists(path):
		return
	var sd := BackgroundReader.here(path) as ShotDef
	var from: Vector3 = args[1]
	var vel: Vector3 = args[2]
	if sd == null or not from.is_finite() or not vel.is_finite() or vel.length() > 2000.0 or from.distance_to(r.global_position) > 30.0:
		return
	r.act("kick")
	var copy := Shot.show_theirs(sd, r.get_parent(), from, vel, clampf(float(args[3]), 0.05, 20.0))
	if copy != null and sd.returns_after > 0.0:   # (a boomerang: it flies back to their figure, and their recall turns it)
		copy.shooter = r
		_thrown[whose] = copy
		r.thrown = copy


# The way the surface at "end" faces, seen from "from"; null when nothing is there.
func _surface_normal(from: Vector3, end: Vector3) -> Variant:
	var dir := (end - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(end - dir * 0.5, end + dir * 0.3)
	q.collision_mask = Layers.SOLID
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["normal"] if not hit.is_empty() else null
