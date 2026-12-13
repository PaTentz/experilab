class_name PlayerState
extends Node
## What you're doing right now, for weapons and effects to read (docs/your_state.md). One lives
## on the player (player.state); the player works it out at the end of its step every physics
## frame, so whatever reads it later in the frame (guns, the sword, enemies) sees the step you
## just took. Three things in it:
##   flags    what's true now (on the ground, sliding, on the rope...), bits below
##   numbers  speed, fall speed, seconds in the air / on the ground / standing still, health...
##   moments  what just happened: every flag turning on / off is timed by itself; other moments
##            (jumped, perfect dodge, switched weapon, perfect reload...) are marked where they
##            happen: mark(&"name"). A new moment is that one line; nothing else to edit.
## A StateCheck file asks it "does this apply now?" (weapon effects, phase 4).

## The flags. Stable: online-free, but files (StateCheck) store them as bits. Never renumber;
## a new one goes at the END (TITLES too, and StateCheck's export list). 30 fit.
const GROUND := 1 << 0
const AIR := 1 << 1
const RISING := 1 << 2
const FALLING := 1 << 3
const FALLING_FAST := 1 << 4
const STILL := 1 << 5
const MOVING := 1 << 6
const SPRINTING := 1 << 7
const FAST := 1 << 8
const CROUCHED := 1 << 9
const SLIDING := 1 << 10
const WALLRUN := 1 << 11
const ON_ROPE := 1 << 12
const DASHING := 1 << 13
const SLAMMING := 1 << 14
const CLIMBING := 1 << 15
const SWIMMING := 1 << 16
const WADING := 1 << 17
const AIMING := 1 << 18
const RELOADING := 1 << 19
const GUARDING := 1 << 20
const USING_ITEM := 1 << 21
const STAGGERED := 1 << 22
const DOWN := 1 << 23
const LOW_HEALTH := 1 << 24
const UNTOUCHABLE := 1 << 25

## Each flag in plain words, in bit order, and the moments marked today in plain words: kept in
## StateCheck (the "when" files read them without loading this, which loads the player). A new
## flag or moment gets its words there.
const TITLES := StateCheck.TITLES
const MOMENTS := StateCheck.MOMENTS

const NEVER := 1.0e6   ## since() for something that hasn't happened (since the last respawn)

@export var still_speed := 0.6   ## you count as standing still under this speed (m/s, on the ground, not sliding). The guns' standing-still bonus uses it: more = it counts while you shuffle, less = only dead still
@export var fast_margin := 1.0   ## "faster than you run": this many m/s over your running speed (falling counts). Less = it counts sooner, more = only real momentum (slides, rope, bhops)
@export var fast_fall := 9.0   ## "falling fast": coming down at least this many m/s (the speed a landing kicks up dust). Less = most falls count, more = only big drops
@export_range(0.0, 1.0) var low_health_at := 0.3   ## "low on health": at or under this much of your health (0.3 = 30%, the same as the red screen edge)
@export var show_state := false:   ## a box on screen listing what's true now and what just happened (for designing weapons and effects)
	set(v):
		show_state = v
		if is_inside_tree():
			_sync_box()

var player: Player
var flags := 0             ## what's true now (bits above)
var speed := 0.0           ## m/s, falling included
var flat_speed := 0.0      ## m/s along the ground
var fall_speed := 0.0      ## m/s coming down (0 while rising or on the ground)
var air_time := 0.0        ## seconds since you left the ground (0 on it)
var ground_time := 0.0     ## seconds on the ground (0 in the air)
var still_time := 0.0      ## seconds standing still (0 moving)
var health := 1.0          ## your health, 0..1
var land_speed := 0.0      ## how hard the last landing was (m/s)
var weapon := -1           ## the slot in your hands (Weapons), -1 = none yet
var last_weapon := -1      ## the one before it
var hits_since_switch := 0 ## hits that landed (on something that fights) since the last switch

var _clock := 0.0
var _on_at: PackedFloat64Array = []    ## per flag: the clock when it last turned on
var _off_at: PackedFloat64Array = []   ## per flag: the clock when it last turned off
var _moments := {}                     ## name -> the clock when it last happened
var _box: Label


func _init() -> void:
	_on_at.resize(TITLES.size())
	_off_at.resize(TITLES.size())
	_forget()


