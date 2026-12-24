class_name NetDown
extends Node
## Online, in a boss fight together (Net.down): dying puts you DOWN instead of ending the
## fight, while a friend in it is still standing. You drop to the ground and can crawl (slowly, eyes low, looking
## around; no shooting or moves: Player.crawling) and the bosses leave you be. A standing friend who stays next to you for a few seconds brings you back (each
## game watches it itself: you get up on yours, they see the progress on theirs). Only when
## everyone in the fight is down is it lost, for all. Win while down: you win too.
## Being down travels in your regular updates (RemotePlayer.G_DOWN), so nothing is lost on
## the way. Works for every boss: it lives in the fight, not in any boss.

const NOTICE := preload("res://scenes/ui/net/notice.tscn")   ## a line under the crosshair (NetRope uses it too)
const RANGE := 2.5          ## how close a friend has to stand to bring you back (metres)
const TIME := 3.0           ## seconds they have to stay there
const BACK_HEALTH := 0.4    ## the share of your health you get up with
const SAFE_AFTER := 1.5     ## seconds nothing can hurt you once you're up
const ALL_DOWN := 0.6       ## seconds everyone has to be down before it's lost: you see your friends a moment late, one may just be getting up

var down := false           ## you're down right now
var revive := 0.0           ## (you, down) 0..1: how far a friend has brought you back
var helping := {}           ## peer -> 0..1: a friend that's down, how far you've brought them back
var downs := 0              ## (tests) times you went down
var revives := 0            ## (tests) times a friend brought you back
var lost_together := 0      ## (tests) fights lost because everyone was down

var _label: Label
var _all_down := 0.0


func _ready() -> void:
	var notice := NOTICE.instantiate()
	add_child(notice)
	_label = notice.get_node("%Text")


## Leaving the session: whole again, nothing on screen.
func reset() -> void:
	var p := Players.local()
	if down and p != null and p.is_inside_tree():
		get_up(p, 1.0)
	clear_down()
	helping.clear()
	_label.visible = false


## Friends in this place (their figures are shown here).
static func friends_here() -> Array[RemotePlayer]:
	var out: Array[RemotePlayer] = []
	for r: Variant in Net.remotes.values():
		if r is RemotePlayer and is_instance_valid(r) and (r as RemotePlayer).visible:
			out.append(r)
	return out


static func is_down(r: RemotePlayer) -> bool:
	return r.is_down()


## Friends here still standing.
static func friends_up() -> Array[RemotePlayer]:
	return friends_here().filter(func(r: RemotePlayer) -> bool: return not is_down(r))


## You just died: go down instead of losing? (a fight together. Everyone else down too: then it's lost in a moment, tick())
func can_go_down() -> bool:
	return Net.online() and Net.fights.in_fight() and not Net.fights.watched_place() and not friends_here().is_empty()


func go_down(p: Player) -> void:
	down = true
	revive = 0.0
	_all_down = 0.0
	downs += 1
	p.crawling = true   # on the ground: you can crawl and look around, nothing else


## You're up some other way (crawled off the edge and came back whole: Player.respawn).
func clear_down() -> void:
	down = false
	revive = 0.0


func get_up(p: Player, share := BACK_HEALTH) -> void:
	down = false
	revive = 0.0
	if p == null or not is_instance_valid(p):
		return
	p.crawling = false
	p.process_mode = Node.PROCESS_MODE_INHERIT   # (frozen by a lost fight: back on)
	p.health = maxf(p.health, p.max_health * share)
	p.respawned.emit()   # (back in it: the music comes back up)
	p.spare(self)   # a moment to get your bearings
	var ref: WeakRef = weakref(p)   # (the scene may change before the timer ends)
	get_tree().create_timer(SAFE_AFTER).timeout.connect(func() -> void:
		var q: Variant = ref.get_ref()
		if q != null:
			(q as Player).unspare(self))
	Fx.kill_burst(p.global_position + Vector3.UP, Color(0.5, 1.0, 0.6))


## Each frame (Net).
func tick() -> void:
	var delta := get_process_delta_time()
	var p := Players.local()
	if not Net.fights.in_fight() or Net.fights.watched_place() or p == null:   # (one fights and the rest watch: nobody goes down, they try again)
		if down and p != null and is_instance_valid(p) and (p.crawling or p.process_mode == Node.PROCESS_MODE_DISABLED):
			get_up(p, 1.0)   # out of the fight (it ended, you left): you're whole again
		down = false
		helping.clear()
		_label.visible = false
		return
	var here := friends_here()
	if down:
		var near := false
		for r: RemotePlayer in here:
			if not is_down(r) and r.global_position.distance_to(p.global_position) <= RANGE:
				near = true
		revive = clampf(revive + (delta if near else -delta * 0.5) / TIME, 0.0, 1.0)
		if revive >= 1.0:
			revives += 1
			get_up(p)
		elif not friends_up().is_empty():
			_all_down = 0.0
		elif _all_down < ALL_DOWN:
			_all_down += delta
		else:   # everyone's down: lost, for all of you
			var run := get_tree().get_first_node_in_group("run") as Run
			if run != null and run.lose_together():
				lost_together += 1
	var lost := p.health <= 0.0 and not p.crawling   # (you all lie there: nobody brings anybody back)
	var seen := {}
	for r: RemotePlayer in here:
		if is_down(r):
			seen[r.peer_id] = true
			var near := not down and not lost and r.global_position.distance_to(p.global_position) <= RANGE
			helping[r.peer_id] = clampf(float(helping.get(r.peer_id, 0.0)) + (delta if near else -delta * 0.5) / TIME, 0.0, 1.0)
	for id: int in helping.keys():
		if not seen.has(id):
			helping.erase(id)
	_show(here, lost)


func _show(here: Array[RemotePlayer], lost: bool) -> void:
	var lines: PackedStringArray = []
	if lost:   # (its own screen says so)
		pass
	elif down:
		if friends_up().is_empty():
			lines.append("DOWN")
		elif revive > 0.0:
			lines.append("GETTING UP  %d%%" % roundi(revive * 100.0))
		else:
			lines.append("DOWN")
			lines.append("Crawl to a friend (WASD / left stick): one standing next to you brings you back")
	else:
		for r: RemotePlayer in here:
			if not helping.has(r.peer_id):
				continue
			var k: float = helping[r.peer_id]
			if k > 0.0:
				lines.append("Bringing %s back  %d%%" % [r.shown_name, roundi(k * 100.0)])
			else:
				lines.append("%s is down: stand next to them to bring them back" % r.shown_name)
	_label.text = "\n".join(lines)
	_label.visible = not lines.is_empty()
