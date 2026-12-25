class_name FighterDef
extends Resource
## What a fighter IS (docs/boss_kit.md, "What an enemy is made of"): one .tres per enemy or boss, the fighter's scene
## points at it. The scene is the body (how it looks, its hit shapes, its moves' animations);
## this is the numbers and the move list. Any tier: a normal enemy, a stronger one, a
## mini-boss, a boss - all the same kit.

enum Tier { NORMAL, STRONG, MINI_BOSS, BOSS }

## Its name (shown in "what hit you" and the recordings).
@export var title := "Fighter"
## Normal enemy, a stronger normal enemy, a mini-boss or a boss.
@export var tier := Tier.NORMAL
## Its health, in your hits: 10 = one pistol shot (an Undertaker), 2 = one assault rifle bullet.
## Changed while some are alive (the Lab), they change at once and keep their share (half stays half).
@export var max_health := 10.0:
	set(v):
		if v != max_health:
			max_health = v
			emit_changed()
## Health your close moves can tear out of it in all (docs/rip_it_out.md). -1 = the rip book's
## share of its health, at most the book's cap. 0 = nothing to rip.
@export_range(-1.0, 500.0, 0.5, "or_greater") var rip_supply := -1.0
## The most health one rip of yours (a punch into it, opened by your parry) takes from it. 0 = no limit: a rip kills it.
## A boss needs one, or your first parry ends the fight.
@export_range(0.0, 500.0, 0.5, "or_greater") var rip_most := 0.0
## ONLY THE RIGHT ANSWER HURTS IT. How much a hit of yours does while it isn't open, as a share: 1 = all of it, as for everybody else; less = it
## only scratches. It's open after you parry it or hit it with a shot of its own sent back on time (Opens For). What you send back at it always hurts in full.
@export_range(0.0, 1.0, 0.01) var unearned_damage := 1.0
## Those scratches give you no health back (the rally). Off = they do, as with everybody else.
@export var scratches_dont_heal := true
## The right answer opens it for this many seconds: it stops, its own cuts in the air are gone, nothing comes at you. A dodge never opens it.
## 0 = as its moves say (MoveDef.parry_down).
@export_range(0.0, 5.0, 0.05) var opens_for := 0.0
## Your first cut (or rip) into that opening takes at least this much, however slow you are. Then it's on its feet again. 0 = none of
## that: every hit of yours does its normal damage for as long as it's open.
@export_range(0.0, 500.0, 0.5, "or_greater") var deep_cut := 0.0
## That cut gives you at least this much health back (with Deep Cut above 0): this, or all you can still win back with the rally if that's more.
@export_range(0.0, 200.0, 1.0) var deep_cut_heals := 0.0
## IT PARRIES YOU. After this many hits you didn't earn it puts its guard up, as soon as its blade is free. 0 = never.
@export_range(0, 20) var guards_after := 0
## Hits further apart than this many seconds don't add up for that.
@export_range(0.5, 20.0, 0.5) var guards_within := 4.0
## Against a blade or a fist it only guards while you're this near (metres), and drops it to come after you when you step back. Shots it guards
## against from any distance.
@export_range(1.0, 60.0, 0.5) var guards_near := 6.0
## It only guards against a blade it sees coming: you run or dash at it, or swing. Stop, and after this many seconds it drops its guard and
## attacks instead. Less = it uses your hesitation sooner.
@export_range(0.0, 2.0, 0.05) var guard_patience := 0.25
## The move that is its guard: its animation calls guard_up() and guard_down(). Between them it catches what comes from the front.
@export var guard_move := &""
## What it answers with when your blade meets its guard: a swing you can parry.
@export var guard_answer := &""
## It parries your grappling hook: unless it's open, it knocks the hook away and it comes straight back to you. Open, the hook catches it and pulls
## you in.
@export var parries_hook := false
## Shots that meet its guard come back as this.
@export var guard_sends: VolleyDef
## Hits landing higher than this above its feet (metres) count as head hits: the weapon's
## head bonus (a critical). 0 = no head.
@export var head_height := 1.5
## Your hits land on its body parts (its BodyParts, on its bones), wherever they are as it moves: what you see is what you hit.
## Off = they land on one standing shape round it, from its feet up, wherever its body is.
@export var hits_on_parts := false
## How much bigger than each body part your sword, fist, slam and dash count it, metres (your shots: exactly on the part).
## More = easier to hit; 0 = only the body itself.
@export_range(0.0, 0.5, 0.01) var part_reach := 0.15

