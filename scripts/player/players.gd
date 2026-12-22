class_name Players
extends RefCounted
## Who's playing. Ask here, never the "player" group.
##   local()        the one on this screen: UI, sound, camera, settings, recordings
##   nearest(at)    the closest player on this PC (bosses, hazards)
##   all()          every player on this PC a hazard can hurt (lava, rings, blasts)
##   targets()      what enemies chase and hit: the players here, plus, online on the host,
##                  a stand-in (FriendTarget) for each friend in the same place
##   nearest_target(at)  the one of those to chase, face or aim at
## Each Player joins when it enters the scene and leaves when it's freed, so asking is cheap
## (no tree search).

static var _all: Array[Player] = []
static var _stand_ins: Array[Node3D] = []
static var _targets: Array[Node3D] = []


static func join(p: Player) -> void:
	if not _all.has(p):
		_all.append(p)
		_rebuild()


static func leave(p: Player) -> void:
	_all.erase(p)
	_rebuild()


## Online, host: a friend's stand-in comes and goes with their figure.
static func add_stand_in(t: Node3D) -> void:
	if not _stand_ins.has(t):
		_stand_ins.append(t)
		_rebuild()


static func remove_stand_in(t: Node3D) -> void:
	_stand_ins.erase(t)
	_rebuild()


static func _rebuild() -> void:
	_targets.clear()
	_targets.append_array(_all)
	_targets.append_array(_stand_ins)


## Everyone playing on this PC (don't change the array you get).
static func all() -> Array[Player]:
	return _all


## Everyone enemies go after: players here and friends' stand-ins (don't change it).
static func targets() -> Array[Node3D]:
	return _targets


## The one played on this machine (null when there's none, like in a menu).
static func local() -> Player:
	return _all[0] if not _all.is_empty() else null


## The closest player on this PC to `at` (null when there's none).
static func nearest(at: Vector3) -> Player:
	var best: Player = null
	var bd := INF
	for p: Player in _all:
		var d := p.global_position.distance_squared_to(at)
		if d < bd:
			bd = d
			best = p
	return best


## The closest of targets() to `at`: who an enemy goes after (null when there's none).
## Someone down (online, NetDown) is left be while anyone else is standing.
static func nearest_target(at: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	var best_up: Node3D = null
	var bd_up := INF
	for p: Node3D in _targets:
		var d := p.global_position.distance_squared_to(at)
		if d < bd:
			bd = d
			best = p
		if d < bd_up and not (p.has_method("is_down") and p.call("is_down")):
			bd_up = d
			best_up = p
	return best_up if best_up != null else best
