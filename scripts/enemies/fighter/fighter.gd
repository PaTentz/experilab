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
##   HitShape  nodes anywhere under it: where its moves hit (named; HitDef.shape)
##   BodyPart  nodes anywhere under it: heads, weak spots, armour, parts that break
##   Tether    a cord to another fighter of its side (none = no cord)
##   Gaze      a light it looks for you with, and a beam that burns (none = it just sees)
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

signal move_started(id: StringName)
signal move_ended(id: StringName)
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
signal jumped_floors(to: Vector3)   ## it leapt to the floor you're on (FighterDef.jumps_floors)
signal thrown_up(speed: float)   ## something threw it up into the air this fast (m/s): a launch, a hit that lifts
signal hit_taken(hit: HitInfo, result: HitResult)   ## a hit landed on it, and what it did (the weapon test range reads it)

enum Stage { NONE, TELL, STRIKE, RECOVER }

## Lab > Enemies > All enemies > enemy_damage: every kit enemy's and boss's hits times this (all of them at once).
static var damage_scale := 1.0
## Lab > Enemies > All enemies > enemy_moved_by_hits: how far hits that push, lift or pull move kit enemies (times each hit's own numbers).
static var moved_scale := 1.0
## Lab > Enemies > All enemies > enemy_shove_fade: how fast a shove fades, m/s lost per second.
static var shove_fade := 14.0
## Lab > Enemies > All enemies > enemy_too_heavy: this heavy or heavier (weight times size), hits don't move it.
static var too_heavy := 3.0

var _shove := Vector3.ZERO   ## (the flat speed hits gave it, on top of its own movement; fades by itself)
var _lift_now := 0.0         ## (a hit's throw up, applied as it next moves)

## Seconds the body stays after it dies (then it's gone).
@export var corpse_time := 1.0
## How big it is (1 = as built in its scene): its body, its hit shapes and the parts you hit all
## grow with it, so its reach grows too. Its ranges (when it picks a move) stay as they are.
@export_range(0.25, 4.0, 0.05) var size := 1.0:
	set(v):
		size = v
		_apply_size()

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

var health: HealthComponent
var posture: Posture          ## (null: it never breaks)
var reflexes: Reflexes        ## (null: no reflexes)
var feel: FighterFeel         ## (null: no hit-stop, flash, flinches, entrance or death moment)
var tether: Tether            ## (null: no cord to another one)
var pair: Pair                ## (null: it fights alone; else the two of them are one boss, and the Pair says what each does)
var gaze: Gaze                ## (null: it sees like anyone; else it only finds you with its light)
var habits := Habits.new()    ## how you fight it
var parts: Array[BodyPart] = []
var target: Node3D            ## who it fights (you)
var situation := &"idle"      ## idle (hasn't seen you), fight, move (doing one), broken (posture), home (gave up: walking back), dead
var phase := 1                ## 1 = the first; FighterDef.phases bring the next ones
var speed := 1.0              ## its moves' animations and its walking, times this (phases)
var answering := false        ## its moves made for your habits come more (a phase or the def turns it on)
var move: MoveDef             ## the move it's doing, or null
var stage := Stage.NONE       ## where in that move it is
var rng := RandomNumberGenerator.new()
var cooling := {}             ## move id -> seconds before it may be used again
var blocked := {}             ## move id -> true: it can't do it any more (a broken part)
var moves: Array[MoveDef] = []   ## what it can pick from now (the def's, changed by phases)
var arena: FightArena          ## the arena it fights in (null: anywhere, no spots)
var floors := FighterFloors.Floors.new()   ## you on another floor: what it knows of the way
var ground := FighterGround.Ground.new()   ## where it's going between attacks (circling, hiding)
var patrol: FighterPatrol.Round   ## the round it walks while it hasn't noticed you (null: it stands there)
var spot: ArenaSpot            ## the spot the current move goes to (MoveDef.spot), or null

var _by_id := {}
var _anim: AnimationPlayer
var _mover: Mover
var _built := {}   ## its 3D children as built: node -> [position, scale] (size works from these)
var _shape: CollisionShape3D
var _hit_shapes := {}         ## name -> HitShape
var _live := {}               ## shape name -> HitDef (switched on now)
var _landed := {}             ## shape name -> when it hit you this time it's on (_clock)
var _clock := 0.0             ## (seconds it has been awake: HitDef.again_after)
var _rest := 0.0
const PICK_AGAIN := 0.15   ## a pick that found nothing: it looks again this many seconds later
var _step := Vector2.ZERO     ## (forward, right) metres per second with the swing
var _opening := &""           ## a phase's opening move, waiting for it to be free
var _music: AudioStream   ## the music of the phase it's in (null: its def's)
var to_the_end := false   ## it never gives up on you and walks home (an Encounter's fighters)
var group_music: AudioStream   ## its group's fight music (EnemyGroup.music: the encounter's, over its own; a phase's still wins)
var _flinch_left := 0.0
var _leap := {}               ## a leap in the air: from, to, t, time, height
var _on_spot: ArenaSpot       ## the spot it stands on (others leave it free)
var hurt_at := -100.0          ## when you last hurt it (seconds, Fx.now(): real time, frames in tests): small bars show for a while after
var phase_at := -100.0         ## when its last phase began (Fx.now()): its bar marks the moment
var title := ""                ## its name now (the def's, or a phase's new one)
var conditions: Conditions      ## burning, wet, frozen... on it now (built in _ready; docs/conditions.md)
var _reader: ThreatReader
var _hsm: LimboHSM
var _states := {}


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("fighters")
	if def == null:
		def = FighterDef.new()
	collision_layer = Layers.SOLID   # bullets, the grapple and the world all see it
	collision_mask = Layers.SOLID
	rng.randomize()
	for m in def.moves:
		if m != null:
			_by_id[m.id] = m
			_has_answers = _has_answers or m.answers != ""
			moves.append(m)
	answering = def.answers_habits
	habits.def = def
	title = def.title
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
	_anim = get_node_or_null("Moves") as AnimationPlayer
	if _anim != null:
		_anim.animation_finished.connect(_on_anim_done)
	_mover = get_node_or_null("Mover") as Mover
	if _mover == null:   # (none: a rooted one, it only falls)
		_mover = Mover.new()
		_mover.name = "Mover"
		add_child(_mover)
	_shape = get_node_or_null("Shape") as CollisionShape3D
	posture = get_node_or_null("Posture") as Posture
	if posture != null:
		posture.broke.connect(_on_posture_broke)
		posture.recovered.connect(_on_posture_back)
	reflexes = get_node_or_null("Reflexes") as Reflexes
	if reflexes != null:
		add_to_group(ThreatReader.WATCHERS)   # (the reader works out what you do only for what reads it)
	feel = get_node_or_null("Feel") as FighterFeel
	tether = get_node_or_null("Tether") as Tether
	gaze = get_node_or_null("Gaze") as Gaze
	_warm_shots()
	_warm_sounds()   # (after its feel and its cord: their sounds too, how it dies among them)
	BodyCutter.warm(self)   # (so a blade can cut it in two without a stutter)
	arena = FightArena.of(self)
	for n in find_children("*", "HitShape", true, false):
		_hit_shapes[StringName(n.name)] = n
	for n in find_children("*", "BodyPart", true, false):
		parts.append(n as BodyPart)
		(n as BodyPart).broken.connect(_on_part_broken)
	for n in get_children():   # (what size grows: its body and its shapes, as built)
		if n is Node3D:
			_built[n] = [(n as Node3D).position, (n as Node3D).scale]
	conditions = Conditions.new()
	conditions.name = "Conditions"
	add_child(conditions)
	conditions.changed.connect(_on_conditions_changed)
	_apply_size()
	_build_brain()
	conditions.look = ConditionLook.put_on(self)
	if not def.voices.is_empty():
		voice = def.voices[int(_voices.get(def, 0)) % def.voices.size()]
		_voices[def] = int(_voices.get(def, 0)) + 1
	if round_path != null and patrol == null:
		patrol = FighterPatrol.Round.new()
		patrol.path = round_path
	Fighters.join(self)   # (one list every system reads: Fighters)


func _enter_tree() -> void:
	if is_node_ready():   # (moved: it was taken out of the tree and put back)
		Fighters.join(self)


func _exit_tree() -> void:
	Fighters.leave(self)
	_be_solid()


var _let: Array[Player] = []   # (who runs through it: FighterDef.blocks_you off)


func _let_through() -> void:
	if def.blocks_you and not def.dash_through:
		if not _let.is_empty():
			_be_solid()
		return
	for p in Players.all():
		var through := not def.blocks_you or p.is_dashing() or (_let.has(p) and _inside_it(p))   # (solid again once you're out of it)
		if through and not _let.has(p):
			p.add_collision_exception_with(self)
			_let.append(p)
		elif not through and _let.has(p):
			p.remove_collision_exception_with(self)
			_let.erase(p)


# Is that player still standing in its body (a dash went through it)?
func _inside_it(p: Player) -> bool:
	var c := _shape.shape as CapsuleShape3D if _shape != null else null
	var off := p.global_position - global_position
	return c != null and absf(off.y) < c.height * size and Vector2(off.x, off.z).length() < (c.radius + 0.55) * size


func _be_solid() -> void:
	for p: Variant in _let:
		if is_instance_valid(p):
			(p as Player).remove_collision_exception_with(self)
	_let.clear()


func _build_brain() -> void:
	_hsm = LimboHSM.new()
	_hsm.name = "Brain"
	_hsm.update_mode = LimboHSM.MANUAL
	add_child(_hsm)
	_add_state(&"idle", func() -> void: pass, _idle_update)
	_add_state(&"fight", func() -> void: _think_in = 0.0, _fight_update)
	_add_state(&"move", func() -> void: pass, _move_update)
	_add_state(&"flinch", func() -> void: pass, _flinch_update)
	_add_state(&"broken", func() -> void: pass, func(d: float) -> void: _hold(d))
	_add_state(&"held", func() -> void: pass, _held_update)
	_add_state(&"home", func() -> void: pass, _home_update)
	_add_state(&"dead", func() -> void: velocity = Vector3.ZERO, func(_d: float) -> void: pass)
	for s: StringName in _states:
		_hsm.add_transition(_hsm.ANYSTATE, _states[s], s)
	_hsm.initial_state = _states[&"idle"]
	_hsm.initialize(self)
	_hsm.set_active(true)


func _add_state(id: StringName, on_enter: Callable, on_update: Callable) -> void:
	var s := LimboState.new().named(String(id)).call_on_enter(on_enter).call_on_update(on_update)
	_hsm.add_child(s)
	_states[id] = s


func _go(s: StringName) -> void:
	situation = s
	_hsm.dispatch(s)


func _physics_process(delta: float) -> void:
	if situation == &"dead":
		return
	_let_through()
	if _down_next > 0.0:   # (parried: after the swing's own tick is done)
		var t := _down_next
		_down_next = 0.0
		parry_lands(t)
	if not _home_set:   # (where it first stands: it walks back here when it gives up)
		home = global_position
		_home_set = true
	if _can_rest():
		_wake_in -= delta
		if _wake_in <= 0.0:
			awake = _awake_level()
			if awake == Awake.DOZING and patrol != null:   # (on its round: no jerks)
				awake = Awake.FULL
			_wake_in = SLEEP_LOOK if awake == Awake.ASLEEP else DOZE_STEP
		if awake == Awake.ASLEEP:
			return
		if awake == Awake.DOZING:   # (a few times a second, with the time since)
			_doze_t += delta
			if _doze_t < DOZE_STEP:
				return
			delta = _doze_t
			_doze_t = 0.0
	else:
		awake = Awake.FULL
		_doze_t = 0.0
	if target == null or not is_instance_valid(target):
		target = Players.nearest_target(global_position)
	if not cooling.is_empty():
		for id: StringName in cooling.keys():
			cooling[id] = maxf(float(cooling[id]) - delta, 0.0)
	if not conditions.acting() and (situation == &"fight" or situation == &"move" or situation == &"flinch" or situation == &"home"):
		condition_hold()   # (frozen while it was busy: it stops)
	if reflexes != null:
		reflexes.advance(delta)
	if posture != null:
		if not conditions.holds_posture():
			posture.tick(delta)
	if target != null and situation != &"idle":
		habits.watch(_dist(), Vector2(target.get("velocity").x, target.get("velocity").z).length() if target is CharacterBody3D else 0.0, delta)
	_since_attack = 0.0 if situation == &"move" and move != null and move.is_attack() else _since_attack + delta
	if (_has_answers or def.dash_habit_after > 0) and target != null:   # (it keeps an eye on you)
		_watch_your_dashes(LastDodge.of(target))
	_leave_guard(delta)
	_tick = delta
	_hsm.update(delta)
	if parry_lead > 0.0 and not _glinted and _parry_hit != null:
		_glint_check(delta)
	elif parry_lead > 0.0 and not _glinted and _swing_shot != null:
		_glint_swing()
	_edge_tick(delta)
	if _tow != Vector3.ZERO:   # (a cord has it: that way, whatever it was doing)
		velocity = _tow
		_tow = Vector3.ZERO
		_shove = Vector3.ZERO
		_lift_now = 0.0
		move_and_slide()
	elif not _leap.is_empty():
		_leap_tick(delta)
	else:
		_move_with_shove(delta)
		_look_for_crash()
	if _on_spot != null and _leap.is_empty() and global_position.distance_to(_on_spot.global_position) > 2.0:
		_on_spot.taken_by = null   # (it walked off)
		_on_spot = null
	_clock += delta
	for s: StringName in _live:
		_check_hit(s)


