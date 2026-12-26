class_name Fighter
extends CharacterBody3D
## Every enemy and boss built on the fight kit (docs/boss_kit.md): the root of its scene. Any
## tier, any body. What it is comes from its FighterDef (`def`); its parts are children found
## by name:
##   Shape     the CollisionShape3D of its body (a capsule: where your hits land)
##   Body      what you see (the animations move it)
##   Moves     an AnimationPlayer with one animation per move, named like the move's id
##   Mover     how it gets around (WalkMover...; none = it stands its ground)
##   Posture   its posture bar (none = it never breaks)
##   Reflexes  what it answers when it sees you do something (none = it only attacks)
##   Feel      how it feels to fight: its hit-stop, flash, flinches and death (FighterFeel; none = none of that)
##   Tether    a cord to another fighter of its side (none = no cord)
##   Gaze      a light it looks for you with, and a beam that burns (none = it just sees)
##   Doorway   it is a door: what that does (none = it isn't)
##   AfterDeath   what it still does once it's dead: it runs on, it kicks (none = it goes limp)
## and by what they are, under any name:
##   HitShape  where its moves hit (HitDef.shape says it by its name)
##   BodyPart  heads, weak spots, armour, parts that break
##   StateLight, BladeTrail, LegSkirt   lights that say what it's doing, what its blade leaves in the air, many legs that step
##   InnerBurst, HatchedInside   what bursts in it, and what its own sack does when it's sent back
##   EnemySceneCheck   says in Godot what's wrong with its scene (FighterCheck)
##
## The loop: it notices you, walks to its distance, picks a move (MovePicker). The move's
## animation does the timing: its method track calls tell() (the wind-up starts: its sound),
## strike_on("Shape") / strike_off("Shape") (the hit is live), step(speed, side) / stop()
## (it moves with the swing), chain() (a follow-up may start here) and recover() (your
## opening). When the animation ends it rests a moment and picks again. Between moves its
## reflexes may answer what you do. Its phases (FighterDef.phases) change the rules at
## health marks; a full posture bar breaks it for a while.
##
## Your hits arrive as one HitInfo (receive_hit), from Combat.strike like every weapon's.
##
## This script is what it's busy with, its moves, what hits it and its phases. The rest it leaves to its own helpers, all in
## scripts/enemies/fighter/: body, aim, parry_window, guard, answers, push and death below, and FighterGround, FighterFloors, FighterPatrol
## (where it goes), FighterLeaps, FighterSenses, FighterWarmup. A name that starts with an underscore is only for the script it's in.
## To make a new one: scenes/enemies/_template/. What's wrong with one: FighterCheck (a yellow triangle on its "Check" node in Godot).

signal move_started(id: StringName)
signal move_ended(id: StringName)
signal move_cut   ## the move it was doing didn't run out: it was knocked down, gave it up, lost you, changed phase...
signal struck(hit: HitInfo)   ## one of its hits landed on you (before your dodge or guard: see hit.amount vs what you lost)
signal reflexed(id: StringName)   ## it answered something you did with this move
signal part_broken(part: BodyPart)
signal posture_broke
signal phase_changed(phase: int)
signal phase_event(event: String)   ## a phase asks its arena for a change ("floor_falls")
signal flinched
signal finished   ## your finisher landed on it while it was broken
signal noticed    ## it saw you for the first time (its entrance)
signal died
signal gave_up   ## you got too far from its home: it walks back (FighterDef.give_up_range)
signal shot_fired(volley: VolleyDef)   ## one of its moves fired a volley (shoot())
signal held   ## a condition stopped it (frozen, thrown up): what it was doing is cut (docs/conditions.md)
signal windup_cut   ## a condition cut its wind-up (Rattled, Shocked): it flinched
signal knocked_down(time: float)   ## a strong hit on the right part, or your parry, dropped it: it's open this long
signal caught    ## you looked at it while it crept up on you (MoveDef.caught)
signal opened   ## you answered its attack right: it's open (FighterDef.opens_for)
signal cut_deep(hit: HitInfo)   ## your cut into that opening (FighterDef.deep_cut)
signal guarded(hit: HitInfo)   ## your blow met its guard (FighterDef.guard_move)
signal hook_parried(at: Vector3)   ## it knocked your hook away (FighterDef.parries_hook)
signal crashed   ## charging, it ran into a wall (MoveDef.wall_crash)
signal took_off   ## it left the ground on its wings (WalkFlyMover)
signal landed     ## ...and stands on it again
signal jumped_floors(to: Vector3)   ## it leapt to the floor you're on (FighterDef.jumps_floors)
signal thrown_up(speed: float)   ## something threw it up into the air this fast (m/s): a launch, a hit that lifts
signal hit_taken(hit: HitInfo, result: HitResult)   ## a hit landed on it, and what it did (the weapon test range reads it)

enum Stage { NONE, TELL, STRIKE, RECOVER }
enum Awake { ASLEEP, DOZING, FULL }
enum Mind { WALKS, PICKS, ANSWERS }   ## what its last thought came to: it only walks, it's after its next move too, it answers you too
## What it can be busy with (`situation`): it hasn't seen you; it's fighting, between its moves; it's doing one; a blow or a knock-down has it;
## its posture is broken; a condition stopped it; it gave up and walks home; it's dead.
const SITUATIONS: Array[StringName] = [&"idle", &"fight", &"move", &"flinch", &"broken", &"held", &"home", &"dead"]

const SLEEP_LOOK := 1.0     ## asleep, it looks again this often (seconds)
const DOZE_STEP := 0.2      ## dozing, it thinks this often (seconds)
const LOOKS_EVERY := 0.2    ## it looks for you this often (seconds: a look costs a ray)
const PICK_AGAIN := 0.15    ## a pick that found nothing: it looks again this many seconds later
const WAITS_FOR := 0.25     ## others are attacking: it asks for its turn again after this many seconds
const LIMP_FALL := 40.0     ## out of the fight in the air it drops this much faster every second (m/s)
const CRASH_ROLLS := 7.0    ## charging into a wall it rolls back off it this fast (m/s)
const BEHIND_BLIND := 2.0   ## keeping behind you, something between you and it: it comes this close (metres) to see you again

# ---------------------------------------------------------------- set for all of them at once

## Lab > Enemies > All enemies > enemy_damage: every kit enemy's and boss's hits times this (all of them at once).
static var damage_scale := 1.0
## Lab > Enemies > All enemies > enemy_moved_by_hits: how far hits that push, lift or pull move kit enemies (times each hit's own numbers).
static var moved_scale := 1.0
## Lab > Enemies > All enemies > enemy_shove_fade: how fast a shove fades, m/s lost per second.
static var shove_fade := 14.0
## Lab > Enemies > All enemies > enemy_too_heavy: this heavy or heavier (weight times size), hits don't move it.
static var too_heavy := 3.0
## Lab > Enemies > All enemies > enemy_think_gap: in a fight, between its attacks, it works out where to go this often
## (seconds; a boss every tick). Meanwhile it goes on that way, turns to you and answers what you do every tick, and its
## next attack comes when it's due: only where it walks lags a little. 0 = every tick.
static var think_gap := 0.1
## How many seconds before a blow you can parry lands it glints (glint_on): as soon as a parry of yours would work, the punch's or the
## sword's (your Fist sets it).
static var parry_lead := 0.2
## ...and how many before it your punch already parries it (its Parry Time).
static var punch_lead := 0.2
static var glint_on := true
static var _voices := {}   # FighterDef -> how many of its kind came (each gets the next of its voices)
## Asked before a hit costs one of them anything, while there's an enemy that takes it for the others (ScapegoatBears; empty: there is none):
## (who is hit, the hit, what it would cost) -> does another one take it?
static var bears := Callable()

# ---------------------------------------------------------------- settings

## Seconds until a dead one is taken out of the game: you see nothing of it by then, so it's not in the Lab.
@export var corpse_time := 1.0
## How big it is (1 = as built in its scene): its body, its hit shapes and the parts you hit all
## grow with it, so its reach grows too. Its ranges (when it picks a move) stay as they are.
@export_range(0.25, 4.0, 0.05) var size := 1.0:
	set(v):
		size = v
		body.apply_size()

## This fighter's own settings (Inspector; the Lab leaves these alone).
@export_group("Placed")
## What it is: its health, moves, phases, look and name (a FighterDef file, shared by every copy).
@export var def: FighterDef
## Off: it stands there and does nothing on its own (practice, tests, the 3-2-1). Moves can
## still be started by hand (force_move).
@export var brain_on := true
## A path it walks until it notices you (a Path3D). Empty = it stands where it is. (A whole group: put the path under its
## EnemyGroup instead.)
@export var round_path: Path3D

# ---------------------------------------------------------------- what it is made of

var health: HealthComponent
var conditions: Conditions    ## burning, wet, frozen... on it now (docs/conditions.md)
var mover: Mover              ## how it gets around (always one: without a "Mover" of its own it only falls)
var posture: Posture          ## (null: it never breaks)
var reflexes: Reflexes        ## (null: no reflexes)
var feel: FighterFeel         ## (null: no hit-stop, flash, flinches, entrance or death moment)
var strings: FighterStrings   ## online, a friend's game runs it, here it only does as it does there (null, and always when you play alone: this one does)
var tether: Tether            ## (null: no cord to another one)
var gaze: Gaze                ## (null: it sees like anyone; else it only finds you with its light)
var parts: Array[BodyPart] = []
var _anim: AnimationPlayer    # its "Moves" (null: it can't do any)
var _hit_shapes := {}         # name -> HitShape

var body := FighterBody.new(self)                  ## where your hits land on it, its size, what hangs over it
var aim := FighterAim.new(self)                    ## turning to you, and where its attacks go
var parry_window := FighterParryWindow.new(self)   ## when you can parry its blow, and the light that shows it
var guard := FighterGuard.new(self)                ## its blade up against yours, and what your hits are worth
var answers := FighterAnswers.new(self)            ## its reflexes, and the moves that answer what you do
var push := FighterPush.new(self)                  ## what moves it besides its own legs: your hits, a cord
var death := FighterDeath.new(self)                ## how it dies
var legs := FighterLegs.new(self)                  ## what its legs do while it attacks (MoveDef.legs)

var ground := FighterGround.Ground.new()   ## where it's going between attacks (circling, hiding)
var floors := FighterFloors.Floors.new()   ## you on another floor: what it knows of the way
var patrol: FighterPatrol.Round            ## the round it walks while it hasn't noticed you (null: it stands there)
var habits := Habits.new()                 ## how you fight it
var rally := Rally.new()                   ## its rally with you (PhaseDef.rally)


## The colour of what it bleeds (FighterDef.wounds).
func blood_color() -> Color:
	return def.wounds.color if def.wounds != null else DeadBody.PLAIN


## Its blood flies out there, in its own colour, as Fx.bleed does it. Nothing if it has none.
func bleed(at: Vector3, way: Vector3, count: int, how_fast: float, wide := 0.3, big := 1.0) -> void:
	if def.wounds == null or def.wounds.blood > 0.0:
		Fx.bleed(at, way, count, how_fast, blood_color(), wide, big)


# ---------------------------------------------------------------- where it stands in the fight

