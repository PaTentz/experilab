class_name NetTuning
extends Node
## Online, the host's fight numbers count for everyone. Each game works out its own hits
## (and its own health), so a friend's Lab could otherwise make their gun hit harder or
## their health bigger. The host sends its numbers for the things in FIGHT (every gun,
## the sword, punches, the hook punch, the slam, items, your health and how it comes back);
## a friend's game holds them (Lab.hold: they win over their own tuning, aren't saved, and
## go when they leave). A new gun, move or item is covered by itself: its section is
## yours (the player's) and its knobs have these names.

## Knob names that decide how hard you hit and how much you take.
const FIGHT := [
	"damage", "head_mult", "pellets", "fire_rate", "charge_time", "charge_min",
	"falloff_start", "falloff_end", "falloff_min_mult", "close_range", "close_mult",
	"max_range", "pierce", "magazine_size", "reload_time", "drop_start", "drop_at_200",
	"finisher_mult", "still_mult", "max_mult", "max_mult_speed", "top_mult", "top_mult_speed",
	"max_total", "plunge_mult", "sweep_mult", "swing_time", "reach",
	"guard_block", "perfect_damage_mult", "perfect_heal", "parry_damage_mult",
	"guard_meter", "guard_refill", "guard_refill_delay", "guard_break_time", "perfect_refill",
	"hook_punch_mult", "hook_stagger", "hook_stagger_player", "slam_damage", "slam_radius",
	"edge_damage", "blast_radius", "amount", "cooldown",
	"max_health", "regen", "regen_delay", "regen_rate", "rally",
]
const SEND_EVERY := 0.5   ## seconds between the host's checks for changed numbers

var _sent := {}      ## host: what everyone was last told
var _check_in := 0.0


## The host's numbers now: { "Section/knob": value }.
func values() -> Dictionary:
	return Lab.player_values(FIGHT)


## Host: tell everyone when a number changed (a Lab tweak).
func tick(delta: float) -> void:
	if Net.state != Net.State.HOSTING:
		return
	_check_in -= delta
	if _check_in > 0.0:
		return
	_check_in = SEND_EVERY
	var now := values()
	if now != _sent:
		_sent = now
		Net.link.send(NetLink.ALL, [Net.Msg.TUNING, now])


## Host: a friend just came in.
func send_to(id: int) -> void:
	if _sent.is_empty():
		_sent = values()
	Net.link.send(id, [Net.Msg.TUNING, _sent])


## A friend's game: the host's numbers (only knobs from FIGHT, only numbers and switches).
func take(from: int, m: Array) -> void:
	if Net.state != Net.State.JOINED or from != NetLink.HOST or m.size() < 2 or not m[1] is Dictionary:
		return
	Lab.hold(clean(m[1]))


## What of a message can be held: "Section/knob" keys whose knob is in FIGHT, finite numbers or switches.
static func clean(d: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in d:
		if not k is String or not String(k).contains("/") or not FIGHT.has(String(k).get_slice("/", 1)):
			continue
		var v: Variant = d[k]
		if v is bool or v is int or (v is float and is_finite(float(v))):
			out[k] = v
	return out


## Leaving: your own numbers again.
func reset() -> void:
	_sent = {}
	_check_in = 0.0
	Lab.release_held()