# Charging into a wall (MoveDef.wall_crash): down it goes.
func _look_for_crash() -> void:
	if move == null or move.wall_crash <= 0.0 or stage != Stage.STRIKE or _step.x <= 0.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if not c.get_collider() is CharacterBody3D and c.get_normal().dot(-global_basis.z) < -0.55:
			var how_long := move.wall_crash
			Sfx.play_def(move.crash_sound, global_position + Vector3.UP)
			crashed.emit()
			knock_down(how_long)
			_shove = c.get_normal() * 7.0   # (it rolls back off it)
			return


# ---------------------------------------------------------------- situations

func _idle_update(delta: float) -> void:
	if not brain_on or patrol == null or not FighterPatrol.walk(self, delta):
		_hold(delta)
	if not brain_on or target == null:
		return
	var d := _dist()
	if d > def.sight_range or _gives_up():   # (too far, or so far from its home it would give up at once)
		return
	if global_position.distance_to(target.global_position) <= def.hear_range:   # (this close it hears you, wall or not; a floor above counts as far as it is)
		notice()
		return
	if gaze != null and gaze.searches:   # (its light finds you, or nothing does: Gaze)
		return
	_look_in -= delta   # (looking costs a ray: 5 times a second is plenty)
	if _look_in <= 0.0:
		_look_in = 0.2
		if sees(target) and (patrol == null or FighterPatrol.in_view(self, target)):
			notice()


var _look_in := 0.0


# ---------------------------------------------------------------- how often its body moves

var _body_t := 0.0
var _body_n := 0

## Its body (a rig) asks this every tick: the seconds to move by now, or 0 = not this tick. Near you it's every
## tick; far off, or out of sight behind you, less often: with fifty of them that's most of what they cost.
func body_step(delta: float) -> float:
	_body_t += delta
	_body_n -= 1
	if _body_n > 0:
		return 0.0
	_body_n = 1
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var d := cam.global_position.distance_to(global_position)
		if d > 20.0 and (d > 50.0 or cam.is_position_behind(global_position)):
			_body_n = 2
		if situation == &"idle" and d > 25.0:
			_body_n = 3 if d < 60.0 else 8
	var t := _body_t
	_body_t = 0.0
	return t


# ---------------------------------------------------------------- awake levels, giving up

enum Awake { ASLEEP, DOZING, FULL }
const SLEEP_LOOK := 1.0   ## asleep, it looks again this often (seconds)
const DOZE_STEP := 0.2    ## dozing, it thinks this often (seconds)

var awake := Awake.FULL   ## how much it does now (not fighting, far from everyone: less; FighterDef sleep_beyond, dozing_beyond)
var home := Vector3.ZERO  ## where it stood (where it first stood, or was placed): it walks back here when it gives up
var _home_set := false
var _met := false   ## it has fought you before (its entrance move only the first time)
var _wake_in := -1.0
var _doze_t := 0.0


## Idle, standing still on the floor, nothing hitting or moving it: it may sleep or doze.
func _can_rest() -> bool:
	return situation == &"idle" and _leap.is_empty() and _shove == Vector3.ZERO and _lift_now == 0.0 \
		and _lift_t <= 0.0 and _live.is_empty() and not _mover.airborne(self)


func _awake_level() -> Awake:
	return FighterSenses.awake_level(self) as Awake


func _gives_up() -> bool:
	return FighterSenses.gives_up(self)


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
		_hold(delta)
		_go(&"idle")
		return
	_walk(home, def.walk_speed * pace(), delta)


const BEHIND_BLIND := 2.0   ## keeping behind you, something between you and it: it comes this close (metres) to see you again
var _waiting := false  ## it wanted to attack but others hold the tickets: it keeps back (Fighters)


## Where to step to keep its def's `spread` from the fighters near it (flat; zero when none is
## that close).
func _apart() -> Vector3:
	if def.spread <= 0.0:
		return Vector3.ZERO
	return Fighters.push_apart(self, def.spread)


## Is it attacking on a ticket now (in a move it started)? Fighters frees the ticket once not.
func holds_ticket() -> bool:
	return situation == &"move" and move != null


## How far ahead of you it runs (FighterDef.cuts_off): the way you're going, never through a wall it
## couldn't follow you through (flat; zero when you stand still).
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


## Does it come when one of its pack notices you (Fighters.call_pack)?
func pack_answers() -> bool:
	return def.joins_pack


## Nothing of the level between its eyes and `who` (a wall, a floor, a ceiling): it can see them.
func sees(who: Node3D) -> bool:
	return FighterSenses.sees(self, who)


# Where it wants to be now: behind you, or at you (ahead of you when you're that fast).
func _goal() -> Vector3:
	if def.stays_behind:
		return FighterGround.behind(self, def.keep_distance + (def.wait_distance if _waiting else 0.0) if ground.sees else BEHIND_BLIND) + _ahead()
	var p := FighterGround.ahead(self)
	return p if p != Vector3.INF else target.global_position + _ahead()


# ---------------------------------------------------------------- how often it thinks

## Lab > Enemies > All enemies > enemy_think_gap: in a fight, between its attacks, it works out where to go this often
## (seconds; a boss every tick). Meanwhile it goes on that way, turns to you and answers what you do every tick, and its
## next attack comes when it's due: only where it walks lags a little. 0 = every tick.
static var think_gap := 0.1

enum Mind { WALKS, PICKS, ANSWERS }   # what its last thought came to: it only walks, it's after its next move too, it answers you too
var _mind := Mind.WALKS
var _think_in := 0.0
var _unthought := 0.0   # (seconds since its last thought)
var _tick := 0.0        # (this tick's seconds: it speeds up by these, however long ago it thought)


# Not yet time to think again: on as it was. False (and nothing done): it thinks now.
func _between_thoughts(delta: float) -> bool:
	_think_in -= delta
	if think_gap <= 0.0 or _think_in <= 0.0 or def.tier == FighterDef.Tier.BOSS:
		return false
	var alive := _target_alive()
	if _mind != Mind.WALKS and alive and _rest - delta <= 0.0:   # (its next move is due)
		return false
	if not _mover.keep_going(self, delta):
		return false
	_unthought += delta
	if _mind != Mind.WALKS and alive:
		if _mind == Mind.ANSWERS and _answers_you(_dist(), delta):
			return true
		_rest -= delta
	return true


# One of its reflexes, if what you do calls for it.
func _answers_you(d: float, delta: float) -> bool:
	if reflexes == null:
		return false
	if _reader == null or not is_instance_valid(_reader):
		_reader = ThreatReader.find(get_tree())
	var bits := _reader.read(self) if _reader != null else 0
	var r := reflexes.tick(bits, d, delta, rng)
	if r != null:
		if not blocked.has(r.move) and _may_answer(r, d) and force_move(r.move):
			reflexed.emit(r.move)
			return true
		reflexes.give_back(r)   # (couldn't start: not counted against it)
	return false


func _fight_update(delta: float) -> void:
	if not brain_on or target == null:
		_hold(delta)
		return
	if _gives_up():
		give_up()
		return
	if _opening != &"":   # a new phase opens with its move as soon as it's free
		var o := _opening
		_opening = &""
		if force_move(o):
			return
	if _leap.has("floor"):   # (in the air between two floors)
		return
	_turn_to_target(def.turn_speed, delta)
	if pair != null and pair.leads(self, delta):
		return
	if _between_thoughts(delta):
		return
	_think_in = think_gap * (0.8 + 0.1 * (get_instance_id() % 5))   # (a little apart: not all on one tick)
	var since := delta + _unthought
	_unthought = 0.0
	_mind = Mind.WALKS
	if tether != null:   # (it keeps over the ones it's tied to, not at its distance from you)
		tether.fly(delta)
		return
	if FighterFloors.come(self, since):
		_mind = Mind.PICKS
		if not _leap.has("floor"):
			_look_for_move(_dist(), delta)
		return
	if def.hide_out_of_reach and FighterGround.out_of_reach(self, since):   # (you're too high up for it: out of your sight)
		FighterGround.hide(self, since)
		return
	var d := _dist()
	if def.stays_behind:
		_mind = Mind.PICKS
		FighterGround.sees_now(self, since)
		_walk(_goal() + _apart(), top_speed(def.walk_speed), delta)
		_look_for_move(d, delta)
		return
	_mind = Mind.ANSWERS
	var want := def.keep_distance + (def.wait_distance if _waiting else 0.0)   # (waiting its turn: further out)
	var apart := _apart()
	var goal := target.global_position + _ahead() - _flat_to_target() * want + apart   # (its place round you, apart from the others)
	var ahead := FighterGround.ahead(self) if d > want + 0.5 else Vector3.INF
	if ahead != Vector3.INF:
		_walk(ahead + apart, top_speed(def.walk_speed), delta)
	elif def.circle_speed > 0.0 and not FighterGround.sees_now(self, since):   # (it lost sight of you: it comes looking)
		_walk(FighterGround.look_for(self, since), top_speed(def.walk_speed), delta)
	elif d > want + 0.5 or (apart.length() > 0.3 and def.circle_speed <= 0.0):
		_walk(goal, top_speed(def.walk_speed), delta)
	elif d < def.keep_distance * 0.5 or (_waiting and d < want - 1.0):   # much too close (or waiting, too close): a step back
		_walk(global_position + _flat_to_target() * -2.0 + apart, top_speed(def.walk_speed) * 0.6, delta)
	elif def.circle_speed > 0.0:
		FighterGround.circle(self, want, apart, since)
	else:
		_hold(delta)
	if not _target_alive():
		return
	if _answers_you(d, delta):
		return
	_look_for_move(d, delta)


# Rested: its next move, if there's one it can do from here.
func _look_for_move(d: float, delta: float) -> void:
	if not _target_alive():
		return
	_rest -= delta
	if _rest <= 0.0 and _mover.settled(self):
		var back := _answer()
		if back != null and (not back.is_attack() or Fighters.take_ticket(self)) and start_move(back):
			return
		var m := MovePicker.pick(moves, &"fight", phase, d, angle_to_target(), cooling, rng, _blocked_now(), habits.current() if answering else {}, _free_spots() if _needs_spots() else {}, _when_it_lands if def.aims_ahead > 0.0 else Callable())
		if m == null:   # (nothing it can do from here: it looks again in a moment, not every tick)
			_rest = PICK_AGAIN
		if m != null and m.is_attack() and not Fighters.take_ticket(self):   # (others are attacking: it waits its turn)
			_waiting = true
			_rest = 0.25
			return
		_waiting = false
		if m != null:
			start_move(m)


# How near it comes while it winds up this move.
func _comes_to(m: MoveDef) -> float:
	return m.comes_to if m.comes_to > 0.0 else def.keep_distance


func _move_update(delta: float) -> void:
	if move != null and _anim != null:   # (its wind-up has a speed of its own: MoveDef.windup)
		_anim.speed_scale = _move_rate()
	if _planted:   # (it strikes the spot it meant to, wherever you go)
		if stage == Stage.TELL and move != null:
			_turn_to_target(move.track_tell, delta, _spot_meant)
		if _step.x > 0.0 and (move == null or move.step_stops_at <= 0.0 or _mover.distance(self, _spot_meant) > move.step_stops_at):
			var on := -global_basis.z * _step.x * attack_pace()
			velocity.x = on.x
			velocity.z = on.z
			_mover.fall(self, delta)
		else:
			_hold(delta)
		return
	match stage:
		Stage.TELL, Stage.NONE:
			if move != null and move.caught > 0.0 and FighterSenses.watched(self):   # (you turned round in time)
				Sfx.play_def(move.caught_sound, global_position + Vector3.UP)
				caught.emit()
				knock_down(move.caught)
				return
			_turn_to_target(move.track_tell if move != null else 0.0, delta, _faces_at(delta))
		Stage.STRIKE:
			_turn_to_target(move.track_strike if move != null else 0.0, delta, _faces_at(delta))
	if move != null and move.keeps_coming > 0.0 and stage == Stage.TELL and _leap.is_empty():   # (winding up on the run)
		var gap := _mover.distance(self, _aims_at()) - _comes_to(move)
		if gap > 0.0:   # (it slows down into its place, as fast as you run from it: not full on, full off)
			var away := maxf(_flat_to_target().dot(Vector3((target as CharacterBody3D).velocity.x, 0.0, (target as CharacterBody3D).velocity.z)), 0.0) if target is CharacterBody3D else 0.0
			_walk(_goal() + _apart(), minf(top_speed(def.walk_speed) * move.keeps_coming, away + gap * 10.0), delta)
		else:   # (no nearer than it fights from, or a high swing goes over you)
			_hold(delta)
		return
	if _step != Vector2.ZERO:
		if _step.x > 0.0 and move != null and move.step_stops_at > 0.0 and _mover.distance(self, _aims_at()) <= move.step_stops_at:
			_step.x = 0.0   # (near enough: it swings from there)
		var v := -global_basis.z * (_step.x if _step.x < def.walk_speed else top_speed(_step.x) / maxf(attack_pace(), 0.05)) + global_basis.x * _step.y
		velocity.x = v.x * attack_pace()
		velocity.z = v.z * attack_pace()
		_mover.fall(self, delta)
	else:
		_hold(delta)


