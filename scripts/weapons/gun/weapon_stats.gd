class_name WeaponStats
extends Resource
## All the numbers of a gun: how it shoots, aims, kicks and reloads. One file per gun
## (resources/weapons), its section in the Lab; the Arsenal gives you your own copy, the Gun reads it.

const RIGHT_MOUSE_MOST := 2   ## (right_mouse) the most right mouse uses a gun has: two abilities and aiming
const CAN_AIM := {"ads_enabled": [true], LabKnobs.ANY: [{"Loadout/aim_needs_scope": [false]}, {"ads_scope": [true]}]}   ## can_aim(), as the Lab asks it (lab_needs)
const AIMING: Array[String] = ["ads_time", "ads_zoom", "ads_spread_mult", "ads_move_mult", "ads_sens_mult", "ads_keeps_run", "ads_keeps_air", "kick_aiming", "bolt_unscopes"]   ## what only does something while you aim

signal loadout_changed   ## in_loadout was flipped (the Arsenal drops it from your hands if you held it)

@export_group("Loadout")
## This weapon exists in the game. Off: it's gone. No number key (the ones after it move up), not on the wheel or
## in the ring, not on the LOADOUT page, not in the guide; holding it, the first one left comes up. Its settings stay
## here, so you can still tune it.
@export var in_loadout := true:
	set(v):
		if v != in_loadout:
			in_loadout = v
			loadout_changed.emit()

@export_group("Damage")
@export var damage := 5.0   ## damage of one bullet (one pellet, for a shotgun). 10 = a pistol shot, which kills an Undertaker (10 health)
@export var head_mult := 1.5   ## damage on a head hit (players, enemies with a head) compared with a body hit: 1.5 = 50% more, 1 = no bonus. Bosses have their own weak spots instead
@export var fire_rate := 10.0           ## attack speed: shots per second while holding the trigger. More = faster, empties the magazine sooner (60 is the most)
@export var max_range := 250.0   ## the farthest a shot can hit, in metres

@export_group("Pellets")
@export var pellets := 1                ## bullets per shot (a shotgun fires a cone of them)
@export var falloff_start := 0.0        ## full damage up to this distance in metres, then it drops off (0 = no drop-off)
@export var falloff_end := 0.0          ## from this distance (metres) on, damage is at its lowest
@export var falloff_min_mult := 1.0   ## the lowest damage at long range (0.5 = half damage)

@export_group("Accuracy")
@export var spread_first := 0.002       ## how inaccurate the first shot is (0 = dead on)
@export var spread_max := 0.012         ## how inaccurate shots get after holding the trigger for a while
@export var spread_ramp_shots := 6      ## how many shots it takes to go from the first-shot accuracy to the worst
@export var spread_air := 0.008         ## extra inaccuracy while you're in the air

@export_group("Stance Spread")
@export var spread_move := 0.02         ## extra inaccuracy while running at full speed (less when slower)
@export var spread_crouch_mult := 0.6  ## accuracy bonus when crouched and slow (0.6 = 40% tighter)
@export var spread_recover := 9.0      ## how quickly accuracy adjusts when you stop, crouch or land (higher = faster)
@export_range(0.0, 1.0, 0.01) var spread_still_mult := 1.0         ## how tight hip fire gets once you stand still a moment (0.3 = 70% tighter; 1 = standing still doesn't help)
@export_range(0.0, 1.0, 0.01) var spread_still_crouch_mult := 1.0  ## the same crouched and still, on top of the crouch bonus (lower = tighter; 1 = no extra)
@export var still_settle_time := 0.35   ## seconds of standing still before that full steadiness is reached (it builds up; moving loses it fast). Less: stop-and-shoot works sooner

@export_group("Crosshair")
@export_enum("cross", "circle", "dot", "small cross:4") var crosshair := 0   ## crosshair style. cross: the gap shows the spread. circle: shows the cone (shotguns). dot: tiny, for precise guns. small cross: a tiny plus, a faint ring shows the spread

@export_group("Recoil")
@export var recoil_climb := 0.012       ## how far the view kicks up with each shot
@export var recoil_climb_shots := 8     ## how many shots kick the view up fully before the climb flattens out
@export var recoil_late_climb_scale := 0.35   ## how much the view still climbs after that (0.35 = 35% of the early kick)
@export var recoil_wiggle := 0.006      ## how much the aim drifts sideways later in a long burst
@export var pattern_reset_time := 0.25  ## stop firing for this many seconds and both the recoil and the spread start fresh, from the first shot. It has to be longer than the time between two shots (1 / Fire Rate), or every shot is a first shot: then Max Spread, Late Recoil Climb and Sideways Recoil never come