var target: Node3D            ## who it fights (you)
var arena: FightArena         ## the arena it fights in (null: anywhere, no spots)
var pair: Pair                ## (null: it fights alone; else the two of them are one boss, and the Pair says what each does)
var mother: Fighter           ## it came out of something this one threw (Brood); null = it came by itself
var situation := &"idle"      ## what it's busy with: one of SITUATIONS
var phase := 1                ## 1 = the first; FighterDef.phases bring the next ones
var speed := 1.0              ## its moves' animations and its walking, times this (phases)
var title := ""               ## its name now (the def's, or a phase's new one)
var voice := 1.0              ## the pitch of its sounds (FighterDef.voices)
var clock := 0.0              ## seconds it has been awake
var rng := RandomNumberGenerator.new()
var to_the_end := false       ## it never gives up on you and walks home (an Encounter's fighters)
var group_music: AudioStream  ## its group's fight music (EnemyGroup.music: the encounter's, over its own; a phase's still wins)
var _music: AudioStream       # the music of the phase it's in (null: its def's)
var _opening := &""           # a phase's opening move, waiting for it to be free
var hurt_at := -100.0         ## when you last hurt it (seconds, Fx.now(): real time, frames in tests): small bars show for a while after
var phase_at := -100.0        ## when its last phase began (Fx.now()): its bar marks the moment

var awake := Awake.FULL       ## how much it does now (not fighting, far from everyone: less; FighterDef sleep_beyond, dozing_beyond)
var home := Vector3.ZERO      ## where it stood (where it first stood, or was placed): it walks back here when it gives up
var _home_set := false
var _met := false             # it has fought you before (its entrance move only the first time)
var _wake_in := -1.0          # seconds until it looks how awake it should be
var _doze_t := 0.0            # dozing: seconds since it last did something
var _look_in := 0.0           # idle: seconds until it looks for you again

var _mind := Mind.WALKS
var _think_in := 0.0          # seconds until it works out where to go again
var _unthought := 0.0         # seconds since it last did
var _tick := 0.0              # this tick's seconds: it speeds up by these, however long ago it thought

# ---------------------------------------------------------------- its moves

var moves: Array[MoveDef] = []   ## what it can pick from now (the def's, changed by phases)
var has_answers := false      ## one of them answers what you do (MoveDef.answers)
var answering := false        ## its moves made for your habits come more (a phase or the def turns it on)
var cooling := {}             ## move id -> seconds before it may be used again
var blocked := {}             ## move id -> true: it can't do it any more (a broken part)
var asked_turn := -1000       ## the tick it last asked to attack, and the one it last got to (Fighters.take_ticket: taking turns)
var had_turn := -1000
var _by_id := {}              # move id -> MoveDef: all it can do, follow-ups, reflexes and openings too
var _waiting := false         # it wanted to attack but others hold the tickets: it keeps back (Fighters)
var _rest := 0.0              # seconds until it picks its next move
var _since_attack := 0.0      # seconds since its last attack ended (MoveDef.patience)
var _patience_k := 1.0        # a little more or less patient each time

# The move it's doing: all of it starts anew with the next one (_begin_move).
var move: MoveDef             ## the move it's doing, or null
var stage := Stage.NONE       ## where in that move it is
var swing := 0                ## counts its moves: a cut in the air knows which swing it came off
var spot: ArenaSpot           ## the spot this move goes to (MoveDef.spot), or null
var stepping := Vector2.ZERO  ## (forward, right) metres per second it moves with the swing
var stride := 1.0             ## in an attack on the move it goes this many times as fast (MoveDef.legs_speed)
var was_parried := false      ## you parried this move
var winds_more := 1.0         ## it winds up this many times as long (Pair: the one behind you)
var holds_back := false       ## it stands there wound up and waits (Pair: you keep going past the same one)
var _tempo := 1.0             # this move's own speed (MoveDef.times_to_landing, a rally's answers)
var _struck := false          # its blow has fallen
var _touched := false         # its hit reached you, dodged or guarded too (MoveDef.after_miss)
var _tries := 0               # how many misses in a row led to this move (MoveDef.after_miss_times)
var _in_row := 0              # how many attacks it has done straight out of each other (FighterDef.longest_string)
var _planted := false         # it strikes the spot it meant to, wherever you go now (plant)
var _spot_meant := Vector3.ZERO
var _live := {}               # shape name -> HitDef: switched on now
var _landed := {}             # shape name -> when it hit you this time it's on (clock)

# ---------------------------------------------------------------- what has hold of it

var flight: FighterLeaps.Leap   ## the leap it's in the air on (null: it isn't)
var stands_on: ArenaSpot      ## the spot it leapt to and stands on (others leave it free)
var rip_until := -100.0       ## your parry opened it: a punch before then (Fx.now) rips it (Fist)
var _down := false            # knocked down (its flinch is an opening: more hits don't shorten it)
var _down_next := 0.0         # a parry knocks it down on its next tick, for this long
var _flinch_left := 0.0       # seconds until it gets up, or stops flinching...
var _open_for := 1.0          # ...of this many in all
var _before_held := &"idle"   # what it was doing when a condition stopped it


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("fighters")
	FighterCheck.tell(self, Sfx.bank)
	if def == null:
		def = FighterDef.new()
	collision_layer = Layers.SOLID   # bullets, the grapple and the world all see it
	collision_mask = Layers.SOLID
	rng.randomize()
	for m in def.moves:
		if m != null:
			_learn(m)
			moves.append(m)
	answering = def.answers_habits
	habits.def = def
	title = def.title
	_set_up_health()
	find_parts()
	_set_up_parts()
	FighterWarmup.warm(self)
	arena = FightArena.of(self)
	body.build()
	conditions = Conditions.new()
	conditions.name = "Conditions"
	add_child(conditions)
	conditions.changed.connect(_on_conditions_changed)
	conditions.look = ConditionLook.put_on(self)
	if not def.voices.is_empty():
		voice = def.voices[int(_voices.get(def, 0)) % def.voices.size()]
		_voices[def] = int(_voices.get(def, 0)) + 1
	if round_path != null and patrol == null:
		patrol = FighterPatrol.Round.new()
		patrol.path = round_path
	Fighters.join(self)   # (one list every system reads: Fighters)


func _set_up_health() -> void:
	health = get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		health = HealthComponent.new()
		health.name = "HealthComponent"
		add_child(health)
	health.max_health = def.max_health   # (its def's health, even with its own HealthComponent node)
	health.health = def.max_health
	def.changed.connect(_on_def_changed)
	health.died.connect(func(_crit: bool) -> void: _die())
	health.stops_at = _stops_at
	health.damaged.connect(func(_amount: float, _at: Vector3, _crit: bool) -> void:
		if health.health <= _stops_at():   # (whatever took it there: a burn too)
			_check_phase.call_deferred())


## Its parts, by their names in its scene and by what they are. (One that never comes into the game has them too: the Lab's, FighterWarmup's.)
func find_parts() -> void:
	_anim = get_node_or_null("Moves") as AnimationPlayer
	mover = get_node_or_null("Mover") as Mover
	posture = get_node_or_null("Posture") as Posture
	reflexes = get_node_or_null("Reflexes") as Reflexes
	feel = get_node_or_null("Feel") as FighterFeel
	tether = get_node_or_null("Tether") as Tether
	gaze = get_node_or_null("Gaze") as Gaze
	parts.assign(find_children("*", "BodyPart", true, false))
	for n in find_children("*", "HitShape", true, false):
		_hit_shapes[StringName(n.name)] = n


func _set_up_parts() -> void:
	if _anim != null:
		_anim.animation_finished.connect(_on_anim_done)
		# A move's timing is what its animation calls: those calls come on the physics tick, the moment they're due (neither is Godot's default).
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		_anim.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	if mover == null:   # (none: a rooted one, it only falls)
		mover = Mover.new()
		mover.name = "Mover"
		add_child(mover)
	if posture != null:
		posture.broke.connect(_on_posture_broke)
		posture.recovered.connect(_on_posture_back)
	if reflexes != null:
		add_to_group(ThreatReader.WATCHERS)   # (the reader works out what you do only for what reads it)
	for p in parts:
		p.broken.connect(_on_part_broken)


func _enter_tree() -> void:
	if is_node_ready():   # (moved: it was taken out of the tree and put back)
		Fighters.join(self)


func _exit_tree() -> void:
	Fighters.leave(self)
	body.be_solid()


# ---------------------------------------------------------------- its tick

func _physics_process(delta: float) -> void:
	if situation == &"dead":
		return
	body.let_through()
	if strings != null:
		strings.tick(delta)
		return
	if _down_next > 0.0:   # (parried: after the swing's own tick is done)
		var t := _down_next
		_down_next = 0.0
		parry_lands(t)
	if not _home_set:   # (where it first stands: it walks back here when it gives up)
		home = global_position
		_home_set = true
	delta = _awake_for(delta)
	if delta <= 0.0:
		return
	if target == null or not is_instance_valid(target):
		target = Players.nearest_target(global_position)
	for id: StringName in cooling:
		var left: float = cooling[id]
		if left > 0.0:
			cooling[id] = maxf(left - delta, 0.0)
	if not conditions.acting() and (situation == &"fight" or situation == &"move" or situation == &"flinch" or situation == &"home"):
		condition_hold()   # (frozen while it was busy: it stops)
	if reflexes != null:
		reflexes.advance(delta)
	if posture != null and not conditions.holds_posture():
		posture.tick(delta)
	if target != null and situation != &"idle" and _minds_habits():
		var you := target as CharacterBody3D
		habits.watch(distance(), Vector2(you.velocity.x, you.velocity.z).length() if you != null else 0.0, delta)
	_since_attack = 0.0 if situation == &"move" and move != null and move.is_attack() else _since_attack + delta
	if (has_answers or def.dash_habit_after > 0) and target != null:
		answers.watch_your_dashes()
	guard.tick(delta)
	_tick = delta
	_act(delta)
	parry_window.tick(delta)
	_moves_on(delta)
	if stands_on != null and flight == null and global_position.distance_to(stands_on.global_position) > 2.0:   # (it walked off)
		leave_spot()
	clock += delta
	for s: StringName in _live:
		_check_hit(s)


# Does it, or a phase of it, answer how you fight? Then it counts that, from the start. (Asked every tick: the Lab changes these live.)
func _minds_habits() -> bool:
	if answering or def.answers_habits or def.dash_habit_after > 0:
		return true
	for p in def.phases:
		if p != null and p.answers_habits:
			return true
	return false


# Not fighting and far from everyone it does less (FighterDef.sleep_beyond, dozing_beyond): the seconds to do now, 0 = nothing this tick.
func _awake_for(delta: float) -> float:
	if not _can_rest():
		awake = Awake.FULL
		_doze_t = 0.0
		return delta
	_wake_in -= delta
	if _wake_in <= 0.0:
		awake = FighterSenses.awake_level(self) as Awake
		if awake == Awake.DOZING and patrol != null:   # (on its round: no jerks)
			awake = Awake.FULL
		_wake_in = SLEEP_LOOK if awake == Awake.ASLEEP else DOZE_STEP
	if awake == Awake.ASLEEP:
		return 0.0
	if awake == Awake.FULL:
		return delta
	_doze_t += delta   # (a few times a second, with the time since)
	if _doze_t < DOZE_STEP:
		return 0.0
	delta = _doze_t
	_doze_t = 0.0
	return delta


