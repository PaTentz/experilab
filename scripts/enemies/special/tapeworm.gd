class_name Tapeworm
extends Fighter
## The Tapeworm (scenes/enemies/tapeworm.tscn): a fighter thirty metres long. A hit on its body can cut it through there, and all behind that is
## dead (TapewormRig); that costs it as much of its health as it loses of its length. A hit on its head costs it what it costs anybody. As long as a
## Scapegoat takes your hits for it, its body is only a body: the goat gets the hit as you gave it, and nothing is cut.

const CUT := "cut through"   ## (a hit's tag) it went through its body: online that's how the game that runs it knows

var rig: TapewormRig
var _here := false   # the hit that lands now landed here, and wasn't told by a friend's game


func _ready() -> void:
	rig = $Body/Rig
	super()
	hit_taken.connect(_cut_by_a_friend)


func receive_hit(hit: HitInfo) -> HitResult:
	var place := -1 if health.is_dead or hit.soft or hit.kind == &"hazard" or hit.kind == &"condition" else rig.place_of(hit.at)
	if place < 0 or _is_covered():
		return super(hit)
	var cut := rig.cuts_through(place, hit)
	hit.amount = rig.costs(cut, place, hit.amount, health.health)
	if cut:
		hit.tags = hit.tags + PackedStringArray([CUT])
	_here = true
	var r := super(hit)
	_here = false
	if cut and not health.is_dead:
		_lose_from(place, hit)
	return r


# Does another one (Fighter.bears) take your hits for it now? It's asked about a hit that is nothing.
func _is_covered() -> bool:
	if not bears.is_valid():
		return false
	var nothing := HitInfo.new()
	nothing.soft = true
	return bears.call(self, nothing, HitResult.new())


# All of it from there on is off, and that breaks off what it was doing.
func _lose_from(place: int, hit: HitInfo) -> void:
	rig.let_go(place, hit)
	if not is_down():
		flinch()


func _cut_by_a_friend(hit: HitInfo, _r: HitResult) -> void:
	var place := rig.place_of(hit.at) if not _here and hit.has(CUT) and not health.is_dead else -1
	if place >= 0:
		_lose_from(place, hit)


## What of it is nearest to you: that's what you swing, dash and look at. (All of it in one shape would be thirty metres of air.)
func get_hit_capsule() -> Array:
	if target == null or not is_instance_valid(target):
		return super()
	var from := target.global_position + Vector3.UP
	var best := INF
	var out: Array = []
	for c: Array in get_hit_capsules():
		var d := Geometry3D.get_closest_point_to_segment(from, c[0], c[1]).distance_to(from) - float(c[2])
		if d < best:
			best = d
			out = c
	return out if not out.is_empty() else super()


func over_head() -> Vector3:
	return rig.head_at() + Vector3.UP * 0.9 * size
