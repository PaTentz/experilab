class_name ArenaLayouts
extends Node3D
## The layouts a hall can stand in, and the change from one to the next (docs/endless_mode.md): the old one's blocks slide back in, then the
## new one's slide out. Put it in the arena, at the middle of its hall's floor. While nothing changes everything stands still but the blocks
## that move by themselves (LayoutBlock.moves): those go by one time (`run`), so with friends they're in the same place for all of you.
##
## What enemies know of the place changes with it: where they can walk is baked for each layout as the hall starts (LevelNav.plan_with), and
## where they can fly is looked at again (AirPath). Neither goes through the room a block needs that moves by itself, wherever it is just then.

const AHEAD := 3       ## a block that would press you against something this many ticks from now is air to you till you're out of it...
const NEAR := 0.4      ## ...or that has you this near to it, metres
const DEEP := 0.3      ## so is one you're this deep in, metres...
const FOR_TICKS := 3   ## ...for this many ticks
const CATCHES_UP := 2.0   ## (with friends) a second behind where the leader's are: they move this many times faster on top, till they're there

## The layouts: scenes with an ArenaLayout on top.
@export var layouts: Array[PackedScene] = []

static var _plans := {}   # (a layout's file, with what moves in it or without -> where enemies can walk in it: the same every time)

var now := -1             ## which one stands (-1: none yet, the hall is empty)
var run := 0.0            ## for how many seconds the blocks that move by themselves have done so in this one
var speed := 0.0          ## how fast they do (1 = as the layout says, 0 = this one came without them)
var _next := -1           # the one that comes once the old one is gone
var _comes_in := 1.0
var _fast := 0.0
var _asked := {}          # (the paths being made)
var _run_there := -1.0    # (with friends) `run` in the leader's game (-1: this one goes by itself)
var _movers: Array[LayoutBlock] = []     # those of the one that stands
var _blocks: Array[Array] = []           # each layout's LayoutBlocks
var _spots: Array[Dictionary] = []       # each layout's {"ground", "air"}: places in the world
var _level: Level
var _air_known := true
var _in_you := {}         # LayoutBlock -> for how many ticks you've been deep in it
var _air_to_you := {}     # LayoutBlock -> true: it lets you through


func _ready() -> void:
	_level = get_parent().find_children("*", "Level", true, false)[0] as Level
	if _level.nav != null:
		_level.nav.changes = true
	for scene in layouts:
		var l := scene.instantiate() as ArenaLayout
		var blocks := l.blocks()
		for b in blocks:
			add_child(b)
		_blocks.append(blocks)
		var places := {}
		for slot: String in ["ground", "air"]:
			places[slot] = global_transform * l.spots(slot)
		_spots.append(places)
		l.free()
		_plan(_blocks.size() - 1, false)


# Which paths are for this layout, with what moves in it or without, for the ones that need this much room over them (metres; 0: everybody else).
func _paths(which: int, with_movers: bool, room := 0.0) -> String:
	return layouts[which].resource_path + (" moving" if with_movers else "") + (" %.2f high" % room if room > 0.0 else "")


# Where enemies can walk in this layout: baked once, on a thread.
func _plan(which: int, with_movers: bool, room := 0.0) -> void:
	var name_ := _paths(which, with_movers, room)
	if _plans.has(name_) or _asked.has(name_) or _level.nav == null:
		return
	_asked[name_] = true
	var all := StaticBody3D.new()   # (all of it as it will stand, only for a moment)
	for b: LayoutBlock in _blocks[which]:
		if b.moves != null and not with_movers:
			continue
		for s: Array in b.solid:
			all.add_child(Piece.shape_node(s[0], s[1], null))
		for r in b.rooms:   # (over everybody else's heads, but not over a tall one's)
			if r.position.y >= LayoutBlock.WALKS_UNDER and r.position.y < room and r.has_volume():
				var hangs := BoxShape3D.new()
				hangs.size = r.size
				all.add_child(Piece.shape_node(hangs, Transform3D(Basis(), r.get_center()), null))
	add_child(all)
	_level.nav.plan_with(all, func(plan: NavigationMesh) -> void: _plans[name_] = plan, room)
	all.free()


## Into this layout: what stands goes in `goes_in` seconds, then it comes in `comes_in`. Its blocks that move by themselves do so `fast` as fast as
## it says, and go on from `from` seconds into it (`fast` 0: it comes without them).
func change_to(which: int, goes_in: float, comes_in: float, fast := 1.0, from := 0.0) -> void:
	_next = which
	_comes_in = comes_in
	_fast = fast
	_plan(which, fast > 0.0)
	run = from
	_run_there = -1.0
	for b: LayoutBlock in _standing():
		if b.out > 0.0 or b.moving():
			b.go(false, goes_in)


## It stands, and the enemies know their way in it.
func is_ready() -> bool:
	return now >= 0 and _next < 0 and not moving() and _plans.has(_paths(now, speed > 0.0))


func moving() -> bool:
	if _next >= 0:
		return true
	for b: LayoutBlock in _standing():
		if b.moving():
			return true
	return false


## The one that stands, or is on its way in (-1: none yet).
func to_come() -> int:
	return _next if _next >= 0 else now


## How fast its parts that move do so (0: it has none).
func to_move() -> float:
	return _fast


## Any but the one that stands.
func another(rng: RandomNumberGenerator) -> int:
	if layouts.size() < 2:
		return 0
	var i := rng.randi() % (layouts.size() - (1 if now >= 0 else 0))
	return i + 1 if now >= 0 and i >= now else i


