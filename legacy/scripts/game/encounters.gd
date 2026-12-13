class_name Encounters
extends Node3D
## Sends enemies into a big level as you roam it, so there's always something around
## without the whole map being full. Every few seconds, while fewer than max_active are
## out, it picks a spot you can't see (behind a wall, or behind you), not too near and
## not too far, and puts there a random enemy from that part of the map's mix (each part
## has its own: VERTIGO's NE has snipers and floaters, SW chargers and hunters...).
## Enemies it placed don't come back when they die; it sends new ones instead. Ones left
## far behind you that never noticed you are taken away to make room.
## The level gives the spots (points: {pos, slot, district}); slot says what fits there:
## "ground" = walkers, "roof" = snipers / mortars / chargers, "air" = floaters.
## Set pieces: the level can also give fixed fights (fixed: [{kind, pos}], placed by hand:
## chargers lined up down VERTIGO's alley, turrets in the foundry...). Those stand at their
## spots from the start and come back there after dying, apart from the cap.

@export var enabled := true   ## enemies keep arriving (off: none, and the ones out now leave)
@export var max_active := 22   ## at most this many enemies out at once (a hunter counts as one; a pack or squad of three as three)
@export var spawn_every := 1.6   ## seconds between new enemies while there's room
@export var min_distance := 22.0   ## new enemies appear at least this many metres from you...
@export var max_distance := 70.0   ## ...and at most this many
@export var despawn_distance := 95.0   ## an enemy this far away that never noticed you is taken away (makes room nearer you)
@export var set_pieces := true   ## the fixed fights: each district's own enemies waiting at their spots (chargers lined up in the alley, turrets in the foundry, chargers in the office rooms...); they come back after dying (off: only the ones that wander in)
@export var squads := true   ## groups of mixed enemies arrive together (a brute with two chargers, three floaters, a sniper with a mortar...) and fight together (off: only single enemies and hunter packs)

## What each part of the map sends, with weights (higher = more often). The names are each
## kind's FoeDef.encounter_name, or a squad's name (SQUADS); whether a kind is sent at all is
## its own Lab section's "encounters_on", and which spots fit it is its FoeDef.slots.
const POOLS := {
	"ne": {"hunters": 2, "sniper": 2, "floater": 3, "charger": 1, "flock": 1, "nest": 1},
	"nw": {"floater": 3, "mortar": 2, "charger": 2, "flock": 1, "stampede": 1},
	"sw": {"charger": 3, "hunters": 2, "sniper": 1, "stampede": 1, "escort": 1},
	"foundry": {"floater": 3, "mortar": 2, "sniper": 2, "flock": 2, "nest": 1},
	"plaza": {"brute": 2, "charger": 2, "hunters": 1, "floater": 1, "escort": 1, "wall": 1},
	"pit": {"charger": 3, "hunters": 2, "brute": 1, "sniper": 1, "stampede": 2, "escort": 1},
	"offices": {"charger": 3, "hunters": 2, "brute": 1, "mortar": 1, "stampede": 1, "wall": 1},
	"alley": {"charger": 3, "hunters": 1, "brute": 1, "sniper": 1, "mortar": 1, "stampede": 2, "escort": 1},
}
const PACK_SIZE := 3
## Squads: mixed groups sent as one (see Squad). members = encounter names (all must fit the
## spot's slot and be switched on); spread = how far apart they stand round the spot.
const SQUADS := {
	"stampede": {"members": ["charger", "charger", "charger"], "slot": "ground", "spread": 2.5},   # three chargers at once
	"escort": {"members": ["brute", "charger", "charger"], "slot": "ground", "spread": 2.5},     # a shield brute walks in, chargers either side
	"wall": {"members": ["brute", "brute", "charger"], "slot": "ground", "spread": 3.0},         # two shields and a runner
	"flock": {"members": ["floater", "floater", "floater"], "slot": "air", "spread": 3.5},       # three floaters
	"nest": {"members": ["sniper", "mortar"], "slot": "roof", "spread": 1.2},                   # a sniper and a mortar on one roof
}

var points: Array[Dictionary] = []
var fixed: Array[Dictionary] = []    ## set pieces from the level: {kind, pos} (and "range": how far a turret shoots / how near you must be for an enemy to notice you)
var fixed_out: Array[Node3D] = []    ## the set pieces standing now
var _fixed_placed := false
var _spots_taken := false   ## the level's EnemySpots are read (once)
## One unspawned stand-in per kind (group -> node): the Lab tunes these, and every enemy
## sent copies its numbers from its kind's stand-in.
var templates := {}
var spawned: Array[Node3D] = []      ## enemies (and packs) out now
var history: Array[Dictionary] = []  ## every spawn: {kind, pos, district, slot, seen, distance} (tests)

var _t := 1.0
var _sweep := 0.0
var _player: Player
var _knob_names := {}   ## stand-in -> its knob names (read once: the list never changes, only the values)


func _ready() -> void:
	add_to_group("encounters")
	_take_spots.call_deferred()   # (the level's parts are all in by then; set pieces go out on the first physics frame)
	for d in Foes.all():   # every kind's stand-in (and its group's, the hunter pack's)
		var t := d.make()
		templates[d.id + "s"] = t
		var g := d.make_group()
		if g != null:
			templates[str(g.get("kind")) + "s"] = g


