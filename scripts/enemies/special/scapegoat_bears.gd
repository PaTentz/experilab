class_name ScapegoatBears
extends Node
## What makes a Scapegoat one: as long as it lives, what you do to the enemies near it happens to it instead. The one you hit only jerks; a thread
## of dark blood flies from where you hit it to the goat, and there the wound opens. Pushed, thrown, set on fire, cut through: the goat is.
## Bosses and mini-bosses it takes nothing for, nor what the place itself does (lava). Two goats: the nearest one takes it.
## Fighter asks here (Fighter.bears) before a hit costs its enemy anything, and only while there is a goat.

@export_group("Who it takes it for")
## Every enemy up to this far from it is safe from you, metres. More = you find it later, less = lure them away from it.
@export_range(1.0, 200.0, 1.0) var reach := 40.0
## What you do to the goat itself hurts it this many times as much as the same hit on another one. More = going for it pays off more, 1 = no difference.
@export_range(0.1, 10.0, 0.1) var own_hits := 2.0
## The goat dies: those it took it for fall over and lie open for this many seconds. 0 = they only go back to normal.
@export_range(0.0, 10.0, 0.1) var they_fall_for := 1.3

@export_group("What you see of it")
## A thread of blood flies from the one you hit to the goat.
@export var threads := true
## How long a thread is there, seconds. More = easier to follow with your eyes, less = a flick.
@export_range(0.1, 3.0, 0.05) var thread_time := 0.5
## How soon it's at the goat, seconds.
@export_range(0.02, 1.0, 0.01) var thread_flies := 0.10
## How high a thread is thrown in the middle, for every metre of it. More = over everybody's heads, 0 = a straight line.
@export_range(0.0, 0.5, 0.01) var thread_rises := 0.10
## How many drops spurt out of the goat with each hit. 0 = none.
@export_range(0, 200) var spurts := 26
## The colour of its blood. Dark is best: bright red means "only dodge".
@export var blood_color := Color(0.17, 0.018, 0.03)

@export_group("What you hear of it")
## It bleats with each hit.
@export var bleat_sound: SoundDef
## The bell on its horn.
@export var bell_sound: SoundDef
## At the one you hit: nothing got through to it.
@export var passes_sound: SoundDef

const SOUND_GAP := 0.28      # a hail of bullets is no hail of bleats (seconds)

# A hit it takes for another one.
class Taken:
	extends HitInfo
	var costs := 0.0         # what it was about to cost that one
	var was_crit := false

static var _all: Array[ScapegoatBears] = []   # those that live

var _f: Fighter
var _threads: ScapegoatThreads
var _quiet_until := 0.0
var _last_who := 0           # the one it last took something for, and when: a blast of pellets is one thread
var _last_tick := -1
var _opened: HitInfo         # the last hit on itself that has had its wound


func lab_needs() -> Dictionary:
	return {"thread_time": {"threads": [true]}, "thread_flies": {"threads": [true]}, "thread_rises": {"threads": [true]}, "blood_color": {"spurts": [LabKnobs.SOME]}}


func _ready() -> void:
	_f = get_parent() as Fighter
	_f.died.connect(_dies)
	_f.hit_taken.connect(_hit_by_a_friend)
	_threads = ScapegoatThreads.new()
	add_child(_threads)
	_f.ready.connect(_begins, CONNECT_ONE_SHOT)   # (its health is there from then on)


func _enter_tree() -> void:
	if is_node_ready() and _f.is_node_ready():   # (taken out of the tree and put back)
		_begins()


func _exit_tree() -> void:
	_ends()


func _begins() -> void:
	if not _all.has(self) and not _f.health.is_dead:
		_all.append(self)
		Fighter.bears = _bear


func _ends() -> void:
	_all.erase(self)
	if _all.is_empty():
		Fighter.bears = Callable()


## (Online, for the friends' games: FighterStrings) Its wounds.
func tells() -> Array:
	var rig := _rig()
	return rig.wounds().map(func(v: float) -> float: return snappedf(v, 0.01)) if rig != null else []


func shows(what: Array) -> void:
	var rig := _rig()
	if rig != null and NetLink.fits(what, [NetLink.NUMBER, NetLink.NUMBER, NetLink.NUMBER, NetLink.NUMBER]):
		rig.has_wounds(what[0], what[1], what[2], what[3])


# A friend hit it, or one it takes it for: they saw the wound open, here it opens now.
func _hit_by_a_friend(hit: HitInfo, r: HitResult) -> void:
	if hit == _opened:
		_opened = null
	elif not hit is Taken and _wounds(hit) and r.damage > 0.0:
		_opens(_nearest(hit.at), hit.at, hit.from_dir, r.damage)


static func _wounds(hit: HitInfo) -> bool:
	return hit.kind != &"hazard" and hit.kind != &"condition" and not hit.soft


## The living ones up to this far from it that it takes it for, or would if they were nearer.
func others(within: float) -> Array[Fighter]:
	return Fighters.near(_f.global_position, within).filter(_covers)


static func _covers(who: Fighter) -> bool:
	return who.def.tier < FighterDef.Tier.MINI_BOSS and _goat(who) == null


static func _goat(who: Fighter) -> ScapegoatBears:
	for g in _all:
		if g._f == who:
			return g
	return null