func _ready() -> void:
	if player == null:
		player = get_parent() as Player
	var p := player
	p.jumped.connect(mark.bind(&"jumped"))
	p.air_jumped.connect(mark.bind(&"air_jump"))
	p.double_jumped.connect(mark.bind(&"air_jump"))
	p.landed.connect(func(f: float) -> void:
		land_speed = f
		mark(&"landed"))
	p.dashed.connect(mark.bind(&"dashed"))
	p.dodged.connect(mark.bind(&"dodged"))
	p.perfect_dodged.connect(mark.bind(&"perfect_dodge"))
	p.slammed.connect(func(_f: float) -> void: mark(&"slam_landed"))
	p.hurt.connect(func(a: float) -> void:
		if a > 0.0:
			mark(&"hurt"))
	p.hit_confirmed.connect(_on_hit)
	p.respawned.connect(clear)
	if p.gun != null:
		weapon = p.arsenal.weapon
		p.arsenal.used.connect(_on_used)   # (the holder's weapon events: any weapon the same way)
		p.arsenal.blocked.connect(func(_d: WeaponDef, _a: StringName, perfect: bool) -> void: _on_guarded(perfect))
		p.gun.blast_jumped.connect(mark.bind(&"blast_jump"))
		p.arsenal.swapped.connect(_on_switched)
		p.gun.reloaded.connect(func(perfect: bool) -> void:
			mark(&"reloaded")
			if perfect:
				mark(&"perfect_reload"))
	if p.melee != null:
		p.melee.punched.connect(mark.bind(&"punched"))
		p.melee.parried.connect(func(_n: int) -> void: mark(&"punch_parry"))
	if p.grapple != null:
		p.grapple.attached.connect(func(_d: float) -> void: mark(&"hooked"))
		p.grapple.slingshot_fired.connect(func(_b: float) -> void: mark(&"slingshot"))
	if p.healing != null:
		p.healing.healed.connect(func(a: float, _why: String) -> void:
			if a > 0.0:
				mark(&"healed"))
	_sync_box()


# ---------------------------------------------------------------- reading it

## All of `bits` are true now.
func is_on(bits: int) -> bool:
	return flags & bits == bits


## Any of `bits` is true now.
func any(bits: int) -> bool:
	return flags & bits != 0


## Seconds since the flag `bit` last turned on (NEVER if it hasn't since the respawn).
## While it's on: how long it has been on.
func since_on(bit: int) -> float:
	var i := _index(bit)
	return NEVER if i < 0 or _on_at[i] <= -NEVER else _clock - _on_at[i]


## Seconds since the flag `bit` last turned off (NEVER if it hasn't).
func since_off(bit: int) -> float:
	var i := _index(bit)
	return NEVER if i < 0 or _off_at[i] <= -NEVER else _clock - _off_at[i]


## Seconds since the moment `what` (&"landed", &"perfect_dodge"...) last happened.
func since(what: StringName) -> float:
	return _clock - float(_moments[what]) if _moments.has(what) else NEVER


## The moment `what` happened within the last `seconds`.
func within(what: StringName, seconds: float) -> bool:
	return since(what) <= seconds


## The condition `def` is on you now (StateCheck asks; a Frozen copy answers for back then).
func has_condition(def: ConditionDef) -> bool:
	return player != null and player.conditions != null and player.conditions.has(def)


## A copy of it right now that never changes, for something that leaves you and hits later (a
## projectile, a thrown explosive): its effects then read what you were doing when it left you
## (flags, numbers, moments, conditions), not when it lands. StateCheck reads either the same way.
func frozen() -> Frozen:
	var z := Frozen.new()
	z.flags = flags
	z.speed = speed
	z.fall_speed = fall_speed
	z.air_time = air_time
	z.health = health
	z.hits_since_switch = hits_since_switch
	for m: StringName in _moments:
		z.times[m] = since(m)
	if player != null and player.conditions != null:
		z.conditions = player.conditions.active.keys()
	return z


## (PlayerState.frozen(): your state at one moment, answering like PlayerState does.)
class Frozen extends RefCounted:
	var flags := 0
	var speed := 0.0
	var fall_speed := 0.0
	var air_time := 0.0
	var health := 1.0
	var hits_since_switch := 0
	var times := {}        ## moment -> seconds since it, back then
	var conditions := []   ## the ConditionDefs on you back then

	func since(what: StringName) -> float:
		return float(times.get(what, NEVER))

	func within(what: StringName, seconds: float) -> bool:
		return since(what) <= seconds

	func has_condition(def: ConditionDef) -> bool:
		return def != null and conditions.has(def)


## The flags in `bits`, in plain words.
static func names(bits: int) -> PackedStringArray:
	return StateCheck.names(bits)


# ---------------------------------------------------------------- keeping it

## Something happened now (any name; MOMENTS lists the ones that exist).
func mark(what: StringName) -> void:
	_moments[what] = _clock


## The start of your step (the player calls it): the clock moves on, so what happens in the
## step and the flags worked out after it share one time.
func begin(delta: float) -> void:
	_clock += delta