# Idle, standing still on the floor, nothing hitting or moving it: it may sleep or doze.
func _can_rest() -> bool:
	return situation == &"idle" and flight == null and not push.moves_it() and _live.is_empty() and mover.can_rest(self)


# Its body goes where it's going: on a cord, on its leap, or on its own feet (with what your hits gave it).
func _moves_on(delta: float) -> void:
	if push.follow_cord():
		return
	if flight != null:
		FighterLeaps.fly(self, delta)
	else:
		push.step(delta)
		_look_for_crash()


# Charging into a wall (MoveDef.wall_crash): down it goes.
func _look_for_crash() -> void:
	if move == null or move.wall_crash <= 0.0 or stage != Stage.STRIKE or stepping.x <= 0.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if not c.get_collider() is CharacterBody3D and c.get_normal().dot(-global_basis.z) < -0.55:
			var how_long := move.wall_crash
			Sfx.play_def(move.crash_sound, global_position + Vector3.UP)
			crashed.emit()
			knock_down(how_long)
			push.slide(c.get_normal() * CRASH_ROLLS)
			return


# ---------------------------------------------------------------- what it's busy with

# From now on it's in situation `s` (what it does in it: _act, from its next tick).
func _go(s: StringName) -> void:
	assert(s in SITUATIONS, "%s: there is no situation called %s" % [name, s])
	if s == situation:
		return
	situation = s
	match s:
		&"fight":
			_think_in = 0.0   # (it works out what to do at once)
		&"dead":
			velocity = Vector3.ZERO


## Whatever it was busy with is over: back to the fight (its brain off: it stands there).
func back_to_it() -> void:
	_go(&"fight" if brain_on else &"idle")


# Its tick, by the situation it's in. (Dead: nothing, _physics_process stops before this.)
func _act(delta: float) -> void:
	match situation:
		&"idle":
			_idle_update(delta)
		&"fight":
			_fight_update(delta)
		&"move":
			_move_update(delta)
		&"flinch":
			_flinch_update(delta)
		&"broken":
			hold(delta)
		&"held":
			_held_update(delta)
		&"home":
			_home_update(delta)


func _idle_update(delta: float) -> void:
	if not brain_on or patrol == null or not FighterPatrol.walk(self, delta):
		hold(delta)
	if not brain_on or target == null:
		return
	if distance() > def.sight_range or FighterSenses.gives_up(self):   # (too far, or so far from its home it would give up at once)
		return
	if global_position.distance_to(target.global_position) <= def.hear_range:   # (this close it hears you, wall or not; a floor above counts as far as it is)
		notice()
		return
	if gaze != null and gaze.searches:   # (its light finds you, or nothing does: Gaze)
		return
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = LOOKS_EVERY
		if sees(target) and (patrol == null or FighterPatrol.in_view(self, target)):
			notice()


## It sees you (or you hit it, idle or on its way home): the fight starts (its music; its
## entrance move the first time only).
func notice() -> void:
	if strings != null:
		return
	if situation != &"idle" and situation != &"home":
		return
	if patrol != null:
		patrol.found = false
	var first := not _met
	_met = true
	awake = Awake.FULL
	_go(&"fight")
	Fighters.music_check()   # (its music, its phase's, unless a stronger one's plays)
	noticed.emit()
	if def.joins_pack:
		Fighters.call_pack(self)   # (the ones near it come too)
	if first and feel != null and feel.entrance_move != &"" and brain_on:
		force_move(feel.entrance_move)


## It knows where you are now, if it hadn't noticed you yet (FightArena.hunts_after).
func notice_if_idle() -> void:
	if situation == &"idle" and brain_on and target_alive():
		notice()


## It gives up: it walks back home and forgets you (a hit on the way, or seeing you again once
## home, starts the fight again).
func give_up() -> void:
	cancel_move()
	_waiting = false
	Fighters.release(self)
	_go(&"home")
	Fighters.music_check()   # (no longer fighting: its music may stop)
	gave_up.emit()


func _home_update(delta: float) -> void:
	var to := home - global_position
	to.y = 0.0
	if to.length() < 1.0:
		hold(delta)
		_go(&"idle")
		return
	walk(home, def.walk_speed * pace(), delta)


# ---------------------------------------------------------------- fighting, between its moves

func _fight_update(delta: float) -> void:
	if not brain_on or target == null:
		hold(delta)
		return
	if FighterSenses.gives_up(self):
		give_up()
		return
	var first := move_by_id(_opening)
	if _opening != &"" and (first == null or mover.allows(self, first)):   # a new phase opens with its move as soon as it's free
		var o := _opening
		_opening = &""
		if force_move(o):
			return
	if flight != null and flight.to_floor:   # (in the air between two floors)
		return
	aim.turn_to(def.turn_speed, delta)
	if pair != null and pair.leads(self, delta):
		return
	if _between_thoughts(delta):
		return
	_think_in = think_gap * (0.8 + 0.1 * (get_instance_id() % 5))   # (a little apart: not all on one tick)
	var since := delta + _unthought
	_unthought = 0.0
	_think(delta, since)


# Not yet time to think again: on as it was. False (and nothing done): it thinks now.
func _between_thoughts(delta: float) -> bool:
	_think_in -= delta
	if think_gap <= 0.0 or _think_in <= 0.0 or def.tier == FighterDef.Tier.BOSS:
		return false
	if _mind != Mind.WALKS and _rest - delta <= 0.0 and target_alive():   # (its next move is due)
		return false
	if not mover.keep_going(self, delta):
		return false
	_unthought += delta
	if _mind != Mind.WALKS and target_alive():
		if _mind == Mind.ANSWERS and answers.reflex(distance(), delta):
			return true
		_rest -= delta
	return true


# Where it goes now, and whether it attacks from there. (`since`: seconds since it last thought.)
func _think(delta: float, since: float) -> void:
	_mind = Mind.WALKS
	if tether != null:   # (it keeps over the ones it's tied to, not at its distance from you)
		tether.fly(delta)
		return
	if FighterFloors.come(self, since):
		_mind = Mind.PICKS
		if flight == null or not flight.to_floor:
			_look_for_move(distance(), delta)
		return
	if def.hide_out_of_reach and FighterGround.out_of_reach(self, since):   # (you're too high up for it: out of your sight)
		FighterGround.hide(self, since)
		return
	var d := distance()
	if def.stays_behind:
		_mind = Mind.PICKS
		FighterGround.sees_now(self, since)
		walk(_goal() + _apart(), top_speed(def.walk_speed), delta)
		_look_for_move(d, delta)
		return
	_mind = Mind.ANSWERS
	_keep_its_distance(delta, since)
	if target_alive() and not answers.reflex(d, delta):
		_look_for_move(d, delta)


# To its place round you (FighterDef.keep_distance), apart from the others; there it circles you, or stands.
func _keep_its_distance(delta: float, since: float) -> void:
	var d := mover.spacing(self, target.global_position)
	var want := def.keep_distance + (def.wait_distance if _waiting else 0.0)   # (waiting its turn: further out)
	var apart := _apart()
	var goal := target.global_position + _ahead() - flat_to_target() * want + apart
	var ahead := FighterGround.ahead(self) if d > want + 0.5 else Vector3.INF
	if ahead != Vector3.INF:
		walk(ahead + apart, top_speed(def.walk_speed), delta)
	elif def.circle_speed > 0.0 and not FighterGround.sees_now(self, since):   # (it lost sight of you: it comes looking)
		walk(FighterGround.look_for(self, since), top_speed(def.walk_speed), delta)
	elif d > want + 0.5 or (apart.length() > 0.3 and def.circle_speed <= 0.0):
		walk(goal, top_speed(def.walk_speed), delta)
	elif d < def.keep_distance * 0.5 or (_waiting and d < want - 1.0):   # much too close (or waiting, too close): a step back
		walk(from_itself(flat_to_target() * -2.0) + apart, top_speed(def.walk_speed) * 0.6, delta)
	elif def.circle_speed > 0.0:
		FighterGround.circle(self, want, apart, since)
	else:
		hold(delta)


# Where it wants to be now: behind you, or at you (ahead of you when you're that fast).
func _goal() -> Vector3:
	if def.stays_behind:
		return FighterGround.behind(self, def.keep_distance + (def.wait_distance if _waiting else 0.0) if ground.sees else BEHIND_BLIND) + _ahead()
	var p := FighterGround.ahead(self)
	return p if p != Vector3.INF else target.global_position + _ahead()


# Where to step to keep its def's `spread` from the fighters near it (flat; zero when none is that close).
func _apart() -> Vector3:
	return Fighters.push_apart(self, def.spread) if def.spread > 0.0 else Vector3.ZERO


# How far ahead of you it runs (FighterDef.cuts_off): the way you're going, never through a wall it
# couldn't follow you through (flat; zero when you stand still).
func _ahead() -> Vector3:
	if def.cuts_off <= 0.0 or not target is CharacterBody3D:
		return Vector3.ZERO
	var v := (target as CharacterBody3D).velocity
	var way := Vector3(v.x, 0.0, v.z) * def.cuts_off
	if way.length() < 0.5:
		return Vector3.ZERO
	var from := target.global_position + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, from + way, Layers.SOLID, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return way if hit.is_empty() else way.normalized() * maxf(from.distance_to(hit["position"]) - 1.0, 0.0)


# Rested: its next move, if there's one it can do from here.
func _look_for_move(d: float, delta: float) -> void:
	if not target_alive():
		return
	_rest -= delta
	if _rest > 0.0 or not mover.settled(self):
		return
	var back := answers.pick()
	if back != null and (not back.is_attack() or Fighters.take_ticket(self, back)) and start_move(back):
		return
	var m := MovePicker.pick(moves, &"fight", phase, d, angle_to_target(), cooling, rng, blocked_now(), habits.current() if answering else {}, free_spots(), aim.when_it_lands if def.aims_ahead > 0.0 else Callable())
	if m == null:   # (nothing it can do from here: it looks again in a moment, not every tick)
		_rest = PICK_AGAIN
	if m != null and m.is_attack() and not Fighters.take_ticket(self, m):   # (others are attacking: it waits its turn)
		_waiting = true
		_rest = WAITS_FOR
		return
	_waiting = false
	if m != null:
		start_move(m)


## What it can't pick right now: its broken parts' moves; while a wall hides you, the moves that
## need to see you; the ones that don't reach as high, or as low, as you are; one that burns a line while another of its lines isn't a scar yet;
## and, with `patient`, the ones it still waits with (MoveDef.patience).
func blocked_now(patient := true) -> Dictionary:
	if target == null or not is_instance_valid(target):
		return _without_lines(blocked)
	var out := blocked.duplicate()
	var hidden := not sees(target)
	var rise := target.global_position.y - global_position.y
	var seen := moves.any(func(m: MoveDef) -> bool: return m.only_unseen) and FighterSenses.watched(self)
	for m in moves:
		if (hidden and m.needs_sight) or (m.needs_way and not _way_is_clear(m)) or (seen and m.only_unseen) or (m.max_rise > 0.0 and rise > m.max_rise) or (m.max_drop > 0.0 and rise < -m.max_drop) \
				or (patient and m.patience > 0.0 and _since_attack < m.patience * _patience_k) or _needs_another(m) \
				or (m.only_after > 0.0 and mover.been(self) < m.only_after) or not mover.allows(self, m) \
				or (m.legs == MoveDef.Legs.PAST_YOU and legs.arrives_in(m) > FighterLegs.TOO_LONG):
			out[m.id] = true
	return _without_lines(out)