@export_group("Aim (ADS)")
@export var ads_enabled := true         ## hold right mouse to aim down sights (off: hip-fire only)
@export var ads_scope := false          ## when fully aimed, the gun hides and a scope frames the view. With Aim Needs Scope on (All guns: recoil and shot feel), only a gun with this on can aim
@export var ads_time := 0.12            ## seconds to raise or lower the sights
@export var ads_zoom := 0.72            ## how much aiming zooms in (0.72 = the view narrows to 72%)
@export var ads_spread_mult := 0.35   ## accuracy while aiming (0.35 = shots spread 65% less)
@export var ads_recoil_mult := 0.7   ## recoil while aiming (0.7 = 30% less). A gun that can't aim (no scope, Aim Needs Scope on) has it on every shot; turning its Aim Down Sights off takes that away too, so its shots then push the view up harder
@export var ads_move_mult := 0.6        ## how fast you move while aiming (0.6 = 60% of normal)
@export var ads_sens_mult := 1.0        ## extra turn-speed change while aiming with this gun, on top of the normal aiming sensitivity (1 = no change)
@export_range(0.0, 1.0, 0.05) var ads_keeps_run := 0.0   ## how much of the running inaccuracy aiming does NOT take away. 0: fully aimed, a shot on the run lands where you aim; 1: aiming doesn't help while you run (stop to shoot)
@export_range(0.0, 1.0, 0.05) var ads_keeps_air := 0.0   ## the same in the air (jumping, falling, on the rope). 0: fully aimed, an air shot lands where you aim; 1: aiming doesn't help in the air

@export_group("How heavy a shot feels")
## How heavy each shot feels. One number sets it all, by the same rules for every gun (Gun:
## Shot feel): the screen shake, the zoom punch, the size of the flash, and how hard a head hit lands (a brief freeze; light guns get none, so a
## fast gun never stutters). Looks and feel only: the shot itself doesn't change.
@export_range(0.0, 1.0, 0.05) var shot_weight := 0.15   ## how heavy each shot feels: 0 = a light tap, 1 = the heaviest (a sniper). More = more shake, zoom punch, a bigger flash and a harder head hit (how the gun moves in your hands: Kick in your hands)

@export_group("Kick in your hands")
## How the gun moves in your hands on each shot (looks only). A charged shot kicks by its charge and a
## second shot (right mouse) as hard as the heaviest, both from these. Every gun's: Gun Kick (All guns).
@export_range(0.0, 0.6, 0.005) var kick_back := 0.093   ## how far it's thrown back toward you, in metres. You see about a third to a half of it: the faster it comes back (Kick Return), the less. More = a heavier, more violent shot
@export_range(0.0, 90.0, 0.5) var kick_up := 13.3   ## how far the barrel tips up, in degrees. More = it rears up, less = it slides straight back
@export_range(0.0, 30.0, 0.5) var kick_side := 0.0   ## a random twist left or right (and a roll) on each shot, in degrees. 0 = every shot the same, more = wilder, shakier hands
@export_range(4.0, 40.0, 0.5) var kick_return := 18.0   ## how fast it comes back into place. Less = slow and floaty, and it's thrown further back; more = a sharp snap back
@export_range(0.0, 1.0, 0.05) var kick_bounce := 0.0   ## how far it overshoots forward as it settles. 0 = it eases straight back, more = it springs past and wobbles
@export_range(0.0, 1.0, 0.05) var kick_aiming := 0.5   ## the share of the kick left while you aim down its sights (0.5 = half). Less = steadier when aimed

@export_group("Controller")
## With a controller: how strongly aim assist helps with this gun (0 = off, 1 = full, 2 = double).
## Off for the shotgun by default: its wide spread is help enough.
@export_range(0.0, 2.0, 0.05) var aim_assist := 1.0

@export_group("Handling")
## How the gun moves in your hands (looks only, never the shot).
@export_range(0.5, 2.5, 0.05) var handling_weight := 1.0   ## how heavy it feels in your hands: more = it follows your turns and moves slower, swings wider and settles later; less = snappy
@export var carry_offset := Vector3(-0.08, -0.1, 0.05)   ## sprinting: where the gun is carried (metres from where it sits: right, up, back)
@export var carry_turn := Vector3(-0.35, 0.0, 0.35)      ## sprinting: how it is turned (pitch up, yaw left, roll left, radians)