## One hit of yours with any of these tags kills it, whatever its health ("melee", "slam": get up
## close and it's over). Empty = only its health counts.
@export var dies_to := PackedStringArray()
## Health you get back for killing it with a melee hit or a slam (those kill it at once). More = worth going for; 0 = nothing.
@export_range(0.0, 100.0, 1.0, "or_greater") var dies_to_heal := 0.0

## What your hits do to it while it's open (after an attack that missed, or knocked down), times this.
## More = waiting for your moment is worth more; 1 = the same as always.
@export_range(0.5, 10.0, 0.1, "or_greater") var open_damage := 1.0
## How it bleeds, in the drawn comic and in the pixel look: the wounds that stay on it, and what flies out of it (Bleeding). Empty = it doesn't.
@export var wounds: WoundLook

@export_group("Codex")
## Kit bosses keep their codex page and death line here (with each move's label, codex_tell
## and codex_answer). The line under its name ("Boss 10 - the duellist").
@export var subtitle := ""
## What it is, in a sentence or two.
@export_multiline var about := ""
## How to hurt it: its weak spots, what works.
@export_multiline var hurt := ""
## What changes in its later phases.
@export_multiline var phase_text := ""
## The death screen's headline when it kills you (empty = "YOU DIED").
@export var death_title := ""

@export_group("Senses")
## It notices you within this many metres when it can see you (not through walls), and fights
## you from then on. More = it spots you from further away; less = you can get closer unseen.
@export var sight_range := 30.0
## It notices you this close even when it can't see you (it hears you behind the wall). More =
## harder to sneak past or hide from; less = you can creep right up to it.
@export var hear_range := 5.0
## Further than this from every player (metres), not fighting, it sleeps: it does nothing but
## look again about once a second. Less = far ones cost nothing sooner; more = they stay ready
## (a sentry you might snipe from afar). Never less than its sight range.
@export var sleep_beyond := 60.0
## Further than this (metres), not fighting, it thinks only a few times a second instead of
## every frame. Less = cheaper crowds; more = sharper far ones. 0 = always every frame.
@export var dozing_beyond := 35.0
## Once it fights you, you get this far from where it stood (its home, metres) and it gives up:
## it walks back home and forgets you (until it notices you again). Less = easy to shake off;
## more = it chases you far. 0 = never (in an arena it never gives up).
@export var give_up_range := 45.0

@export_group("Patrol")
## Walking its round (an EnemyGroup with a path under it), it goes at this share of its walking speed. More = it's back sooner;
## less = a slow guard.
@export_range(0.05, 1.0, 0.05) var round_speed := 0.3
## ...and it sees this many degrees to each side of where it looks. 70 = in front only: you can come up behind it or let
## it pass. 180 = all round.
@export_range(10.0, 180.0, 5.0) var round_view := 70.0

