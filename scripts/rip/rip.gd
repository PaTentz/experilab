class_name Rip
extends Node
## Rip it out (docs/rip_it_out.md): your close, violent moves tear health out of enemies. Each
## enemy holds a limited supply; a hit the rip book knows (a whip pull, a hook punch, a chainsaw
## rip, a punch, an uppercut) takes its share, which flies to you as crimson shards and heals you
## when it arrives (Healing.give, reason "rip": the style rank multiplies it, full health wastes
## it, poison blocks it). Guns rip nothing. The player builds it (player.rip). Offline only for now.

## A hit tore health out: the book row's id and how much (before it lands).
signal ripped(id: StringName, amount: float)
## Health that came out but healed nothing: "wasted" (you were at full health), "faded" (it lay on
## the floor too long). For the recordings.
signal lost(amount: float, why: String)

const BOOK := "res://resources/rip/rip_book.tres"

## Rip it out works (off: close moves heal nothing; rally and parries still do).
@export var on := true
## Seconds a shard takes to reach you (it heals when it arrives). Less = snappier, more = you see
## it come.
@export_range(0.05, 1.5, 0.01, "or_greater", "suffix:s") var flight_time := 0.25
## How far a shard first bursts out of the wound before it turns to you (metres).
@export_range(0.0, 3.0, 0.05, "or_greater", "suffix:m") var burst := 0.8
## The shards' colour (grey while poison blocks your heals).
@export var color := Color(0.62, 0.03, 0.1)
## A shard's size (metres).
@export_range(0.02, 0.5, 0.01, "or_greater", "suffix:m") var shard_size := 0.1
## Spilled shards (a slam, a death) lie on the floor; within this distance they drift to you.
## More = less walking, less = you have to go right up to the body.
@export_range(0.5, 15.0, 0.1, "or_greater", "suffix:m") var magnet := 4.0
## Seconds spilled shards lie there before they're gone (at full health they wait for you).
@export_range(0.5, 30.0, 0.1, "or_greater", "suffix:s") var floor_time := 6.0
## How far around the enemy a spill scatters (metres).
@export_range(0.0, 5.0, 0.1, "or_greater", "suffix:m") var spill_radius := 1.5
## When an enemy dies, what it still holds spills at the body (off: it's just gone).
@export var death_burst := true

var book: RipBook
var player: Player
var _supply := {}        ## fighter instance id -> health it still holds
var _last_action := {}   ## weapon id -> the action it last started (whose hits are whose)


func _ready() -> void:
	book = load(BOOK) as RipBook
	if player == null:
		player = get_parent() as Player
	_wire.call_deferred()   # (the player's arsenal is built after this)


func _wire() -> void:
	if player != null:
		player.respawned.connect(refill)   # (a death, a retry: every enemy holds its full supply again)
	_hook_fighters()
	if player != null and player.arsenal != null:
		player.arsenal.used.connect(func(d: WeaponDef, action: StringName) -> void:
			if d != null:
				_last_action[d.id] = action)


## Health this enemy still holds for you to rip.
func supply_of(f: Fighter) -> float:
	if f == null:
		return 0.0
	var id := f.get_instance_id()
	if not _supply.has(id):
		_supply[id] = full_supply(f)
	return float(_supply[id])


## What this enemy holds when untouched: its file's rip_supply, else the book's share of its
## health, at most the book's cap.
func full_supply(f: Fighter) -> float:
	if f == null or book == null:
		return 0.0
	var own := f.def.rip_supply if f.def != null else -1.0
	if own >= 0.0:
		return own
	return minf(f.health.max_health * book.supply_share, book.supply_cap)


## Everything holds its full supply again (a new fight; tests).
func refill() -> void:
	_supply.clear()


## Hooks every fighter there is now (and the ones that come: _wire); tests call it too.
func _hook_fighters() -> void:
	for f in Fighters.all():
		_hook(f)


func _hook(f: Fighter) -> void:
	if f == null or f.get_meta(&"_rip_hooked", 0) == get_instance_id():
		return
	f.set_meta(&"_rip_hooked", get_instance_id())   # (by this one: a new player hooks it again)
	f.hit_taken.connect(_on_hit.bind(f))
	f.died.connect(_on_died.bind(f))
	f.phase_changed.connect(func(_p: int) -> void: _supply[f.get_instance_id()] = full_supply(f))   # (a boss: full again each new phase)