@export_group("Magazine")
@export var magazine_enabled := true    ## the gun has a magazine and needs reloading (off: infinite ammo)
@export var magazine_size := 30   ## shots per magazine
@export var reload_time := 1.4   ## seconds a reload takes
@export var auto_reload := true         ## trying to shoot with an empty magazine starts a reload

@export_group("Active Reload")
@export var active_reload_enabled := true ## press reload again while the bar is in the sweet spot for an instant reload and a damage boost
@export var perfect_start := 0.35       ## where the sweet spot starts along the reload bar (0.35 = 35% of the way)
@export var perfect_width := 0.12   ## how wide the sweet spot is (0.12 = 12% of the bar)
@export var jam_slowdown := 1.6         ## missing the sweet spot makes the rest of the reload this much slower (1.6 = 60% slower)
@export var perfect_damage_mult := 1.3   ## damage boost after hitting the sweet spot (1.3 = 30% more)
@export var perfect_buff_time := 4.0   ## how long the damage boost lasts, in seconds

@export_group("Blast Jump")
@export var blast_jump := 0.0           ## look down and shoot: the blast launches you up at this speed in m/s (0 = off)
@export var blast_jump_angle := 40.0    ## how far down (degrees) you must aim for the blast to launch you
@export var blast_jump_push := 0.6      ## when aiming at an angle, how much the blast also pushes you sideways
@export var blast_jumps_in_air := 2     ## how many blast jumps you get per jump (landing gives them back)

@export_group("Charge")
@export var charge_time := 0.0          ## hold the trigger this many seconds for a full charge, let go to shoot (only when its shot's action has the Charge trigger, the rail's; 0 = no charging)
@export var charge_min := 0.3           ## damage of an uncharged shot (0.3 = 30% of a full charge)
@export_range(0.1, 1.0, 0.05) var charge_min_speed := 0.4   ## (a gun that fires something that flies: a bow) how fast an uncharged shot flies (0.4 = 40% of a full draw's speed). Less = a quick tap barely lobs it
@export var charge_spread_mult := 0.15  ## accuracy at full charge (0.15 = 85% tighter; charging steadies your aim)
@export var pierce := 0                 ## a fully charged shot goes through this many targets (walls still stop it)

@export_group("Bullet Drop")
## Past `drop_start` metres the shot bends down (it still lands at once: no travel time). The
## drop grows faster the further it goes: drop_at_200 metres lower at 200 m, more beyond.
@export var drop_start := 0.0           ## metres the shot flies dead straight before it starts to drop (0 = no drop at all)
@export var drop_at_200 := 0.0          ## how far below where you aimed it lands at 200 m, in metres. More: long shots need more aiming high; 0 = no drop

@export_group("Casings")
## An empty casing flies out of the gun with every shot. Off: nothing does (a gun that keeps its own, like
## the hand cannon's drum). How long they lie around is one setting for every gun (FX, Shell casings).
@export var drops_casing := true

@export_group("Bolt Action")
## After each shot you work the bolt (the time between shots, `fire_rate`): the casing flies
## out as the bolt comes back. Off: the gun cycles by itself and the casing flies at once.
@export var bolt_action := false
@export var bolt_unscopes := true       ## working the bolt takes you out of the scope; still holding aim brings you back in as it closes. Off: you stay scoped

@export_group("Point Blank")
@export var close_range := 0.0          ## pellets that land within this many metres do extra damage (0 = off)
@export var close_mult := 1.0           ## the extra damage up close (1.6 = 60% more)
@export var close_hitstop := 0.0        ## a blast landing many pellets up close freezes the game this many seconds, to make it feel heavy
@export var close_hitstop_pellets := 5  ## how many close pellets must hit for that freeze

@export_group("Second shot (right mouse)")
## Which of its right mouse uses is on: its abilities, counted from 0 in its file's list, then aiming, while the gun
## can aim. A number past the last picks the last; the others are kept for its variants later. The hand cannon: 0 its
## charged shot, 1 the tossed bullet, 2 aiming. The AR: 0 Burn Out, 1 the grenade, 2 aiming.
@export_range(0, RIGHT_MOUSE_MOST) var right_mouse := 0
## (Guns whose file has one: the shotgun's Kickback, the pistol's tossed bullet, the rifle's grenade, which costs no rounds and hits for its own damage times second_damage.)
@export_range(1, 10) var second_rounds := 2            ## how many rounds it fires at once. More: more damage, an emptier magazine (with fewer left, it fires those)
@export_range(0.0, 3.0, 0.05) var second_damage := 0.25 ## how hard each of its pellets hits, next to a normal blast's. 0.25 with two rounds: half a normal blast (it's for moving, left mouse is for damage); 0.5: the same as one; 1: twice as much
@export_range(0.0, 5.0, 0.05) var second_rest := 1.1   ## seconds before right mouse works again. Less: you can chain them; left mouse doesn't wait for it