# It strings a beam to another one (BeamDef.between_two), and nobody is near enough.
func _needs_another(m: MoveDef) -> bool:
	for v in m.volleys:
		if v != null and v.shot is BeamDef and (v.shot as BeamDef).between_two and Beam.nearest_other(self, (v.shot as BeamDef).between_reach) == null:
			return true
	return false


# Floor all the way to where a charge would go.
func _way_is_clear(m: MoveDef) -> bool:
	return FighterGround.way_clear(self, aim.point_of(m, seconds_of(m, 0.0, timeline(m.id).acts_at)) if def.aims_ahead > 0.0 else Vector3.INF)


# One burning line at a time (ShotDef.slit): while one of its own isn't a scar yet, it doesn't do a move that cuts another.
func _without_lines(no: Dictionary) -> Dictionary:
	if not get_tree().get_nodes_in_group("cut_slits").any(func(s: Node) -> bool: return (s as CutSlit).shooter == self):
		return no
	var out := no.duplicate()
	for m in def.moves:
		if m != null and m.volleys.any(func(v: VolleyDef) -> bool: return v != null and v.shot != null and v.shot.slit != null and v.shot.slit.on):
			out[m.id] = true
	return out


## The kinds of arena spot free for it now (empty when none of its moves needs one: working them out costs leap rays to every spot).
func free_spots() -> Dictionary:
	if arena == null or not moves.any(func(m: MoveDef) -> bool: return m.spot >= 0):
		return {}
	return FighterLeaps.free_spots(self)


# ---------------------------------------------------------------- doing a move

func _move_update(delta: float) -> void:
	if move == null:   # (something cancelled it: whoever did says what comes next)
		hold(delta)
		return
	_anim.speed_scale = _move_rate()   # (its wind-up has a speed of its own: MoveDef.windup)
	if _planted:   # (it strikes the spot it meant to, wherever you go)
		_strikes_the_spot(delta)
		return
	match stage:
		Stage.TELL, Stage.NONE:
			if move.caught > 0.0 and FighterSenses.watched(self):   # (you turned round in time)
				Sfx.play_def(move.caught_sound, global_position + Vector3.UP)
				caught.emit()
				knock_down(move.caught)
				return
			aim.turn_to(move.track_tell, delta, legs.faces() if legs.faces() != Vector3.INF else aim.point_to_face(delta))
		Stage.STRIKE:
			aim.turn_to(move.track_strike, delta, legs.faces() if legs.faces() != Vector3.INF else aim.point_to_face(delta))
		Stage.RECOVER:
			if move.legs != MoveDef.Legs.STAND and not move.stops_after and not legs.runs_on():
				aim.turn_to(def.turn_speed, delta)
	if legs.go(delta):
		if move != null:   # (its wind-up began, or goes faster or slower now; or its run is over later than its animation)
			_anim.speed_scale = _move_rate()
			if not _anim.is_playing() and not legs.runs_on():
				_on_anim_done(move.id)
	elif move.keeps_coming > 0.0 and stage == Stage.TELL and flight == null:
		_winds_up_on_the_run(delta)
	elif stepping != Vector2.ZERO:
		_goes_with_the_swing(delta)
	else:
		hold(delta)


func _strikes_the_spot(delta: float) -> void:
	if stage == Stage.TELL:
		aim.turn_to(move.track_tell, delta, _spot_meant)
	if stepping.x <= 0.0 or (move.step_stops_at > 0.0 and mover.distance(self, _spot_meant) <= move.step_stops_at):
		hold(delta)
		return
	var on := -global_basis.z * stepping.x * attack_pace()
	velocity.x = on.x
	velocity.z = on.z
	mover.fall(self, delta)


## In the middle of an attack it goes on as between them, `fast` times as fast (MoveDef.legs): over the ones it's tied to, behind you, or at its
## distance from you. It picks nothing, hides from nothing and leaps to no other floor.
func goes_on(fast: float, delta: float) -> void:
	var since := _gone_on(delta)
	if since <= 0.0:
		return
	stride = fast
	var kept_back := _waiting   # (it's attacking: it doesn't keep out of the way of the others now)
	_waiting = false
	if tether != null:
		tether.fly(delta)
	elif def.stays_behind:
		FighterGround.sees_now(self, since)
		walk(_goal() + _apart(), top_speed(def.walk_speed), delta)
	else:
		_keep_its_distance(delta, since)
	_waiting = kept_back
	stride = 1.0


## In the middle of an attack it circles you at `want` metres, `fast` times as fast as it does between them (one that never does: as it walks).
func goes_round(want: float, fast: float, delta: float) -> void:
	var since := _gone_on(delta)
	if since <= 0.0:
		return
	stride = fast
	var runs_up := mover.spacing(self, target.global_position) > want * FighterLegs.FAR_OUT + 1.0
	FighterGround.circle(self, want, _apart(), since, def.walk_speed if runs_up or def.circle_speed <= 0.0 else def.circle_speed)
	stride = 1.0


## In the middle of an attack: to just that point.
func goes_to(point: Vector3, fast: float, delta: float) -> void:
	mover.drive_at(self, point, fast, minf(delta, _tick))


# On as it was going between two thoughts (0), or it's time to think again: the seconds since it last did.
func _gone_on(delta: float) -> float:
	_think_in -= delta
	if think_gap > 0.0 and _think_in > 0.0 and def.tier != FighterDef.Tier.BOSS and mover.keep_going(self, delta):
		_unthought += delta
		return 0.0
	_think_in = think_gap * (0.8 + 0.1 * (get_instance_id() % 5))
	var since := delta + _unthought
	_unthought = 0.0
	return since


# It keeps coming while it winds up (MoveDef.keeps_coming), and slows down into its place, as fast as you run from it: not full on, full off.
func _winds_up_on_the_run(delta: float) -> void:
	var gap := mover.distance(self, aim.point()) - comes_to(move)
	if gap <= 0.0:   # (no nearer than it fights from, or a high swing goes over you)
		hold(delta)
		return
	var you := target as CharacterBody3D
	var away := maxf(flat_to_target().dot(Vector3(you.velocity.x, 0.0, you.velocity.z)), 0.0) if you != null else 0.0
	walk(_goal() + _apart(), minf(top_speed(def.walk_speed) * move.keeps_coming, away + gap * 10.0), delta)


func _goes_with_the_swing(delta: float) -> void:
	if stepping.x > 0.0 and move.step_stops_at > 0.0 and mover.distance(self, aim.point()) <= move.step_stops_at:
		stepping.x = 0.0   # (near enough: it swings from there)
	var ahead := stepping.x if stepping.x < def.walk_speed else top_speed(stepping.x) / maxf(attack_pace(), 0.05)
	var v := (-global_basis.z * ahead + global_basis.x * stepping.y) * attack_pace()
	velocity.x = v.x
	velocity.z = v.z
	mover.fall(self, delta)


## Start a move now (the picker does this; reflexes, phases, practice and tests can too).
## False if it has no animation, it's dead or broken, or a broken part took it.
func start_move(m: MoveDef) -> bool:
	if m == null or strings != null or situation == &"dead" or situation == &"broken" or situation == &"held" or blocked.has(m.id) or not has_animation(m.id) or not mover.allows(self, m):
		return false
	var to: ArenaSpot = null
	if m.spot >= 0:
		to = arena.pick_spot(m.spot, global_position, m.spot_pick, self, rng, func(a: ArenaSpot) -> bool: return FighterLeaps.can_reach(self, a)) if arena != null else null
		if to == null:
			return false
	spot = to
	_begin_move(m)
	_go(&"move")
	_tempo = answers.landing_tempo(m) if m.times_to_landing and target != null and is_instance_valid(target) else 1.0
	if _tempo <= 0.0:
		_tempo = 1.0
	_anim.stop()
	_anim.play(m.id)
	_anim.speed_scale = _move_rate()
	_anim.advance(0.0)   # (its first keys - the wind-up's tell() - fire now, not a tick late)
	move_started.emit(m.id)
	return true


# The last move is over, and all that was true of it alone; `m` begins.
func _begin_move(m: MoveDef) -> void:
	_judge_dodge()
	_down = false
	rip_until = -100.0
	swing += 1
	parry_window.begin(m)
	guard.begin(m)
	legs.begin(m)
	if m.is_attack():
		_patience_k = rng.randf_range(0.8, 1.2)
	was_parried = false
	winds_more = 1.0
	holds_back = false
	_touched = false
	_tries = 0
	_planted = false
	for p in parts:
		p.forget_knocks()
	flight = null
	_end_strikes()
	if move != null and move != m:
		move_ended.emit(move.id)
	_in_row = (_in_row if move != null else 0) + int(m.is_attack())   # (straight out of the last one: still the same string)
	move = m
	stage = Stage.NONE
	stepping = Vector2.ZERO
	cooling[m.id] = m.cooldown


## Start the move with this id (console, tests, reflexes, phase openings).
func force_move(id: StringName) -> bool:
	return start_move(move_by_id(id))


## The move with this id, of all it can do: its follow-ups, reflexes and openings too (null: it has none, or a phase took it).
func move_by_id(id: StringName) -> MoveDef:
	return _by_id.get(id) as MoveDef


func move_names() -> Array:
	return _by_id.keys()


# It can do this move from now on.
func _learn(m: MoveDef) -> void:
	_by_id[m.id] = m
	has_answers = has_answers or m.answers != ""


## Stop the move it's doing (no recovery: a break or a phase change cut it).
func cancel_move() -> void:
	flight = null   # (cut off mid-leap: it falls from there)
	if move == null:
		return
	var was := move.id
	guard.raise(false)
	_end_strikes()
	_anim.stop()
	move = null
	stage = Stage.NONE
	stepping = Vector2.ZERO
	Fighters.release(self)
	move_ended.emit(was)
	move_cut.emit()


## Nothing can come of the move it's doing: it drops it and goes on fighting.
func break_off() -> void:
	if move == null or situation != &"move":
		return
	cancel_move()
	mover.leave(self)
	_rest = def.rest_min
	back_to_it()


func _on_anim_done(anim: StringName) -> void:
	if move == null or anim != move.id or situation == &"dead" or legs.runs_on():
		return
	var done := move.id
	_judge_dodge()
	_end_strikes()
	move = null
	stage = Stage.NONE
	stepping = Vector2.ZERO
	_rest = rng.randf_range(def.rest_min, maxf(def.rest_max, def.rest_min)) / pace()
	back_to_it()
	Fighters.release(self)   # (its turn is over: the next one may attack)
	move_ended.emit(done)