## Where enemies may come in now ("ground", "air"), in the world.
func spots(slot: String) -> PackedVector3Array:
	return _spots[now][slot] if now >= 0 else PackedVector3Array()


## What a layout is called: its file.
func title(which: int) -> String:
	return layouts[which].resource_path.get_file().get_basename()


## (With friends) How long they have moved in the leader's game: here they keep to that.
func goes_by(run_there: float) -> void:
	_run_there = run_there


## Somebody seen as they were `ago` seconds before now, their feet at `feet`: how far what they stood on has gone since (ZERO: that doesn't move).
func gone_since(feet: Vector3, ago: float) -> Vector3:
	if ago <= 0.0 or moving():
		return Vector3.ZERO
	var at := to_local(feet)
	for b in _movers:
		if b.reach.grow(LayoutBlock.FEET).has_point(at):
			var by := b.gone_since(at, ago)
			if by != Vector3.ZERO:
				return global_basis * by
	return Vector3.ZERO


func _standing() -> Array:
	return _blocks[now] if now >= 0 else []


func _physics_process(delta: float) -> void:
	var was := moving()
	if _next >= 0 and not _standing().any(func(b: LayoutBlock) -> bool: return b.moving()):
		_let_go()
		now = _next
		_next = -1
		speed = _fast
		_movers.assign(_standing().filter(func(b: LayoutBlock) -> bool: return b.moves != null and speed > 0.0))
		for b: LayoutBlock in _standing():
			if b.moves == null or speed > 0.0:
				b.at = run
				b.go(true, _comes_in)
	elif was or not _air_to_you.is_empty() or not _movers.is_empty():
		_keep_you_whole()
	if not moving():
		_move_on(delta)
	if not _air_known and not moving():
		_air_known = AirPath.settled(self)   # (a little every tick)
	elif moving():
		_air_known = false
		AirPath.forget(_level, _needed())
	_tell_walkers()


# The blocks that move by themselves go on. (They're put there after this, each by itself: LayoutBlock.)
func _move_on(delta: float) -> void:
	var by := delta * speed
	if _run_there >= 0.0:
		by *= clampf(1.0 + (_run_there - run) * CATCHES_UP, 0.0, 1.0 + CATCHES_UP)
	run += by
	for b in _movers:
		b.at = run


# The rooms they need, in the world.
func _needed() -> Array[AABB]:
	var out: Array[AABB] = []
	for b in _movers:
		for room in b.rooms:
			out.append(global_transform * room)
	return out


# The walkers' paths go by the layout that stands (once it's baked).
func _tell_walkers() -> void:
	if _level.nav == null or now < 0 or moving():
		return
	var plan := _plans.get(_paths(now, speed > 0.0)) as NavigationMesh
	if plan != null and _level.nav.navigation_mesh != plan:
		_level.nav.use(plan)
	for room: float in _level.nav.rooms_asked():
		var tall := _plans.get(_paths(now, speed > 0.0, room)) as NavigationMesh
		if tall == null:
			_plan(now, speed > 0.0, room)
		elif _level.nav.with_room(room) != tall:
			_level.nav.use_with_room(tall, room)


# The block your hook is in is gone: the hook lets go.
func _let_go() -> void:
	var p := Players.local()
	if p != null and is_instance_valid(p.grapple.caught) and p.grapple.caught is LayoutBlock and not (p.grapple.caught as LayoutBlock).visible:
		p.grapple.release(false, &"gone")


# Between a block and the ceiling (or another block) there's no room for you: that block lets you through till you're out of it.
func _keep_you_whole() -> void:
	var p := Players.local()
	if p == null or not p.collider.shape is CapsuleShape3D:
		return
	var touching := _solid_in(p, 0.15).filter(func(c: Object) -> bool: return c is LayoutBlock)
	var deep := _solid_in(p, -DEEP)
	for b: LayoutBlock in touching:
		_in_you[b] = int(_in_you.get(b, 0)) + 1 if deep.has(b) else 0
		if _air_to_you.has(b) or not (_presses(p, b) or int(_in_you[b]) >= FOR_TICKS):
			continue
		_air_to_you[b] = true
		p.add_collision_exception_with(b)
	for b: LayoutBlock in _in_you.keys():
		if not touching.has(b):
			_in_you.erase(b)
	for b: LayoutBlock in _air_to_you.keys():
		if not touching.has(b):
			_air_to_you.erase(b)
			p.remove_collision_exception_with(b)


# Where this block takes you there's something else soon.
func _presses(p: Player, b: LayoutBlock) -> bool:
	return b.step != Vector3.ZERO and _solid_in(p, -0.1, b.step * AHEAD + b.step.normalized() * NEAR).any(func(c: Object) -> bool:
		return c != b and not c is CharacterBody3D and not _air_to_you.has(c) and not (c is LayoutBlock and (c as LayoutBlock).step.is_equal_approx(b.step)))


# Everything solid that touches your body, that much wider all round, and that far from where you are.
func _solid_in(p: Player, wider: float, by := Vector3.ZERO) -> Array:
	var body := p.collider.shape as CapsuleShape3D
	var shape := CapsuleShape3D.new()
	shape.radius = maxf(body.radius + wider, 0.05)
	shape.height = maxf(body.height + wider * 2.0, shape.radius * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = p.collider.global_transform.translated(by)
	q.collision_mask = Layers.SOLID
	return p.get_world_3d().direct_space_state.intersect_shape(q, 16).map(func(h: Dictionary) -> Object: return h["collider"])
