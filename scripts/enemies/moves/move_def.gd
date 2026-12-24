class_name MoveDef
extends Resource
## One move of a fighter (docs/boss_kit.md, "Moves"): WHEN it may be picked and how often, WHAT its
## hits are. HOW it plays (the timing: the wind-up, the hit, the recovery) is the animation
## with the same name in the fighter's Moves AnimationPlayer: its method track calls tell(),
## strike_on("Shape"), strike_off("Shape"), step(speed), stop(), chain() and recover() on
## the timeline, so timing is edited there, not in code.

enum Legs { STAND, GO_ON, ROUND_YOU, PAST_YOU }   ## (legs: the same order)
enum From { ANYWHERE, GROUND, AIR }              ## (only_from: the same order)

## Its name, and the name of its animation in the fighter's Moves player.
@export var id := &""
## Its name for you ("Killed by: overhead slam" on the death screen); empty = its id.
@export var label := ""
## Its name in the Lab (F1), when its label alone would be unclear there (three different "side cut"s). Empty = its id.
@export var lab_name := ""
## The codex: what gives it away ("crouches, arm back"). Empty = not on its codex page.
@export var codex_tell := ""
## The codex: how to answer it ("dash through", "parry the second hit").
@export var codex_answer := ""

@export_group("When")
## It's only picked when you're at least this far (metres, centre to centre)...
@export var min_range := 0.0
## ...and at most this far.
@export var max_range := 3.0
## ...and within this many degrees of where it faces (180 = anywhere, even behind it).
@export_range(0.0, 180.0) var max_angle := 60.0
## With "fight" in it (the only one there is) it picks this by itself. Empty = only ever as a
## follow-up of another move, never picked on its own.
@export var situations := PackedStringArray(["fight"])
## The phases it can be picked in (1 = the first). Empty = every phase.
@export var phases := PackedInt32Array()
## Seconds before it can start with this again. As a follow-up, or after a miss, it can come sooner.
@export var cooldown := 1.0
## Only when it can see you (no wall between): shots and throws that need a clear line. Off =
## also while you hide (rain from above, a slam that shakes the whole floor).
@export var needs_sight := false
## Only when you're at most this much higher than it (metres). More = it reaches you further up
## on roofs and walls. 0 = height doesn't matter.
@export var max_rise := 0.0
## Only when you're at most this much lower than it (metres): else it comes down to you first. 0 = depth doesn't matter.
@export var max_drop := 0.0
## Only with floor all the way to you: no hole, no drop and no low wall between. For a charge. Off = it
## doesn't look where it's going.
@export var needs_way := false
## Only while you look somewhere else. On = it comes at you from where you can't see it.
@export var only_unseen := false
## It only starts this on its own after this many seconds without attacking (a little more or
## less each time); a reflex can still start it sooner. More = it waits longer for you to make
## the first mistake; 0 = it doesn't wait.
@export var patience := 0.0
## (One that walks and flies: WalkFlyMover) It only does this from the ground, or only from the air.
@export_enum("Anywhere", "The ground", "The air") var only_from := 0
## ...and only once it has been there for this many seconds. More = it stays longer before this (a take-off, a landing).
## As a follow-up, a reflex or a phase's opening it can come sooner.
@export_range(0.0, 60.0, 0.5) var only_after := 0.0
# (This list repeats ArenaSpot.Kind, in its order: the kit check compares the two.)
## Only when its arena has a free spot of this kind (a perch to leap to, cover); the move's
## animation goes there with leap(). None = it doesn't need one.
@export_enum("None:-1", "Start:0", "Spawn:1", "Perch:2", "Hook:3", "Cover:4", "Drop:5", "Orb:6") var spot := -1
## Which one: the nearest to it, the farthest, or any.
@export_enum("nearest", "farthest", "random") var spot_pick := "nearest"