# Its last attack is over and never touched you, though you were near: you dodged it.
func _judge_dodge() -> void:
	if _struck and not _touched and not was_parried:
		if move != null and target_alive() and distance() < move.max_range + 6.0:
			habits.answered("dodges")
		rally.missed(swing)
	_struck = false


## The one this node belongs to: the fighter it hangs under, however deep. Null: none (a body open on its own in the editor).
static func over(n: Node) -> Fighter:
	n = n.get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	return n as Fighter


## A move's name for you (its label, or its id with spaces).
static func move_label(m: MoveDef) -> String:
	if m == null:
		return ""
	return m.label if m.label != "" else String(m.id).replace("_", " ")


## The flags of the move it's winding up or swinging now, all its hits together
## (HitInfo.UNDODGEABLE / UNBLOCKABLE / UNPARRYABLE); 0 when none.
func move_flags() -> int:
	var flags := 0
	if move != null:
		for hd in move.hits:
			if hd != null:
				flags |= hd.flags
		for v in move.volleys:
			if v != null and v.shot != null:
				flags |= v.shot.flags
		for s in move.stabs:
			if s != null:
				flags |= s.flags
	return flags


# ---------------------------------------------------------------- called by the move animations (their method tracks: keep these names)

## The wind-up starts: its sound, and it tracks you at the move's tell speed.
func tell() -> void:
	if strings != null:
		return
	if legs.waits:   # (it still runs at you: FighterLegs calls this as its wind-up begins)
		return
	stage = Stage.TELL
	if move == null:
		return
	if not move.hyper_armour and conditions != null and conditions.take_waiting_cut() != null:
		condition_interrupt.call_deferred()   # (rattled: the wind-up it was waiting for; cut after this animation key)
	Sfx.play_def(move.tell, global_position + Vector3.UP, 1.0, voice)
	if feel != null and move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE):
		feel.danger()


## The hit shape `shape` is live: it hits you (once) while you're inside it.
func strike_on(shape: StringName) -> void:
	if strings != null:
		strings.strikes()
		return
	if move == null:
		return
	if stage != Stage.STRIKE:   # (the first shape of this swing: its sound)
		Sfx.play_def(move.swing, global_position + Vector3.UP, 1.0, voice)
	stage = Stage.STRIKE
	if parry_window.cut != null:   # (the blade only sends it: what hurts is the cut that flies off it)
		return
	_struck = true
	for h in move.hits:
		if h != null and h.shape == shape:
			_live[shape] = h
			_landed.erase(shape)
			_check_hit(shape)
			return
	push_warning("%s: move %s switches on %s but has no hit for it" % [name, move.id, shape])


func strike_off(shape: StringName) -> void:
	_live.erase(shape)


## This shape, still on, starts another swing (Doorway's arm): a blow of its own, that hits, is guarded and glints like the first.
func strike_again(shape: StringName) -> void:
	if strings != null:
		return
	_landed.erase(shape)
	parry_window.begin_again()


## It moves with the swing: `forward` metres per second ahead (negative: back) and `side`
## to its right (negative: left), until stop().
func step(forward: float, side := 0.0) -> void:
	stepping = Vector2(forward, side)


## It steps aside at `speed` metres per second, to a random side (a dodge), until stop(). Not off an
## edge: a side with no floor is left for the other, on a narrow walkway it goes back instead.
func step_aside(fast: float) -> void:
	var side := fast if rng.randf() < 0.5 else -fast
	stepping = Vector2.ZERO
	for way: Vector2 in [Vector2(0.0, side), Vector2(0.0, -side), Vector2(-fast, 0.0)]:
		if not mover.walks() or FighterGround.floor_along(self, global_basis.x * way.y - global_basis.z * way.x):
			stepping = way
			return


func stop() -> void:
	stepping = Vector2.ZERO


## The hit is over: your opening. It stops turning and moving.
func recover() -> void:
	stage = Stage.RECOVER
	stepping = Vector2.ZERO
	_end_strikes()


## It fires the move's volley number `which` (0 = the first of its volleys) from the node at
## `from` (a hand, a mouth: a node under it; empty = its chest). The shots fly on their own.
func shoot(which := 0, from := NodePath("")) -> void:
	if move == null or which < 0 or which >= move.volleys.size() or move.volleys[which] == null:
		push_warning("%s: move %s shoots volley %d but has none there" % [name, move.id if move != null else &"-", which])
		return
	var volley := move.volleys[which]
	if volley.most_coming > 0 and shots_coming() >= volley.most_coming:
		return
	parry_window.cut_sent = true
	var muzzle: Node3D = get_node_or_null(from) as Node3D if not from.is_empty() else null
	var at := muzzle.global_position if muzzle != null else body.chest()
	Volley.start(volley, self, muzzle, target, arena, at, -global_basis.z, get_parent())
	shot_fired.emit(volley)
	if which == 0 and move.at_your_dash != null and answering and target_alive():
		answers.cut_your_side(move.at_your_dash, muzzle, at)


## Its move's floor stab number `which` (0 = the first): a line of them across where you'll be.
func stab(which := 0) -> void:
	if strings != null:
		return
	if move == null or which < 0 or which >= move.stabs.size():
		push_warning("%s: move %s stabs %d but has none there" % [name, move.id if move != null else &"-", which])
		return
	FloorStab.line(move.stabs[which], self, target, "%s %s" % [title.to_lower(), move_label(move)])


## From here on it doesn't follow you any more: it strikes the spot where you'd be when its blow falls, as things are now. It's your
## moment to be somewhere else.
func plant() -> void:
	_planted = true
	_spot_meant = aim.point()
	legs.stop()


## It leaps to the move's spot (MoveDef.spot) in an arc over `time` seconds, `height` metres above the straight line at the top.
func leap(time: float, height := 3.0) -> void:
	if spot != null and strings == null:
		FighterLeaps.to_spot(self, time, height)


## It leaps at you, in an arc over `time` seconds, `height` metres over the straight line at the top. It aims where you'll be
## (MoveDef.leap_lead) and commits: it doesn't steer in the air. A wall on the way stops it.
func leap_at_you(time: float, height := 1.2) -> void:
	if target != null and is_instance_valid(target) and strings == null:
		FighterLeaps.at_you(self, time, height)


## Its blade is up, and it comes down again (its guard move: FighterDef.guard_move).
func guard_up() -> void:
	guard.raise(true)


func guard_down() -> void:
	guard.raise(false)


## It takes off, one that walks and flies too (WalkFlyMover); on anything else it does nothing.
func take_off() -> void:
	if strings == null and not mover.take_off(self):
		_stays_where_it_is.call_deferred()


## ...and it comes down where it is, to walk again.
func land() -> void:
	if strings == null and not mover.land(self):
		_stays_where_it_is.call_deferred()


# It can't take off or land there any more: it drops that move, and stands (or flies) as before. (Not from inside the animation's own call.)
func _stays_where_it_is() -> void:
	if move != null and situation == &"move":
		break_off()
		stand_pose()


## A follow-up may start right here (the move's followups, at its followup_chance).
func chain() -> void:
	if move == null or strings != null:
		return
	if def.longest_string > 0 and _in_row >= def.longest_string:   # (it has to stop, whatever you do now)
		return
	var back := answers.pick()
	if back != null:
		_goes_on_with.call_deferred(back)
		return
	if not _touched and not was_parried and _tries < move.after_miss_times and move.after_miss != &"" and rng.randf() < move.after_miss_chance:
		var again := move_by_id(move.after_miss)
		if again != null and target_alive() and MovePicker.allowed(again, &"fight", phase, distance(), angle_to_target(), {}, blocked_now(false), {}):
			_goes_on_with.call_deferred(again, _tries + 1)
			return
	if move.followups.is_empty() or rng.randf() >= move.followup_chance:
		return
	var no := _without_lines(blocked).duplicate()
	for id: StringName in move.followups:
		var its := move_by_id(id)
		if its != null and not mover.allows(self, its):   # (on the ground, or in the air: MoveDef.only_from)
			no[id] = true
	var next := MovePicker.pick_followup(move, _by_id, rng, no, habits.current() if answering else {})
	if next != null:
		_goes_on_with.call_deferred(next)


# The next move of its string (chain calls it as the tick ends: not from inside the animation player's own call). None if you knocked it out of
# this one in the same tick: that opening is yours. Nor if the place it or you were in was closed meanwhile (a retry).
func _goes_on_with(m: MoveDef, tries := 0) -> void:
	if not is_inside_tree() or (is_instance_valid(target) and not target.is_inside_tree()):
		return
	if situation != &"flinch" and start_move(m):
		_tries = tries


# ---------------------------------------------------------------- when its blow falls

## When things happen in the move with this id: its wind-up is over, its blow falls... (an empty one: it has no such animation).
func timeline(id: StringName) -> MoveTimeline:
	return MoveTimeline.of(_anim.get_animation(id) if has_animation(id) else null)


## Can it show this (a move, "flinch", "down"...)?
func has_animation(id: StringName) -> bool:
	return _anim != null and _anim.has_animation(id)


## How fast it goes now: its phase speed, times what its conditions do (chilled, slowed).
func pace() -> float:
	return speed * (conditions.speed_mult() if conditions != null else 1.0)


## How fast its attacks play now: the same, times its Attack Speed.
func attack_pace() -> float:
	return pace() * (def.attack_speed if def != null else 1.0)


# How fast the move it's doing plays right now: its wind-up and getting back from it at their own lengths, the blow as it is.
func _move_rate() -> float:
	var k := attack_pace() * _tempo * legs.hurry
	if legs.runs_on() and move.stops_after and stage == Stage.RECOVER and _anim.is_playing() and _anim.current_animation_position >= timeline(move.id).stops_at:
		return 0.0   # (still on its way past you: it gets back from it once it stands)
	if (move.windup == 1.0 and move.pause_after == 1.0 and winds_more == 1.0 and not holds_back and not legs.waits) or not _anim.is_playing():
		return k
	var at := _anim.current_animation_position
	var when := timeline(move.id)
	if at < when.winds_until:
		return 0.0 if holds_back or legs.waits else k / maxf(move.windup * winds_more, 0.05)
	return k / maxf(move.pause_after, 0.05) if move.is_attack() and at >= when.stops_at else k


## Seconds from `from` to `to` in `m`'s animation, as it plays now (below 0: already past it).
func seconds_of(m: MoveDef, from: float, to: float) -> float:
	var long := m.windup * (winds_more if m == move else 1.0)
	var slow := maxf(minf(to, timeline(m.id).winds_until) - from, 0.0) if long != 1.0 else 0.0
	return (to - from + slow * (long - 1.0)) / maxf(attack_pace(), 0.05)


## Seconds from starting this move until its blow falls, its wind-up `more` times as long.
func takes(id: StringName, more := 1.0) -> float:
	var m := move_by_id(id)
	if m == null:
		return 0.0
	var when := timeline(id)
	return (when.acts_at + when.winds_until * (m.windup * more - 1.0)) / maxf(attack_pace(), 0.05)


## Seconds until the blow of the move it's doing falls (below 0: it fell that long ago).
func time_to_blow() -> float:
	return time_to(timeline(move.id).acts_at)


