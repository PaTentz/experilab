class_name Healing
extends Node
## How you get health back (docs/boss_kit.md, step 7: healing switches). Every way in goes
## through give(), so the rules here hold for all of them (regen, the heal flask, parries...).
## Switches to try, mixable (defaults since 2026-12-14: rally + parry heals, regen off); the first set to test: rally + parry heals + finisher heals +
## hard damage (heal by playing well, while getting hit still costs).

## Health came back: how much, and why ("regen", "flask", "parry", "finisher", "rally", "hit").
signal healed(amount: float, why: String)

## Regen: health comes back on its own after a while without being hit. Off (the default since
## 2026-12-14): health only comes back from rally, parries and respawns, so you heal by fighting
## well. (Souls rules turn it off too.)
@export var regen := false
## (regen on) Seconds without being hit before your health starts coming back.
@export var regen_delay := 4.0
## (regen on) How much health comes back per second.
@export var regen_rate := 20.0

## Rally (like Bloodborne; on by default since 2026-12-14): health a hit just took stays on your bar as a lighter part for a
## while, and hitting back wins it back. Rewards fighting back right away instead of running.
@export var rally := true
## How long (seconds) the lighter part waits before it starts fading.
@export var rally_hold := 1.0
## How long (seconds) it then takes to fade away completely. More = more time to win it back.
@export var rally_fade := 2.5
## Health you win back per point of damage you deal (up to what's still lighter).
## 10 = a pistol shot (1) wins back 10. More = rally is easier.
@export var rally_per_damage := 10.0
## (Rally on) How fast you must be going (m/s) for a hit to win health back. 0 = always. Slower than this, the hit counts for Every Hit Heals instead,
## if that lets it.
@export_range(0.0, 60.0, 0.5, "or_greater") var rally_from_speed := 0.0

## Every hit of yours that really hurts an enemy gives health back, at any time, whatever the weapon: with the lighter part of your bar
## gone too. The more it hurts (the faster you are), the more you get. Scratches on something that isn't open give nothing.
@export var hits_heal := true
## (Every Hit Heals on) Health per point of damage you deal, once there's nothing lighter left to win back. 5 = a cut while running (1) gives 5.
## More = you can fight your way back up sooner. The rally has its own number.
@export_range(0.0, 50.0, 0.5, "or_greater") var hits_heal_per_damage := 5.0
## (Every Hit Heals on) How fast you must be going (m/s) for a hit to heal: 11 = at 10 nothing, from 11 up it heals. 0 = always.
@export_range(0.0, 60.0, 0.5, "or_greater") var hits_heal_from_speed := 0.0
## (Every Hit Heals on) The speed (m/s) where a hit heals all it can: from Hit Heal From Speed (nothing yet) it grows up to here. 0, or not above
## Hit Heal From Speed = no growing: all of it at once. More = you must go faster for the full heal.
@export_range(0.0, 60.0, 0.5, "or_greater") var hits_heal_full_speed := 0.0

## Which speed the From Speed and Full Speed settings here look at. Off: only along the ground, the number in the corner of the screen. On: going up and
## down counts too, so jumps, dives and slams can be fast enough on their own.
@export var heal_speed_falls := false
## How long (seconds) your fastest recent speed still counts for them after you slow down, so you can dash and then hit. More = more forgiving, 0 = only
## your speed right as it hits.
@export_range(0.0, 2.0, 0.05, "or_greater") var heal_speed_memory := 0.35

## Parry heals: a punch parry and a perfect sword guard give health back (the amounts are
## the Melee's parry_heal and the Sword's perfect_heal). Off: parries don't heal.
@export var parry_heals := true

## Finisher heals: your finisher on a posture-broken enemy gives health back.
@export var finisher_heals := false
## How much one finisher gives back.
@export var finisher_heal := 25.0

## Hard damage (like Ultrakill): part of every hit can't be healed for a while: your bar's top
## end is closed off (shown dark), then slowly opens again. Keeps the generous heals (rally,
## parries, finishers) from erasing mistakes.
@export var hard_damage := false
## How much of each hit is hard (0.5 = half of it).
@export_range(0.0, 1.0) var hard_share := 0.5
## How long (seconds) after a hit before the closed-off part starts opening.
@export var hard_hold := 3.0
## How fast it opens again, in health per second.
@export var hard_recover := 10.0

var player: Player
var rally_amount := 0.0   ## how much is still lighter on your bar (can be won back)
var hard := 0.0           ## how much of the top of your bar is closed off
var _rally_peak := 0.0
var _rally_t := 0.0
var _hard_t := 0.0
var _since_hurt := 99.0
var _fast := Vector2.ZERO   ## your fastest recent speed, and how long ago (Momentum.remember)


func _ready() -> void:
	add_to_group("healing")
	if player == null:
		player = get_parent() as Player
	player.hurt.connect(_on_hurt)
	player.hit_confirmed.connect(_on_dealt)
	player.respawned.connect(clear)


## The most your health can be right now (full, minus hard damage).
func cap() -> float:
	return maxf(player.max_health - (hard if hard_damage else 0.0), 0.0)


