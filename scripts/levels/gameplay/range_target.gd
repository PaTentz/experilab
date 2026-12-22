@icon("res://assets/editor_icons/enemy_spot.svg")
class_name RangeTarget
extends Marker3D
## A target for the weapon test range (a level part: scenes/level_kit/gameplay/range_target.tscn; docs/
## weapons.md "The test range"). A fight-kit test dummy stands here, never fights back and never
## stays down (it heals), and shows over its head what your hits did: the last hit (damage,
## critical, what the hit was, how far it was moved), its damage per second, how long your hits
## took to take out a player's health, and the conditions on it. Set in the Inspector: its name,
## how heavy it is, how much health the "takes out" line counts.

const DUMMY := "res://scenes/enemies/test_dummy.tscn"

## Its name over it ("10 m", "heavy", "in water"); empty: no name.
@export var title := ""
## How heavy it is: how much hits move it (1 = normal; at or above Lab > Enemies > All enemies > enemy_too_heavy,
## 3 by default, hits can't move it at all; below 1 they throw it further).
@export_range(0.1, 10.0, 0.1) var weight := 1.0
## How tough it is against build-ups (burning, shocked, launched...): a normal enemy fills them
## quickest, a boss needs 2.5 times as much (Conditions.tier_meter). Normal by default, so a
## weapon's job shows (the hammer's launch, the whip's shock); a boss target shows the hard case.
@export var tier := FighterDef.Tier.NORMAL
## The "takes out" line: how long your hits needed to deal this much damage (10 = an Undertaker).
## Less = a light enemy; more = a tougher one.
@export var kill_health := 10.0
## Seconds with no hit before it starts over (the numbers clear, it goes back to its spot).
@export var rest_after := 3.0
## Seconds of hits its damage per second is measured over.
@export var dps_window := 2.0
## Show the readout over it (off: a plain target).
@export var readout := true

var dummy: Fighter
var _text: Label3D
var _clock := 0.0           # game seconds since it started (slows with hitstops and slow motion, like the fight)
var _hits: Array = []        # [time, damage] in the last dps_window
var _dealt := 0.0            # damage since this round of hits started
var _first := -1.0           # when this round started (s)
var _last_at := -100.0       # the last hit (s)
var _took := -1.0            # how long this round took to deal kill_health (s), -1 = not yet
var _last := ""              # the last hit, in words


func _ready() -> void:
	var scene: PackedScene = BackgroundReader.here(DUMMY)
	dummy = scene.instantiate() as Fighter
	dummy.def = dummy.def.duplicate()
	dummy.def.max_health = 1000000.0   # (it never goes down: it heals back on its own)
	dummy.def.weight = weight
	dummy.def.tier = tier
	dummy.brain_on = false
	add_child(dummy)
	dummy.hit_taken.connect(_on_hit)
	_text = Label3D.new()
	_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_text.pixel_size = 0.004
	_text.font_size = 48
	_text.outline_size = 12
	_text.no_depth_test = true
	_text.fixed_size = false
	_text.position = Vector3(0, 2.9, 0)
	_text.visible = readout
	add_child(_text)
	_show()


func _now() -> float:
	return _clock


func _on_hit(hit: HitInfo, r: HitResult) -> void:
	var t := _now()
	if _first < 0.0 or t - _last_at > rest_after:
		_first = t
		_dealt = 0.0
		_took = -1.0
	_last_at = t
	_dealt += r.damage
	_hits.append([t, r.damage])
	if _took < 0.0 and _dealt >= kill_health:
		_took = t - _first
	var words := PackedStringArray(["%.0f" % r.damage])
	if r.crit:
		words.append("CRIT")
	if r.armored:
		words.append("armour")
	if not hit.tags.is_empty():
		words.append(", ".join(hit.tags))
	if r.moved.length() > 0.05:
		words.append("moved %.1f m/s" % r.moved.length())
	elif r.too_heavy:
		words.append("too heavy to move")
	_last = "  ".join(words)
	_show()


## The numbers it shows now (tests read these): dps, took (-1: not yet), last.
func numbers() -> Dictionary:
	return {dps = _dps(), took = _took, last = _last, dealt = _dealt}


func _dps() -> float:
	var t := _now()
	var sum := 0.0
	for h: Array in _hits:
		if t - float(h[0]) <= dps_window:
			sum += float(h[1])
	return sum / maxf(dps_window, 0.1)


func _physics_process(delta: float) -> void:
	_clock += delta
	if dummy == null or not is_instance_valid(dummy):
		return
	var t := _now()
	while not _hits.is_empty() and t - float(_hits[0][0]) > dps_window:
		_hits.pop_front()
	if dummy.health != null and dummy.health.health < dummy.health.max_health * 0.5:
		dummy.health.health = dummy.health.max_health
	if _first >= 0.0 and t - _last_at > rest_after:   # quiet for a while: start over, back to its spot
		_first = -1.0
		_dealt = 0.0
		_took = -1.0
		_last = ""
		_hits.clear()
		if dummy.global_position.distance_to(global_position) > 0.3:
			dummy.place_at(global_position)
	_show()


func _show() -> void:
	if _text == null or not readout:
		return
	var lines := PackedStringArray()
	if title != "":
		lines.append(title)
	if _last != "":
		lines.append(_last)
		lines.append("%.0f dps" % _dps())
		lines.append(("takes out %.0f in %.2f s" % [kill_health, _took]) if _took >= 0.0 else ("%.0f / %.0f" % [_dealt, kill_health]))
	var conds := PackedStringArray()
	if dummy != null and dummy.conditions != null:
		for d: ConditionDef in dummy.conditions.active:
			conds.append(d.title)
		for d: ConditionDef in dummy.conditions.meters:
			if not dummy.conditions.active.has(d) and float(dummy.conditions.meters[d]) > 0.5:
				conds.append("%s %.0f%%" % [d.title.to_lower(), float(dummy.conditions.meters[d])])
	if not conds.is_empty():
		lines.append(" · ".join(conds))
	_text.text = "\n".join(lines)