## Seconds until the move it's doing gets to `at` in its animation (below 0: it was there that long ago).
func time_to(at: float) -> float:
	return seconds_of(move, _anim.current_animation_position, at) / maxf(_tempo * legs.hurry, 0.05)


## The same, never below 0; 0 when it isn't doing a move.
func acts_in() -> float:
	return maxf(time_to_blow(), 0.0) + legs.waits_for() if move != null and _anim.is_playing() else 0.0


## Seconds until the blow it's winding up falls (below 0: it isn't winding one up).
func falls_in() -> float:
	if move == null or not move.is_attack() or _struck or stage == Stage.RECOVER:
		return -1.0
	return acts_in()


## The move it just started goes as fast as it must for its blow to fall in `time` seconds.
func hurry_to(time: float) -> void:
	if move == null:
		return
	_tempo = maxf(seconds_of(move, 0.0, timeline(move.id).acts_at) / maxf(time, 0.05), 0.05)
	_anim.speed_scale = _move_rate()


## How near it comes while it winds up this move.
func comes_to(m: MoveDef) -> float:
	return m.comes_to if m.comes_to > 0.0 else def.keep_distance


## Did the move it's doing reach you (hit, dodged or guarded)?
func touched() -> bool:
	return _touched


## Seconds since its last attack ended.
func waited() -> float:
	return _since_attack


## Is it attacking on a ticket now (in a move it started)? Fighters frees the ticket once not.
func holds_ticket() -> bool:
	return situation == &"move" and move != null and not legs.waits


## It rests this long before its next move (seconds).
func rest_for(time: float) -> void:
	_rest = time


# ---------------------------------------------------------------- its blows land on you

## The hit shape with this name (null: it has none).
func hit_shape(id: StringName) -> HitShape:
	return _hit_shapes.get(id) as HitShape


## The first of its hit shapes: the one a cut flies off (null: it has none).
func first_hit_shape() -> HitShape:
	return _hit_shapes.values()[0] as HitShape if not _hit_shapes.is_empty() else null


func _end_strikes() -> void:
	_live.clear()
	_landed.clear()


# Does this shape reach you now?
func _check_hit(shape: StringName) -> void:
	var hs := hit_shape(shape)
	if hs == null:
		return
	hs.show_zone()
	var hd := _live.get(shape) as HitDef
	if hd == null:
		return
	var again := _landed.has(shape)
	if again and (hd.again_after <= 0.0 or clock - float(_landed[shape]) < hd.again_after):
		return
	for p: Node3D in hs.players_inside():
		if p.has_method("receive_hit") and not _walled_off(hs, p):   # (inside its shape, but a wall between: no hit)
			_hits(p, hs, hd, again)


