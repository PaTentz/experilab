@tool
class_name ShotDef
extends HitPayload
## One kind of projectile (docs/projectiles.md), an enemy's or yours: how it looks, how it flies,
## what its hit is (the shared HitPayload: damage, tags, flags, conditions, push, lift, pull), and
## what happens when it ends. How many are fired at once, in what shape and
## aimed how is a VolleyDef; a move fires volleys from its animation (Fighter.shoot). Make a new
## projectile = a new file in res://resources/enemies/shots/ (copy one that's close).

enum Shape { LINE, CROSS, RING }   ## what `shape` means, in the same order

const BALL: ShotBody = preload("res://resources/enemies/shot_bodies/ball.tres")

## Its name for you ("Killed by: ember"); empty = the file's name.
@export var label := ""

@export_group("Look")
## Its colour (it glows in it).
@export var color := Color(1.0, 0.25, 0.55)
## Its size: the radius of its body and of its hit, in metres. Bigger = easier to see, harder
## to slip past.
@export_range(0.05, 3.0, 0.01, "or_greater") var radius := 0.3
## How long it is across its flight, end to end, in metres: a flying cut. It hits and can be parried anywhere along it.
## More = harder to step aside of. 0 = just its size above.
@export_range(0.0, 30.0, 0.1, "or_greater") var long := 0.0
## (A long one) which way it lies, degrees: 0 = level, jump over it or slide under it; 90 = upright, step aside of it.
@export_range(-90.0, 90.0, 1.0) var slant := 0.0
## (A long one) what it's shaped like:
## Line: one cut. Cross: two, across each other: you fit between its arms. Ring: a wheel, as wide as it's long above: you fit through its middle.
@export_enum("Line", "Cross", "Ring") var shape := 0
## (A long one) seconds it hangs in the air where it's made, being drawn, before it flies at you. It does nothing to you until then, and opening
## the one who draws it wipes it out. More = more time to see what's coming. 0 = it flies at once.
@export_range(0.0, 5.0, 0.05) var draws := 0.0
## What it looks like (a ShotBody file: resources/enemies/shot_bodies/): ball, bolt (stretched along its
## flight: fast, sharp shots), disc (flat), or a new one. Empty = the ball.
@export var body: ShotBody
## Its own light on what it passes (pretty, costs more: only a few at a time get one).
@export var glow := false
## Optional: its own look (a scene), in place of the ball, bolt or disc.
@export var look: PackedScene
## It spins flat as it flies, degrees per second (a boomerang, a saw blade); 0 = it doesn't.
@export_range(-3600.0, 3600.0, 10.0) var spin := 0.0

@export_group("Trail")
## A ribbon in its colour behind it as it flies, covering this many seconds of its way. More = longer, 0 = none.
@export_range(0.0, 3.0, 0.05) var trail_time := 0.0
## How wide the ribbon is where it leaves the shot, compared with the shot's size (1 = the same); it thins out behind.
@export_range(0.05, 4.0, 0.05) var trail_width := 0.8

