class_name NetDown
extends Node
## Online, in a boss fight together (Net.down): dying puts you DOWN instead of ending the
## fight, while a friend in it is still standing. You drop to the ground and can crawl (slowly, eyes low, looking
## around; no shooting or moves: Player.crawling) and the bosses leave you be. A standing friend who stays next to you for a few seconds brings you back (each
## game watches it itself: you get up on yours, they see the progress on theirs). Only when
## everyone in the fight is down is it lost, for all. Win while down: you win too.
## Being down travels in your regular updates (RemotePlayer.G_DOWN), so nothing is lost on
## the way. Works for every boss: it lives in the fight, not in any boss.

const RANGE := 2.5          ## how close a friend has to stand to bring you back (metres)
const TIME := 3.0           ## seconds they have to stay there
const BACK_HEALTH := 0.4    ## the share of your health you get up with
const SAFE_AFTER := 1.5     ## seconds nothing can hurt you once you're up

var down := false           ## you're down right now
var revive := 0.0           ## (you, down) 0..1: how far a friend has brought you back
var helping := {}           ## peer -> 0..1: a friend that's down, how far you've brought them back
var downs := 0              ## (tests) times you went down
var revives := 0            ## (tests) times a friend brought you back
var lost_together := 0      ## (tests) fights lost because everyone was down

var _ui: CanvasLayer
var _label: Label


func _ready() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 79
	add_child(_ui)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.position = Vector2(-320, 90)
	_label.custom_minimum_size = Vector2(640, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	_ui.add_child(_label)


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


## You just died: go down instead of losing? (a fight together, someone else still up)
func can_go_down() -> bool:
	return Net.online() and Net.fights.in_fight() and not friends_up().is_empty()


func go_down(p: Player) -> void:
	down = true
	revive = 0.0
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
	var was := p.invulnerable
	p.invulnerable = true   # a moment to get your bearings
	var ref: WeakRef = weakref(p)   # (the scene may change before the timer ends)
	get_tree().create_timer(SAFE_AFTER).timeout.connect(func() -> void:
		var q: Variant = ref.get_ref()
		if q != null:
			(q as Player).invulnerable = was)
	Fx.kill_burst(p.global_position + Vector3.UP, Color(0.5, 1.0, 0.6))


## Each frame (Net).
func tick() -> void:
	var delta := get_process_delta_time()
	var p := Players.local()
	if not Net.fights.in_fight() or p == null:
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
		elif friends_up().is_empty():   # everyone's down: lost, for all of you
			var run := get_tree().get_first_node_in_group("run") as Run
			if run != null and run.lose_together():
				lost_together += 1
	var seen := {}
	for r: RemotePlayer in here:
		if is_down(r):
			seen[r.peer_id] = true
			var near := not down and r.global_position.distance_to(p.global_position) <= RANGE
			helping[r.peer_id] = clampf(float(helping.get(r.peer_id, 0.0)) + (delta if near else -delta * 0.5) / TIME, 0.0, 1.0)
	for id: int in helping.keys():
		if not seen.has(id):
			helping.erase(id)
	_show(here)


func _show(here: Array[RemotePlayer]) -> void:
	var lines: PackedStringArray = []
	if down:
		if revive > 0.0:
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
