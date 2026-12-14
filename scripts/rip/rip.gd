class_name Rip
extends Node
## Rip it out (docs/rip_it_out.md): your close, violent moves tear health out of enemies. Each
## enemy holds a limited supply; a hit the rip book knows (a whip pull, a hook punch, a chainsaw
## rip, a punch, an uppercut) takes its share, which flies to you as crimson shards and heals you
## when it arrives (Healing.give, reason "rip": the style rank multiplies it, full health wastes
## it, poison blocks it). Guns rip nothing. The player builds it (player.rip). Offline only for now.

## A hit tore health out: the book row's id and how much (before it lands).
signal ripped(id: StringName, amount: float)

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

var book: RipBook
var player: Player
var _supply := {}        ## fighter instance id -> health it still holds
var _last_action := {}   ## weapon id -> the action it last started (whose hits are whose)
var _scan := 0.0


func _ready() -> void:
	book = load(BOOK) as RipBook
	if player == null:
		player = get_parent() as Player
	_wire.call_deferred()   # (the player's arsenal is built after this)


func _wire() -> void:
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


func _process(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.25
		_hook_fighters()


func _hook_fighters() -> void:
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		if f != null and not f.has_meta(&"_rip_hooked"):
			f.set_meta(&"_rip_hooked", true)
			f.hit_taken.connect(_on_hit.bind(f))


func _on_hit(hit: HitInfo, r: HitResult, f: Fighter) -> void:
	if not _counts() or hit == null or r == null or hit.by != player or f == null:
		return
	var w: StringName = Combat.weapon.id if Combat.weapon != null else &""
	var row := book.find(hit.kind, w, _last_action.get(w, &"") if w != &"" else &"")
	if row == null or row.spill:   # (spills: step 2)
		return
	tear(f, row)


## Tear `row`'s health out of `f` (no more than it still holds): shards fly to you. Returns how
## much came out.
func tear(f: Fighter, row: RipDef) -> float:
	var left := supply_of(f)
	var take := minf(row.health, left)
	if take <= 0.0:
		return 0.0
	_supply[f.get_instance_id()] = left - take
	var from := Combat.center(f)
	var n := maxi(row.shards, 1)
	var blocked := player.conditions != null and player.conditions.heal_blocked()
	for i in n:
		_send(from, take / n, Color(0.5, 0.5, 0.5) if blocked else color)
	ripped.emit(row.id, take)
	return take


func _send(from: Vector3, amount: float, col: Color) -> void:
	var s := RipShard.new()
	s.target = player
	s.amount = amount
	s.flight_time = flight_time
	s.size = shard_size
	s.color = col
	var out := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.0), randf_range(-1.0, 1.0)).normalized()
	s.bulge = out * burst
	var world: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	world.add_child(s)
	s.global_position = from


func _counts() -> bool:
	return on and book != null and player != null and Net.state == Net.State.OFFLINE