@export_group("Flight")
## How fast it starts, metres per second. More = less time to react.
@export_range(0.0, 200.0, 0.5, "or_greater") var speed := 14.0
## Speed gained every second (minus = it slows down). Slow starts that speed up read well.
@export_range(-100.0, 100.0, 0.5) var accel := 0.0
## It never goes slower than this...
@export_range(0.0, 200.0, 0.5, "or_greater") var min_speed := 0.0
## ...or faster than this.
@export_range(0.0, 400.0, 0.5, "or_greater") var max_speed := 120.0
## Pull down, metres per second each second (0 = a straight line; ~20 = a lobbed rock).
@export_range(0.0, 60.0, 0.5) var gravity := 0.0
## How fast it turns toward you, degrees per second (0 = it doesn't home). More = harder to
## shake off.
@export_range(0.0, 720.0, 1.0) var homing := 0.0
## For how many seconds it homes (after that it flies on straight: you can sidestep it late).
@export_range(0.0, 20.0, 0.1) var homing_for := 2.0
## It curves the whole way, degrees per second (minus = the other way). A ring of curving shots
## makes a whirl.
@export_range(-360.0, 360.0, 1.0) var curve := 0.0
## It weaves side to side, this many metres each way (0 = no weave)...
@export_range(0.0, 10.0, 0.05) var wave := 0.0
## ...this many times a second.
@export_range(0.0, 10.0, 0.05) var wave_rate := 1.0
## It stops after this many seconds of flight (0 = never)...
@export_range(0.0, 10.0, 0.05) var pause_after := 0.0
## ...hangs there this long...
@export_range(0.0, 10.0, 0.05) var pause_for := 0.5
## ...then turns to where you are now before it goes on (off: it goes on the way it was going).
@export var then_aim := true
## ...at this speed (0 = its starting speed).
@export_range(0.0, 200.0, 0.5) var then_speed := 0.0
## Sent back by you, it flies straight where you aim instead of falling on the way.
@export var back_straight := false
## Times it bounces off walls, floors and ceilings before it ends (0 = it ends on the first).
@export_range(0, 20) var bounces := 0
## How much of its speed it keeps on each bounce (1 = all of it, a hard rubber ball; 0.5 = half: a
## bomb that hops a few times and settles).
@export_range(0.05, 1.0, 0.05) var bounce_keep := 1.0
## Seconds it lives before it ends by itself.
@export_range(0.1, 30.0, 0.1) var life := 6.0
## (Your shots) it flies on through what it hits instead of ending there, hitting each thing once on
## the way out (and once more on the way back, if it comes back). Walls still stop it.
@export var pierce := false

@export_group("Growing")
## It grows as it flies: its radius by this many metres a second, the hit too. Below 0 = it shrinks, when Grows To is less than its Radius. 0 = it stays as it is.
@export_range(-10.0, 20.0, 0.05) var grows := 0.0
## ...until its radius is this, in metres. (Only when Grows isn't 0.)
@export_range(0.05, 30.0, 0.05, "or_greater") var grows_to := 2.0
## (A long one: Long is set) it gets this much longer a second, in metres: a cut that widens, a ring that opens. 0 = it stays as it is.
@export_range(0.0, 100.0, 0.5) var long_grows := 0.0
## ...until it's this long, in metres.
@export_range(0.5, 200.0, 0.5, "or_greater") var long_to := 40.0

@export_group("Along the floor")
## It runs along the floor, over bumps and slopes. Fired in the air, it falls to the floor first.
@export var crawls := false
## It also goes up walls, over their tops and down again, and along ceilings. Off = a wall ends it, and at an edge it falls.
@export var climbs := true

@export_group("Circling")
## It circles round who fired it, this far out, in metres, and then flies off. 0 = it flies off at once. (Fired as a ring, they spread out evenly.)
@export_range(0.0, 30.0, 0.1) var circles := 0.0
## Seconds it circles.
@export_range(0.1, 60.0, 0.1) var circle_time := 2.5
## How fast it goes round, in degrees a second. Below 0 = the other way round.
@export_range(-1080.0, 1080.0, 5.0) var circle_turn := 180.0
## Then it flies at you. Off = straight out, away from who fired it.
@export var circle_aims := true

@export_group("Staying")
## It stays: No. Sticks: where it hits a wall or a floor. Hangs: it stops in the air, or where it hits something before that. Either way it waits, and then it ends as its file says
## (Blast Radius, Split, what it leaves). Touching it before that hurts like any shot.
@export_enum("No", "Sticks", "Hangs") var stays := 0
## Hangs: seconds it flies before it stops.
@export_range(0.05, 20.0, 0.05) var hangs_after := 0.8
## Seconds it stays before it ends by itself.
@export_range(0.05, 120.0, 0.05) var stays_for := 4.0
## Somebody this near sets it off before that, in metres. 0 = it only waits its time.
@export_range(0.0, 30.0, 0.1) var wakes_near := 0.0
## ...this many seconds after they came near: it swells meanwhile. It also swells this long before its time is up. More = more time to get away.
@export_range(0.0, 5.0, 0.05) var wakes_in := 0.4