# A hit is about to cost `who` what `r` says (Fighter.bears). Does a goat take it?
static func _bear(who: Fighter, hit: HitInfo, r: HitResult) -> bool:
	var own := _goat(who)
	if own != null:
		if hit is Taken:
			r.damage = (hit as Taken).costs
			r.crit = (hit as Taken).was_crit
		elif _wounds(hit):
			r.damage *= own.own_hits
			own._opened = hit
			own._opens(own._nearest(hit.at), hit.at, hit.from_dir, r.damage)
		return false
	if hit.kind == &"hazard" or not _covers(who):
		return false
	var best: ScapegoatBears = null
	var best_d := INF
	for g in _all:
		var d := g._f.global_position.distance_to(who.global_position)
		if d <= g.reach and d < best_d:
			best = g
			best_d = d
	if best == null:
		return false
	best._take(who, hit, r)
	return true


# The same hit, on the goat: as high on it as it was on the other, from the same side.
func _take(who: Fighter, hit: HitInfo, r: HitResult) -> void:
	r.borne = true
	if who.feel != null and not hit.soft:
		who.feel._do_twitch(hit.from_dir)
	if r.damage <= 0.0:
		return
	var place := _place(clampf((hit.at.y - who.global_position.y) / maxf(who.top_y() - who.global_position.y, 0.1), 0.0, 1.0), hit.from_dir)
	var h := Taken.new()
	for p: String in ["posture", "tags", "flags", "from_dir", "source", "kind", "head_mult", "by", "weapon", "action", "build", "soft", "crit", "moves", "push", "lift", "pull", "throws", "hit_sparks"]:
		h.set(p, hit.get(p))
	h.amount = r.damage
	h.costs = r.damage
	h.was_crit = r.crit
	h.at = place[1]
	if hit.cut != null:
		h.cut = BladeCut.make(h.at, hit.cut.plane.normal, hit.cut.travel, hit.cut.color)
		h.cut.together = hit.cut.together
	var tick := Engine.get_physics_frames()
	if threads and (who.get_instance_id() != _last_who or tick != _last_tick):
		_threads.fly(who, hit.at, _node(place[0]), h.at, self)
	if Fx.now() >= _quiet_until:
		Sfx.play_def(passes_sound, hit.at)
	_last_who = who.get_instance_id()
	_last_tick = tick
	_opens(place[0], h.at, hit.from_dir, r.damage)
	var lay := who.is_down()
	var took := _f.receive_hit(h)
	if took.killed and hit.has("sent well") and not lay and who.strings == null and who.def.opens_for > they_fall_for:   # (it fell over as the goat died, and that's shorter than what your parry earned)
		who._down_next = who.def.opens_for
	r.damage = took.damage
	r.killed = took.killed
	r.extra = 0.0


func _rig() -> ScapegoatRig:
	return _f.get_node_or_null("Body/Rig") as ScapegoatRig


# The piece of its body with that name.
func _node(piece: StringName) -> Node3D:
	var rig := _rig()
	if rig == null:
		return _f
	return rig.head if piece == &"Head" else rig.chest if piece == &"Chest" else rig.hips


# The piece nearest to there.
func _nearest(at: Vector3) -> StringName:
	var best := &"Hips"
	for n: StringName in [&"Chest", &"Head"]:
		if _node(n).global_position.distance_to(at) < _node(best).global_position.distance_to(at):
			best = n
	return best


# [the piece it comes out on, where]: `up` of the way from its feet to its head, on the side the hit came from.
func _place(up: float, from: Vector3) -> Array:
	var rig := _rig()
	if rig == null:
		return [&"", Combat.center(_f)]
	var piece: Node3D = rig.head if up > 0.85 else rig.chest if up > 0.5 else rig.hips
	var shape := piece.get_node("Part").get_child(0) as CollisionShape3D
	var half := ShapeMath.half(shape.shape)
	var to := shape.global_basis.inverse() * -from
	to.y = 0.0
	to = to.normalized() if to.length() > 0.01 else Vector3.FORWARD
	var at := Vector3(to.x * half.x, (up - 0.5) * half.y * 0.8 if piece != rig.hips else (up * 2.0 - 0.8) * half.y * 0.8, to.z * half.z) * 0.85
	return [StringName(piece.name), shape.global_transform * at]


# A wound opens on it there: the spurt, the jerk, the bleat and the bell.
func _opens(piece: StringName, at: Vector3, from: Vector3, damage: float) -> void:
	var much := clampf(damage / _f.health.max_health, 0.0, 1.0)
	var rig := _rig()
	if rig != null:
		rig.takes(piece, much, from)
	var out := (at - _f.global_position) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.05 else -_f.global_basis.z
	if spurts > 0:
		Fx.bleed(at, out + Vector3.UP * 0.9, roundi(spurts * clampf(much * 5.0, 0.1, 2.0)), 5.0, blood_color, 0.4)
	if Fx.now() < _quiet_until:
		return
	_quiet_until = Fx.now() + SOUND_GAP
	Sfx.play_def(bell_sound, at, 1.0, randf_range(0.94, 1.06))
	Sfx.play_def(bleat_sound, at, 1.0, randf_range(0.92, 1.10))


# Those it took it for lose that all at once.
func _dies() -> void:
	var they := others(reach)
	_ends()
	if they_fall_for <= 0.0:
		return
	for o: Fighter in they:
		if _all.any(func(g: ScapegoatBears) -> bool: return g._f.global_position.distance_to(o.global_position) <= g.reach):   # (another goat has them)
			continue
		if o.strings != null:   # (a friend's game runs it: that one lets it fall)
			continue
		if o.is_down() and o._flinch_left >= they_fall_for:   # (it lies open for longer than that already)
			continue
		if o.has_animation(&"down"):
			o.fall_open(they_fall_for)
		else:
			o.flinch()
