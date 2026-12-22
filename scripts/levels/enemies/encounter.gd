@tool
@icon("res://assets/editor_icons/enemy_spot.svg")
class_name Encounter
extends LevelZone
## A fight that a place is built for (docs/level_parts.md): walk into its box and its groups come in, one
## after another, until none is left. Put EnemyGroup nodes under it (trigger: Called), in the order they come.
## Won, it fires its event: a gate (a LevelMover set to that event) opens, for good.
## Die, and it's as if the fight never started: it begins again from its first group.

signal started
signal won

@export_group("Placed")
## On: its first group lives here: already standing at its spots before you come, each one after you only once
## it sees or hears you (all of them, once the second group comes). Off: it comes in as you walk in.
@export var waits := true
## The ones who live here are only there after this level event (the fight before this one is won): two big
## places don't cost you both at once. Empty = from the start. Walk in without it and they come anyway.
@export var lives_from := "":
	set(v):
		lives_from = v
		LevelEvents.words_changed(self)
## The next group comes as soon as no more than this many of the ones here are left. 0 = only once all are
## dead. More = they overlap, no pause between them.
@export_range(0, 20) var next_at := 2
## Seconds between that moment and the next group. More = a longer breath.
@export_range(0.0, 20.0, 0.1, "suffix:s") var breath := 1.5
## How many may attack you at the same time in this fight, in tickets (most enemies take 2 each, a few 1 or 3).
## 0 = as Lab > Enemies > All enemies > enemy_attackers says; it never goes under that.
@export_range(0, 40) var at_once := 0
## They know where you are this many seconds after they come in.
@export_range(0.0, 20.0, 0.1, "suffix:s") var hunts_after := 0.8
## The level event it fires when it's won (LevelEvents): a gate opens, air starts to rise. Empty = none.
@export var wins_with := "":
	set(v):
		wins_with = v
		LevelEvents.words_changed(self)
@export_group("")

var going := false     ## it's on now
var beaten := false    ## it's won: it never starts again
var came := 0          ## how many of its groups came in so far
var _next := -1.0      # (seconds until the next group; below 0: none on the way)
var _look := 0.0
var _who: Player
var _called := false   # (its lives_from came)


func zone_color() -> Color:
	return Color(1.0, 0.2, 0.15)


## Its groups, in the order they come.
func groups() -> Array[EnemyGroup]:
	var out: Array[EnemyGroup] = []
	for c in get_children():
		if c is EnemyGroup:
			out.append(c)
	return out


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if groups().is_empty():
		out.append("No fight here: put an EnemyGroup under it for each group that comes, in the order they come.")
	for g in groups():
		if g.trigger != EnemyGroup.Trigger.CALLED:
			out.append("%s comes on its own, whatever happens here: set its Trigger to Called." % g.name)
	for word: String in [LevelEvents.warn_unsent(self, lives_from), LevelEvents.warn_unheard(self, wins_with)]:
		if word != "":
			out.append(word)
	return out


## The level event words it waits for, and the ones it sends (LevelEvents).
func hears() -> PackedStringArray:
	return PackedStringArray([lives_from]) if lives_from != "" else PackedStringArray()


func sends() -> PackedStringArray:
	return PackedStringArray([wins_with]) if wins_with != "" else PackedStringArray()


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		child_order_changed.connect(update_configuration_warnings)
	elif lives_from != "":
		add_to_group(LevelEvents.GROUP)


func on_level_event(word: String) -> void:
	if word == lives_from and word != "":
		_called = true


func _on_enter(p: Player) -> void:
	if beaten or going or p.health <= 0.0:
		return
	going = true
	_who = p
	_next = 0.0 if came == 0 else -1.0
	if not p.respawned.is_connected(_on_respawned):
		p.respawned.connect(_on_respawned)
	Fighters.fight_on(self, at_once)
	started.emit()


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() or beaten:
		return
	var all := groups()
	if waits and came == 0 and not all.is_empty() and (lives_from == "" or _called):
		came = 1
		_next = -1.0
		all[0].bring_in()
	if not going:
		return
	if _next >= 0.0:
		_next -= delta
		if _next < 0.0 and came < all.size():
			all[came].bring_in()
			came += 1
			_look = maxf(hunts_after, 0.05)
		return
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.5
	var alive := 0
	for g in all:
		alive += g.left()
		for f in g.fighters:
			if is_instance_valid(f) and not f.health.is_dead:
				f.to_the_end = true   # (nobody walks home from this one)
				if not waits or came > 1:
					f.notice_if_idle()
	if came < all.size():
		if alive <= next_at:
			_next = breath if came > 0 else 0.0
	elif alive == 0:
		_win()


func _win() -> void:
	going = false
	beaten = true
	_stop()
	if LevelEvents.fire(get_tree(), wins_with) == 0 and wins_with != "":
		push_warning("Encounter %s: nothing waits for the event \"%s\"" % [get_path(), wins_with])
	won.emit()


# You died (or went back to the start): as if it never started.
func _on_respawned() -> void:
	if not going:
		return
	going = false
	came = 0
	_next = -1.0
	for g in groups():
		g.take_back()
	inside.clear()   # (back where you stood inside it: that counts as walking in again)
	_stop()


func _stop() -> void:
	Fighters.fight_over(self)
	if is_instance_valid(_who) and _who.respawned.is_connected(_on_respawned):
		_who.respawned.disconnect(_on_respawned)


func _exit_tree() -> void:
	super()
	if going and not Engine.is_editor_hint():
		_stop()