@export_group("Moving")
## Walking speed, metres per second.
@export var walk_speed := 4.5
## How fast it turns toward you when not in a move, degrees per second.
@export var turn_speed := 240.0
## Its weight when it turns: seconds it takes to get up to its full turning speed, and to stop from it. More = heavier, it
## swings round; less = sharper; 0 = at once, and then a fast one twitches when you dash past it.
@export_range(0.0, 1.0, 0.01) var turn_ease := 0.06
## The distance it likes to fight from (metres, centre to centre): it walks in when you're
## further, backs off a little when you're much closer.
@export var keep_distance := 2.4
## How hard it is to move with hits that push, lift or pull (1 = a normal body; 2 = about a quarter as far; at the
## Lab's enemy_too_heavy or more, times its size, hits don't move it and a pull doesn't bring it).
@export_range(0.1, 20.0, 0.1, "or_greater") var weight := 1.0
## You run into it like a wall. Off = you run right through it and lose no speed (small ones); it can still hit you and be hit.
@export var blocks_you := true
## With Blocks You: your dash goes through it all the same (THE VOW: getting past one of them is the whole fight).
@export var dash_through := false
## It circles you: how fast it walks round you at its distance (metres per second). 0 = it
## stands there between attacks. More = harder to aim at, more restless.
@export var circle_speed := 0.0
## Circling: it goes one way for a random time between these two (seconds), then may turn back.
## Less = jumpier, hard to read; more = long smooth circles.
@export var circle_turn := Vector2(2.0, 5.0)
## Coming at you, or waiting its turn, it heads for where you'll be in this many seconds, not where you
## are: it cuts you off. More = running straight away gets you caught; 0 = it runs after you.
@export_range(0.0, 3.0, 0.05) var cuts_off := 0.0
## It keeps behind your back, at its keep_distance: turn and it goes round you again. Off = it comes from
## wherever it is.
@export var stays_behind := false
## You're on another floor: it leaps there when it can, up to this many metres higher (down: any
## height). 0 = it doesn't leap, it takes the ramps and stairs. More = going up a floor saves you for less long.
@export_range(0.0, 30.0, 0.5, "or_greater") var jumps_floors := 0.0
## You stand on something small (a block, a ledge): it leaps up right beside you, this far from you, in metres. 0 = it only comes down
## further off (4.5 metres or more), so you're safe from it up there. (Only when it leaps at all: the setting above.)
@export_range(0.0, 4.0, 0.1) var leaps_beside_you := 0.0
## The sound of that leap.
@export var floor_jump_sound: SoundDef
## When you stand higher than any of its attacks reach (MoveDef max_rise) and there's no way up to you, it gets out of your
## sight and waits there until you come down. Off = it stays in the open and can be shot freely.
@export var hide_out_of_reach := false

## (Not in the Lab) The settings of this file that do nothing on it, because it has a way of its own to get around: the Lab leaves them out.
@export var unused := PackedStringArray()
@export_group("Your speed")
## You go faster than it does: it speeds up too, by this share of the difference (walking, circling, charging).
## 0.5 = half of it: at 30 m/s one that walks 10 goes 20. 0 = never, you leave it behind. Above 1 = faster than you,
## whatever you do: it catches you.
@export_range(0.0, 1.5, 0.05) var keeps_up := 0.0
## It can't catch you from behind, so it goes where you'll come by: it looks this many seconds ahead along your way, and
## if you keep running the same lap it knows the rest of it. More = it's in front of you more often; 0 = it only
## follows you.
@export_range(0.0, 8.0, 0.1) var gets_ahead := 0.0
## It starts its attacks, and turns, for where you'll be when they land: 1 = all the way, 0 = for where you are now (at
## speed you're gone by then). More = running straight on gets you hit, changing your way saves you.
@export_range(0.0, 1.0, 0.05) var aims_ahead := 0.0

