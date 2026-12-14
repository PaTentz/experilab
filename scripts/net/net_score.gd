class_name NetScore
extends Node
## Kills, deaths and assists online (Net.score), for the session (they start at zero each time
## you host or join). PvP is on for everyone outside your party, and a kill is worth only this.
## The host is the referee. Every hit that really landed on a player passes through the host (the
## damage number going back to the shooter: Net.Msg.HIT_TAKEN), so the host remembers who hit whom,
## with what and when. When a player dies (their game says so: died_here), the host names the
## killer: the last player who landed a hit on them in the KILL_WINDOW seconds before. Everyone
## else who landed one in that time gets an assist. A death with no player hit in that time (an
## enemy, lava, a fall) is a death with no killer. The host keeps the table (each player's K / D /
## A, whom they took out how many times, who took them out, with which weapons) and sends it to
## everyone, with a line for the kill feed (top right).
## Weapon names: whatever landed the hit (weapon_name): the gun or blade in hand, or a punch,
## slam, hook punch, parried shot, bomb launcher.

const KILL_WINDOW := 10.0     ## seconds: the last player to hit you within this long gets the kill
const FEED_TIME := 6.0        ## seconds a kill feed line stays
const FEED_MAX := 5           ## lines in the kill feed at once

var table := {}               ## peer -> {name, k, d, a, victims {peer: n}, by {peer: n}, weapons {name: n}} (everyone's copy of the host's)
var _recent := {}             ## host: victim -> [[shooter, at (ms), weapon], ...] hits that landed lately
var _sent_names := -1         ## host: who was here when the table last went out (a newcomer gets it)
var feed_lines := 0           ## (tests) kill feed lines shown here
var last_feed := ""           ## (tests) the newest one
var last_weapon := ""         ## (tests) the weapon of the newest kill seen here
var died_here_count := 0      ## (tests) deaths of your player sent to the host

var _ui: CanvasLayer
var _feed: VBoxContainer
var screen := ScoreScreen.new()   ## Tab, online: the scoreboard over the game


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	add_child(screen)


# ---------------------------------------------------------------- numbers

## A player's row (empty numbers if they have none yet).
func row(peer: int) -> Dictionary:
	return table.get(peer, {"name": String(Net.names.get(peer, "?")), "k": 0, "d": 0, "a": 0, "victims": {}, "by": {}, "weapons": {}})


func kills(peer: int) -> int:
	return int(row(peer).k)


func deaths(peer: int) -> int:
	return int(row(peer).d)


func assists(peer: int) -> int:
	return int(row(peer).a)


## Everyone here now, best first (most kills, then fewest deaths, then most assists).
func ranked() -> Array:
	var ids: Array = Net.names.keys()
	ids.sort_custom(func(x: int, y: int) -> bool:
		if kills(x) != kills(y):
			return kills(x) > kills(y)
		if deaths(x) != deaths(y):
			return deaths(x) < deaths(y)
		return assists(x) > assists(y))
	return ids


## A player's story in plain words: whom they took out, who took them out, with what.
func details(peer: int) -> String:
	var r := row(peer)
	var lines: Array[String] = []
	lines.append("%s:  %s,  %s,  %s" % [r.name, _many(int(r.k), "kill"), _many(int(r.d), "death"), _many(int(r.a), "assist")])
	lines.append("Took out:  " + _counts(r.victims, true))
	lines.append("Taken out by:  " + _counts(r.by, true))
	lines.append("Kills with:  " + _counts(r.weapons, false))
	return "\n".join(lines)


static func _many(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "s"]


func _counts(d: Dictionary, peers: bool) -> String:
	if d.is_empty():
		return "nobody" if peers else "nothing yet"
	var keys: Array = d.keys()
	keys.sort_custom(func(x: Variant, y: Variant) -> bool: return int(d[x]) > int(d[y]))
	var parts: Array[String] = []
	for k: Variant in keys:
		parts.append("%s x%d" % [_name_of(int(k)) if peers else String(k), int(d[k])])
	return ",  ".join(parts)


func _name_of(peer: int) -> String:
	if Net.names.has(peer):
		return String(Net.names[peer])
	return String(table[peer].name) if table.has(peer) else "someone who left"


## What is landing a hit on a player right now (RemotePlayer.take_hit asks, Combat.strike says):
## what set Combat.now.source (a punch, hook punch), else a slam or parried shot, else
## the weapon dealing it (Combat.now.weapon: a shot, a cut, a projectile you fired earlier), else what
## you hold.
static func weapon_name() -> String:
	if Combat.now.source != &"":
		return String(Combat.now.source)
	var named := HitKinds.of(Combat.striking).score_name   # (a slam, a parried shot: the kind says)
	if named != "":
		return named
	if Combat.now.weapon != null and Combat.now.weapon.title != "":
		return Combat.now.weapon.title
	var p := Players.local()
	var d: WeaponDef = null
	if p != null and p.gun != null and not p.arsenal.bare():   # (hands empty: nothing to name)
		d = Weapons.def(int(p.arsenal.weapon))
	if HitKinds.of(Combat.striking).tags.has("melee"):   # (punches say so themselves: Melee sets Combat.now.source)
		return d.title if d != null and d.is_melee() else "punch"
	return d.title if d != null and d.title != "" else "a hit"


# ---------------------------------------------------------------- the referee (host)

## Host: a hit on a player really landed (Net passes every one through here).
func landed(shooter: int, victim: int, amount: float, weapon: String) -> void:
	if not Net.is_host() or shooter == victim or amount <= 0.0 or shooter < 0:
		return
	var list: Array = _recent.get(victim, [])
	list.append([shooter, Time.get_ticks_msec(), weapon.left(24)])
	_recent[victim] = list


