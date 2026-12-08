class_name Players
extends RefCounted
## Who's playing. Today there's always one, but asking the right question keeps the door
## open for more (multiplayer is "maybe someday"):
##   local()        the one on this screen: UI, sound, camera, settings, recordings
##   nearest(at)    the one to chase, face or aim at
##   all()          everyone a hazard can hurt (lava, rings, blasts)
## Each Player joins when it enters the scene and leaves when it's freed, so asking is cheap
## (no tree search).

static var _all: Array[Player] = []


static func join(p: Player) -> void:
	if not _all.has(p):
		_all.append(p)


static func leave(p: Player) -> void:
	_all.erase(p)


## Everyone playing (don't change the array you get).
static func all() -> Array[Player]:
	return _all


## The one played on this machine (null when there's none, like in a menu).
static func local() -> Player:
	return _all[0] if not _all.is_empty() else null


## The closest one to `at` (null when there's none).
static func nearest(at: Vector3) -> Player:
	var best: Player = null
	var bd := INF
	for p: Player in _all:
		var d := p.global_position.distance_squared_to(at)
		if d < bd:
			bd = d
			best = p
	return best