@export_group("Charged shot (right mouse)")
## (A right mouse you hold to charge and let go to fire: the hand cannon's.) A beam that goes through enemies.
@export_range(0.05, 3.0, 0.05) var charged_time := 0.5   ## seconds of holding right mouse for a full charge. Let go sooner and it's called off (nothing fires). More: a slower, more deliberate shot
@export_range(0.0, 20.0, 0.25) var charged_damage := 3.0   ## its damage to each enemy it goes through, next to a normal shot (3 = three times). A head hit doubles it as usual
@export_range(0, 10) var charged_pierce := 3   ## how many enemies it goes through after the first (walls still stop it). 0 = it stops at the first
@export_range(0.0, 10.0, 0.1) var charged_rest := 2.5   ## seconds before you can charge it again. Left mouse works meanwhile

@export_group("Heat")
## Every bullet heats it. Full: it overheats and stops firing for a moment while it cools. It cools by itself soon after
## you stop. Shown on the gun, on its screen and in an arc under the crosshair. (The AR; 0 bullets: it never heats.)
@export_range(0, 300) var heat_shots := 0   ## bullets in a row until it overheats. More: you can hold the trigger longer. 0 = it never heats
@export_range(0.0, 3.0, 0.05) var heat_cools_after := 0.5   ## seconds after your last bullet before it starts cooling. More: short pauses don't help
@export_range(0.2, 10.0, 0.1) var heat_cool_time := 2.5   ## seconds it takes to cool from overheated to cold. Less: it's ready again sooner
@export_range(0.0, 5.0, 0.05) var overheat_stop := 1.5   ## seconds it can't fire once it overheats (it cools meanwhile, to cold by the end). 0 = it never stops, only shows it

@export_group("Burn Out (right mouse)")
## (A gun that heats, with Burn Out on right mouse: the AR.) Right mouse pours its heat out at once: it fires by itself,
## faster, with burning bullets, for as long as its heat lasts. Then it's cold.
@export_range(0.1, 5.0, 0.05) var burn_time := 1.0   ## seconds a Burn Out lasts when it's nearly overheated (half the heat: half as long)
@export_range(1.0, 8.0, 0.25) var burn_rate := 3.0   ## how much faster it fires during a Burn Out (3 = three times as fast). No gun fires more than 60 shots a second: Fire Rate times this gets no higher
@export_range(0.0, 5.0, 0.05) var burn_damage := 1.0   ## each Burn Out bullet's damage, next to a normal one
@export_range(0.0, 100.0, 1.0) var burn_builds := 20.0   ## how much each Burn Out bullet sets an enemy burning (a light enemy catches fire at about 100)

@export_group("Kickback")
@export_range(0.0, 60.0, 0.5) var kick_push := 0.0   ## right mouse throws you this fast (m/s), straight away from where you aim. More: you fly further. 0 = it doesn't throw you
@export_range(0.0, 20.0, 0.5) var kick_hop := 4.5    ## on the ground it also lifts you at least this fast (m/s), so you leave the floor instead of scraping along it. More: a higher hop
@export_range(0.0, 2.0, 0.05) var kick_hold := 0.4   ## for this many seconds, running the other way (forward, usually) doesn't brake the throw; you can still turn. More: it always carries you far; 0: holding forward nearly cancels it

@export_group("Clear Shots")
@export var clear_shots_range := 0.0    ## each shot pops enemy shots (projectiles) in front of you out to this many metres: gone with a pop, nothing split or left behind. Shots that can't be blocked stay (dodge those). 0 = off (the shotgun's job)
@export_range(0.0, 90.0, 1.0) var clear_shots_cone := 30.0   ## how wide that is: degrees either side of where you aim. Wider = easier to clear, less like aiming

@export_group("Air Kick")
@export var air_kick := 0.0             ## shooting in the air or on the grapple rope pushes you backward this hard (m/s); never upward (that's the blast jump)