## Your player just died (Player.take_hit, outside a fight: you come back right away).
func died_here(cause: String) -> void:
	if not Net.online():
		return
	died_here_count += 1
	if Net.is_host():
		_died(Net.my_id(), cause)
	else:
		Net.link.send(NetLink.HOST, [Net.Msg.SCORE, ["died", cause.left(40)]])


## Host: a player died. Who gets the kill, who helps; the table and the feed go to everyone.
func _died(victim: int, cause: String) -> void:
	var now := Time.get_ticks_msec()
	var killer := -1
	var weapon := ""
	var helpers: Array = []
	var list: Array = _recent.get(victim, [])
	_recent.erase(victim)
	for i in range(list.size() - 1, -1, -1):
		var h: Array = list[i]
		if now - int(h[1]) > int(KILL_WINDOW * 1000.0) or not Net.names.has(int(h[0])):
			continue
		if killer < 0:
			killer = int(h[0])
			weapon = String(h[2])
		elif int(h[0]) != killer and not helpers.has(int(h[0])):
			helpers.append(int(h[0]))
	_add(victim, "d", 1)
	if killer >= 0:
		_add(killer, "k", 1)
		_bump(killer, "victims", victim)
		_bump(victim, "by", killer)
		_bump(killer, "weapons", weapon)
	for h: int in helpers:
		_add(h, "a", 1)
	_send_all(["kill", killer, victim, weapon, helpers, cause])
	_send_table()


func _add(peer: int, key: String, n: int) -> void:
	var r := row(peer).duplicate(true)
	r.name = String(Net.names.get(peer, r.name))
	r[key] = int(r[key]) + n
	table[peer] = r


func _bump(peer: int, key: String, what: Variant) -> void:
	var r := row(peer).duplicate(true)
	(r[key] as Dictionary)[what] = int((r[key] as Dictionary).get(what, 0)) + 1
	table[peer] = r


func _send_table() -> void:
	_sent_names = Net.names.size()
	_send_all(["table", table])


## Host -> everyone (the host itself too).
func _send_all(m: Array) -> void:
	for id: int in Net.names:
		if id == Net.my_id():
			_from_host(m[0], m.slice(1))
		else:
			Net.link.send(id, [Net.Msg.SCORE, m])


# ---------------------------------------------------------------- messages (Net.Msg.SCORE)

func take(from: int, m: Array) -> void:
	if m.is_empty() or not m[0] is String:
		return
	var a := m.slice(1)
	if Net.is_host() and Net.names.has(from) and m[0] == "died" and a.size() >= 1 and a[0] is String:
		_died(from, a[0])
	elif from == NetLink.HOST and not Net.is_host():
		_from_host(m[0], a)


func _from_host(kind: String, a: Array) -> void:
	match kind:
		"table":
			if a.size() >= 1 and a[0] is Dictionary:
				table = a[0]
		"kill":
			if a.size() >= 5 and a[0] is int and a[1] is int and a[2] is String and a[3] is Array and a[4] is String:
				_show_kill(a[0], a[1], a[2], a[4])


## A line in the kill feed: "Pal took out Bud (assault rifle)", or "Bud died (lava)".
func _show_kill(killer: int, victim: int, weapon: String, cause: String) -> void:
	var me := Net.my_id()
	if victim == me:
		Net.death.killed_by(killer, weapon)   # (your death screen names them; your view turns to them)
	elif killer == me:
		Net.death.you_took_out(victim)   # (the kill marker and sound, "You took out NAME")
	var text := ""
	if killer >= 0:
		text = "%s  took out  %s   (%s)" % [_name_of(killer), _name_of(victim), weapon]
		last_weapon = weapon
	else:
		text = "%s died" % _name_of(victim) + ("   (%s)" % cause if cause != "" and cause != "unknown" else "")
	var colour := Color(1, 1, 1, 0.92)
	if killer == me or victim == me:
		colour = UiStyle.GOLD
	elif Net.party.partner(killer) or Net.party.partner(victim):
		colour = NetParty.MARK_COLOUR
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_outline_color", Color(UiStyle.INK, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta(&"left", FEED_TIME)
	_feed.add_child(l)
	while _feed.get_child_count() > FEED_MAX:
		var old := _feed.get_child(0)
		_feed.remove_child(old)
		old.free()
	feed_lines += 1
	last_feed = text


# ---------------------------------------------------------------- every frame

func peer_left(peer: int) -> void:
	_recent.erase(peer)


func reset() -> void:
	screen.set_open(false)
	table = {}
	_recent = {}
	_sent_names = -1
	for c: Node in _feed.get_children():
		c.free()


func tick(delta: float) -> void:
	_feed.visible = not screen.is_open   # (the scoreboard says it all; the feed would run into it)
	if Net.is_host() and Net.names.size() != _sent_names:   # someone came or went: everyone gets the table
		_send_table()
	for l: Node in _feed.get_children():
		var left := float(l.get_meta(&"left", 0.0)) - delta
		l.set_meta(&"left", left)
		(l as Label).modulate.a = clampf(left / 0.6, 0.0, 1.0)   # (the last bit fades)
		if left <= 0.0:
			l.queue_free()


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 4
	add_child(_ui)
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.size = Vector2(560, 0)
	_feed.position = Vector2(-578, 70)   # (under the corner's numbers)
	_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_feed.add_theme_constant_override("separation", 4)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_feed)
