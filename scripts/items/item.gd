class_name Item
extends Node
## One thing on your belts: a throwable (G throws, T / D-pad left-right cycles) or a
## consumable (X uses, Z / D-pad up-down cycles). Every item gets, from here:
##   charges        that come back over time, or only on a respawn / a fight's start
##   a cooldown     between two uses
##   a use time     (drinking): you're slowed, can't shoot, dash or use another item, a hit
##                  can waste it, and bosses that punish heals see you doing it
##   the HUD pips, the D-pad and keys, its own Lab section, the run summary and recordings,
##   and online: friends see you using it, and its effects show on their screens
## A new item = one script that extends Item (what it is in _init, what it does in _start /
## _finish), its node under Items in player.tscn, and its line in Items.KINDS (what friends see online).

signal used       ## a use was accepted (a charge spent; slow items start here)
signal finished   ## it took effect (instant items: right after used; slow ones: at the end)
signal wasted     ## a hit cancelled it while in use
## Something friends should see. Net sends it; on their screen show_remote() plays it.
signal net_event(kind: String, args: Array)

const THROW := &"throw"   ## the belt G throws from
const USE := &"use"       ## the belt X uses from

# What it is. Each item sets these in _init (they aren't Lab knobs).
var id := &""             ## stable: sent online and written in recordings. Never reuse one.
var title := ""           ## its name on the belts ("heal flask")
var belt := THROW
var lab_section := ""     ## its section in the Lab
var lab_tab := ""         ## the Lab tab that section sits in (empty: a tab of its own)
var lab_fight := true      ## (Lab) changing its knobs changes the fight
var color := Color.WHITE  ## its HUD pips
var verb := "use"         ## the HUD hint next to it ("X heal")
var none_left := ""       ## the HUD hint when it's empty ("no heals"; "" = no hint)
var stat := ""            ## counted in the run summary and recordings when it takes effect ("heals")

@export_group("Item")
@export var enabled := true                 ## it's on your belt
@export_range(0, 10) var charges_max := 1   ## how many you can carry (and use in a row)
@export var refill_time := 0.0              ## seconds for one to come back on its own (0 = only on a respawn or at a fight's start)
@export var cooldown := 0.0                 ## seconds between two uses
@export var use_time := 0.0                 ## seconds it takes to use (0 = instant); meanwhile you're slowed and can't shoot, dash or use anything else
@export var use_move_mult := 1.0            ## how fast you move while using it (0.35 = 35% of running speed)
@export var hit_cancels := false            ## getting hit while using it wastes it

var player: Player
var charges := 0.0
var _cd := 0.0
var _use_t := 0.0


func _ready() -> void:
	charges = float(charges_max)


## On a belt now: the HUD, the keys and the D-pad see it.
func shown() -> bool:
	return enabled and _allowed()


## Can it be used right now? (a charge, no cooldown, alive, hands free...)
func can_use() -> bool:
	return shown() and charges >= 1.0 and _cd <= 0.0 and player != null and player.health > 0.0 \
		and not player.items.busy() and not Pad.blocked() and _ready_to_use()


## Use it (the keys, the D-pad, tests). `forced` skips can_use (tests / console), not the charge.
func use(forced := false) -> bool:
	if not forced and not can_use():
		return false
	charges -= 1.0
	_cd = cooldown
	used.emit()
	_start()
	if use_time > 0.0:
		_use_t = use_time
	else:
		_take_effect()
	return true


## Being used right now (drinking).
func in_use() -> bool:
	return _use_t > 0.0


## 0..1 along the use in progress (HUD).
func progress() -> float:
	return 1.0 - _use_t / maxf(use_time, 0.01) if in_use() else 0.0


## You got hit: a use that a hit cancels is wasted.
func hurt() -> void:
	if in_use() and hit_cancels:
		_use_t = 0.0
		wasted.emit()


## Full again (a respawn, a fight's start).
func refill() -> void:
	charges = float(charges_max)
	_cd = 0.0
	_use_t = 0.0


## Every physics frame (Items calls both): the cooldown and refills...
func tick_timers(delta: float) -> void:
	_cd -= delta
	if refill_time > 0.0:
		charges = minf(charges + delta / refill_time, float(charges_max))


## ...then, after the keys, the use in progress and the item's own doings.
func tick_use(delta: float) -> void:
	if _use_t > 0.0:
		_use_t -= delta
		if _use_t <= 0.0:
			_use_t = 0.0
			_take_effect()
	_tick(delta)


func _take_effect() -> void:
	_finish()
	finished.emit()


# ---------------------------------------------------------------- what each item fills in

## An extra rule for being on the belt at all (the heal flask: only with Souls rules).
func _allowed() -> bool:
	return true


## An extra rule for using it now (the heal flask: not at full health, not mid-dash).
func _ready_to_use() -> bool:
	return true


## A use starts (instant items: the whole thing, e.g. the throw).
func _start() -> void:
	pass


## It takes effect (slow items: at the end of the use, e.g. the heal lands).
func _finish() -> void:
	pass


## Every physics frame, for what it does on its own (the explosive: being punched in the air).
func _tick(_delta: float) -> void:
	pass


## On a friend's screen: play what net_event sent (`r` is that friend, `at` where they are).
## Items calls this on a fresh, unplaced instance of the item.
func show_remote(_kind: String, _args: Array, _r: Node3D, _at: Vector3) -> void:
	pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:   # (every class in the chain gets this, whatever _init each one has)
		add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section, set by each one)