@export_group("Moves")
## How fast all its attacks play: the wind-up, the blow and getting back. More = less time to read them and less time after them.
## How fast it runs and how long it rests have their own settings; each move's Wind-Up Time changes only that.
@export_range(0.25, 3.0, 0.05) var attack_speed := 1.0
## The most attacks it can do in a row, one straight out of the other. After that many it has to stop: it gets back from the last
## one, rests, and only then goes on. Less = more moments for you. 0 = no limit: only Follow-Up Chance decides.
@export_range(0, 20) var longest_string := 0
## Everything it can do. Each has an animation of the same name in its Moves player.
@export var moves: Array[MoveDef] = []
## After a move ends it waits a random time between these two (seconds) before picking the
## next one. Less = more relentless; more = more room to hit back.
@export var rest_min := 0.4
## The longest wait between moves (seconds; see rest_min). More = slower, more breathing room.
@export var rest_max := 1.0
## The move it gets back up with after it was knocked down (a hop back...). Empty = none: it
## just stands up and goes on.
@export var after_down := &""

@export_group("Group")
## How much of the shared attack tickets one of its attacks takes (Lab > Enemies > All enemies > enemy_attackers:
## 3 around you). Without a ticket it keeps back and waits its turn while others attack. 0 = it
## never waits (a boss with adds). More = it counts as several attackers (a big one). A move that only shoots
## counts as one shooter instead (enemy_shooters, next to it in the Lab).
@export_range(0, 5) var attack_cost := 1
## At most this many of its kind near each other attack at the same time: 1 = they take turns, the one that
## waited longest next, as soon as this one's attack is out. 0 = any number (only the tickets count).
@export_range(0, 20) var take_turns := 0
## ...counting the ones within this many metres of it. Two groups further apart each take their own turns.
@export_range(1.0, 200.0, 1.0) var turns_within := 40.0
## The pitch of its voice, a different one for each that comes, in this order and round again (1 = as made, 2 = an
## octave up). Empty = they all sound the same.
@export var voices := PackedFloat32Array()
## While it waits its turn it stays this many metres further out than keep_distance. More = the
## crowd hangs back wider; less = they crowd you while they wait. (A Sidekick never waits further
## off than its kick reaches: from there it couldn't ask for its turn.)
@export var wait_distance := 3.0
## Others of its kind near it keep this far apart (metres) as they move. More = a wider spread
## around you; 0 = they bunch up.
@export var spread := 2.0
## When one near it (Lab > Enemies > All enemies > enemy_pack_range) notices you, it comes too. Off = it notices you only
## on its own (a lone sentry, a boss).
@export var joins_pack := true
@export_group("Music")
## Its own fight music, from when it notices you until it dies (a boss). Empty = the place's.
@export var music: AudioStream

@export_group("Phases")
## Its phases after the first, in order (each starts at its health mark).
@export var phases: Array[PhaseDef] = []
## It answers the last thing you did to get out of the way (a dash, a jump, a slide) with the move made for it (MoveDef.answers), this
## often: 0 = never, 1 = every time. Less than 1 = you can't be sure.
@export_range(0.0, 1.0, 0.05) var answer_chance := 0.6
## Seconds before it can have seen what you did: its reaction time. Less = it's there almost as you do it.
@export_range(0.0, 2.0, 0.05) var answer_delay := 0.2
## It doesn't answer something older than this, seconds.
@export_range(0.1, 5.0, 0.1) var answer_within := 1.2
## It answers your habits from the start (otherwise only from a phase that does).
@export var answers_habits := false
## Reading your habits: nearer than this (metres) counts as you fighting close. More = it
## thinks you're a close fighter sooner.
@export var close_within := 4.0
## Reading your habits: faster than this (metres per second) counts as you always moving.
## Less = it calls you mobile sooner.
@export var moving_over := 3.0
## Reading your habits: how long it remembers how you fight (seconds; older play fades). Less =
## it changes its mind fast when you change your style; more = it holds a grudge.
@export var habit_memory := 20.0
## Reading your habits: one side of a pair counts as your habit when it's this much of the
## two (0.5 to 1). Less = it decides on a habit from a slight lean; more = only a clear one.
@export_range(0.5, 1.0, 0.05) var habit_share := 0.6

## It learns which side you always dash to: after this many dashes there, the moves made for it (MoveDef.at_your_dash) send a second
## cut to where that dash would end. It forgets when you mix your sides, or after Habit Memory seconds. More = it learns later, 0 = never.
@export_range(0, 5) var dash_habit_after := 0