# A wall (the level) between it and `p`: from its middle and from the hit shape, both blocked.
func _walled_off(hs: Node3D, p: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var to := p.global_position + Vector3.UP * 0.9
	var c := get_hit_capsule()
	return Combat.level_between(space, (c[0] + c[1]) * 0.5, to, p) and Combat.level_between(space, hs.global_position, to, p)


# `again`: you stand in something that goes on hurting (HitDef.again_after).
func _hits(p: Node3D, hs: HitShape, hd: HitDef, again: bool) -> void:
	_landed[hs.name] = clock
	_touched = true
	var from := p.global_position - global_position
	from.y = 0.0
	from = from.normalized() if from.length() > 0.01 else -global_basis.z
	var h := hd.info(hd.damage * damage_scale, from, "%s %s" % [title.to_lower(), move_label(move)])
	h.at = hs.global_position
	h.by = self
	h.soft = again
	var hp_before: float = p.get("health")
	struck.emit(h)
	p.call("receive_hit", h)
	if h.parried:
		parried_by_you()
	if h.parried and move != null and move.parry_down > 0.0:
		_down_next = opens_after(move)   # (next tick: not from inside its own swing)
	if not h.parried and not h.met:
		rally.missed(swing)
	if flight != null and flight.at_you:   # (it hit you: it bounces off instead of flying on through)
		FighterLeaps.bounce_off(self)
	var lost := hp_before - float(p.get("health"))
	if feel != null and lost > 0.0 and not again:
		feel.hit_you(lost)


## Which swing a shot leaving now comes off (Shot.swing); 0 = it isn't a swing's.
func swing_of(shot: ShotDef) -> int:
	return swing if move != null and (shot == parry_window.cut or shot.long > 0.0 and move.hits.is_empty()) else 0   # (a long one cut from far off too: it glints and is parried the same)


## How many of its shots are still on their way to you (not sent back, not past you).
func shots_coming() -> int:
	var n := 0
	if target != null and is_instance_valid(target):
		for s: Node in get_tree().get_nodes_in_group("shots"):
			var k := s as Shot
			if k != null and k.shooter == self and not k.is_parried and not k.aside and (k.drawing() or k.velocity.dot(target.global_position - k.global_position) > 0.0):
				n += 1
		n += ShotField.coming_from(self, target)
	return n


## A cut off one of its swings did something to you (Shot says so): it hit you...
func cut_landed(of_swing: int) -> void:
	if of_swing == swing:
		_touched = true


## ...or you sent it back.
func cut_parried(of_swing: int) -> void:
	if of_swing == swing:
		was_parried = true


# ---------------------------------------------------------------- your parry

## It's striking now with something a parry can meet: how long that leaves it down (seconds), else 0.
func parry_now() -> float:
	if strings != null:   # (its blow is for a friend: theirs to parry)
		return 0.0
	if move == null or _down or situation == &"dead":
		return 0.0
	var w := parry_window
	if w.for_punch and stage != Stage.RECOVER:
		if w.blow != null and not _landed.has(w.blow.shape):   # (its blow is about to fall: a punch meets it)
			return opens_after(move)
		if w.cut != null and not w.cut_sent:   # (its cut is about to leave the blade: a punch stops the swing)
			return opens_after(move)
	for s: StringName in _live:
		if not _landed.has(s) and FighterParryWindow.can_meet(_live[s] as HitDef):
			return opens_after(move)
	return 0.0


## How long your parry of `m` leaves it open, seconds.
func opens_after(m: MoveDef) -> float:
	return def.opens_for if def.opens_for > 0.0 and m.parry_down > 0.0 else m.parry_down


## You gave it the right answer (a parry, its cut sent back): it's open for `time` seconds, or, in a phase with a rally, it answers. Did it open?
func parry_lands(time: float) -> bool:
	if time > 0.0 and rally.takes(self):
		return false
	if time > 0.0 and pair != null and pair.parried(self, time):
		return false
	knock_down(time)
	return true


## You parried its blow (your fist, a perfect guard): it learns that you do (Habits).
func parried_by_you() -> void:
	if not was_parried:
		was_parried = true
		habits.answered("parries")


# ---------------------------------------------------------------- your hits

## Every hit from your side (Combat.strike builds it). Where it lands picks the body part
## (its multipliers, armour, a critical on a head); it wears down a breakable part, pushes
## posture (a melee hit while it's broken is the finisher), may make it flinch (its Feel's
## poise), and can start the next phase. A hazard or lava (hit.kind &"hazard") only hurts it:
## it doesn't count as you hitting it (no habits learnt, no noticing you, never a finisher).
func receive_hit(hit: HitInfo) -> HitResult:
	if strings != null:
		return strings.hit(hit)
	if guard.meets(hit):
		if situation == &"idle" or situation == &"home":
			notice()
		return guard.catches(hit)
	var r := _land_hit(hit)
	if def.opens_for > 0.0 and hit.has("sent well") and not _down and not health.is_dead:   # (a shot you sent back on time: the right answer too)
		_down_next = def.opens_for
	if not r.borne:
		hit_taken.emit(hit, r)
	return r


# What a hit does to it (receive_hit tells hit_taken after).
func _land_hit(hit: HitInfo) -> HitResult:
	var r := HitResult.new()
	if health.is_dead or not mover.lets_hit(self, hit):
		return r
	var yours := hit.kind != &"hazard" and hit.kind != &"condition"
	var part := part_at(hit.at)
	_weigh_damage(hit, part, yours, r)
	var ends_it := yours and not hit.soft and def.dies_to_hit(hit)
	if ends_it:
		r.damage = maxf(r.damage, health.health)
		r.crit = true
	var finisher := yours and posture != null and posture.is_broken and posture.finisher_mult > 0.0 and hit.has("melee")
	if posture != null and posture.is_broken:
		r.damage *= posture.finisher_mult if finisher else posture.broken_damage_mult
	if yours and is_open() and def.open_damage != 1.0 and not hit.has("guard hit"):   # (what your perfect guard itself does: a plain hit, not one into the opening it just made)
		r.damage *= def.open_damage
		r.crit = r.crit or def.open_damage > 1.0
	if yours:
		if situation == &"idle" or situation == &"home":
			notice()
		habits.hit_by(hit.tags)
	if def.rip_most > 0.0 and hit.has("rip"):
		r.damage = minf(r.damage, def.rip_most)
	if yours and not ends_it:
		guard.weigh(hit, r)
	if bears.is_valid() and bears.call(self, hit, r):   # (another one takes it: nothing happens to this one)
		return r
	if hit.has("spare"):   # (your parry: it opens it, it never kills it)
		r.damage = minf(r.damage, maxf(health.health - 0.01, 0.0))
	Fx.damage_number(hit.at, r.damage, r.crit)
	death.remember(hit)
	if feel != null:
		feel.hit_it(r.damage, hit.from_dir, yours and (hit.kind == &"punch" or hit.kind == &"hook") and hit.cut == null)
	r.killed = health.take_damage(r.damage, hit.at, r.crit)
	if r.damage > 0.0:
		hurt_at = Fx.now()
	if finisher:
		_finished()
	if yours and not hit.soft and hit.by is Player and hit.by == Players.local():
		(hit.by as Player).fight_feel.landed(self, hit, r)
	if r.killed:
		if ends_it and def.dies_to_heal > 0.0 and hit.by is Player:
			(hit.by as Player).healing.give(def.dies_to_heal, "close_kill")
	elif strings == null:
		_after_hit(hit, part, yours, finisher, r)
	return r


# What it costs it by where it lands and what it already has on it (a hazard's, a condition's: counted in your health).
func _weigh_damage(hit: HitInfo, part: BodyPart, yours: bool, r: HitResult) -> void:
	var mult := part.mult_for(hit.tags) if part != null else 1.0
	if part != null:
		r.crit = part.crit and hit.head_mult > 1.0
		r.armored = part.kind == BodyPart.Kind.ARMOUR or mult < 1.0
	elif not parts.any(func(p: BodyPart) -> bool: return p.crit):   # (no head of its own: this high up counts as one)
		r.crit = def.head_height > 0.0 and hit.at.y - global_position.y > def.head_height and hit.head_mult > 1.0
	r.damage = (hit.amount if yours else Combat.on_enemy(hit.amount)) * mult * (hit.head_mult if r.crit else 1.0)
	r.damage *= conditions.before_hit(hit)   # (a reaction it sets off: frozen + a slam shatters)
	var more := conditions.damage_taken_mult()
	r.extra = r.damage * (more - 1.0)
	r.damage *= more
	r.crit = r.crit or hit.crit   # (a reaction can make it one: a critical)
	if part != null and part.kind == BodyPart.Kind.WEAK and mult > 1.0:   # (a weak spot shows and sounds like one; its extra damage is its own multiplier)
		r.crit = true


# Your melee hit on it while its posture was broken.
func _finished() -> void:
	Fx.hitstop(posture.finisher_hitstop)
	Sfx.play("finisher", Combat.center(self))
	if target is Player:
		(target as Player).healing.finisher()
	finished.emit()


# It's still alive: pushed, burning, a part of it broken, knocked down, its posture, a flinch, its next phase.
func _after_hit(hit: HitInfo, part: BodyPart, yours: bool, finisher: bool, r: HitResult) -> void:
	if r.damage > 0.0 and not hit.soft:
		push.by_hit(hit, r)
	conditions.build_from(hit)
	if health.is_dead:   # (a reaction it set off finished it)
		return
	if finisher:
		posture.end_break()
	if part != null:
		part.wear(r.damage, hit.tags)
		if yours and not hit.soft and _can_be_knocked() and part.knocks(r.damage):
			knock_down(move.knock_down)
	var wears := hit.posture * (part.posture_mult if part != null else 1.0) * conditions.posture_taken_mult()
	if posture != null and not finisher:
		posture.push(wears, hit.tags)
	if feel != null and not _down and feel.flinches(wears) and situation != &"broken" and situation != &"dead" and situation != &"held" \
			and not (move != null and (move.hyper_armour or stage == Stage.STRIKE)):
		flinch()
	_check_phase()


## A plain hit, for what only knows its amount.
func take_hit(amount: float, at: Vector3) -> HitResult:
	return receive_hit(Combat.hit_info(&"hit", amount, at))


## The body part a hit at `at` lands on: the one it's inside (or within a hand's width of),
## the closest if several; null = the plain body.
func part_at(at: Vector3) -> BodyPart:
	var best: BodyPart = null
	var best_d := 0.2   # (a hit on the capsule's surface just outside a part's shape still counts)
	for p in parts:
		if p.is_broken:
			continue
		var d := p.distance_to(at)
		if d < best_d:
			best_d = d
			best = p
	return best


## What a hit at `at` lands on, for weapon effects (WeaponEffect.target): a weak spot (a weak
## body part there), an opening (broken, recovering after an attack, flinching, held).
func target_facts(at: Vector3) -> int:
	var facts := 0
	var p := part_at(at)
	if p != null and p.kind == BodyPart.Kind.WEAK:
		facts |= WeaponEffect.T_WEAK
	if situation == &"broken" or situation == &"flinch" or situation == &"held" or (situation == &"move" and stage == Stage.RECOVER):
		facts |= WeaponEffect.T_OPENING
	return facts


## Its weak spot as [centre, radius] (its first unbroken weak body part), for the threat reader
## ("aiming at its weak spot") and the debug view; empty = it has none.
func get_weak_spot() -> Array:
	for p in parts:
		if p.kind == BodyPart.Kind.WEAK and not p.is_broken:
			var s := p.spot()
			if not s.is_empty():
				return s
	return []


## What a shot that went through it shouldn't hit again: its body and every part's box (a
## piercing shot hits a fighter once).
func shot_skips() -> Array[RID]:
	var out: Array[RID] = [get_rid()]
	for bp: BodyPart in parts:
		if is_instance_valid(bp) and bp.box_rid().is_valid():
			out.append(bp.box_rid())
	return out


## Its body as weapons, lights and the UI ask any enemy for it (FighterBody has the words for each).
func get_hit_capsule() -> Array:
	return body.capsule()


func get_hit_capsules() -> Array:
	return body.capsules()


func hit_on_parts() -> bool:
	return body.hit_on_parts()


func top_y() -> float:
	return body.top_y()


func over_head() -> Vector3:
	return body.over_head()


func _on_part_broken(part: BodyPart) -> void:
	for id: StringName in part.removes_moves:
		blocked[id] = true
	if move != null and blocked.has(move.id):
		cancel_move()
		back_to_it()
	part_broken.emit(part)
	if part.drops_it > 0.0:
		fall_open(part.drops_it)


# ---------------------------------------------------------------- down, flinching, broken, held

## A heavy blow makes it flinch: it stops what it was doing for a moment (its "flinch"
## animation if it has one, else its Feel's flinch_time).
func flinch() -> void:
	cancel_move()
	if feel != null:
		feel.stop_twitch()
	_flinch_left = (feel.flinch_time if feel != null else 0.4) / maxf(pace(), 0.05)   # (chilled: it shakes it off slower)
	if has_animation(&"flinch"):
		_anim.speed_scale = pace()
		_anim.play(&"flinch")
		_flinch_left = _anim.get_animation(&"flinch").length / maxf(pace(), 0.01)
	_go(&"flinch")
	flinched.emit()


func _flinch_update(delta: float) -> void:
	hold(delta)
	_flinch_left -= delta
	if _flinch_left <= 0.0:
		_down = false
		stand_pose()
		_rest = def.rest_min / maxf(pace(), 0.05)
		back_to_it()


## Its body back to how it stands, or how it flies (a pose a cut move or a knock-down left it in).
func stand_pose() -> void:
	var pose := mover.pose() if has_animation(mover.pose()) else &"RESET"
	if has_animation(pose):
		_anim.speed_scale = 1.0
		_anim.play(pose)


## One of its animations plays by itself, over `time` seconds, and it isn't a move: what it does while a scene of its own plays. Its body
## needs them by these names:
##   WayIn (it comes in): in_stand, in_leap.
##   LastAct (it breaks the floor): end_limp, end_round, end_down.
##   Shed (it sheds its hide): end_limp.
func play_pose(id: StringName, time: float) -> void:
	if _anim == null or not has_animation(id):
		push_warning("%s has no animation \"%s\": it stands still there" % [title, id])
		return
	_anim.speed_scale = 1.0
	_anim.stop()
	_anim.play(id, -1, _anim.get_animation(id).length / maxf(time, 0.05))


## Whatever it was showing stops, and one of its animations plays through as it was made. How long that takes (seconds; 0: it has no such one).
func play_through(id: StringName) -> float:
	if _anim == null:
		return 0.0
	_anim.stop()
	if not has_animation(id):
		return 0.0
	_anim.speed_scale = 1.0
	_anim.play(id)
	return _anim.get_animation(id).length


## It stays exactly as it stands now.
func freeze_pose() -> void:
	if _anim != null:
		_anim.pause()


# Is it in the wind-up or the middle of a move a strong hit can drop it out of?
func _can_be_knocked() -> bool:
	return situation == &"move" and move != null and not legs.waits and move.knock_down > 0.0 and stage != Stage.RECOVER


## It drops and stays open for `time` seconds (its "down" animation holds its last pose), then gets
## up with its def's after_down move.
func knock_down(time: float) -> void:
	if situation == &"dead" or situation == &"broken" or situation == &"held" or time <= 0.0:
		return
	cancel_move()
	if feel != null:
		feel.stop_twitch()
	_down = true
	_flinch_left = time
	_open_for = time
	if _opening == &"":
		_opening = def.after_down
	if has_animation(&"down"):
		_anim.speed_scale = 1.0
		_anim.play(&"down")
	_go(&"flinch")
	if feel != null:
		feel.lies_open()
	knocked_down.emit(time)
	if def.opens_for > 0.0:
		guard.opened()


## It falls out of whatever held it up (a launch, a cord) and lies open for `time` seconds.
func fall_open(time: float) -> void:
	if situation == &"dead" or situation == &"broken":
		return
	conditions.end_throws()
	if situation == &"held" and conditions.acting():   # (still frozen: it stays that way, open enough)
		back_to_it()
	velocity = Vector3.ZERO
	knock_down(time)


## Knocked down, it gets up now, however long it had left.
func get_up() -> void:
	if _down:
		_flinch_left = 0.0


## Down or flinching, that lasts `time` more seconds at most.
func open_no_longer_than(time: float) -> void:
	_flinch_left = minf(_flinch_left, time)


## Is it knocked down now (your opening)?
func is_down() -> bool:
	return _down


## How much of its opening is left: 1 = it just fell open, 0 = it isn't open (any more).
func open_left() -> float:
	if not _down or health.is_dead:
		return 0.0
	return clampf(_flinch_left / maxf(_open_for, 0.01), 0.0, 1.0)


## Does it show you that it's open now (AttackColors: every boss and mini-boss, the same)?
func shows_open() -> bool:
	return AttackColors.LOOK.open_light and def.tier >= FighterDef.Tier.MINI_BOSS and open_left() > 0.0


## Open to you now: knocked down, or an attack of its own just ended (your chance).
func is_open() -> bool:
	return _down or (situation == &"move" and stage == Stage.RECOVER and move != null and move.is_attack())


func _on_posture_broke() -> void:
	_down = false
	if feel != null:
		feel.set_process(true)   # (its glow: Feel stops updating while there's nothing to show)
	cancel_move()
	Sfx.play("posture_break", Combat.center(self))
	_go(&"broken")
	posture_broke.emit()


func _on_posture_back() -> void:
	if situation == &"broken":
		_rest = def.rest_min / maxf(pace(), 0.05)
		back_to_it()


## A condition stopped it (frozen, thrown up): what it was doing is cut, it waits until the
## condition lets go (docs/conditions.md).
func condition_hold() -> void:
	if situation == &"dead" or situation == &"broken":
		return
	_down = false
	cancel_move()
	if feel != null:
		feel.stop_twitch()
	if situation != &"held":
		if _anim != null:
			_anim.speed_scale = 0.0
		_before_held = situation
	_go(&"held")
	held.emit()


func _held_update(delta: float) -> void:
	if push.leaves_floor(delta):   # (just thrown up: no snapping back down)
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		hold(delta)
	if not conditions.acting():
		return
	if _anim != null:
		_anim.speed_scale = pace()
	_rest = def.rest_min / pace()
	stand_pose()
	if _before_held == &"idle" or _before_held == &"home":   # (back to that, not into a fight it never started)
		_go(_before_held)
	else:
		back_to_it()


## A condition cut its wind-up (shocked, rattled): a flinch, unless the move can't be stopped or
## it's already past its tell. True if it cut one.
func condition_interrupt() -> bool:
	if move == null or situation != &"move" or legs.waits or move.hyper_armour or stage == Stage.STRIKE or stage == Stage.RECOVER:
		return false
	flinch()
	windup_cut.emit()
	return true


func _on_conditions_changed() -> void:
	if situation == &"move" and move != null:
		_anim.speed_scale = _move_rate()


# ---------------------------------------------------------------- its phases

func _check_phase() -> void:
	if arena != null and is_instance_valid(arena) and arena.lost:   # (you're dead: a burn or a late shot begins nothing any more)
		return
	while phase - 1 < def.phases.size() and not health.is_dead:
		var p := def.phases[phase - 1]
		if p == null:   # (an empty slot in its list: skipped, the phases after it still come)
			phase += 1
			continue
		if health.health > p.at_health * health.max_health:
			return
		if p.last_act != null and (not _has_place_for(phase + 1) or LastAct.begins(self, p)):
			return
		if p.sheds != null and Shed.begins(self, p):
			return
		enter_phase(p)


# Is there somewhere to fall into for that phase (PhaseDef.last_act)?
func _has_place_for(n: int) -> bool:
	return arena != null and is_instance_valid(arena) and arena.has_place(n)


# Nothing takes it under the mark of a phase that breaks the floor or sheds its hide before it has.
func _stops_at() -> float:
	if pair != null:
		return pair.stops_at(self)
	var p := def.phases[phase - 1] if phase - 1 < def.phases.size() else null
	return p.at_health * health.max_health if p != null and (p.last_act != null and _has_place_for(phase + 1) or p.sheds != null) else -INF


## The next phase starts now (its health mark was reached; practice and tests can call it).
func enter_phase(p: PhaseDef) -> void:
	phase += 1
	if p.sheds != null:   # (as it is once it has shed: at once if the shedding didn't play)
		Shed.settle(self)
	_change_moves(p)
	speed = maxf(p.speed, 0.1)   # (0 would freeze it for good)
	if p.title != "":
		title = p.title
	phase_at = Fx.now()
	answering = answering or p.answers_habits
	if p.music != null:
		_music = p.music
		Fighters.music_check()   # (fighting: its new track; not yet noticed you: notice() starts it)
	for e: String in p.events:
		phase_event.emit(e)
	if p.opening_move != &"":
		_open_with(p.opening_move)
	phase_changed.emit(phase)


func _change_moves(p: PhaseDef) -> void:
	for m in p.add_moves:
		if m != null:
			moves = moves.filter(func(old: MoveDef) -> bool: return old == m or old.id != m.id)   # (its own version of one it had)
			_learn(m)
			if not moves.has(m):
				moves.append(m)
	for id: StringName in p.remove_moves:   # (gone for good: not picked, and not as a follow-up, a reflex or an opening either)
		moves = moves.filter(func(m: MoveDef) -> bool: return m.id != id)
		_by_id.erase(id)


# The phase's opening move: now, or as soon as it can (it lies there broken; the 3-2-1, practice skipping ahead: once the fight starts).
func _open_with(id: StringName) -> void:
	if situation == &"broken" or not brain_on:
		_opening = id
		return
	cancel_move()
	if not force_move(id):
		_opening = id
		if situation == &"move":   # (cut off mid-move with nothing to start: back to fighting)
			_go(&"fight")


## Practice: straight to phase `n` (its health mark, its opening move and arena events, as if
## you'd got there). Returns the phase it's in after.
func skip_to_phase(n: int) -> int:
	n = clampi(n, 1, def.phases.size() + 1)
	while phase < n:
		var p := def.phases[phase - 1]
		if p == null:   # (an empty slot: skipped)
			phase += 1
			continue
		health.health = minf(health.health, p.at_health * health.max_health)
		enter_phase(p)
	return phase


## The health marks where its phases begin (0..1), in order.
func phase_marks() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in def.phases:
		if p != null:
			out.append(p.at_health)
	return out


# ---------------------------------------------------------------- out of the fight, dead

## Out of the fight for a while (LastAct, Shed, a Pair on its way out): as good as dead to everybody, nothing hits it, it does nothing by itself.
func steps_out() -> void:
	health.is_dead = true
	_down = false
	_down_next = 0.0
	_opening = &""
	velocity = Vector3.ZERO
	push.stop()   # (or it would slide on once it's back)
	_go_down()


## One tick of its way down, out of the fight: caught in the air it drops to `floor_y`, faster and faster. (Lower than that it stays.)
func drops_limp(floor_y: float, delta: float) -> void:
	velocity.y -= LIMP_FALL * delta
	global_position.y = maxf(global_position.y + velocity.y * delta, minf(global_position.y, floor_y))
	if global_position.y <= floor_y:
		velocity.y = 0.0


## Back in it.
func comes_back() -> void:
	health.is_dead = false
	body.be_there(true)
	_rest = def.rest_min
	back_to_it()
	Fighters.music_check()


# It does nothing any more, and nothing hits it.
func _go_down() -> void:
	Fighters.release(self)
	parry_window.goes_dark()
	flight = null
	conditions.clear()
	leave_spot()
	_end_strikes()
	move = null
	stage = Stage.NONE
	_go(&"dead")
	body.be_there(false)


func _die() -> void:
	if strings != null:
		strings.lets_go()
	_go_down()
	if music_now() != null:
		Fighters.music_check()   # (another one fighting with music keeps it; none: the place's music)
	if feel != null and feel.kill_moment and def.tier >= FighterDef.Tier.MINI_BOSS:   # (a normal one on a boss body dies plainly)
		Fx.finisher(Combat.center(self), self)
	died.emit()
	Fighters.events.died.emit(self)
	death.begin()


## (Brood) The one it came out of died: so does it.
func dies_with_mother() -> void:
	if strings == null and is_inside_tree() and not health.is_dead:   # (online, a friend's game runs it: that one says so)
		health.take_damage(health.health + 1.0, global_position)


# ---------------------------------------------------------------- where you are, and how it gets there

## How far off you are (along the ground; a flyer counts height).
func distance() -> float:
	return mover.distance(self, target.global_position)


## Which way you are, flat.
func flat_to_target() -> Vector3:
	var d := target.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else -global_basis.z


## Degrees between where it faces and you (0 = straight ahead, 180 = behind it).
func angle_to_target() -> float:
	if target == null:
		return 180.0
	var fwd := -global_basis.z
	fwd.y = 0.0
	return rad_to_deg(fwd.normalized().angle_to(flat_to_target()))


func target_alive() -> bool:
	if target == null:
		return false
	var you := target as Player
	if you != null:
		return you.health > 0.0
	var hp: Variant = target.get("health")
	return not (hp is float and float(hp) <= 0.0)


## Nothing of the level between its eyes and `who` (a wall, a floor, a ceiling): it can see them.
func sees(who: Node3D) -> bool:
	return FighterSenses.sees(self, who)


## One tick of its way to `goal`.
func walk(goal: Vector3, walk_speed: float, delta: float) -> void:
	mover.drive(self, goal, walk_speed * stride, minf(delta, _tick))


## One tick of staying where it is.
func hold(delta: float) -> void:
	mover.hold(self, minf(delta, _tick))


## The place `way` (flat) from where it stands or flies.
func from_itself(way: Vector3) -> Vector3:
	return Vector3(global_position.x, mover.level(self), global_position.z) + way


## How fast it goes at `base` m/s with you as fast as you are now (FighterDef.keeps_up), and what slows it.
func top_speed(base: float) -> float:
	return (base + gains(base)) * pace()


## How much faster than `base` (below 0: than it walks) that makes it, m/s.
func gains(base := -1.0) -> float:
	if def.keeps_up <= 0.0 or target == null or not is_instance_valid(target):
		return 0.0
	return maxf(Foresight.speed(target) - (base if base >= 0.0 else def.walk_speed), 0.0) * def.keeps_up


## How high over where it's going it keeps itself (a flyer), metres.
func flies_at() -> float:
	return mover.flies_at()


## In the air on a leap of its own (not one between two floors)?
func leaping() -> bool:
	return flight != null and not flight.to_floor


## Off the floor: launched, thrown, jumping (rip it out: what you tear out of it in the air is doubled).
func in_air() -> bool:
	if strings != null:
		return strings.flies
	return push.just_lifted() or flight != null or mover.airborne(self)   # (a flyer flying isn't: its mover says)


## The arena spot it leapt to is free again.
func leave_spot() -> void:
	if stands_on != null:
		stands_on.taken_by = null
		stands_on = null


## Puts it at `at`, standing still: what hits gave it (a push, a lift) is dropped too.
func place_at(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	push.stop()
	reset_physics_interpolation()
	if mover != null:
		mover.placed(self)
	home = at   # (placed: this is where it stands now)
	_home_set = true


## Something has hold of it (a cord reeling it in): helpless for up to `time` seconds.
func grabbed(time: float) -> void:
	if situation == &"dead" or situation == &"broken" or situation == &"held":
		return
	flinch()
	_flinch_left = time


# ---------------------------------------------------------------- what others ask

## Is it in a fight with you (has seen you, alive)?
func fighting() -> bool:
	return situation != &"idle" and situation != &"home" and situation != &"dead" and not health.is_dead


## Does it come when one of its pack notices you (Fighters.call_pack)?
func pack_answers() -> bool:
	return def.joins_pack


## Its fight music now: its phase's, else its group's, else its own (null: none). Fighters.music_check picks
## whose plays.
func music_now() -> AudioStream:
	if _music != null:
		return _music
	return group_music if group_music != null else def.music


# Its file changed (the Lab): a new health counts at once, the share it has left kept.
func _on_def_changed() -> void:
	if health == null or health.is_dead or is_equal_approx(health.max_health, def.max_health):
		return
	var share := health.health / maxf(health.max_health, 0.0001)
	health.max_health = def.max_health
	health.health = share * def.max_health


## Its parts with settings of their own: [name, part] for each it has. Each gets a tab in the Lab under this name ("NAME: feel"...: what the
## owner tuned is saved under it), and its sounds are made ahead (FighterWarmup). A new kind of part joins both by being listed here; what a
## part has inside with settings of its own (how its burst looks) it lists itself, in a lab_parts() of its own.
func lab_parts() -> Array:
	var out := []
	for entry: Array in [["feel", feel], ["posture", posture], ["reflexes", reflexes], ["movement", mover], ["cord", tether], ["gaze", gaze]]:
		_list_part(out, entry[0], entry[1])
	for l in find_children("*", "StateLight", false, false):   # (the light that says what it's doing: its colours)
		_list_part(out, "light", l)
	for t in find_children("*", "BladeTrail", true, false):   # (what its blade leaves in the air)
		_list_part(out, "swing trail", t)
	for b in find_children("*", "InnerBurst", false, false):   # (what bursts in it)
		_list_part(out, "burst", b)
	for h in find_children("*", "HatchedInside", false, false):   # (its own sack, sent back into it)
		_list_part(out, "hatched inside", h)
	for k in find_children("*", "KnockedOver", false, false):   # (you slide into it, and it goes flying)
		_list_part(out, "knocked over", k)
	for r in find_children("Rig", "Node3D", true, false):   # (a body that moves itself: its walk, its lights)
		if r.get_script() != null:
			_list_part(out, "body", r)
	_list_part(out, "doorway", get_node_or_null("Doorway") as Doorway)
	_list_part(out, "after death", AfterDeath.of(self))
	var skirts := find_children("*", "LegSkirt", true, false)   # (many legs in one: how they step)
	if not skirts.is_empty():
		_list_part(out, "legs", skirts[0])
	return out


static func _list_part(out: Array, called: String, part: Node) -> void:
	if part == null:
		return
	out.append([called, part])
	if part.has_method(&"lab_parts"):
		out.append_array(part.call(&"lab_parts"))


## For a part's own lab_parts(): how its burst looks, and that burst's sparks.
static func burst_parts(look: BurstLook, called: String, sparks_called: String) -> Array:
	if look == null:
		return []
	return [[called, look]] if look.sparks == null else [[called, look], [sparks_called, look.sparks]]


## (The Lab) What you can't see: how long until a dead one is taken away.
func lab_leaves_out() -> Array:
	return ["corpse_time"]