## Every enemy spot placed in the level (EnemySpot, a level part): spots join `points`, set
## pieces join `fixed`, next to the ones the level's code gives.
func _take_spots() -> void:
	if _spots_taken:
		return
	_spots_taken = true
	for s: Node in get_tree().get_nodes_in_group("enemy_spots"):
		var es := s as EnemySpot
		if es == null or not es.is_inside_tree():
			continue
		if es.kind != "":
			fixed.append(es.as_set_piece())
		else:
			points.append(es.as_point())


func _exit_tree() -> void:
	for t: Node in templates.values():
		t.free()   # never in the tree: freed by hand
	templates.clear()


func _physics_process(delta: float) -> void:
	_take_spots()   # (before anything goes out, even on a physics frame ahead of the deferred call)
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player == null:
			return
	_prune()
	if not enabled or (Net.online() and not Net.is_host()):   # (online: the host's game runs the enemies; friends see copies)
		if not spawned.is_empty() or _fixed_placed:
			clear()
		return
	if set_pieces != _fixed_placed:
		if set_pieces:
			place_set_pieces()
		else:
			clear_set_pieces()
	_sweep -= delta
	if _sweep <= 0.0:
		_sweep = 2.0
		_despawn_far()
	_t -= delta
	if _t <= 0.0:
		_t = spawn_every
		if active() < max_active:
			spawn_one()


## Enemies standing now (each hunter in a pack counts).
func active() -> int:
	var n := 0
	_prune()
	for e: Node3D in spawned:
		n += e.alive().size() if e.has_method("alive") else (0 if (e as Critter).health.is_dead else 1)
	return n


## Take every enemy it placed away (set pieces too).
func clear() -> void:
	for e: Node3D in spawned:
		e.queue_free()
	spawned.clear()
	clear_set_pieces()


## Put every set piece at its spot (kinds switched off are left out). They come back at
## their spot after dying.
func place_set_pieces() -> void:
	clear_set_pieces()
	_fixed_placed = true
	for f: Dictionary in fixed:
		var kind: String = f["kind"]
		if not _allowed(kind):
			continue
		var e := _make(kind, f["pos"])
		if e == null:
			continue
		for n: Node in [e] + e.get_children():   # (a group: its members too)
			if "respawns" in n:
				n.set("respawns", true)
		if f.has("range"):   # notices you only this close (a sniper kept from seeing the plaza); a turret shoots only this far
			if "aggro_range" in e:
				e.set("aggro_range", f["range"])
			elif "max_range" in e:
				e.set("max_range", f["range"])
		fixed_out.append(e)


func clear_set_pieces() -> void:
	for e: Node3D in fixed_out:
		if is_instance_valid(e):
			e.queue_free()
	fixed_out.clear()
	_fixed_placed = false


## Put one enemy (or pack) at a spot out of sight. False if no spot or kind fits now.
func spawn_one() -> bool:
	var views := _views()
	var order := points.duplicate()
	order.shuffle()
	for sp: Dictionary in order:
		var pos: Vector3 = sp["pos"]
		var d := _nearest_player(pos)
		if d < min_distance or d > max_distance or _seen_by_any(views, pos) or _quiet(pos):
			continue
		var kind := _pick(sp)
		if kind == "" or (size_of(kind) > 1 and active() + size_of(kind) > max_active):
			continue
		var e := _make_squad(kind, pos) if SQUADS.has(kind) else _make(kind, pos)
		if e == null:
			continue
		spawned.append(e)
		history.append({"kind": kind, "pos": pos, "district": sp["district"], "slot": sp["slot"], "seen": false, "distance": d})
		return true
	return false


## Every player's eyes and look: yours, and online your friends' too. [[eye, look], ...]
func _views() -> Array:
	var cam := get_viewport().get_camera_3d()
	var out: Array = [[cam.global_position, -cam.global_basis.z] if cam != null \
			else [_player.global_position + Vector3.UP * 1.6, Vector3.FORWARD]]
	for r: Variant in Net.remotes.values():
		if r is RemotePlayer and is_instance_valid(r) and (r as Node).is_inside_tree():
			out.append([(r as RemotePlayer).eye(), (r as RemotePlayer).look()])
	return out


func _seen_by_any(views: Array, pos: Vector3) -> bool:
	for v: Array in views:
		if _seen(v[0], v[1], pos):
			return true
	return false


## How far the closest player is (online: friends count).
func _nearest_player(pos: Vector3) -> float:
	var best := INF
	for t: Node3D in Players.targets():
		best = minf(best, pos.distance_to(t.global_position))
	return best if best < INF else pos.distance_to(_player.global_position)