# ---------------------------------------------------------------- moves

## Start a move now (the picker does this; reflexes, phases, practice and tests can too).
## False if it has no animation, it's dead or broken, or a broken part took it.
func start_move(m: MoveDef) -> bool:
	if m == null or situation == &"dead" or situation == &"broken" or situation == &"held" or blocked.has(m.id) \
			or _anim == null or not _anim.has_animation(m.id):
		return false
	var to: ArenaSpot = null
	if m.spot >= 0:
		to = arena.pick_spot(m.spot, global_position, m.spot_pick, self, rng, can_reach) if arena != null else null
		if to == null:
			return false
	spot = to
	_down = false
	rip_until = -100.0
	_glinted = false
	_edge_total = -1.0
	_edge_after = 0.0
	_parry_hit = null
	_swing += 1
	_swing_shot = m.volleys[0].shot if swings_a_cut(m) else null
	_swing_sent = false
	_gap_was = -1.0
	for h in m.hits:
		if h != null and h.tags.has("melee") and h.info(0.0, Vector3.ZERO, "").can_parry():
			_parry_hit = h
			break
	if m.is_attack():
		_patience_k = rng.randf_range(0.8, 1.2)
	_judge_dodge(_swing - 1)
	_guard_on = false
	if m.id == def.guard_move:   # (what it guards for is used up: one guard, then you have to cut it again)
		_unearned = 0
	_touched = false
	_was_parried = false
	_tries = 0
	for p in parts:
		p.forget_knocks()
	_leap.clear()
	_end_strikes()
	if move != null and move != m:
		move_ended.emit(move.id)
	_in_row = (_in_row if move != null else 0) + int(m.is_attack())   # (straight out of the last one: still the same string)
	move = m
	stage = Stage.NONE
	_step = Vector2.ZERO
	cooling[m.id] = m.cooldown
	if situation != &"move":
		_go(&"move")
	_planted = false
	winds_more = 1.0
	holds_back = false
	_tempo = _landing_tempo(m) if m.times_to_landing and target != null and is_instance_valid(target) else 1.0
	if _tempo <= 0.0:
		_tempo = 1.0
	_anim.stop()
	_anim.play(m.id)
	_anim.speed_scale = _move_rate()
	_anim.advance(0.0)   # (its first keys - the wind-up's tell() - fire now, not a tick late)
	move_started.emit(m.id)
	return true


## May it answer with this reflex now? One that waits its turn (ReflexDef.waits_turn) follows the
## rules of its own attacks: range, sight, cooldown, a ticket (its patience doesn't count: you
## gave it its moment).
func _may_answer(r: ReflexDef, d: float) -> bool:
	if not r.waits_turn:
		return true
	var m := _by_id.get(r.move) as MoveDef
	if not MovePicker.allowed(m, &"fight", phase, d, angle_to_target(), cooling, _blocked_now(false), _free_spots() if _needs_spots() else {}):
		return false
	return not m.is_attack() or Fighters.take_ticket(self)


## Start the move with this id (console, tests, reflexes, phase openings).
func force_move(id: StringName) -> bool:
	return start_move(_by_id.get(id) as MoveDef)


func move_names() -> Array:
	return _by_id.keys()


## Stop the move it's doing (no recovery: a break or a phase change cut it).
func cancel_move() -> void:
	_leap.clear()   # (cut off mid-leap: it falls from there)
	if move == null:
		return
	var was := move.id
	_guard_on = false
	_end_strikes()
	if _anim != null:
		_anim.stop()
	move = null
	stage = Stage.NONE
	_step = Vector2.ZERO
	Fighters.release(self)
	move_ended.emit(was)


## Nothing can come of the move it's doing: it drops it and goes on fighting.
func break_off() -> void:
	if move == null or situation != &"move":
		return
	cancel_move()
	_mover.leave(self)
	_rest = def.rest_min
	_go(&"fight" if brain_on else &"idle")


var asked_turn := -1000   ## the tick it last asked to attack, and the one it last got to (Fighters.take_ticket: taking turns)
var had_turn := -1000
var mother: Fighter   ## it came out of something this one threw (Brood); null = it came by itself
var voice := 1.0   ## the pitch of its sounds (FighterDef.voices)
static var _voices := {}   # (FighterDef -> how many came)


# Called by the move animations' method tracks:

## The wind-up starts: its sound, and it tracks you at the move's tell speed.
func tell() -> void:
	stage = Stage.TELL
	if move != null:
		if not move.hyper_armour and conditions != null and conditions.take_waiting_cut() != null:
			condition_interrupt.call_deferred()   # (rattled: the wind-up it was waiting for; cut after this animation key)
		Sfx.play_def(move.tell, global_position + Vector3.UP, 1.0, voice)
		if feel != null and move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE):
			feel.danger()


## It's striking now with something a parry can meet: how long that leaves it down (seconds), else 0.
func parry_now() -> float:
	if move == null or _down or situation == &"dead":
		return 0.0
	if _glinted and _parry_hit != null and stage != Stage.RECOVER and not _landed.has(_parry_hit.shape):   # (its blow is about to fall: a punch meets it)
		return opens_after(move)
	if _glinted and _swing_shot != null and not _swing_sent and stage != Stage.RECOVER:   # (its cut is about to leave the blade: a punch stops the swing)
		return opens_after(move)
	for s: StringName in _live:
		var h := _live[s] as HitDef
		if not _landed.has(s) and h.tags.has("melee") and h.info(0.0, Vector3.ZERO, "").can_parry():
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


## The move it just started goes as fast as it must for its blow to fall in `time` seconds.
func hurry_to(time: float) -> void:
	if move == null or _anim == null:
		return
	_tempo = maxf(_seconds(move, 0.0, acts_at(move.id)) / maxf(time, 0.05), 0.05)
	_anim.speed_scale = _move_rate()


## The hit shape `shape` is live: it hits you (once) while you're inside it.
func strike_on(shape: StringName) -> void:
	if move == null:
		return
	if stage != Stage.STRIKE:   # (the first shape of this swing: its sound)
		Sfx.play_def(move.swing, global_position + Vector3.UP, 1.0, voice)
	stage = Stage.STRIKE
	if _swing_shot != null:   # (the blade only sends it: what hurts is the cut that flies off it)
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


## It moves with the swing: `forward` metres per second ahead (negative: back) and `side`
## to its right (negative: left), until stop().
func step(forward: float, side := 0.0) -> void:
	_step = Vector2(forward, side)


## It steps aside at `speed` metres per second, to a random side (a dodge), until stop(). Not off an
## edge: a side with no floor is left for the other, on a narrow walkway it goes back instead.
func step_aside(speed: float) -> void:
	var side := speed if rng.randf() < 0.5 else -speed
	_step = Vector2.ZERO
	for way: Vector2 in [Vector2(0.0, side), Vector2(0.0, -side), Vector2(-speed, 0.0)]:
		if not _mover.walks() or FighterGround.floor_along(self, global_basis.x * way.y - global_basis.z * way.x):
			_step = way
			return


func stop() -> void:
	_step = Vector2.ZERO


## A blow you can parry is close (parry_lead seconds before it lands): from now a punch that reaches
## it parries it, and it glints (once a move).
func _glint_check(delta: float) -> void:
	if situation != &"move" or move == null or _down or stage == Stage.RECOVER or _anim == null or not _anim.has_animation(move.id):
		return
	var left := _seconds(move, _anim.current_animation_position, acts_at(move.id)) / maxf(_tempo, 0.01)
	var hs := _hit_shapes.get(_parry_hit.shape) as Node3D
	if not _leap.is_empty() and hs != null and target is Node3D and is_instance_valid(target):   # (flying at you: when it reaches you, not when it lands)
		var feet := (target as Node3D).global_position
		var at := hs.global_position
		var gap := at.distance_to(Vector3(feet.x, clampf(at.y, feet.y + 0.4, feet.y + 1.4), feet.z)) - _reach_of(hs) - 0.45   # (to your body: a capsule)
		if gap <= 0.0:
			left = 0.0
		elif _gap_was > 0.0 and delta > 0.0 and _gap_was > gap:
			left = minf(left, gap / ((_gap_was - gap) / delta) - delta)   # (a tick early: it's checked once a tick)
		_gap_was = gap
	if left > parry_lead:
		return
	_glinted = true
	if glint_on:
		Fighters.events.glint.emit(self, _hit_shapes.get(_parry_hit.shape, self) as Node3D, maxf(left, 0.0))


var _edge: EdgeLight        # (the light along the edge of what will hit you: made the first time it's needed)
var _edge_total := -1.0     # (seconds from the start of this wind-up to its glint; below 0: not measured yet)
var _edge_after := 0.0      # (seconds since it glinted or its cut left: the line goes)

## A blow you can parry winds up at you: the edge of what will hit you fills with light, from its root out, brighter as it goes, and is full as
## it glints (EdgeLight, AttackColors.edge_light). A cut off a swing: full as it leaves the blade (then the cut glints itself, as ever). Never on
## one you can only dodge (that one burns red), nor at anybody else.
func _edge_tick(delta: float) -> void:
	var grow := 0.0
	var bright := 0.0
	var cut := _swing_shot   # (the cut it will send off its blade: off a swing, or one cut from far)
	if cut == null and move != null and move.hits.is_empty() and not move.volleys.is_empty() and move.volleys[0] != null and move.volleys[0].shot != null \
			and move.volleys[0].shot.long > 0.0:
		cut = move.volleys[0].shot
	var on := AttackColors.LOOK.edge_light and glint_on and parry_lead > 0.0 and situation == &"move" and move != null and not _down \
		and (stage == Stage.TELL or stage == Stage.STRIKE) and (_parry_hit != null or cut != null and cut.flags & HitInfo.UNPARRYABLE == 0) \
		and move_flags() & (HitInfo.UNBLOCKABLE | HitInfo.UNPARRYABLE) == 0 and target is Node and (target as Node).is_in_group("player") \
		and _anim != null and _anim.has_animation(move.id)
	var shape: Node3D = null
	if on:
		shape = (_hit_shapes.get(_parry_hit.shape) if _parry_hit != null else (_hit_shapes.values()[0] if not _hit_shapes.is_empty() else null)) as Node3D
		on = shape != null
	if on:
		if _glinted or _swing_sent:
			_edge_after += delta
			grow = 1.0
			bright = 1.0 - _edge_after / EdgeLight.FADE
		else:
			var left := _seconds(move, _anim.current_animation_position, acts_at(move.id)) / maxf(_tempo, 0.01)
			if cut != null:   # (full as it leaves the blade, or as it glints if that comes first: you're close)
				left = minf(left, left + maxf(_dist() - 1.5, 0.0) / maxf(cut.speed * Shot.speed_scale, 1.0) - parry_lead)
			else:
				left -= parry_lead
			if _edge_total < 0.0:
				_edge_total = left
			if _edge_total > 0.05:
				grow = clampf(1.0 - left / _edge_total, 0.0, 1.0)
				bright = grow
	if bright <= 0.0 and _edge == null:
		return
	if _edge == null:
		_edge = EdgeLight.new()
		_edge.name = "EdgeLight"
		add_child(_edge)
	_edge.at = shape
	_edge.near = global_position + Vector3.UP * (1.0 * size)
	_edge.grow = grow
	_edge.bright = maxf(bright, 0.0)


## How far the light along its edge has come (0..1) and how bright it is (0..1): what the player sees of the wind-up of a blow they can parry.
func edge_light() -> Vector2:
	return Vector2(_edge.grow, _edge.bright) if _edge != null and _edge.visible else Vector2.ZERO


## About how far a hit shape reaches from its middle (its collision shape), metres.
static func _reach_of(hs: Node3D) -> float:
	var r := 0.0
	for c in hs.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var s := cs.shape
		var k := cs.global_basis.get_scale().x
		var own := 0.0
		if s is SphereShape3D:
			own = (s as SphereShape3D).radius
		elif s is BoxShape3D:
			own = (s as BoxShape3D).size.length() * 0.5
		elif s is CapsuleShape3D:
			own = (s as CapsuleShape3D).height * 0.5
		elif s is CylinderShape3D:
			own = Vector2((s as CylinderShape3D).radius, (s as CylinderShape3D).height * 0.5).length()
		r = maxf(r, (own + cs.position.length()) * k)
	return r


## The hit is over: your opening. It stops turning and moving.
func recover() -> void:
	stage = Stage.RECOVER
	_step = Vector2.ZERO
	_end_strikes()


## It fires the move's volley number `which` (0 = the first of its volleys) from the node at
## `from` (a hand, a mouth: a node under it; empty = its chest). The shots fly on their own.
func shoot(which := 0, from := NodePath("")) -> void:
	if move == null or which < 0 or which >= move.volleys.size() or move.volleys[which] == null:
		push_warning("%s: move %s shoots volley %d but has none there" % [name, move.id if move != null else &"-", which])
		return
	var most := move.volleys[which].most_coming
	if most > 0 and shots_coming() >= most:
		return
	_swing_sent = true
	var muzzle: Node3D = get_node_or_null(from) as Node3D if not from.is_empty() else null
	var at := muzzle.global_position if muzzle != null else _chest()
	Volley.start(move.volleys[which], self, muzzle, target, arena, at, -global_basis.z, get_parent())
	shot_fired.emit(move.volleys[which])
	if which == 0 and move.at_your_dash != null and answering and _target_alive():
		_cut_your_side(move.at_your_dash, muzzle, at)