## Only guns with a scope aim (the Gun's knob of the same name sets it: Lab > Weapons > "All guns: recoil and shot feel").
static var aim_needs_scope := true


## Right mouse aims this gun: its own switch is on, and it has a scope (unless every gun may aim).
func can_aim() -> bool:
	return ads_enabled and (ads_scope or not aim_needs_scope)


## The settings that only do something with a switch set: the Lab shows each only then. How it aims: only on a gun
## that can (can_aim), so a scope too while Aim Needs Scope is on. (What goes with its right mouse: GunLab, it knows the gun's file.)
func lab_needs() -> Dictionary:
	var out := {"ads_recoil_mult": {"ads_enabled": [true]}, "ads_scope": {"ads_enabled": [true]}}
	for p in AIMING:
		out[p] = CAN_AIM
	out["bolt_unscopes"] = CAN_AIM.merged({"bolt_action": [true]})
	var on_the_move := {"Loadout/steady_on_the_move": [false]}
	for p: String in ["spread_air", "spread_move"]:
		out[p] = on_the_move
	for p: String in ["ads_keeps_run", "ads_keeps_air"]:
		out[p] = CAN_AIM.merged(on_the_move)
	out["magazine_enabled"] = {"Ammo/endless": [false]}
	for p: String in ["magazine_size", "reload_time", "auto_reload", "active_reload_enabled"]:
		out[p] = {"Ammo/endless": [false], "magazine_enabled": [true]}
	for p: String in ["perfect_start", "perfect_width", "jam_slowdown", "perfect_damage_mult", "perfect_buff_time"]:
		out[p] = {"Ammo/endless": [false], "magazine_enabled": [true], "active_reload_enabled": [true]}
	for p: String in ["blast_jump", "air_kick"]:
		out[p] = {"Loadout/shots_push_you": [true]}
	for p: String in ["blast_jump_angle", "blast_jump_push", "blast_jumps_in_air"]:
		out[p] = {"Loadout/shots_push_you": [true], "blast_jump": [LabKnobs.SOME]}
	for p: String in ["charge_min", "charge_min_speed", "charge_spread_mult", "pierce"]:
		out[p] = {"charge_time": [LabKnobs.SOME]}
	var of_number := {   # (0 = this gun hasn't got it)
		"heat_shots": ["heat_cools_after", "heat_cool_time", "overheat_stop", "burn_time", "burn_rate", "burn_damage", "burn_builds"],
		"close_range": ["close_mult", "close_hitstop", "close_hitstop_pellets"],
		"clear_shots_range": ["clear_shots_cone"],
		"falloff_start": ["falloff_end", "falloff_min_mult"],
		"drop_start": ["drop_at_200"],
	}
	for number: String in of_number:
		for p: String in of_number[number]:
			out[p] = {number: [LabKnobs.SOME]}
	return out


## The Lab's line over this gun's knobs: how fast it takes out an Undertaker at perfect aim.
func lab_readout() -> String:
	var shot := damage * pellets
	var gap := 1.0 / maxf(fire_rate, 0.01)
	var first := 0.0
	if charge_time > 0.0:   # every shot a full charge
		gap = maxf(gap, charge_time)
		first = charge_time
	var mag := magazine_size if magazine_enabled and TimeToKill.guns_reload else 0
	var out := "Takes out %s (perfect aim%s):  %s  ·  %s" % [TimeToKill.whom(), ", every pellet" if pellets > 1 else "",
		TimeToKill.say("body", shot, gap, first, mag, reload_time), TimeToKill.say("head", shot * head_mult, gap, first, mag, reload_time)]
	if close_range > 0.0 and close_mult != 1.0:
		out += "  ·  " + TimeToKill.say("within %.1f m" % close_range, shot * close_mult, gap, first, mag, reload_time)
	if falloff_end > 0.0 and falloff_min_mult < 1.0:
		out += "  ·  " + TimeToKill.say("past %d m" % roundi(falloff_end), shot * falloff_min_mult, gap, first, mag, reload_time)
	return out


## How far below the aim line a shot is after flying `dist` metres (bullet drop; 0 before
## drop_start). The shot's real path, the scope's aim-point ticks and the tracers all use this.
func drop_at(dist: float) -> float:
	if drop_start <= 0.0 or drop_at_200 <= 0.0 or dist <= drop_start:
		return 0.0
	return drop_at_200 * pow((dist - drop_start) / maxf(200.0 - drop_start, 1.0), 1.5)