## Give `amount` health back (`why`: "regen", "flask", "parry", "rally", "finisher").
## Returns how much you got. Nothing for the dead.
func give(amount: float, why := "") -> float:
	if amount <= 0.0 or player.health <= 0.0:
		return 0.0
	if why == "parry" and not parry_heals:
		return 0.0
	if player.conditions != null and player.conditions.heal_blocked():   # (poisoned: nothing comes back)
		return 0.0
	if why != "rally":   # (rally: its rate is boosted where it's won back, still capped by what you lost)
		amount *= _style_mult(why)
	var before := player.health
	player.health = minf(player.health + amount, maxf(cap(), player.health))
	if player.health > before:
		healed.emit(player.health - before, why)
	return player.health - before


## A hit that took `lost` didn't count after all (parried a moment late): exactly that comes back,
## whatever heals you have on, and what the hit left behind (rally, hard damage) goes with it.
func undo(lost: float) -> void:
	if lost <= 0.0 or player.health <= 0.0:
		return
	if hard_damage:
		hard = maxf(hard - lost * hard_share, 0.0)
	rally_amount = maxf(rally_amount - lost, 0.0)
	var before := player.health
	player.health = minf(player.health + lost, maxf(cap(), player.health))
	if player.health > before:
		healed.emit(player.health - before, "late_parry")


## Your style rank's multiplier for a heal of this kind (docs/style_meter.md, section 6): 1 with no
## style meter, no rank, or a heal it doesn't boost.
func _style_mult(why: String) -> float:
	return player.style.heal_mult(why) if player.style != null else 1.0


## Your finisher landed (a kit fighter's posture break, finished).
func finisher() -> void:
	if finisher_heals:
		give(finisher_heal, "finisher")


func clear() -> void:
	rally_amount = 0.0
	_rally_peak = 0.0
	hard = 0.0
	_fast = Vector2.ZERO


func _on_hurt(amount: float) -> void:
	_since_hurt = 0.0
	if amount <= 0.0:
		return
	if rally:
		rally_amount = minf(rally_amount + amount, player.max_health - player.health)
		_rally_peak = rally_amount
		_rally_t = 0.0
	if hard_damage:
		hard = minf(hard + amount * hard_share, player.max_health)
		_hard_t = 0.0


func _on_dealt(r: HitResult) -> void:
	if r != null and r.scratch:   # (it barely hurt it: nothing to win back)
		return
	if r != null and r.heals > 0.0:   # (a deep cut: its own heal, then what you can still win back)
		rally_amount = maxf(rally_amount - give(r.heals, "rally"), 0.0)
	if r == null or r.prop or r.damage <= 0.0:
		return
	var speed := heal_speed()
	var left := _win_back(r.damage) if rally and rally_amount > 0.0 and speed >= rally_from_speed else r.damage
	if hits_heal:   # (what of it didn't win anything back; a deep cut's own heal counts in it)
		give(maxf(left * hits_heal_per_damage * _speed_share(speed) - r.heals, 0.0), "hit")


## How fast you are for the heals that ask for speed (m/s): your fastest of the last moment.
func heal_speed() -> float:
	return maxf(_fast.x, _speed_now())


func _speed_now() -> float:
	return player.velocity.length() if heal_speed_falls else player.get_horizontal_speed()


## How much of its heal a hit at `speed` gives (0..1): Hit Heal From Speed, Hit Heal Full Speed.
func _speed_share(speed: float) -> float:
	if speed < hits_heal_from_speed:
		return 0.0
	if hits_heal_full_speed <= hits_heal_from_speed:
		return 1.0
	return clampf((speed - hits_heal_from_speed) / (hits_heal_full_speed - hits_heal_from_speed), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	_fast = Momentum.remember(_fast, _speed_now(), delta, heal_speed_memory)


## The rally: `damage` wins back what's still lighter. Returns the damage it didn't need for that.
func _win_back(damage: float) -> float:
	var per := rally_per_damage * _style_mult("rally")
	var won := give(minf(damage * per, rally_amount), "rally")
	rally_amount = maxf(rally_amount - maxf(won, 0.0), 0.0)
	if won <= 0.0 and player.health >= cap():   # (nothing more can come back: hard damage)
		rally_amount = minf(rally_amount, maxf(cap() - player.health, 0.0))
	return maxf(damage - won / per, 0.0) if per > 0.0 else damage


func _process(delta: float) -> void:
	_since_hurt += delta
	if regen and not player.souls_rules and _since_hurt > regen_delay and player.health > 0.0:
		give(regen_rate * delta, "regen")
	if rally_amount > 0.0:
		_rally_t += delta
		if _rally_t > rally_hold:
			rally_amount = maxf(rally_amount - _rally_peak / maxf(rally_fade, 0.05) * delta, 0.0)
		rally_amount = maxf(minf(rally_amount, player.max_health - player.health), 0.0)
	if hard > 0.0:
		_hard_t += delta
		if _hard_t > hard_hold:
			hard = maxf(hard - hard_recover * delta, 0.0)
		hard = maxf(minf(hard, player.max_health - player.health), 0.0)   # (never over health you have, never below 0)


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## A setting that only works with a switch on shows only then.
func lab_needs() -> Dictionary:
	return {hits_heal_per_damage = {hits_heal = [true]}, hits_heal_from_speed = {hits_heal = [true]}, hits_heal_full_speed = {hits_heal = [true]},
		rally_from_speed = {rally = [true]}}


var lab_section := "Healing"   ## its section in the Lab (F1)
var lab_tab := "Health & style"   ## the Lab tab that section sits in