@export_group("Answering you")
## It answers this, the last thing you did to get out of the way: its next attack can be this one (FighterDef: Answer Chance...). It's
## never picked otherwise: leave its weight at 0 and keep it out of follow-ups.
@export_enum("nothing:", "dash", "jump", "slide") var answers := ""
## (Answering a jump) Its wind-up is drawn out or hurried so its blow falls as you land. It waits for a moment that fits.
@export var times_to_landing := false

@export_group("How often")
## How likely it is next to the other moves allowed right now (picked at random by weight:
## 2 = twice as likely as a move with 1). 0 = never picked on its own (a follow-up only).
@export var weight := 1.0
## Optional: how the weight changes across its range: left of the curve = at min_range,
## right = at max_range; the curve's height multiplies the weight (0 there = not picked
## there). Empty = the same everywhere.
@export var weight_by_range: Curve
## Optional: one of your habits this move is made to answer ("close", "far", "melee",
## "ranged", "mobile", "still", "parries", "dodges"). Once a phase answers habits and you have that one, its
## weight is times habit_mult (it adapts to how you fight).
@export_enum("none:", "close", "far", "melee", "ranged", "mobile", "still", "parries", "dodges") var habit := ""
## How much more often it picks this move while you have that habit (2.5 = two and a half
## times as often; 1 = no change). More = it answers your habit sooner and harder.
@export var habit_mult := 2.5

@export_group("Hits")
## Its hits: each names the hit shape that deals it while the animation has it switched on.
@export var hits: Array[HitDef] = []

@export_group("Shots")
## What it fires (docs/projectiles.md): its animation calls shoot(0) for the first volley,
## shoot(1) for the second, each at its own moment (from a node: shoot(0, "Body/Hand")).
@export var volleys: Array[VolleyDef] = []
## Sent right behind its first volley once it knows which side you always dash to (FighterDef.dash_habit_after), to where that dash would
## take you. Empty = this move doesn't care.
@export var at_your_dash: VolleyDef
## What it sends up out of the floor under you: its animation calls stab(0) for the first, stab(1) for the second.
@export var stabs: Array[StabDef] = []

@export_group("Timing")
## How long it winds up, times how long it was made to: that's the time you have to read it. 2 = twice as long (easier), 0.5 = half
## (harder). The blow itself stays as fast as it is.
@export_range(0.25, 4.0, 0.05) var windup := 1.0
## How long it needs to get back from this attack when nothing follows it, times how long it was made to: that's your time to hit back.
## 2 = twice as long (easier), 0.5 = half (harder). What it goes straight on into comes just as soon.
@export_range(0.25, 6.0, 0.05) var pause_after := 1.0

@export_group("Tracking")
## How fast it keeps turning toward you during the wind-up, in degrees per second. More =
## harder to sidestep the wind-up; 0 = it commits to where it faced at the start.
@export var track_tell := 180.0
## How fast it still turns during the hit itself (usually 0: once it swings, it's locked,
## so stepping aside at the right moment makes it miss).
@export var track_strike := 0.0
## While it winds up it keeps coming at you (or keeping behind you), at this share of its speed. More = running away
## from the wind-up doesn't work; 0 = it stands still for it; above 1 = it bursts in, faster than it walks. It stops at the
## distance it fights from (Keep Distance).
@export_range(0.0, 3.0, 0.05) var keeps_coming := 0.0
## How near it comes while it winds up like that, metres. 0 = the distance it fights from (Keep Distance). More = it swings
## from further off: what its swing lets go gets to you before it does.
@export_range(0.0, 30.0, 0.5) var comes_to := 0.0
## Its step with the swing stops this near to you, metres. More = it swings from further off; 0 = it steps on, into you
## and past you.
@export_range(0.0, 10.0, 0.1) var step_stops_at := 0.0
## Hyper armour: your hits don't make it flinch out of this move (a heavy committed swing). Its
## posture still fills.
@export var hyper_armour := false