@export_group("Coming back")
## Seconds out before it stops and flies straight back to whoever threw it, along the way it
## came (a boomerang: what it went through going out, it goes through again); 0 = it never comes
## back. A wall or floor on the way out turns it back early. Back at them it is caught (it ends
## quietly, nothing blasts). Their weapon can also call it back sooner (a Recall action).
@export_range(0.0, 10.0, 0.05) var returns_after := 0.0
## How much it slows by the end of the way out (0 = not at all; 0.7 = down to 30% of its speed: it
## hangs out there for a moment before it comes back).
@export_range(0.0, 0.95, 0.05) var out_slow := 0.0
## Its top speed coming back, times its own speed (1 = the same; more = it snaps back).
@export_range(0.2, 4.0, 0.05) var return_speed := 1.2
## Seconds it takes to get up to that speed again once it turns (0.05 = at once; more = a slow
## start back, easier to see coming).
@export_range(0.0, 2.0, 0.05) var return_ramp := 0.25

@export_group("When it ends")
## Where it ends (on a wall, on you, or when its life runs out) it blasts everything round it
## within this many metres (0 = no blast). Walls stop the blast.
@export_range(0.0, 20.0, 0.1) var blast_radius := 0.0
## The blast's damage at its middle (less toward its edge).
@export var blast_damage := 15.0
## (Yours) how hard your own blast throws you, in m/s, when you're within its blast_radius (the
## closer, the harder: blast-jump off it). 0: it doesn't move you.
@export_range(0.0, 40.0, 0.5) var self_push := 0.0
## (Yours) how much that push points up (0 = straight away from the blast, 1 = always up).
@export_range(0.0, 1.0, 0.05) var self_push_up := 0.45
## (Yours) damage your own blast does to you at its middle (0: blast-jumps are free).
@export var self_damage := 0.0
## It breaks into this volley where it ends (a ball that bursts into a ring). Empty = none.
@export var split: VolleyDef
## Also when its life runs out in the air (off: only when it hits something).
@export var split_in_air := true
## It leaves this scene behind on the floor under where it ends (a fire patch, a puddle)... (a
## file path, not the scene itself: loaded when it's first needed, so the game's helpers exist)
@export_file("*.tscn") var leave := ""
## ...for this many seconds.
@export_range(0.5, 60.0, 0.5) var leave_time := 5.0

## (An enemy's) the burning line it cuts into the floor it flies over and the wall it ends on, when it misses you. A moment later blades
## come up through it (SlitDef). Only for a long one that reaches the floor or a wall. Empty = it cuts nothing.
@export var slit: SlitDef

## (An enemy's) something that spreads over the floor from where it ends. Empty = nothing.
@export var spreads: SpreadDef
## Something solid that comes out of the floor or wall it hits; when it hits you, or its time is up in the air, out of the floor under it. Empty = nothing.
@export var raises: SolidDef

@export_group("Hatching")
## (An enemy's) what comes out of it where it lands: an enemy's scene (a file path: loaded when it's first needed).
## Nothing comes out of one you shot in the air or sent back. Empty = nothing.
@export_file("*.tscn") var hatches := ""
## How many come out of one.
@export_range(0, 20) var hatch_count := 3
## At most this many alive from the same thrower: more than that and less, or nothing, comes out. It keeps the room from
## filling up.
@export_range(0, 60) var hatch_most := 5
## They die when the one that threw them dies.
@export var hatch_dies_with_it := true
## How it looks when it bursts, landing or shot in the air. Empty = the small puff every shot ends with.
@export var bursts: BurstLook
@export_group("Shot in the air")
## You can shoot it while it flies. Yours then blasts bigger than when it touches something (the rifle's grenade); an
## enemy's bursts with nothing coming of it. This is how close to it a bullet must pass, in metres. More = easier to hit, 0 = it can't be shot.
@export_range(0.0, 3.0, 0.05) var shoot_size := 0.0
## Seconds after you fire it before it can be shot, so a held trigger doesn't set it off in your face. 0 = at once.
@export_range(0.0, 2.0, 0.05) var shoot_after := 0.0
## How far the blast reaches when you shoot it in the air, in metres.
@export_range(0.0, 20.0, 0.1) var air_blast_radius := 0.0
## The damage at the middle of that blast (less toward its edge).
@export var air_hit_damage := 0.0
## How hard that blast throws you when you're within it, in m/s (the closer, the harder). 0 = it doesn't move you.
@export_range(0.0, 40.0, 0.5) var air_self_push := 0.0
## How much that throw points up: 0 = straight away from the blast, 1 = straight up.
@export_range(0.0, 1.0, 0.05) var air_self_push_up := 0.45
## Damage that blast does to you in its middle. 0 = none.
@export var air_self_damage := 0.0