## Can you see this spot right now? In front of you and nothing solid in between.
func _seen(eye: Vector3, look: Vector3, pos: Vector3) -> bool:
	var at := pos + Vector3.UP * 1.0
	if look.dot((at - eye).normalized()) < 0.2:
		return false   # behind you, or far off to the side
	var q := PhysicsRayQueryParameters3D.create(eye, at)
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A random kind from the spot's part of the map that fits the spot and is switched on.
func _pick(sp: Dictionary) -> String:
	var pool: Dictionary = POOLS.get(sp["district"], POOLS["plaza"])
	var total := 0.0
	var fits := {}
	for kind: String in pool:
		if fits_slot(kind, sp["slot"]) and _allowed(kind):
			fits[kind] = float(pool[kind])
			total += fits[kind]
	var roll := randf() * total
	for kind: String in fits:
		roll -= fits[kind]
		if roll <= 0.0:
			return kind
	return ""


## Does this kind (or squad) fit a spot of this slot ("ground", "roof", "air")?
func fits_slot(kind: String, slot: String) -> bool:
	if SQUADS.has(kind):
		return SQUADS[kind]["slot"] == slot and (SQUADS[kind]["members"] as Array).all(func(m: String) -> bool: return fits_slot(m, slot))
	var d := Foes.by_encounter_name(kind)
	return d != null and slot in d.slots


## How many enemies sending this one puts out (a pack or a squad: all of them).
func size_of(kind: String) -> int:
	if SQUADS.has(kind):
		return (SQUADS[kind]["members"] as Array).size()
	var d := Foes.by_encounter_name(kind)
	return PACK_SIZE if d != null and d.group_script != null else 1


## Is this kind sent? Its own Lab section's "encounters_on" (on its stand-in). A squad: the
## squads switch, and every member's kind.
func _allowed(kind: String) -> bool:
	if SQUADS.has(kind):
		return squads and (SQUADS[kind]["members"] as Array).all(func(m: String) -> bool: return _allowed(m))
	var d := Foes.by_encounter_name(kind)
	var t: Variant = templates.get(String(d.id) + "s") if d != null else null
	return t != null and bool((t as Node).get("encounters_on"))


## A new one of this kind (or its group) at `pos`, tuned and in the tree. Null: no such kind.
## A group (the hunter pack) gets `size`, `respawns` and `prepare` (called with each member).
## A squad (SQUADS) round `pos`: its members in a ring, `spread` apart, under one Squad.
func _make_squad(squad: String, pos: Vector3) -> Node3D:
	var def: Dictionary = SQUADS[squad]
	var list: Array = def["members"]
	var s := Squad.new()
	s.squad_name = squad
	add_child(s)
	var turn := randf() * TAU
	for i in list.size():
		var a := turn + TAU * i / list.size()
		var e := _make(list[i], pos + Vector3(cos(a), 0, sin(a)) * float(def["spread"]), s)
		if e is Critter:
			s.members.append(e)
	return s


func _make(kind: String, pos: Vector3, parent: Node = null) -> Node3D:
	var d := Foes.by_encounter_name(kind)
	if d == null:
		push_warning("Encounters: no enemy kind called '%s'" % kind)
		return null
	var e := d.make_group()
	if e != null:
		e.set("size", PACK_SIZE)
		e.set("respawns", false)
		e.set("prepare", _tune)
	else:
		e = d.make()
		if "respawns" in e:
			e.set("respawns", false)
	# (walkers and fliers start a hair above the spot and settle; a fixed one sits right on it)
	e.position = pos + (Vector3.UP * 0.05 if e is CharacterBody3D or d.group_script != null else Vector3.ZERO)
	_tune(e)
	(parent if parent != null else self).add_child(e)
	return e


## Give a new enemy its kind's tuned numbers (from the stand-in) and hand it to the Lab.
func _tune(e: Node) -> void:
	var t: Node = templates.get(_group_of(e))
	if t == null:
		return
	for k: StringName in _knobs_of(t):
		e.set(k, t.get(k))
	Lab.adopt(t, e)


## A kind's knob names (its exported numbers), read once per kind.
func _knobs_of(t: Node) -> Array:
	if not _knob_names.has(t):
		var names := []
		for info: Dictionary in t.get_property_list():
			if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_EDITOR:
				names.append(StringName(info["name"]))
		_knob_names[t] = names
	return _knob_names[t]


static func _group_of(e: Node) -> String:
	return str(e.get("kind")) + "s"


## Forget enemies that are gone (killed and removed).
func _prune() -> void:
	spawned.assign(spawned.filter(func(e: Variant) -> bool: return is_instance_valid(e)))


## Enemies far behind you that never noticed you: taken away, out of sight.
func _despawn_far() -> void:
	for e: Node3D in spawned.duplicate():
		var bodies: Array = e.alive() if e.has_method("alive") else [e]
		var idle := true
		for b: Variant in bodies:
			var c := b as Critter
			if c.aggro or _nearest_player(c.global_position) < despawn_distance:
				idle = false
		if idle:
			spawned.erase(e)
			e.queue_free()


## Near a quiet zone (an NPC's booth, a hub's boss doors: group "quiet_zones", with quiet_radius)? Nothing appears there.
func _quiet(pos: Vector3) -> bool:
	for q: Node in get_tree().get_nodes_in_group("quiet_zones"):
		if (q as Node3D).global_position.distance_to(pos) < float(q.get("quiet_radius")):
			return true
	return false