@export_group("On the move")
## What its legs (or wings) do while it attacks. Stands = only what its animation says, and Keep Coming In Wind-Up. Goes on = as between its attacks: it comes, keeps its
## distance, circles you. Round you = it circles you. Past you = it runs past your side, and its blow falls as it comes by.
@export_enum("Stands", "Goes on", "Round you", "Past you") var legs := 0
## How fast it goes then, times how fast it goes anyway (Walk Speed; round you: Circle Speed). More = harder to get away from; less = easier to hit.
@export_range(0.1, 4.0, 0.05) var legs_speed := 1.0
## It stops while it gets back from the attack: your opening. Off = it goes on then too, you have to keep up with it to hit back.
@export var stops_after := true
## It comes by this far beside you, metres. More = its blow has to reach further, and you see it pass; less = it brushes past you.
@export_range(0.0, 10.0, 0.1) var passes_at := 1.6
## Past you it runs on this far, metres (less with a wall there). More = you have to go after it to hit back.
@export_range(0.0, 60.0, 0.5) var runs_on := 8.0

@export_group("Leaping at you")
## A leap at you (its animation calls leap_at_you) aims where you'll be when it lands: 1 = right
## where you're heading, 0 = where you stand now. More = running straight doesn't save you.
@export_range(0.0, 4.0, 0.05) var leap_lead := 1.0
## How much of your way up or down that leap counts in: 1 = all of it, it meets you in the air; 0 = only a
## little, so jumping and climbing throws it off.
@export_range(0.0, 1.0, 0.05) var leap_lead_up := 0.0
## The furthest it can leap (metres along the ground; further while it keeps up with you: FighterDef.keeps_up). Less = you outrun it more easily.
@export var leap_far := 16.0
## How fast it still slides on after it lands and missed (metres per second, fading). More = it
## ends up further past you.
@export var leap_skid := 6.0
## When its leap hits you it bounces back off you this fast (metres per second, fading). More = it lands
## further away and gives you room.
@export var leap_bounce := 5.0

@export_group("Openings")
## Enough damage on a part that can be knocked (BodyPart knock_at), from this move's wind-up until
## it lands, drops it for this many seconds. More = a bigger reward. 0 = it can't be.
@export var knock_down := 0.0
## Running into a wall with this (a charge) drops it for this many seconds. More = a bigger reward for
## leading it into one. 0 = nothing happens.
@export var wall_crash := 0.0
## The sound of that.
@export var crash_sound: SoundDef
## You turn and look at it while it winds this up: it drops for this many seconds. More = a bigger
## reward for looking round in time. 0 = looking does nothing.
@export var caught := 0.0
## The sound of that.
@export var caught_sound: SoundDef
## You parry this (a perfect guard): it's down for this many seconds. 0 = a parry only saves you.
## On one with Opens For above 0 this only says whether a parry opens it (0 = no); Opens For says how long.
@export var parry_down := 0.0

@export_group("Tell")
## The sound of its wind-up (a named sound, a recipe of your own, or a file). Every move needs
## one: you should be able to fight it by ear, even what's behind you.
@export var tell: SoundDef
## Optional: the sound when its hit goes live (strike_on): the swing, the whoosh.
@export var swing: SoundDef

@export_group("Follow-ups")
## Moves that can come straight after it, at the moment its animation calls chain().
@export var followups: Array[StringName] = []
## The chance (0..1) that one of them follows, picked by their weights (a follow-up with
## weight 0 still counts as 1 here).
@export_range(0.0, 1.0) var followup_chance := 0.0
## When this attack misses you, it can go straight into this move instead (its own id = it does it
## again: a second leap). Only if that move can reach you. Empty = nothing.
@export var after_miss := &""
## The chance (0..1) of that when it misses. More = dodging it once is rarely the end of it.
@export_range(0.0, 1.0) var after_miss_chance := 0.0
## How many misses in a row can lead on like that. 1 = after a second miss you have your moment; more = it covers those too.
@export_range(1, 10) var after_miss_times := 1