@export_group("Its explosion's look")
## How its blast looks. Empty = like every other explosion (Fx.explosions).
@export var explosion: ExplosionLook
## ...and when you shot it in the air. Empty = the same as the one above.
@export var air_explosion: ExplosionLook
## The sparks that fly off an enemy it hits (or its blast). Empty = its weapon's.
@export var hit_sparks: HitSparkLook
## ...and when you shot it in the air. Empty = the same as the ones above.
@export var air_hit_sparks: HitSparkLook

@export_group("Sound")
## When it's fired (once per burst of its volley, not per projectile).
@export var fire_sound: SoundDef
## When it ends.
@export var end_sound: SoundDef


func _init() -> void:
	tags = PackedStringArray(["shot"])   # (how your side reads an enemy's projectile; its blast reaches with half its conditions)


## Its settings that do nothing on an enemy's shot as it's made: the Lab leaves them out (LabEnemyTabs; your own weapons say theirs).
func lab_leaves_out() -> Array:
	var out := ["pierce", "self_push", "self_push_up", "self_damage", "air_blast_radius", "air_hit_damage", "air_self_push", "air_self_push_up", "air_self_damage"]   # (only yours use these)
	if long <= 0.0:
		out.append_array(["shape", "draws", "long_grows", "long_to"])
	if split == null:
		out.append("split_in_air")
	if leave == "":
		out.append("leave_time")
	if hatches == "":
		out.append_array(["hatch_count", "hatch_most", "hatch_dies_with_it"])
	return out


## Its settings that do nothing till another one is set: the Lab shows them only then.
func lab_needs() -> Dictionary:
	var stay := [ShotStay.Kind.STICKS, ShotStay.Kind.HANGS]
	var round_you := {"circles": [LabKnobs.SOME]}
	var flies := {"crawls": [false]}
	return {"wave": flies, "wave_rate": flies, "pause_after": flies, "pause_for": flies, "then_aim": flies, "then_speed": flies, "out_slow": flies, "climbs": {"crawls": [true]}, "circle_time": round_you, "circle_turn": round_you, "circle_aims": round_you, "hangs_after": {"stays": [ShotStay.Kind.HANGS]},
		"stays_for": {"stays": stay}, "wakes_near": {"stays": stay}, "wakes_in": {"stays": stay}, "long_to": {"long_grows": [LabKnobs.SOME]}}


## The body it has, its own or the ball.
func body_now() -> ShotBody:
	return body if body != null and body.mesh != null else BALL


## Its name for you.
func title() -> String:
	if label != "":
		return label
	var f := resource_path.get_file().get_basename()
	return f.replace("_", " ") if f != "" else "shot"


## Start reading, on a thread, the scenes it (and what it splits into) leaves on the floor, so
## the first one landing mid-fight doesn't read a file then (fire.tscn: ~56 ms). A fighter
## warms its moves' shots as it comes; the player its weapons'.
func warm(depth := 0) -> void:
	if depth > 4:
		return
	BackgroundReader.ask(leave)
	BackgroundReader.ask(hatches)
	if split != null:
		split.warm(depth + 1)