## The end of your step (the player calls it, however the step went): what's true now.
func update(delta: float) -> void:
	var p := player
	var was := flags
	var v := p.velocity
	speed = v.length()
	flat_speed = Vector2(v.x, v.z).length()
	var on_floor := p.is_on_floor()
	var f := GROUND if on_floor else AIR
	fall_speed = maxf(-v.y, 0.0) if not on_floor else 0.0
	if not on_floor:
		if v.y > 0.0:
			f |= RISING
		elif v.y < 0.0:
			f |= FALLING
			if fall_speed >= fast_fall:
				f |= FALLING_FAST
	if on_floor and not p.sliding and flat_speed < still_speed:
		f |= STILL
	if flat_speed >= still_speed:
		f |= MOVING
	if p.sprinting:
		f |= SPRINTING
	if speed > p.run_speed + fast_margin:
		f |= FAST
	if p.crouching and not p.sliding:
		f |= CROUCHED
	if p.sliding:
		f |= SLIDING
	if p.wallrun != null and p.wallrun.active():
		f |= WALLRUN
	if p.grapple != null and p.grapple.is_pulling():
		f |= ON_ROPE
	if p.is_dashing():
		f |= DASHING
	if p.slam != null and p.slam.active():
		f |= SLAMMING
	if p.mantle != null and p.mantle.active():
		f |= CLIMBING
	if p.swim != null and p.swim.swimming():
		f |= SWIMMING
	if p.wade_mult < 1.0:
		f |= WADING
	var gun := p.gun
	if gun != null and gun.in_hand():   # (aiming and reloading are the gun's)
		if gun.aim_amount >= Gun.SCOPED_AT:
			f |= AIMING
		if gun.reloading:
			f |= RELOADING
	if p.sword != null and p.sword.guarding:
		f |= GUARDING
	if p.is_using_item():
		f |= USING_ITEM
	if p.stagger_left > 0.0:
		f |= STAGGERED
	if p.crawling or p.is_down():
		f |= DOWN
	health = clampf(p.health / maxf(p.max_health, 0.01), 0.0, 1.0)
	if health > 0.0 and health <= low_health_at:
		f |= LOW_HEALTH
	if p.abilities != null and p.abilities.untouchable():
		f |= UNTOUCHABLE
	flags = f
	# Edges: each flag that turned on or off now.
	var changed := was ^ f
	if changed != 0:
		for i in TITLES.size():
			var b := 1 << i
			if changed & b:
				if f & b:
					_on_at[i] = _clock
				else:
					_off_at[i] = _clock
	air_time = 0.0 if on_floor else air_time + delta
	ground_time = ground_time + delta if on_floor else 0.0
	still_time = still_time + delta if f & STILL else 0.0
	if _box != null:
		_box.text = _readout()


## A respawn: as if nothing had happened yet.
func clear() -> void:
	_forget()
	flags = 0
	air_time = 0.0
	ground_time = 0.0
	still_time = 0.0
	land_speed = 0.0
	hits_since_switch = 0


func _forget() -> void:
	_on_at.fill(-NEVER)
	_off_at.fill(-NEVER)
	_moments.clear()


func _index(bit: int) -> int:
	if bit <= 0 or bit & (bit - 1) != 0:   # (one flag, not a mix)
		return -1
	var i := 0
	while (1 << i) != bit:
		i += 1
	return i if i < TITLES.size() else -1


## One of your weapons was used: a close one marks "swung", anything else "fired".
func _on_used(d: WeaponDef, _action: StringName) -> void:
	mark(&"swung" if d != null and d.is_melee() else &"fired")


func _on_hit(r: HitResult) -> void:
	if r == null or r.prop:   # (a crate isn't a hit that counts)
		return
	mark(&"hit")
	hits_since_switch += 1
	if r.killed and not r.player:
		mark(&"killed")


func _on_switched(w: int) -> void:
	if w == weapon:
		return
	last_weapon = weapon
	weapon = w
	hits_since_switch = 0
	mark(&"switched")


func _on_guarded(perfect: bool) -> void:
	mark(&"blocked")
	if perfect:
		mark(&"perfect_guard")


# ---------------------------------------------------------------- the box (Lab: show_state)

func _sync_box() -> void:
	if show_state and _box == null:
		var layer := CanvasLayer.new()
		layer.layer = 50
		layer.name = "StateBox"
		add_child(layer)
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.06, 0.08, 0.72)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", sb)
		panel.position = Vector2(16, 180)
		layer.add_child(panel)
		_box = Label.new()
		_box.add_theme_font_size_override("font_size", 14)
		_box.add_theme_color_override("font_color", Color(0.88, 0.92, 0.95))
		panel.add_child(_box)
		_box.text = _readout()
	elif not show_state and _box != null:
		_box.get_parent().get_parent().queue_free()
		_box = null


## The box's text: what's true, the numbers, the moments of the last 2 seconds.
func _readout() -> String:
	var lines := PackedStringArray(["NOW:  " + ", ".join(names(flags))])
	lines.append("speed %.1f   fall %.1f   air %.1f s   ground %.1f s   still %.1f s" % [speed, fall_speed, air_time, ground_time, still_time])
	var recent := PackedStringArray()
	for m: StringName in _moments:
		var s := since(m)
		if s <= 2.0:
			recent.append("%s %.1f" % [String(m).replace("_", " "), s])
	lines.append("JUST:  " + (", ".join(recent) if not recent.is_empty() else "-"))
	return "\n".join(lines)