## What the Lab needs to know to show its settings (LabEnemyTabs fills them in): when things happen in its animation, and whose move it is.
var timeline: MoveTimeline
var whose: WeakRef
var flies_too := false   ## ...and whether that one walks and flies


func lab_needs() -> Dictionary:
	var moving := {"legs": [LabKnobs.SOME]}
	var past := {"legs": [Legs.PAST_YOU]}
	return {"legs_speed": moving, "stops_after": moving, "passes_at": past, "runs_on": past, "keeps_coming": {"legs": [Legs.STAND]},
		"comes_to": {"legs": [Legs.STAND, Legs.ROUND_YOU]}, "only_after": {"only_from": [LabKnobs.SOME]}}


## Its settings that can't do anything on this move as it's made (a leap's, on one that never leaps): the Lab leaves them out.
func lab_leaves_out() -> Array:
	var out := []
	if timeline == null:   # (nobody said what its animation does)
		return out
	if not timeline.calls.has(&"leap_at_you"):
		out.append_array(["leap_lead", "leap_lead_up", "leap_far", "leap_skid", "leap_bounce"])
	if not timeline.calls.has(&"leap") and spot < 0:
		out.append_array(["spot", "spot_pick"])
	if not timeline.calls.has(&"step"):
		out.append_array(["step_stops_at", "wall_crash"])
	if timeline.winds_until <= 0.0:
		out.append("windup")
	if not is_attack() or timeline.stops_at >= timeline.ends_at:
		out.append("pause_after")
	if answers != "":   # (never picked by chance)
		out.append("weight")
	if answers != "jump":
		out.append("times_to_landing")
	if habit == "":
		out.append("habit_mult")
	if hits.is_empty():
		out.append("parry_down")
	if followups.is_empty():
		out.append("followup_chance")
	if not flies_too:
		out.append_array(["only_from", "only_after"])
	if not is_attack():
		out.append_array(["legs", "legs_speed", "stops_after", "passes_at", "runs_on"])
	if after_miss == &"":
		out.append_array(["after_miss_chance", "after_miss_times"])
	return out


## The line the Lab shows over its settings: how long you have to read it and to hit back, at the settings as they are.
func lab_readout() -> String:
	var def := whose.get_ref() as FighterDef if whose != null else null
	if def == null or timeline == null or timeline.winds_until <= 0.0 or timeline.calls.has(&"take_off") or timeline.calls.has(&"land"):
		return ""
	var time := (timeline.winds_until * windup + timeline.acts_at - timeline.winds_until) / maxf(def.attack_speed, 0.05)
	if hits.is_empty() and not stabs.is_empty() and stabs[0] != null:   # (the floor warns you first, at its own pace)
		time += stabs[0].warn
	if hits.is_empty() and not volleys.is_empty() and volleys[0] != null and volleys[0].shot != null:   # (one it draws in the air first)
		time += volleys[0].shot.draws
	var says := "%.2f s from when it starts winding up until it %s." % [time, "lets its shot go" if hits.is_empty() and stabs.is_empty() else "hits"]
	if timeline.stops_at < timeline.ends_at:
		says += " When nothing follows it, at least %.2f s until its next move." % ((timeline.ends_at - timeline.stops_at) * pause_after / maxf(def.attack_speed, 0.05) + def.rest_min)
	return says


## Does it attack (hits or shots)? An attack needs a ticket when others are attacking already
## (Fighters: the group rule); a step aside or a taunt doesn't.
func is_attack() -> bool:
	return not hits.is_empty() or not volleys.is_empty() or not stabs.is_empty()


## Does it only shoot (no blow of its own)? Those have their own limit (Fighters.shooters).
func only_shoots() -> bool:
	return hits.is_empty() and stabs.is_empty() and not volleys.is_empty()