const SIDE_LEAST := 3.0   ## a wall closer than this many metres on that side: you can't dash there, it doesn't cut there
const SIDE_WAIT := 0.08   ## the second cut leaves at least this long after the first (seconds): you see two

var _dashes_seen := -1    # (LastDodge.dashes)

func _watch_your_dashes(d: LastDodge) -> void:
	if d.dashes == _dashes_seen:
		return
	if _dashes_seen >= 0 and situation != &"idle":
		var to := (global_position - d.from) * Vector3(1, 0, 1)
		var far := d.went * Vector3(1, 0, 1)
		if to.length() > 0.5:
			habits.dashed(far.dot(to.normalized().cross(Vector3.UP)), far.length(), d.took)
	_dashes_seen = d.dashes


# You always dash to the same side: a second cut goes to where that dash would end, there as it ends.
func _cut_your_side(v: VolleyDef, muzzle: Node3D, at: Vector3) -> void:
	var side := habits.dash_side(def.dash_habit_after)
	if side.is_empty() or v.shot == null:
		return
	var to := Volley.lead(v, at, target)
	var off := (-to * Vector3(1, 0, 1)).normalized().cross(Vector3.UP) * float(side[0])
	var chest := target.global_position + Vector3.UP * 0.9
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + off, Layers.SOLID, [get_rid()]))
	if not wall.is_empty():
		off = off.normalized() * maxf((wall["position"] as Vector3).distance_to(chest) - 0.5, 0.0)
	if off.length() < SIDE_LEAST:
		return
	var pace_of := maxf(v.shot.speed * Shot.speed_scale, 1.0)
	var wait := clampf(float(side[1]) + (to.length() - (to + off).length()) / pace_of, SIDE_WAIT, 0.5)
	Volley.start(v, self, muzzle, target, arena, at, -global_basis.z, get_parent(), 0, {}, at + to + off, wait)


## How many of its shots are still on their way to you (not sent back, not past you).
func shots_coming() -> int:
	var n := 0
	if target != null and is_instance_valid(target):
		for s: Node in get_tree().get_nodes_in_group("shots"):
			var k := s as Shot
			if k != null and k.shooter == self and not k.is_parried and not k.aside and (k.drawing() or k.velocity.dot(target.global_position - k.global_position) > 0.0):
				n += 1
	return n


## From here on it doesn't follow you any more: it strikes the spot where you'd be when its blow falls, as things are now. Called by the move's animation; it's your
## moment to be somewhere else.
func plant() -> void:
	_planted = true
	_spot_meant = _aims_at()


var _planted := false
var _spot_meant := Vector3.ZERO


## Its move's floor stab number `which` (0 = the first): a line of them across where you'll be. Called by the move's animation.
func stab(which := 0) -> void:
	if move == null or which < 0 or which >= move.stabs.size():
		push_warning("%s: move %s stabs %d but has none there" % [name, move.id if move != null else &"-", which])
		return
	FloorStab.line(move.stabs[which], self, target, "%s %s" % [title.to_lower(), move_label(move)])


var _answered := -1       # (the last dodge of yours it answered, or let be: LastDodge.n)
var _has_answers := false
var rally := Rally.new()  ## (its rally with you: PhaseDef.rally)
var _in_row := 0          # (how many attacks it has done straight out of each other: FighterDef.longest_string)
var _tempo := 1.0         # (this move's own speed: MoveDef.times_to_landing)


# The move made for the last thing you did to get out of the way, if it has one, saw it, it fits now, and it feels like it. Each thing
# you do is answered or let be once.
func _answer() -> MoveDef:
	var g := _guard_wanted()
	if g != null:
		return g
	if not _has_answers or def.answer_chance <= 0.0 or not _target_alive():
		return null
	var d := LastDodge.of(target)
	if d.what == &"" or d.n == _answered or d.since() < def.answer_delay or d.since() > def.answer_within:
		return null
	for m in moves:
		if m == null or m.answers == "" or StringName(m.answers) != d.what or _anim == null or not _anim.has_animation(m.id):
			continue
		if not MovePicker.fits(m, &"fight", phase, _dist(), angle_to_target(), cooling, _blocked_now(false), {}):
			continue
		if m.answers == "slide" and target.get("sliding") != true:   # (you're up again: it would only hit the floor)
			continue
		if m.times_to_landing:
			var k := _landing_tempo(m)
			if k <= 0.0:   # (not yet, or too late: it looks again with its next one)
				continue
		_answered = d.n
		return m if rng.randf() < def.answer_chance else null
	return null


const TEMPO_LEAST := 0.6   ## a wind-up can be drawn out to this share of its speed, to fall as you land...
const TEMPO_MOST := 1.2    ## ...or hurried to this much

# How fast `m` has to go for its blow to fall as you land; 0 = it can't.
func _landing_tempo(m: MoveDef) -> float:
	var t := Foresight.lands_in(target)
	if t <= 0.0:
		return 0.0
	var k := _seconds(m, 0.0, acts_at(m.id)) / t
	return k if k >= TEMPO_LEAST and k <= TEMPO_MOST else 0.0


## A follow-up may start right here (the move's followups, at its followup_chance).
func chain() -> void:
	if move == null:
		return
	if def.longest_string > 0 and _in_row >= def.longest_string:   # (it has to stop, whatever you do now)
		return
	var back := _answer()
	if back != null:
		start_move.call_deferred(back)
		return
	if not _touched and not _was_parried and _tries < move.after_miss_times and move.after_miss != &"" and rng.randf() < move.after_miss_chance:
		var again := _by_id.get(move.after_miss) as MoveDef
		if again != null and _target_alive() and MovePicker.allowed(again, &"fight", phase, _dist(), angle_to_target(), {}, _blocked_now(false), {}):
			_try_again.call_deferred(again, _tries + 1)
			return
	if move.followups.is_empty() or rng.randf() >= move.followup_chance:
		return
	var next := MovePicker.pick_followup(move, _by_id, rng, _without_lines(blocked), habits.current() if answering else {})
	if next != null:   # (after the animation player is done with this tick: not from inside its own call)
		start_move.call_deferred(next)


func _try_again(m: MoveDef, tries: int) -> void:
	if start_move(m):
		_tries = tries


# ---------------------------------------------------------------- swings whose cut flies off the blade

var _swing := 0             # (counts its moves: a cut in the air knows which swing it came off)
var _swing_shot: ShotDef    # (this swing's blade doesn't hurt: this, flying off it, does)
var _swing_sent := false    # (it left the blade)


## Does this move swing (strike_on) and send a shot off the blade, with no hit of its own? Then only the shot hurts.
func swings_a_cut(m: MoveDef) -> bool:
	return m.hits.is_empty() and not m.volleys.is_empty() and m.volleys[0] != null and m.volleys[0].shot != null and calls_of(m.id).has(&"strike_on")


## Did this move's blow glint already?
func glinting() -> bool:
	return _glinted


## Which swing a shot leaving now comes off (Shot.swing); 0 = it isn't a swing's.
func swing_of(shot: ShotDef) -> int:
	return _swing if move != null and (shot == _swing_shot or shot.long > 0.0 and move.hits.is_empty()) else 0   # (a long one cut from far off too: it glints and is parried the same)


# Its cut will be on you within parry_lead seconds and hasn't left the blade yet: the blade glints. (Further off, the cut itself glints: Shot.)
func _glint_swing() -> void:
	if situation != &"move" or move == null or _down or _swing_sent or stage == Stage.RECOVER or _anim == null or not _target_alive() \
			or _swing_shot.flags & HitInfo.UNPARRYABLE:
		return
	var left := _seconds(move, _anim.current_animation_position, acts_at(move.id)) / maxf(_tempo, 0.01) \
		+ maxf(_dist() - 1.5, 0.0) / maxf(_swing_shot.speed * Shot.speed_scale, 1.0)
	if left > parry_lead or (move.volleys[0].most_coming > 0 and shots_coming() >= move.volleys[0].most_coming):
		return
	_glinted = true
	if glint_on:
		Fighters.events.glint.emit(self, _hit_shapes.values()[0] as Node3D if not _hit_shapes.is_empty() else self, maxf(left, 0.0))


## A cut off one of its swings did something to you (Shot says so): it hit you...
func cut_landed(swing: int) -> void:
	if swing == _swing:
		_touched = true


## ...or you sent it back.
func cut_parried(swing: int) -> void:
	if swing == _swing:
		_was_parried = true


## You parried its blow (your fist, a perfect guard): it learns that you do (Habits).
func parried_by_you() -> void:
	if not _was_parried:
		_was_parried = true
		habits.answered("parries")


# Its last attack is over and never touched you, though you were near: you dodged it.
func _judge_dodge(swing := _swing) -> void:
	if move != null and _struck and not _touched and not _was_parried and _target_alive() and _dist() < move.max_range + 6.0:
		habits.answered("dodges")
	if _struck and not _touched and not _was_parried:
		rally.missed(swing)
	_struck = false


func _on_anim_done(anim: StringName) -> void:
	if move == null or anim != move.id or situation == &"dead":
		return
	var done := move.id
	_judge_dodge()
	_end_strikes()
	move = null
	stage = Stage.NONE
	_step = Vector2.ZERO
	_rest = rng.randf_range(def.rest_min, maxf(def.rest_max, def.rest_min)) / pace()
	_go(&"fight" if brain_on else &"idle")
	Fighters.release(self)   # (its turn is over: the next one may attack)
	move_ended.emit(done)


func _end_strikes() -> void:
	_live.clear()
	_landed.clear()