## How it comes into its hall, instead of the 3-2-1: it cuts its way in through the wall behind its place. Empty, or no wall there: the usual
## 3-2-1.
@export var way_in: WayInDef

@export_group("Surroundings")
## Liquids that do nothing to it (drop their files in: res://resources/liquids/lava.tres...).
## Lava on the list: lava doesn't burn it, and its paths go straight across lava, so it can
## chase you over it or wait in the middle where you can't follow. Water on the list: water
## doesn't slow it down or float it (it walks along the bottom). Empty: everything affects it
## like everyone else (lava burns it, water slows and floats it). docs/liquids.md.
@export var unaffected_by: Array[LiquidKind] = []

@export_group("Conditions")
## Its conditions' meters, times this (on top of its tier: the Lab's Status effects tab). Bigger =
## harder to set burning, frozen...; smaller = it catches everything quickly.
@export_range(0.1, 10.0, 0.05) var condition_meter := 1.0
## How strong conditions are on it (damage, how long they last), times this (on top of its tier).
@export_range(0.0, 3.0, 0.05) var condition_strength := 1.0
## Per condition: 0 = immune, 0.5 = resistant, 2 = weak (its meter fills twice as fast).
## Not listed = normal.
@export var condition_resist: Dictionary[ConditionDef, float] = {}


## Does this hit end it on the spot (dies_to)?
func dies_to_hit(hit: HitInfo) -> bool:
	for t: String in dies_to:
		if hit.has(t):
			return true
	return false


## Its settings that can't do anything on it: the Lab leaves them out (LabEnemyTabs).
func lab_leaves_out() -> Array:
	var all := moves.duplicate()
	for p in phases:
		if p != null:
			all.append_array(p.add_moves)
	var out := ["unused"] + Array(unused)
	if not all.any(func(m: MoveDef) -> bool: return m != null and (not m.followups.is_empty() or m.after_miss != &"" or m.answers != "")):
		out.append("longest_string")   # (nothing of it ever leads straight on into something else)
	var by_dash := all.any(func(m: MoveDef) -> bool: return m != null and m.at_your_dash != null)
	if not by_dash:
		out.append("dash_habit_after")
	if guard_move == &"":   # (it has no guard to put up)
		out.append_array(["guards_after", "guards_within", "guards_near", "guard_patience"])
	if not all.any(func(m: MoveDef) -> bool: return m != null and m.answers != ""):
		out.append_array(["answer_chance", "answer_delay", "answer_within"])
	var for_habits := all.filter(func(m: MoveDef) -> bool: return m != null and m.habit != "").map(func(m: MoveDef) -> String: return m.habit)
	if for_habits.is_empty():   # (none of its moves is made for a habit of yours)
		out.append_array(["answers_habits", "habit_share"])
		if not by_dash:   # (the side you dash to is remembered that long too)
			out.append("habit_memory")
	if not for_habits.has("close") and not for_habits.has("far"):
		out.append("close_within")
	if not for_habits.has("mobile") and not for_habits.has("still"):
		out.append("moving_over")
	if dies_to.is_empty():
		out.append("dies_to_heal")
	return out


## The settings that only mean something with a switch on (the Lab shows them only then).
func lab_needs() -> Dictionary:
	var guards := {"guards_after": [LabKnobs.SOME]}
	var answers := {"answer_chance": [LabKnobs.SOME]}
	return {"leaps_beside_you": {"jumps_floors": [LabKnobs.SOME]}, "part_reach": {"hits_on_parts": [true]}, "deep_cut_heals": {"deep_cut": [LabKnobs.SOME]}, "turns_within": {"take_turns": [LabKnobs.SOME]},
		"guards_within": guards, "guards_near": guards, "guard_patience": guards, "answer_delay": answers, "answer_within": answers}