func _on_left(f: Fighter) -> void:
	_supply.erase(f.get_instance_id())


func _enter_tree() -> void:   # (every fighter that comes: its hits, its death; one that goes: its line)
	if not Fighters.events.joined.is_connected(_hook):
		Fighters.events.joined.connect(_hook)
		Fighters.events.left.connect(_on_left)


func _exit_tree() -> void:   # (the list outlives this player)
	if Fighters.events.joined.is_connected(_hook):
		Fighters.events.joined.disconnect(_hook)
	if Fighters.events.left.is_connected(_on_left):
		Fighters.events.left.disconnect(_on_left)


func _on_hit(hit: HitInfo, r: HitResult, f: Fighter) -> void:
	if not _counts() or hit == null or r == null or hit.by != player or f == null:
		return
	var w: StringName = Combat.now.weapon.id if Combat.now.weapon != null else &""
	var row := book.find(hit.kind, w, _last_action.get(w, &"") if w != &"" else &"", hit.tags)
	if row != null:
		tear(f, row)


## Tear `row`'s health out of `f` (no more than it still holds): shards fly to you, or spill
## around it (row.spill). Returns how much came out.
func tear(f: Fighter, row: RipDef) -> float:
	var left := supply_of(f)
	var want := row.health * (row.air_mult if f.in_air() else 1.0)   # (in the air: launched, thrown, jumping)
	var take := minf(want, left)
	if take <= 0.0:
		return 0.0
	_supply[f.get_instance_id()] = left - take
	_out(f, take, maxi(row.shards, 1), row.spill)
	ripped.emit(row.id, take)
	return take


## Everything `f` still holds flies straight to you (the parry's rip, Fist). Returns how much.
func tear_all(f: Fighter, id: StringName) -> float:
	if not _counts() or f == null:
		return 0.0
	var left := supply_of(f)
	_supply[f.get_instance_id()] = 0.0
	if left <= 0.0:
		return 0.0
	_out(f, left, clampi(ceili(left / book.burst_shard_health), 3, 12), false)
	ripped.emit(id, left)
	return left


## An enemy died: what it still held spills at the body (one shard per book.burst_shard_health).
func _on_died(f: Fighter) -> void:
	if not _counts() or not death_burst or f == null:
		return
	var left := supply_of(f)
	_supply[f.get_instance_id()] = 0.0
	if left <= 0.0:
		return
	_out(f, left, clampi(ceili(left / book.burst_shard_health), 1, 12), true)
	ripped.emit(&"death_burst", left)


func _out(f: Fighter, amount: float, n: int, spill: bool) -> void:
	var from := Combat.center(f)
	var feet := f.global_position
	var blocked := player.conditions != null and player.conditions.heal_blocked()
	for i in n:
		var spot: Variant = null
		if spill:
			var a := TAU * (float(i) + randf() * 0.6) / float(n)
			spot = _floor_below(feet + Vector3(cos(a), 0.0, sin(a)) * spill_radius * randf_range(0.45, 1.0))
		_send(from, amount / n, Color(0.5, 0.5, 0.5) if blocked else color, spot)


## The floor under this spot (a short ray down), or the spot itself if there's none.
func _floor_below(p: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state if player.is_inside_tree() else null
	if space == null:
		return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 4.0)
	q.collision_mask = Layers.SOLID
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p


func _send(from: Vector3, amount: float, col: Color, floor_at: Variant = null) -> void:
	var s := RipShard.new()
	s.target = player
	s.amount = amount
	s.flight_time = flight_time
	s.size = shard_size
	s.color = col
	s.floor_at = floor_at
	s.magnet = magnet
	s.floor_time = floor_time
	var out := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.0), randf_range(-1.0, 1.0)).normalized()
	s.bulge = out * burst
	var world: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	world.add_child(s)
	s.global_position = from


func _counts() -> bool:
	return on and book != null and player != null and Net.state == Net.State.OFFLINE


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Rip it out"   ## its section in the Lab (F1)
var lab_tab := "Health & style"   ## the Lab tab that section sits in