## A wall (the level) between it and `p`: from its middle and from the hit shape, both blocked.
func _walled_off(hs: Node3D, p: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var to := p.global_position + Vector3.UP * 0.9
	var c := get_hit_capsule()
	return Combat.level_between(space, (c[0] + c[1]) * 0.5, to, p) and Combat.level_between(space, hs.global_position, to, p)


func _check_hit(shape: StringName) -> void:
	if not _hit_shapes.has(shape):
		return
	var hs := _hit_shapes[shape] as HitShape
	hs.show_zone()
	var hd := _live.get(shape) as HitDef
	if hd == null:
		return
	var again := _landed.has(shape)
	if again and (hd.again_after <= 0.0 or _clock - float(_landed[shape]) < hd.again_after):
		return
	for p: Node3D in hs.players_inside():
		if not p.has_method("receive_hit"):
			continue
		if _walled_off(hs, p):   # (inside its shape, but a wall between: no hit)
			continue
		_landed[shape] = _clock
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
			rally.missed(_swing)
		if _leap.has("free"):   # (it hit you: it bounces off instead of flying on through)
			FighterLeaps.bounce_off(self)
		var lost := hp_before - float(p.get("health"))
		if feel != null and lost > 0.0 and not again:
			feel.hit_you(lost)


# ---------------------------------------------------------------- being hit

# ---------------------------------------------------------------- its guard, and what your hits are worth

var _guard_on := false      # (its blade is up: guard_up..guard_down)
var _unearned := 0          # (hits of yours it didn't have to take, lately)
var _unearned_at := -100.0
var _unearned_blade := false   # (the last of them was a blade or a fist, not a shot)
var _sent_at := -100.0
var _deep_done := true      # (your cut into this opening landed)


## Its guard is up from here on. Called by its guard move's animation.
func guard_up() -> void:
	_guard_on = true


func guard_down() -> void:
	_guard_on = false


## Is its guard up now?
func guards() -> bool:
	return _guard_on and situation == &"move" and move != null and move.id == def.guard_move


# You keep hitting it without having earned it: its guard goes up.
func _guard_wanted() -> MoveDef:
	if def.guards_after <= 0 or _unearned < def.guards_after or _clock - _unearned_at > def.guards_within or not _target_alive():
		return null
	var m := _by_id.get(def.guard_move) as MoveDef
	if _unearned_blade and not _coming_at_it() and _clock - _unearned_at > JUST_CUT:   # (nobody is attacking it)
		return null
	if m == null or blocked.has(m.id) or _dist() > (def.guards_near if _unearned_blade else m.max_range) or _anim == null or not _anim.has_animation(m.id):
		return null
	return m


const JUST_CUT := 0.5   ## your cut counts as you attacking it for this long, seconds
var _calm := 0.0        # (how long you haven't come at its raised blade)

# Does it see you coming at it with a blade: running or dashing at it, swinging? (Seen from outside, like everything it reads.)
func _coming_at_it() -> bool:
	if not target is Player:
		return true
	var reader := ThreatReader.find(get_tree())
	return reader == null or reader.read(self) & (ThreatReader.CLOSING | ThreatReader.DASH | ThreatReader.SWING) != 0


# You stepped back from its raised blade, or you just stand there: it drops it and comes for you.
func _leave_guard(delta: float) -> void:
	if not guards() or not _unearned_blade:
		_calm = 0.0
		return
	_calm = 0.0 if _coming_at_it() else _calm + delta
	if _dist() <= def.guards_near + 1.5 and _calm < def.guard_patience:
		return
	cancel_move()
	_rest = 0.0
	_go(&"fight" if brain_on else &"idle")


# Does its guard meet this? Blades, fists and shots from in front; not a blast, not a slam from above, not what you send back.
func _guard_meets(hit: HitInfo) -> bool:
	if not guards() or hit.soft or hit.kind == &"hazard" or hit.kind == &"condition" or hit.kind == &"parry":
		return false
	for t: String in ["explosive", "slam", "spare", "rip", "parry"]:
		if hit.has(t):
			return false
	var to := -hit.from_dir
	if hit.has("melee") and hit.by is Node3D:
		to = (hit.by as Node3D).global_position - global_position
	to.y = 0.0
	return to.length() < 0.1 or to.normalized().dot(-global_basis.z) > -0.1


# Caught on its blade: nothing lands. A blade gets a swing back, a shot comes back.
func _catch_on_guard(hit: HitInfo) -> HitResult:
	var r := HitResult.new()
	r.armored = true
	r.warded = true
	_unearned = 0
	var way := ((target as Node3D).global_position + Vector3.UP * 1.2 - hit.at).normalized() if target is Node3D else -global_basis.z
	Fx.impact(hit.at, Color(1.0, 0.95, 0.85), 1.8)
	Fx.spray(Fx.parry_sparks, hit.at, way, [Color.WHITE, Color(1.0, 0.8, 0.45)], 1.0, 22)
	Sfx.play("sword_clang", hit.at)
	if hit.has("melee"):
		var m := _by_id.get(def.guard_answer) as MoveDef
		_guard_on = false
		if m != null:
			start_move.call_deferred(m)
	elif def.guard_sends != null and _clock - _sent_at > 0.1 and target != null and is_instance_valid(target):
		_sent_at = _clock
		Volley.start(def.guard_sends, self, null, target, arena, hit.at + way * 0.4, way, get_parent())
	guarded.emit(hit)
	return r


## Would it knock your hook away now? (Grapple asks: its aim help doesn't go for it then, and shows no catch on it.)
func would_parry_hook() -> bool:
	return def.parries_hook and not _earned_now() and not health.is_dead


## Your hook is there: it knocks it away (true), or the hook catches (false).
func parry_hook(at: Vector3) -> bool:
	if not would_parry_hook():
		return false
	if situation == &"idle" or situation == &"home":
		notice()
	var way := (target.global_position + Vector3.UP * 1.2 - at).normalized() if target != null and is_instance_valid(target) else -global_basis.z
	Fx.impact(at, Color(1.0, 0.95, 0.85), 1.6)
	Fx.spray(Fx.parry_sparks, at, way, [Color.WHITE, Color(1.0, 0.8, 0.45)], 1.0, 18)
	Sfx.play("sword_clang", at)
	var rig := get_node_or_null("Body/Rig")
	if rig != null and rig.has_method("swat") and stage != Stage.STRIKE:   # (in the middle of a swing, the swing does it)
		rig.call("swat", at)
	hook_parried.emit(at)
	return true


# You gave its attack the right answer and it lies open: a parry, or a shot of its own sent back on time (a dodge only saves you).
func _earned_now() -> bool:
	return _down or situation == &"broken" or situation == &"held"


# What a hit of yours is worth now: deep into an opening you earned, else a scratch (FighterDef: only the right answer hurts it).
func _weigh(hit: HitInfo, r: HitResult) -> void:
	if hit.soft or hit.has("spare") or hit.kind == &"parry" or hit.has("parry"):
		return
	if _earned_now() and not (_down and _deep_done):
		if _down and def.deep_cut > 0.0 and (hit.has("melee") or hit.has("rip")):
			_deep_done = true
			r.damage = maxf(r.damage, def.deep_cut)
			r.crit = true
			r.heals = def.deep_cut_heals
			_flinch_left = minf(_flinch_left, 0.35)   # (it's on its feet again)
			cut_deep.emit(hit)
		return
	if def.unearned_damage < 1.0:
		r.damage *= def.unearned_damage
		r.scratch = def.scratches_dont_heal
		r.armored = true
		r.crit = false
	if _clock - _unearned_at > def.guards_within:
		_unearned = 0
	if _clock - _unearned_at > 0.15:   # (a burst of shots, a shotgun's pellets: one)
		if pair != null:
			pair.scratched(self)
		_unearned += 1
		_unearned_at = _clock
		_unearned_blade = hit.has("melee")


# It's open: what it has in the air is gone, so this moment is yours.
func _open_up() -> void:
	_deep_done = false
	_unearned = 0
	for s: Node in get_tree().get_nodes_in_group("shots"):
		if (s as Shot).shooter == self and not (s as Shot).is_parried:
			(s as Shot).absorb()
	for s: Node in get_tree().get_nodes_in_group("floor_stabs"):
		if (s as FloorStab).shooter == self:
			s.queue_free()
	for s: Node in get_tree().get_nodes_in_group("cut_slits"):
		if (s as CutSlit).shooter == self:
			(s as CutSlit).put_out()
	opened.emit()


## Every hit from your side (Combat.strike builds it). Where it lands picks the body part
## (its multipliers, armour, a critical on a head); it wears down a breakable part, pushes
## posture (a melee hit while it's broken is the finisher), may make it flinch (its Feel's
## poise), and can start the next phase. A hazard or lava (hit.kind &"hazard") only hurts it:
## it doesn't count as you hitting it (no habits learnt, no noticing you, never a finisher).
func receive_hit(hit: HitInfo) -> HitResult:
	if _guard_meets(hit):
		if situation == &"idle" or situation == &"home":
			notice()
		return _catch_on_guard(hit)
	var r := _land_hit(hit)
	if def.opens_for > 0.0 and hit.has("sent well") and not _down and not health.is_dead:   # (a shot you sent back on time: the right answer too)
		_down_next = def.opens_for
	if r != null:
		hit_taken.emit(hit, r)
	return r


## What a hit does to it (receive_hit tells hit_taken after).
func _land_hit(hit: HitInfo) -> HitResult:
	var yours := hit.kind != &"hazard" and hit.kind != &"condition"
	var r := HitResult.new()
	if health.is_dead or not _mover.lets_hit(self, hit):
		return r
	var part := part_at(hit.at)
	var mult := part.mult_for(hit.tags) if part != null else 1.0
	if part != null:
		r.crit = part.crit and hit.head_mult > 1.0
		r.armored = part.kind == BodyPart.Kind.ARMOUR or mult < 1.0
	elif not _has_crit_part():
		r.crit = def.head_height > 0.0 and hit.at.y - global_position.y > def.head_height and hit.head_mult > 1.0
	r.damage = (hit.amount if yours else Combat.on_enemy(hit.amount)) * mult * (hit.head_mult if r.crit else 1.0)   # (a hazard's, a condition's: counted in your health)
	r.damage *= conditions.before_hit(hit)   # (a reaction it sets off: frozen + a slam shatters)
	var more := conditions.damage_taken_mult()
	r.extra = r.damage * (more - 1.0)
	r.damage *= more
	r.crit = r.crit or hit.crit   # (a reaction can make it one: a critical)
	if part != null and part.kind == BodyPart.Kind.WEAK and mult > 1.0:   # (a weak spot shows and sounds like one; its extra damage is its own multiplier)
		r.crit = true
	var ends_it := yours and not hit.soft and def.dies_to_hit(hit)
	if ends_it:
		r.damage = maxf(r.damage, health.health)
		r.crit = true
	var finisher := false
	if posture != null and posture.is_broken:
		finisher = yours and posture.finisher_mult > 0.0 and hit.has("melee")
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
		_weigh(hit, r)
	if hit.has("spare"):   # (your parry: it opens it, it never kills it)
		r.damage = minf(r.damage, maxf(health.health - 0.01, 0.0))
	Fx.damage_number(hit.at, r.damage, r.crit)
	_hit_way = hit.from_dir
	_cut = hit.cut
	_thrown = hit.throws * (feel.kill_look().punch.hook_punch_mult if feel != null and hit.has("hook punch") else 1.0)
	_blasted = hit.has("explosive") and not hit.soft
	_hit_at = hit.at
	if feel != null:
		feel.hit_it(r.damage, hit.from_dir)
	r.killed = health.take_damage(r.damage, hit.at, r.crit)
	if r.damage > 0.0:
		hurt_at = Fx.now()
	if finisher:
		Fx.hitstop(posture.finisher_hitstop)
		Sfx.play("finisher", Combat.center(self))
		if target is Player:
			(target as Player).healing.finisher()
		finished.emit()
	if yours and not hit.soft and hit.by is Player and hit.by == Players.local():
		(hit.by as Player).fight_feel.landed(self, hit, r)
	if r.killed:
		if ends_it and def.dies_to_heal > 0.0 and hit.by is Player:
			(hit.by as Player).healing.give(def.dies_to_heal, "close_kill")
		return r
	if r.damage > 0.0 and not hit.soft:
		move_by(hit, r)
	conditions.build_from(hit)
	if health.is_dead:   # (a reaction it set off finished it)
		return r
	if finisher:
		posture.end_break()
	if part != null:
		part.wear(r.damage, hit.tags)
		if yours and not hit.soft and _can_be_knocked() and part.knocks(r.damage):
			knock_down(move.knock_down)
	var push := hit.posture * (part.posture_mult if part != null else 1.0) * conditions.posture_taken_mult()
	if posture != null and not finisher:
		posture.push(push, hit.tags)
	if feel != null and not _down and feel.flinches(push) and situation != &"broken" and situation != &"dead" and situation != &"held" \
			and not (move != null and (move.hyper_armour or stage == Stage.STRIKE)):
		flinch()
	_check_phase()
	return r


## The old way in (anything that calls take_hit directly): one plain hit.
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
	var f := 0
	var p := part_at(at)
	if p != null and p.kind == BodyPart.Kind.WEAK:
		f |= WeaponEffect.T_WEAK
	if situation == &"broken" or situation == &"flinch" or situation == &"held" or (situation == &"move" and stage == Stage.RECOVER):
		f |= WeaponEffect.T_OPENING
	return f


## Its weak spot as [centre, radius] (its first unbroken weak body part), for the threat reader
## ("aiming at its weak spot") and the debug view; empty = it has none.
func get_weak_spot() -> Array:
	for p in parts:
		if p.kind == BodyPart.Kind.WEAK and not p.is_broken:
			var s := p.spot()
			if not s.is_empty():
				return s
	return []


func _has_crit_part() -> bool:
	return parts.any(func(p: BodyPart) -> bool: return p.crit)


func _on_part_broken(part: BodyPart) -> void:
	for id: StringName in part.removes_moves:
		blocked[id] = true
	if move != null and blocked.has(move.id):
		cancel_move()
		_go(&"fight" if brain_on else &"idle")
	part_broken.emit(part)
	if part.drops_it > 0.0:
		fall_open(part.drops_it)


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
		_go(&"fight" if brain_on else &"idle")


func _check_phase() -> void:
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


## Out of the fight for a while (LastAct): as good as dead to everybody, nothing hits it, it does nothing by itself.
func steps_out() -> void:
	health.is_dead = true
	_down = false
	_down_next = 0.0
	_opening = &""
	_go_down()


## Back in it.
func comes_back() -> void:
	health.is_dead = false
	if _shape != null:
		_shape.set_deferred("disabled", false)
	for p in parts:
		if not p.is_broken:
			p.set_shootable(true)
	_rest = def.rest_min
	_go(&"fight" if brain_on else &"idle")
	Fighters.music_check()


## The next phase starts now (its health mark was reached; practice and tests can call it).
func enter_phase(p: PhaseDef) -> void:
	phase += 1
	if p.sheds != null:   # (as it is once it has shed: at once if the shedding didn't play)
		Shed.settle(self)
	for m in p.add_moves:
		if m != null:
			moves = moves.filter(func(old: MoveDef) -> bool: return old == m or old.id != m.id)   # (its own version of one it had)
			_by_id[m.id] = m
			_has_answers = _has_answers or m.answers != ""
			if not moves.has(m):
				moves.append(m)
	for id: StringName in p.remove_moves:   # (gone for good: not picked, and not as a follow-up, a reflex or an opening either)
		moves = moves.filter(func(m: MoveDef) -> bool: return m.id != id)
		_by_id.erase(id)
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
		if situation == &"broken":
			_opening = p.opening_move   # (after it gets back up)
		elif not brain_on:   # (the 3-2-1, practice skipping ahead: it opens once the fight starts)
			_opening = p.opening_move
		else:
			cancel_move()
			if not force_move(p.opening_move):
				_opening = p.opening_move
				if situation == &"move":   # (cut off mid-move with nothing to start: back to fighting)
					_go(&"fight")
	phase_changed.emit(phase)


## What a shot that went through it shouldn't hit again: its body and every part's box (a
## piercing shot hits a fighter once).
func shot_skips() -> Array[RID]:
	var out: Array[RID] = [get_rid()]
	for bp: BodyPart in parts:
		if is_instance_valid(bp) and bp.box_rid().is_valid():
			out.append(bp.box_rid())
	return out


## What it can't pick right now: its broken parts' moves; while a wall hides you, the moves that
## need to see you; the ones that don't reach as high as you are; and, with `patient`, the ones
## it still waits with (MoveDef.patience).
func _blocked_now(patient := true) -> Dictionary:
	return _without_lines(_blocked_before(patient))


# One burning line at a time (ShotDef.slit): while one of its own isn't a scar yet, it doesn't do a move that cuts another.
func _without_lines(no: Dictionary) -> Dictionary:
	if not get_tree().get_nodes_in_group("cut_slits").any(func(s: Node) -> bool: return (s as CutSlit).shooter == self):
		return no
	var out := no.duplicate()
	for m in def.moves:
		if m != null and m.volleys.any(func(v: VolleyDef) -> bool: return v != null and v.shot != null and v.shot.slit != null and v.shot.slit.on):
			out[m.id] = true
	return out


func _blocked_before(patient: bool) -> Dictionary:
	if target == null or not is_instance_valid(target):
		return blocked
	var out := blocked
	var hidden := not sees(target)
	var rise := target.global_position.y - global_position.y
	var seen := moves.any(func(m: MoveDef) -> bool: return m != null and m.only_unseen) and FighterSenses.watched(self)
	for m in moves:
		if m != null and ((hidden and m.needs_sight) or (m.needs_way and not FighterGround.way_clear(self, _aim_of(m, _seconds(m, 0.0, acts_at(m.id))) if def.aims_ahead > 0.0 else Vector3.INF)) or (seen and m.only_unseen) or (m.max_rise > 0.0 and rise > m.max_rise) \
				or (patient and m.patience > 0.0 and _since_attack < m.patience * _patience_k)):
			if is_same(out, blocked):
				out = blocked.duplicate()
			out[m.id] = true
	return out


var _since_attack := 0.0   # (seconds since its last attack ended: MoveDef.patience)
var _patience_k := 1.0     # (a little more or less patient each time)
var _touched := false      # (this move's hit reached you, dodged or guarded too: MoveDef.after_miss)
var _tries := 0            # (how many misses in a row led to this move: MoveDef.after_miss_times)
var _struck := false       # (this move's blow has fallen)
var _was_parried := false  # (you parried this move)
var _cut: BladeCut   # (the cut your last hit made, null = not a blade: killed by it, it comes apart along it)
var _thrown := Vector3.ZERO   # (your last hit was a fist: killed by it, it flies off whole this way; zero = it wasn't)
var _blasted := false   # (your last hit was an explosion: killed by it, it burns away whole)
var _hit_at := Vector3.ZERO   # (where your last hit landed: the fire starts there)
var _hit_way := Vector3.ZERO   # (which way your last hit travelled: its pieces fly that way)


## Its chest (where a shot comes from when a move names no node).
func _chest() -> Vector3:
	var c := get_hit_capsule()
	return (c[0] as Vector3).lerp(c[1], 0.8)


## [segment start, segment end, radius]: where your hits land (its Shape capsule).
const OVER_HEAD := 0.2       ## metres between what you see of its body and what hangs over it...
const OVER_HEAD_FAR := 0.03  ## ...at least this share of how far away it is (far off, so it never touches)
var _over := 0.0             ## how far over its middle that is now, evened out (its legs move, the bar shouldn't jump)
var _over_at := -1.0
var _seen: Array[MeshInstance3D] = []   ## the meshes of its body

## The top of its hit shape right now (world height).
func top_y() -> float:
	var c := get_hit_capsule()
	return maxf((c[0] as Vector3).y, (c[1] as Vector3).y) + float(c[2])


## Where its small bar, the rings of what's building on it and their names hang: just over its body AS YOU
## SEE IT. "Up" is up on your screen: something flying over you would otherwise carry them across its
## middle. Standing so close that its top is off the screen, they stay at the screen's upper edge.
func over_head() -> Vector3:
	var mid := Vector3(global_position.x, _shape.global_position.y if _shape != null else global_position.y + 1.0, global_position.z)
	var cam := get_viewport().get_camera_3d()
	var plain := Vector3(mid.x, top_y() + OVER_HEAD, mid.z)
	if cam == null:
		return plain
	var to_cam := cam.global_transform.affine_inverse()
	var m := to_cam * mid
	var away := -m.z
	if away < 0.3:   # (beside or behind you)
		return plain
	if _seen.is_empty():
		for n in (get_node("Body").find_children("*", "MeshInstance3D", true, false) if has_node("Body") else []):
			_seen.append(n as MeshInstance3D)
	var top := -INF   # (how high on the screen: height over distance)
	for n in _seen:
		if not is_instance_valid(n) or n.mesh == null or not n.is_visible_in_tree():
			continue
		var box := n.mesh.get_aabb()
		var xf := to_cam * n.global_transform
		for i in 8:
			var p := xf * box.get_endpoint(i)
			if -p.z > away * 0.5:
				top = maxf(top, p.y / -p.z)
	if top == -INF:   # (nothing of it to see)
		return plain
	var over := top * away - m.y
	var now := Fx.now()
	var dt := now - _over_at
	if dt > 0.0:
		_over = over if _over_at < 0.0 or dt > 0.25 else lerpf(_over, over, 1.0 - exp(-14.0 * dt))
		_over_at = now
	var up := _over + maxf(OVER_HEAD, OVER_HEAD_FAR * away)
	var edge := tan(deg_to_rad(cam.fov) * 0.5) * 0.95 * away   # (the screen's upper edge at its distance)
	if m.y < edge:
		up = minf(up, edge - m.y)
	return mid + cam.global_basis.y * up


func get_hit_capsule() -> Array:
	if hit_on_parts():   # (where its body is: from its lowest part to its highest)
		return _body_capsule()
	return _standing_capsule()


## Do your hits land on its body parts (FighterDef.hits_on_parts)?
func hit_on_parts() -> bool:
	return def != null and def.hits_on_parts and not parts.is_empty() and (health == null or not health.is_dead)


## Every shape your hits land on: its body parts, a little bigger (FighterDef.part_reach), or its one standing shape.
func get_hit_capsules() -> Array:
	if not hit_on_parts():
		return [get_hit_capsule()]
	var now := Vector2i(Engine.get_physics_frames(), Engine.get_process_frames())
	if now == _caps_at:
		return _caps
	_caps_at = now
	_caps = []
	for p in parts:
		if p.is_broken or not p.is_inside_tree():
			continue
		for c in p.get_children():
			var cs := c as CollisionShape3D
			if cs != null and cs.shape != null and not cs.disabled:
				_caps.append(Combat.shape_capsule(cs, def.part_reach))
	if _caps.is_empty():
		_caps = [_standing_capsule()]
	return _caps

var _caps: Array = []
var _caps_at := Vector2i(-1, -1)


func _body_capsule() -> Array:
	var r := _standing_capsule()[2] as float
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var low := INF
	var high := -INF
	for c: Array in get_hit_capsules():
		for e: Vector3 in [c[0], c[1]]:
			if e.y - float(c[2]) < low:
				low = e.y - float(c[2])
				lo = Vector3(e.x, low, e.z)
			if e.y + float(c[2]) > high:
				high = e.y + float(c[2])
				hi = Vector3(e.x, high, e.z)
	if high - low <= r * 2.0:
		var mid := (lo + hi) * 0.5
		return [mid, mid, r]
	return [lo + Vector3.UP * r, hi + Vector3.DOWN * r, r]


func _standing_capsule() -> Array:
	var cap := _shape.shape as CapsuleShape3D if _shape != null else null
	if cap == null:
		return [global_position + Vector3.UP * 0.6, global_position + Vector3.UP * 1.6, 0.6]
	var c := _shape.global_position
	var up := _shape.global_basis.y.normalized()
	var s := _shape.global_basis.get_scale().x   # (its size: Fighter.size grows the shape node)
	var half := maxf(cap.height * 0.5 - cap.radius, 0.0) * s
	return [c - up * half, c + up * half, cap.radius * s]


# It does nothing any more, and nothing hits it.
func _go_down() -> void:
	Fighters.release(self)
	if _edge != null:
		_edge.bright = 0.0
	_leap.clear()
	conditions.clear()
	if _on_spot != null:
		_on_spot.taken_by = null
	_end_strikes()
	move = null
	stage = Stage.NONE
	_go(&"dead")
	if _shape != null:
		_shape.set_deferred("disabled", true)
	for p in parts:
		p.set_shootable(false)


func _die() -> void:
	_go_down()
	if music_now() != null:
		Fighters.music_check()   # (another one fighting with music keeps it; none: the place's music)
	if feel != null and feel.kill_moment and def.tier >= FighterDef.Tier.MINI_BOSS:   # (a normal one on a boss body dies plainly)
		Fx.finisher(Combat.center(self), self)
	died.emit()
	Fighters.events.died.emit(self)
	if _waits_for_the_rest():   # (stopped as it stood, cut through; a moment at most if nobody opens it)
		if _anim != null:
			_anim.pause()
		if feel != null:
			feel.stands_cut()
		_cut.together.opened.connect(_fall, CONNECT_ONE_SHOT)
		get_tree().create_timer(WAITS_AT_MOST, false).timeout.connect(_cut.together.now)
		return
	_fall()


func _fall() -> void:
	# Its death animation first (if it has one), then it bursts and is gone.
	var dying := 0.0
	if _anim != null:
		_anim.stop()
		if not _cut_in_two() and not _flies_off() and not _burns_away() and feel != null and feel.death_animation != &"" and _anim.has_animation(feel.death_animation):
			_anim.speed_scale = 1.0
			_anim.play(feel.death_animation)
			dying = _anim.get_animation(feel.death_animation).length
	var t := get_tree().create_timer(dying, false)
	t.timeout.connect(_burst)


## Did a blade kill it, and does that cut it in two (Lab: its Sword kill)? Then at once: no death animation first.
func _cut_in_two() -> bool:
	return _cut != null and feel != null and feel.kill_look().cut.enabled


const WAITS_AT_MOST := 0.5   ## game seconds a cut body stands before it comes apart by itself


## Cut by a move that has everything it kills come apart at once (BladeCut.together)? Never a boss: it has its own end.
func _waits_for_the_rest() -> bool:
	return _cut != null and _cut.together != null and not _cut.together.open and def.tier < FighterDef.Tier.MINI_BOSS


## Did your fist kill it, and does that send it flying whole (Lab: its Punch kill)? At once, too.
func _flies_off() -> bool:
	return _thrown != Vector3.ZERO and feel != null and feel.kill_look().punch.enabled


## Did an explosion kill it, and does that burn it away (Lab: its Explosion kill)? At once, too.
func _burns_away() -> bool:
	return _blasted and not _cut_in_two() and not _flies_off() and feel != null and feel.kill_look().burn.enabled


func _burst() -> void:
	if not is_inside_tree():   # (a retry took its arena away first)
		return
	var body := get_node_or_null("Body") as Node3D
	var flies := body != null and _flies_off()
	if flies:
		feel.fly_off(body, _thrown)
	elif body != null and _burns_away():
		feel.burn_away(body, _hit_at)
	elif body != null and feel != null:
		feel.fall_apart(body, _hit_way, _cut)
	if body != null:
		body.visible = false
	if not flies and (not _cut_in_two() or feel.kill_look().cut.burst_too) and (not _burns_away() or feel.kill_look().burn.burst_too):   # (flying: it bursts where it breaks)
		Fx.kill(Combat.center(self), feel.death_color if feel != null else Color(0.85, 0.3, 0.3), feel.death_bits if feel != null else [], _hit_way, feel.kill_look() if feel != null else null)
	get_tree().create_timer(corpse_time, false).timeout.connect(queue_free)


# ---------------------------------------------------------------- helpers

func _dist() -> float:
	return _mover.distance(self, target.global_position)   # (along the ground; a flyer counts height)


func _flat_to_target() -> Vector3:
	var d := target.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else -global_basis.z


## Degrees between where it faces and you (0 = straight ahead, 180 = behind it).
func angle_to_target() -> float:
	if target == null:
		return 180.0
	var fwd := -global_basis.z
	fwd.y = 0.0
	return rad_to_deg(fwd.normalized().angle_to(_flat_to_target()))


## It turns to you, or to `there`.
func _turn_to_target(deg_per_s: float, delta: float, there := Vector3.INF) -> void:
	if target == null or deg_per_s <= 0.0:
		return
	var d := _flat_to_target()
	if there != Vector3.INF:
		var to := there - global_position
		to.y = 0.0
		if to.length() > 0.5:
			d = to.normalized()
	_turn_round(atan2(-d.x, -d.z), deg_per_s, delta)


# Its body round to `want` (radians), at most this fast, with its weight (FighterDef.turn_ease).
func _turn_round(want: float, deg_per_s: float, delta: float) -> void:
	var most := deg_to_rad(deg_per_s * pace())
	if def.turn_ease <= 0.0 or delta <= 0.0:
		rotation.y = rotate_toward(rotation.y, want, most * delta)
		return
	# With weight: it goes along with you (how fast you go round it, evened out), and closes what's left as fast as it can
	# still stop from. It doesn't answer every little change of where you're heading: that's a shiver.
	var off := angle_difference(rotation.y, want)
	var gain := most / def.turn_ease
	if Engine.get_physics_frames() - _turned_at > 1:
		_turning = 0.0
		_goes_round = 0.0
	else:
		_goes_round = lerpf(_goes_round, clampf(angle_difference(_wanted, want) / delta, -most, most), 1.0 - exp(-delta / GOES_ROUND_OVER))
	_wanted = want
	var go := clampf(_goes_round + signf(off) * minf(sqrt(gain * absf(off)), absf(off) * CLOSES), -most, most)
	_turning = move_toward(_turning, go, gain * delta)
	_turned_at = Engine.get_physics_frames()
	rotation.y = wrapf(rotation.y + _turning * delta, -PI, PI)


const CLOSES := 18.0            ## of what it's still off, it closes this many times that in a second
const GOES_ROUND_OVER := 0.12   ## how you go round it is evened out over this long (seconds)
var _wanted := 0.0
var _goes_round := 0.0
const LEAP_TURN := 1500.0   ## degrees a second it comes round to the way it leaps
var _turning := 0.0     # (how fast it turns now, radians a second: FighterDef.turn_ease)
var _turned_at := -10   # (the tick it last turned)


func _walk(goal: Vector3, walk_speed: float, delta: float) -> void:
	_mover.drive(self, goal, walk_speed, minf(delta, _tick))


func _hold(delta: float) -> void:
	_mover.hold(self, minf(delta, _tick))


func _target_alive() -> bool:
	if target == null:
		return false
	var hp: Variant = target.get("health")
	return not (hp is float and float(hp) <= 0.0)


## It sees you (or you hit it, idle or on its way home): the fight starts (its music; its
## entrance move the first time only).
func notice() -> void:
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


## (Brood) The one it came out of died: so does it.
func dies_with_mother() -> void:
	if is_inside_tree() and not health.is_dead:
		health.take_damage(health.health + 1.0, global_position)


## It knows where you are now, if it hadn't noticed you yet (FightArena.hunts_after).
func notice_if_idle() -> void:
	if situation == &"idle" and brain_on and _target_alive():
		notice()


## How fast it goes at `base` m/s with you as fast as you are now (FighterDef.keeps_up), and what slows it.
func top_speed(base: float) -> float:
	return (base + gains(base)) * pace()


## How much faster than `base` (below 0: than it walks) that makes it, m/s.
func gains(base := -1.0) -> float:
	if def.keeps_up <= 0.0 or target == null or not is_instance_valid(target):
		return 0.0
	return maxf(Foresight.speed(target) - (base if base >= 0.0 else def.walk_speed), 0.0) * def.keeps_up


const LOOKS_AHEAD := 1.5   ## an attack is aimed no further ahead than this (seconds)
static var _act_times := {}   # Animation -> seconds until it strikes, leaps or shoots


## Seconds from a move's start until its blow falls: it lands from its leap, it's in its swing, it shoots (its animation
## says).
func acts_at(id: StringName) -> float:
	if _anim == null or not _anim.has_animation(id):
		return 0.0
	var a := _anim.get_animation(id)
	if not _act_times.has(a):
		var on := a.length
		var off := a.length
		var lands := 0.0
		var time := 0.0
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_METHOD:
				for k in a.track_get_key_count(i):
					var at := a.track_get_key_time(i, k)
					match a.method_track_get_name(i, k):
						&"strike_on", &"shoot", &"stab":
							on = minf(on, at)
						&"strike_off":
							off = minf(off, at)
						&"leap_at_you":
							time = float(a.method_track_get_params(i, k)[0])
							lands = at + time
		_act_times[a] = lands if lands > on else on + minf((off - on) * 0.5, 0.15)
		_leap_times[a] = time if lands > on else 0.0
	return _act_times[a]


static var _leap_times := {}   # Animation -> seconds in the air of its leap at you (0 = it doesn't)

func _leap_time(id: StringName) -> float:
	acts_at(id)
	return float(_leap_times.get(_anim.get_animation(id), 0.0)) if _anim != null and _anim.has_animation(id) else 0.0


static var _charges := {}   # Animation -> how fast it runs at you in it (0 = it doesn't)

# How fast a move runs at you while it strikes (its animation's step): faster than it walks, and for long.
func _charge_speed(id: StringName) -> float:
	var a := _anim.get_animation(id) if _anim != null and _anim.has_animation(id) else null
	if a == null:
		return 0.0
	if not _charges.has(a):
		var speed_ := 0.0
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_METHOD:
				var since := 0.0
				for k in a.track_get_key_count(i):
					if a.method_track_get_name(i, k) == &"step":
						since = a.track_get_key_time(i, k)
						speed_ = float(a.method_track_get_params(i, k)[0])
					elif a.method_track_get_name(i, k) == &"stop" and a.track_get_key_time(i, k) - since < CHARGE_FROM:
						speed_ = 0.0
		_charges[a] = speed_ if speed_ > def.walk_speed else 0.0
	return _charges[a]


const CHARGE_FROM := 0.8   ## running at you this long or longer is a charge (seconds): it's aimed at where it meets you

# Where the move it's doing is aimed: at you, or where you'll be as it gets to you.
func _aims_at() -> Vector3:
	if target == null or not is_instance_valid(target):   # (nobody there any more)
		return global_position - global_basis.z
	return _aim_of(move, _acts_in()) if def.aims_ahead > 0.0 and move != null else target.global_position


# The same, for its body to turn to: how far ahead of you that is, without its jumps. A dash looks as if you'd go on like that
# for half a second: the point jumps right round it and back, and it would turn after it.
func _faces_at(delta: float) -> Vector3:
	var at := _aims_at()
	if def.turn_ease <= 0.0 or target == null or not is_instance_valid(target) or (move != null and (move.times_to_landing or _charge_speed(move.id) > 0.0)):   # (a charge, a cut at your landing: they have to be exact)
		return at
	var ahead := at - target.global_position
	_ahead_of_you = ahead if Engine.get_physics_frames() - _ahead_tick > 1 else _ahead_of_you.move_toward(ahead, maxf(_dist(), 1.0) * AHEAD_MOVES * delta)
	_ahead_tick = Engine.get_physics_frames()
	return target.global_position + _ahead_of_you


const AHEAD_MOVES := 9.0   ## the point it turns to moves over you no faster than this, m/s for every metre you're off: keep running and it's exact, a dash hardly turns it
var _ahead_of_you := Vector3.ZERO
var _ahead_tick := -10


# Where `m` is aimed if its blow falls in `soon` seconds.
func _aim_of(m: MoveDef, soon: float) -> Vector3:
	var fast := _charge_speed(m.id)
	var to := Vector3.INF
	if fast > 0.0:
		to = Foresight.meet(self, target, top_speed(fast), 0.1, MEETS_WITHIN, soon)
	if to == Vector3.INF:
		to = Foresight.at(target, minf(soon, LOOKS_AHEAD))
	return target.global_position.lerp(to, def.aims_ahead)


const MEETS_WITHIN := 2.5   ## a charge looks this far ahead at most (seconds)


# Seconds until the move it's doing strikes.
func _acts_in() -> float:
	if move == null or _anim == null or not _anim.is_playing():
		return 0.0
	return maxf(_seconds(move, _anim.current_animation_position, acts_at(move.id)), 0.0) / maxf(_tempo, 0.05)


# How far off, and how far round, you'll be when `m` strikes ([metres, degrees]: MovePicker).
func _when_it_lands(m: MoveDef) -> Array:
	var soon := _seconds(m, 0.0, acts_at(m.id))
	var at := _aim_of(m, soon)
	var flat := Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	var fwd := -global_basis.z
	fwd.y = 0.0
	var off := _mover.distance(self, at)
	off = maxf(off - top_speed(def.walk_speed) * m.keeps_coming * (soon - _leap_time(m.id) / maxf(attack_pace(), 0.05)) * 0.85, minf(off, _comes_to(m) if m.keeps_coming > 0.0 else 0.0))   # (what it makes up on the run, not quite all of it)
	return [off, rad_to_deg(fwd.normalized().angle_to(flat)) if flat.length() > 0.01 else 0.0]


## How high over where it's going it keeps itself (a flyer), metres.
func flies_at() -> float:
	return _mover.flies_at()


## How fast it goes now: its phase speed, times what its conditions do (chilled, slowed).
func pace() -> float:
	return speed * (conditions.speed_mult() if conditions != null else 1.0)


## A condition stopped it (frozen, thrown up): what it was doing is cut, it waits until the
## condition lets go (docs/conditions.md).
func condition_hold() -> void:
	if situation == &"dead" or situation == &"broken":
		return
	_down = false
	cancel_move()
	if feel != null:
		feel.stop_twitch()
	if _anim != null:
		_anim.speed_scale = 0.0 if situation != &"held" else _anim.speed_scale
	if situation != &"held":
		_before_held = situation
	_go(&"held")
	held.emit()


## A condition cut its wind-up (shocked, rattled): a flinch, unless the move can't be stopped or
## it's already past its tell. True if it cut one.
func condition_interrupt() -> bool:
	if move == null or situation != &"move" or move.hyper_armour or stage == Stage.STRIKE or stage == Stage.RECOVER:
		return false
	flinch()
	windup_cut.emit()
	return true


## How fast its attacks play now: the same, times its Attack Speed.
func attack_pace() -> float:
	return pace() * (def.attack_speed if def != null else 1.0)


# How fast the move it's doing plays right now: its wind-up and getting back from it at their own lengths, the blow as it is.
func _move_rate() -> float:
	var k := attack_pace() * _tempo
	if move == null or (move.windup == 1.0 and move.pause_after == 1.0 and winds_more == 1.0 and not holds_back) or not _anim.is_playing():
		return k
	var at := _anim.current_animation_position
	if at < winds_until(move.id):
		return 0.0 if holds_back else k / maxf(move.windup * winds_more, 0.05)
	return k / maxf(move.pause_after, 0.05) if move.is_attack() and at >= stops_at(move.id) else k


var winds_more := 1.0    ## the attack it's doing winds up this many times as long (the one of a Pair behind you). Its next move: 1 again
var holds_back := false  ## it stands there wound up and waits (Pair: you keep going past the same one). Its next move: no more


# Seconds from `from` to `to` in `m`'s animation, as it plays now (minus: already past it).
func _seconds(m: MoveDef, from: float, to: float) -> float:
	var long := m.windup * (winds_more if m == move else 1.0)
	var slow := (minf(to, winds_until(m.id)) - from) if long != 1.0 else 0.0
	slow = maxf(slow, 0.0)
	return (to - from + slow * (long - 1.0)) / maxf(attack_pace(), 0.05)


## Seconds from starting this move until its blow falls, its wind-up `more` times as long.
func takes(id: StringName, more := 1.0) -> float:
	var m := _by_id.get(id) as MoveDef
	if m == null:
		return 0.0
	var wind := winds_until(id)
	return (acts_at(id) + wind * (m.windup * more - 1.0)) / maxf(attack_pace(), 0.05)


## Seconds until the blow it's winding up falls (below 0: it isn't winding one up).
func falls_in() -> float:
	if move == null or not move.is_attack() or _struck or stage == Stage.RECOVER:
		return -1.0
	return _acts_in()


static var _wind_times := {}   # Animation -> when its wind-up ends
static var _calls := {}   # Animation -> what it calls

## When a move's wind-up ends, seconds into its animation: it steps into its blow, leaps, strikes or shoots. 0 = it has no blow.
func winds_until(id: StringName) -> float:
	calls_of(id)
	return float(_wind_times.get(_anim.get_animation(id), 0.0)) if _anim != null and _anim.has_animation(id) else 0.0


static var _stop_times := {}   # Animation -> when it's too late for something to follow it

## When a move is over and nothing followed it, seconds into its animation: from there it only gets back from it.
func stops_at(id: StringName) -> float:
	calls_of(id)
	return float(_stop_times.get(_anim.get_animation(id), 0.0)) if _anim != null and _anim.has_animation(id) else 0.0


func ends_at(id: StringName) -> float:
	return _anim.get_animation(id).length if _anim != null and _anim.has_animation(id) else 0.0


## What a move's animation calls (strike_on, leap_at_you, step...).
func calls_of(id: StringName) -> Array[StringName]:
	var none: Array[StringName] = []
	if _anim == null or not _anim.has_animation(id):
		return none
	var a := _anim.get_animation(id)
	if not _calls.has(a):
		var all := []   # [when, what, how fast (a step)]
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_METHOD:
				for k in a.track_get_key_count(i):
					var what := a.method_track_get_name(i, k)
					var with := a.method_track_get_params(i, k)
					all.append([a.track_get_key_time(i, k), what, float(with[0]) if what == &"step" and not with.is_empty() else 0.0])
					if not none.has(what):
						none.append(what)
		all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var steps := -1.0   # (the step it's in as the blow comes)
		_wind_times[a] = 0.0
		var over := all.filter(func(c: Array) -> bool: return c[1] == &"recover" or c[1] == &"chain")
		_stop_times[a] = over[-1][0] if not over.is_empty() else a.length
		for c: Array in all:
			if c[1] == &"step":
				steps = c[0] if c[2] > 0.0 else -1.0
			elif c[1] == &"stop":
				steps = -1.0
			elif c[1] in [&"strike_on", &"shoot", &"stab", &"leap_at_you", &"leap"]:
				_wind_times[a] = steps if steps > 0.0 else c[0]
				break
		_calls[a] = none
	return _calls[a]


func _held_update(delta: float) -> void:
	if _lift_t > 0.0:   # (just thrown up: off the floor first, no snapping back down)
		_lift_t -= delta
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		_hold(delta)
	if conditions.acting():
		if _anim != null:
			_anim.speed_scale = pace()
		_rest = def.rest_min / pace()
		_stand_pose()
		var was := _before_held   # (idle or walking home: back to that, not into a fight it never started)
		_go(was if was == &"idle" or was == &"home" else (&"fight" if brain_on else &"idle"))


## Thrown straight up at `v` m/s (launched): it leaves the floor this tick.
func lift(v: float) -> void:
	velocity.y = v
	_lift_t = 0.1
	thrown_up.emit(v)


var _lift_t := 0.0
var _before_held := &"idle"   ## what it was doing when a condition stopped it


## Off the floor: launched, thrown, jumping (rip it out: what you tear out of it in the air is doubled).
func in_air() -> bool:
	return _lift_t > 0.0 or not _leap.is_empty() or _mover.airborne(self)   # (a flyer flying isn't: its mover says)


func _on_conditions_changed() -> void:
	if _anim != null and situation == &"move":
		_anim.speed_scale = _move_rate()


## A heavy blow makes it flinch: it stops what it was doing for a moment (its "flinch"
## animation if it has one, else its Feel's flinch_time).
func flinch() -> void:
	cancel_move()
	if feel != null:
		feel.stop_twitch()
	_flinch_left = (feel.flinch_time if feel != null else 0.4) / maxf(pace(), 0.05)   # (chilled: it shakes it off slower)
	if _anim != null and _anim.has_animation(&"flinch"):
		_anim.speed_scale = pace()
		_anim.play(&"flinch")
		_flinch_left = _anim.get_animation(&"flinch").length / maxf(pace(), 0.01)
	_go(&"flinch")
	flinched.emit()


var _open_for := 1.0      # (how long its opening is in all)
var _down := false        ## knocked down (its flinch is an opening: more hits don't shorten it)
var rip_until := -100.0   ## your parry opened it: a punch before then (Fx.now) rips it (Fist)

## How many seconds before a blow you can parry lands your punch already parries it (your Fist
## sets it: its parry time), and it glints then (glint_on).
static var parry_lead := 0.2
static var glint_on := true
var _glinted := false     ## this move's blow is that close (and it glinted, if glints are on)
var _parry_hit: HitDef    ## this move's first blow you can parry (null: none)
var _gap_was := -1.0      ## in a leap: how far that blow was from you last tick (m)
var _down_next := 0.0     # (a parry knocks it down on its next tick)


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


## Is it in the wind-up or the middle of a move a strong hit can drop it out of?
func _can_be_knocked() -> bool:
	return situation == &"move" and move != null and move.knock_down > 0.0 and stage != Stage.RECOVER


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
	if _anim != null and _anim.has_animation(&"down"):
		_anim.speed_scale = 1.0
		_anim.play(&"down")
	_go(&"flinch")
	if feel != null:
		feel.lies_open()
	knocked_down.emit(time)
	if def.opens_for > 0.0:
		_open_up()


## It falls out of whatever held it up (a launch, a cord) and lies open for `time` seconds.
func fall_open(time: float) -> void:
	if situation == &"dead" or situation == &"broken":
		return
	conditions.end_throws()
	if situation == &"held" and conditions.acting():   # (still frozen: it stays that way, open enough)
		_go(&"fight" if brain_on else &"idle")
	velocity = Vector3.ZERO
	knock_down(time)


## Knocked down, it gets up now, however long it had left.
func get_up() -> void:
	if _down:
		_flinch_left = 0.0


## Something has hold of it (a cord reeling it in): helpless for up to `time` seconds.
func grabbed(time: float) -> void:
	if situation == &"dead" or situation == &"broken" or situation == &"held":
		return
	flinch()
	_flinch_left = time


## Pulled along at `v` this tick, whatever its own movement (call it every tick it lasts).
func tow(v: Vector3) -> void:
	_tow = v


## Dragged `metres` along the ground that way, fading to a stop (walls stop it).
func drag(way: Vector3, metres: float) -> void:
	way.y = 0.0
	if way.length() > 0.01 and metres > 0.0:
		_shove = way.normalized() * sqrt(2.0 * Fighter.shove_fade * metres)


## In the air on a leap of its own?
func leaping() -> bool:
	return not _leap.is_empty() and not _leap.has("floor")


## Did the move it's doing reach you (hit, dodged or guarded)?
func touched() -> bool:
	return _touched


## Seconds since its last attack ended.
func waited() -> float:
	return _since_attack


var _tow := Vector3.ZERO   # (where a cord pulls it this tick: tow)


## Its body back to how it stands (a pose a cut move or a knock-down left it in).
func _stand_pose() -> void:
	if _anim != null and _anim.has_animation(&"RESET"):
		_anim.speed_scale = 1.0
		_anim.play(&"RESET")


func _flinch_update(delta: float) -> void:
	_hold(delta)
	_flinch_left -= delta
	if _flinch_left <= 0.0:
		_down = false
		_stand_pose()
		_rest = def.rest_min / maxf(pace(), 0.05)
		_go(&"fight" if brain_on else &"idle")


## Its arena spots and leaps: FighterLeaps.
func _free_spots() -> Dictionary:
	return FighterLeaps.free_spots(self)


static var _warmed := {}   # (FighterDef -> its sounds are made, or being made)

## What the first of a kind has to make (its sounds, its scene's parts) is made now: for one that comes in
## later, so nothing stutters in the middle of a fight. (EnemyGroup, as the level starts.)
static func get_ready(scene: PackedScene, with_def: FighterDef = null) -> void:
	var f := scene.instantiate() as Fighter
	if f == null:
		return
	if with_def != null:
		f.def = with_def
	f.feel = f.get_node_or_null("Feel") as FighterFeel
	f._warm_shots()
	f._warm_sounds()
	for m in f.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh != null:   # (FighterFeel needs them: read from the graphics card once)
			(m as MeshInstance3D).mesh.get_faces()
	BodyCutter.warm(f)
	f.free()


## Its sounds start being built now (Sfx.warm), the first of its kind for all of them.
func _warm_sounds() -> void:
	if def == null or _warmed.has(def):
		return
	_warmed[def] = true
	Sfx.warm(def)
	for pair: Array in lab_parts():
		Sfx.warm(pair[1])


## What its shots leave on the floor starts reading now (ShotDef.warm), not as the first lands.
func _warm_shots() -> void:
	if def == null:
		return
	var all: Array[MoveDef] = def.moves.duplicate()
	for ph in def.phases:
		if ph != null:
			all.append_array(ph.add_moves)
	for m in all:
		if m != null:
			for v in m.volleys + [m.at_your_dash]:
				if v != null:
					v.warm()


## Does any of its moves need a free arena spot? (Working them out costs leap rays to every spot.)
func _needs_spots() -> bool:
	if arena == null:
		return false
	for m in moves:
		if m != null and m.spot >= 0:
			return true
	return false


func can_reach(a: ArenaSpot) -> bool:
	return FighterLeaps.can_reach(self, a)


func leap_height(from: Vector3, to: Vector3, want: float) -> float:
	return FighterLeaps.leap_height(self, from, to, want)


## Called by a move's animation: it leaps to the move's spot (MoveDef.spot) in an arc over
## `time` seconds, `height` metres above the straight line at the top.
func leap(time: float, height := 3.0) -> void:
	if spot == null:
		return
	if _on_spot != null:
		_on_spot.taken_by = null
	_on_spot = spot
	spot.taken_by = self
	var h := leap_height(global_position, spot.global_position, height)   # (lower under a ceiling)
	_leap = {"from": global_position, "to": spot.global_position, "t": 0.0, "time": maxf(time / maxf(attack_pace(), 0.05), 0.05), "h": maxf(h, 0.0)}


## Called by a move's animation: it leaps at you, in an arc over `time` seconds, `height` metres
## over the straight line at the top. It aims where you'll be (MoveDef.leap_lead) and commits: it
## doesn't steer in the air. A wall on the way stops it. (FighterLeaps.)
func leap_at_you(time: float, height := 1.2) -> void:
	if target != null and is_instance_valid(target):
		FighterLeaps.at_you(self, time, height)


func _leap_tick(delta: float) -> void:
	if _leap.has("face") and _turned_at != Engine.get_physics_frames():   # (it comes round to where it flies, not in one tick)
		_turn_round(_leap["face"], LEAP_TURN, delta)
	if _leap.has("free"):
		FighterLeaps.fly(self, delta)
		return
	_leap["t"] = float(_leap["t"]) + delta
	var k := clampf(float(_leap["t"]) / float(_leap["time"]), 0.0, 1.0)
	var from: Vector3 = _leap["from"]
	var to: Vector3 = _leap["to"]
	global_position = from.lerp(to, k) + Vector3.UP * float(_leap["h"]) * 4.0 * k * (1.0 - k)
	velocity = Vector3.ZERO
	if k >= 1.0:
		_leap.clear()


## A move's name for you (its label, or its id with spaces).
static func move_label(m: MoveDef) -> String:
	if m == null:
		return ""
	return m.label if m.label != "" else String(m.id).replace("_", " ")


## The health marks where its phases begin (0..1), in order.
func phase_marks() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for p in def.phases:
		if p != null:
			out.append(p.at_health)
	return out


## The flags of the move it's winding up or swinging now, all its hits together
## (HitInfo.UNDODGEABLE / UNBLOCKABLE / UNPARRYABLE); 0 when none.
func move_flags() -> int:
	var f := 0
	if move != null:
		for hd in move.hits:
			if hd != null:
				f |= hd.flags
		for v in move.volleys:
			if v != null and v.shot != null:
				f |= v.shot.flags
		for s in move.stabs:
			if s != null:
				f |= s.flags
	return f


## Is it in a fight with you (has seen you, alive)?
func fighting() -> bool:
	return situation != &"idle" and situation != &"home" and situation != &"dead" and not health.is_dead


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


## Its body and shapes at `size` (from how its scene built them).
func _apply_size() -> void:
	for n: Node3D in _built:
		if is_instance_valid(n):
			n.position = (_built[n][0] as Vector3) * size
			n.scale = (_built[n][1] as Vector3) * size


## Its file changed (the Lab): a new health counts at once, the share it has left kept.
func _on_def_changed() -> void:
	if health == null or health.is_dead or is_equal_approx(health.max_health, def.max_health):
		return
	var share := health.health / maxf(health.max_health, 0.0001)
	health.max_health = def.max_health
	health.health = share * def.max_health


# ---------------------------------------------------------------- moved by hits

## How heavy it is for hits that push, lift or pull: its file's weight times its size.
func heaviness() -> float:
	return def.weight * size if def != null else size


## A hit that pushes, lifts or pulls moves it: FighterPush.
func move_by(hit: HitInfo, r: HitResult = null) -> void:
	FighterPush.move_by(self, hit, r)


## Puts it at `at`, standing still: what hits gave it (a push, a lift) is dropped too.
func place_at(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	_shove = Vector3.ZERO
	_lift_now = 0.0
	reset_physics_interpolation()
	home = at   # (placed: this is where it stands now)
	_home_set = true


func _move_with_shove(delta: float) -> void:
	FighterPush.step(self, delta)


## Its fight music now: its phase's, else its group's, else its own (null: none). Fighters.music_check picks
## whose plays.
func music_now() -> AudioStream:
	if _music != null:
		return _music
	return group_music if group_music != null else def.music


## Its parts the Lab gives a tab of their own (each kind's tab: "NAME: feel" ...): [label, part]
## for each it has. A new kind of part joins the Lab by being listed here.
## (The Lab) One of its kind that never comes into the game: what hatches has its settings there while none is alive.
func as_sample() -> void:
	feel = get_node_or_null("Feel") as FighterFeel
	_mover = get_node_or_null("Mover") as Mover
	parts.clear()
	for n in find_children("*", "BodyPart", true, false):
		parts.append(n as BodyPart)


static func _burst_parts(out: Array, as_: String, look: BurstLook) -> void:
	if look != null:
		out.append([as_, look])
		if look.sparks != null:
			out.append([as_ + " sparks", look.sparks])


func lab_parts() -> Array:
	var out := []
	for pair: Array in [["feel", feel], ["posture", posture], ["reflexes", reflexes], ["movement", _mover], ["cord", tether], ["gaze", gaze]]:
		if pair[1] != null:
			out.append(pair)
	for l in find_children("*", "StateLight", false, false):   # (the light that says what it's doing: its colours)
		out.append(["light", l])
	for t in find_children("*", "BladeTrail", true, false):   # (what its blade leaves in the air)
		out.append(["swing trail", t])
	for b: InnerBurst in find_children("*", "InnerBurst", false, false):   # (what bursts in it, and how that looks)
		out.append(["burst", b])
		if b.look != null:
			out.append(["burst look", b.look])
			if b.look.sparks != null:
				out.append(["burst pieces", b.look.sparks])
	for h: HatchedInside in find_children("*", "HatchedInside", false, false):   # (its own sack, sent back into it)
		out.append(["hatched inside", h])
		_burst_parts(out, "hatched bite", h.look)
	for r in find_children("Rig", "Node3D", true, false):   # (a body that moves itself: its walk, its lights)
		if r.get_script() != null:
			out.append(["body", r])
		if r is DeepmouthRig:
			_burst_parts(out, "splash", (r as DeepmouthRig).splash)
	var door := get_node_or_null("Doorway") as Doorway
	if door != null:
		out.append(["doorway", door])
		_burst_parts(out, "shut look", door.shut_look)
	for l in find_children("*", "LegSkirt", true, false):   # (many legs in one: how they step)
		out.append(["legs", l])
		break
	return out
