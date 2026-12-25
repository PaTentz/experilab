class_name BladeStats
extends Resource
## A blade's numbers: how it swings, how speed adds to its damage, its lunge, guard and guard
## meter, its moves (dash cut, plunge, slide sweep, grapple strike), its cuts, look and feel.
## On its WeaponDef (`blade`), as a gun has its WeaponStats; the Sword works whichever blade is
## in your hands with that blade's numbers. Its Lab section is the WeaponDef's lab_section
## ("Sword"): the Lab tunes your copy. docs/weapons.md.
## The numbers here are only where it starts: the game plays with what is saved in the Lab (lab/presets/MAIN.json),
## which changes many of them.

# What the choices below are called in code (the numbers are the ones saved in the Lab: never change them).
enum SwingStyle { CLASSIC, SNAP, LINES }
enum CutPath { PIVOT, THROUGH }
enum Hold { RAISED, TRAILING }
enum Grip { FAR, NEAR }
enum HandGrip { NORMAL, REVERSE }
enum GuardLook { TURN, SPIN }
enum DashStyle { HELD_BACK, THROUGH }

const BURNING_BLADE: PackedScene = preload("res://scenes/weapons/models/sword.tscn")   ## its model with Model empty
const QUICK_START := 0.012   ## seconds before a Quick Cut's blade starts cutting

@export_group("Sword")
## This weapon exists in the game. Off: it's gone. No number key (the ones after it move up), not on the wheel or
## in the ring, not on the LOADOUT page, not in the guide; holding it, the first one left comes up. Its settings stay
## here, so you can still tune it.
@export var enabled := true:
	set(v):
		enabled = v
		emit_changed()   # (the Sword hears it: your loadout changes)
@export var sword_only := false:        ## you get only the sword, no guns: a pure melee test
	set(v):
		sword_only = v
		emit_changed()

@export_group("Swing")
@export var damage := 10.0              ## damage of one slash at normal running speed (10 = a pistol shot) (moving faster or slower changes it: Weapons > All weapons: more damage when you move fast)
@export var still_mult := 0.5           ## the sword's damage when standing still, compared with running (0.5 = half, 1 = the same). Only with Speed Adds Damage on
@export_range(1, 5) var combo_hits := 3 ## how many slashes make one combo; the last one is the big overhead finisher
@export var swing_time := 0.3           ## seconds each slash takes before the next one can start (lower = faster swings)
@export var hit_start := 0.05           ## seconds into a slash before the blade starts hitting things (only with Quick Cut off: Quick Cut hits at once)
@export var hit_end := 0.15             ## seconds into a slash when the blade stops hitting things (with Quick Cut on: only values under 0.11 change anything; not with Swing Style lines: Cut Time)
@export var combo_window := 0.45        ## seconds you have after a slash to click again and continue the combo
@export var finisher_mult := 1.6        ## the finisher's damage compared with a normal slash (1.6 = 60% more)
@export var max_total := 4.0            ## no single cut does more than this many times the slash damage, however speed, moves and ripostes stack (0 = no limit)
@export var finisher_time_mult := 1.35  ## how much slower the finisher swings than a normal slash (1.35 = 35% slower)
@export var reach := 3.0                ## how far a slash reaches, in metres from your eyes
@export_range(0.0, 360.0, 1.0) var slash_width := 145.0   ## how wide a slash cuts in front of you, in degrees across: more = wider (180 = everything in front of you, 360 = all round you)
@export var input_buffer := 0.2         ## a click this many seconds before the current slash ends still counts as the next slash
@export var clear_freezes := true      ## a cut always freezes the game for one same moment and a kill for a longer one, and the enemy shakes in it, so you know what happened (off: longer the faster you go, and the enemy stands still). The dash slash has its own
@export_range(0.0, 0.3, 0.005) var cut_freeze := 0.05    ## seconds the game freezes when you cut an enemy and it lives. Always the same; once per slash
@export_range(0.0, 0.4, 0.005) var kill_freeze := 0.1    ## seconds the game freezes when you kill one. Always the same; everything one slash kills shares it, and falls apart as it ends
@export_range(0.0, 0.5, 0.01) var cut_shake := 0.06      ## how many metres the enemy you cut shakes to each side in that freeze. 0 = it stands still
@export_range(0.0, 0.5, 0.01) var kill_shake := 0.14     ## the same for the one you killed
@export var hitstop := 0.045            ## the game freezes for this many seconds when a slash connects, to make it feel heavy
@export var finisher_hitstop := 0.09   ## the freeze, in seconds, when the finisher connects
@export var cuts_shots := true          ## a slash also sends enemy shots back, at the enemy near your crosshair (Sent Back Aim Assist), or straight ahead if there is none
@export_range(0.0, 10.0, 0.1) var cut_shot_damage := 2.0   ## damage of an enemy shot your slash sends back, compared with what it would have done to you (2 = twice as much). If Deflected Shot Damage is higher, that one counts
@export var finisher_width := 1.2       ## the finisher only hits this many metres either side of your crosshair, so you have to aim it (0 = as wide as a normal slash)

@export_group("Lunge")
@export var lunge := true               ## a slash pulls you toward the enemy you're aiming at
@export var lunge_range := 6.0          ## how far away (metres) an enemy can be for the slash to pull you to it
@export_range(0.0, 1.0) var lunge_cone := 0.85   ## how directly you must aim at an enemy for the pull (1 = dead centre only, lower = more forgiving)
@export var lunge_speed := 20.0         ## how fast the pull moves you, in m/s (it doesn't count as speed for more damage)
@export var lunge_time := 0.14          ## the longest a pull lasts, in seconds. With Quick Cut on, the blade waits for you to arrive, this long at most

@export_group("Slash step")
@export_range(0.0, 4.0, 0.05) var slash_step := 0.8   ## every slash with no enemy to pull you to steps you this many metres forward, the way you look (flat). On the ground it stops at a ledge. Never changes your speed. 0 = no step
@export_range(0.02, 0.4, 0.01) var slash_step_time := 0.1   ## how long that step takes, in seconds (less = a sharper lurch)

@export_group("Guard")
@export var guard_enabled := true       ## hold right mouse to block hits and bounce shots back
@export var guard_perfect_window := 0.2 ## seconds right after you raise the guard that count as a PERFECT guard. More = easier. Enemies glint white this long before a blow you can parry (your punch's Parry Time before it, if the punch can parry and that is longer)
@export var guard_rearm := 0.35         ## seconds the guard must be down before a new perfect guard is possible (stops mashing)
@export_range(0.0, 360.0, 1.0) var guard_width := 157.0   ## how wide the guard protects in front of you, in degrees across: more = wider (180 = everything in front of you, 360 = your back too)
@export var guard_block := 0.75         ## how much of a hit the guard stops (0.75 = 75%; a perfect guard stops all of it)
@export var guard_reach := 3.0          ## shots within this many metres in front of you get bounced back
@export var deflect_speed_mult := 2.0   ## how much faster a bounced shot flies than it came in (one you only block, without a perfect guard, gets 0.7 of this)
@export var deflect_damage_mult := 1.0  ## damage of a shot you only block (it flies straight ahead), compared with what it would have done to you: 1 = the same. A shot you slash does this too when it's higher than Slashed Shot Damage
@export_range(0.0, 1.0, 0.01) var send_back_aim := 0.96   ## how close to your crosshair an enemy must be for a shot your sword sends back (a perfect guard, a slash) to aim itself at it. Closer to 1 = stricter, less = it finds enemies further from your crosshair. With none that close it flies straight ahead
@export var perfect_shot_slash := true   ## a shot you send back with a perfect guard hits like one normal slash of yours, stronger the faster you're moving. Off: its own damage times Perfect Guard Damage
@export var perfect_blow_slash := true   ## perfect-guarding a blow (a blade, a fist, a leap) hits the one who swung like one normal slash of yours, stronger the faster you're moving. Off: it does no damage
@export var perfect_damage_mult := 2.0  ## (with Shots Sent Back = Slash off) damage of a shot bounced by a perfect guard, compared with what it would have done to you (it aims itself at the nearest enemy)
@export var perfect_heal := 8.0         ## health you get back for each perfect guard
@export var riposte_window := 0.9       ## seconds after a perfect guard in which your next slash is a riposte. With Riposte Damage at 1 a riposte only counts for style points
@export var riposte_mult := 1.0   ## riposte damage compared with a normal slash at the same speed (1 = just like any other cut, 2 = double)
@export var guard_move_mult := 0.7      ## how fast you move while guarding (0.7 = 70% of normal)
@export_enum("turn", "spin") var guard_look := 0   ## how the sword comes up when you guard. turn: it swings over the top and lies across your view. spin: your hand turns clockwise, lets go, the sword goes on round and you catch it lying across your view, thumb by the blade; letting go of the guard plays it backwards. Only the look: the guard is up the moment you press either way
@export_range(0.05, 0.6, 0.01) var guard_spin_time := 0.22   ## seconds the sword takes to go round into your hand, and back when you let go of the guard. Less = snappier, more = you see it better

@export_group("Guard meter")
@export var guard_meter := 100.0        ## how much damage the guard can stop before it breaks (each block uses up what it stopped). More = you can hold it longer under fire
@export var guard_refill := 50.0        ## how much of the meter comes back per second while the guard is down
@export var guard_refill_delay := 0.6   ## seconds after lowering the guard before the meter starts coming back
@export var guard_break_time := 0.8    ## seconds the blade is knocked aside when the guard breaks: no guard, no slashes. More = a break costs more
@export var perfect_refill := 25.0     ## a perfect guard uses none of the meter and gives this much back
@export var guard_heavy := 25.0        ## a hit this big or bigger sounds and kicks like a heavy one

@export_group("Look")
@export var blade_color := SwordModel.BLADE_COLOR   ## the colour of the blade: only the old plain sword (kept/sword_plain.tscn). The burning blade keeps the guns' metal
@export var edge_color := SwordModel.EDGE_COLOR      ## the colour of the glowing edge when you're slow
@export var hot_color := Color(1.0, 0.45, 0.25)      ## the colour the edge glows at x2 damage (Speed For x2 Damage), and of the thin line across what you cut
@export var top_color := Color(1.0, 0.8, 0.18)      ## the colour the edge glows at the most damage your speed can give (bright gold); the speed lines, the damage number with its bar and the curves round the crosshair go from white to it as you speed up. Past x2 damage the hits also sound deeper
@export var model: PackedScene   ## the sword's model (empty: scenes/weapons/models/sword.tscn, the burning blade). The old plain one: scenes/weapons/models/kept/sword_plain.tscn (then set Slow Edge Color back to cyan, 0.3 0.95 1)
@export_range(0.0, 1.0, 0.05) var fire_rest := 0.3   ## how much the fire in the blade burns while you're slow; it burns up to full at x2 damage, so the blade shows how hard you'll hit. Less = dark at rest, 1 = always full
@export_range(0.0, 6.0, 0.1) var fire_light := 1.6   ## how brightly that fire lights the metal round it. 0 = not at all
@export var trail := true               ## a slash leaves a glowing arc behind it
@export var trail_time := 0.13          ## seconds the glowing arc stays visible
@export var sparks := true              ## sparks fly where the blade hits
@export var cut_marks := true           ## a bright line flashes across whatever the blade cuts

@export_group("Crosshair")
@export_enum("small cross:4", "dot:2") var crosshair := 4   ## what's in the middle of the screen with the sword in hand. Their size is in HUD & screen > Crosshair, shared with the guns that use them
@export var combo_dots := false         ## small dots under the crosshair that count your combo, one for each slash; they show while you slash and a moment after
@export var curves := false             ## with every weapon, not only the sword: two curves round the crosshair, like ( ), that show how much damage your speed gives: they move apart, get thicker and go yellow as you speed up. The number above your health bar says the same
@export_range(2.0, 80.0, 0.5) var curves_distance := 13.0   ## how far from the middle they are while you run or stand, in pixels. More = a bigger circle
@export_range(0.0, 60.0, 0.5) var curves_spread := 11.0   ## how many pixels further out they are at top-speed damage. More = they open up more as you speed up, 0 = they stay where they are
@export_range(5.0, 180.0, 1.0) var curves_length := 76.0   ## how long each one is, in degrees. Less = two short marks, 180 = they meet in a full circle
@export_range(0.5, 10.0, 0.1) var curves_thickness := 2.0   ## how thick they are while you run or stand, in pixels. Less = finer
@export_range(0.0, 10.0, 0.1) var curves_thicker := 2.5   ## how many pixels thicker they are at top-speed damage. 0 = always the same
@export_range(0.0, 180.0, 1.0) var curves_turn := 0.0   ## turns them round the crosshair, in degrees: 0 = left and right, 90 = above and below
@export_range(0.0, 1.0, 0.05) var curves_opacity := 1.0   ## how solid they are: 1 = as solid as the crosshair, less = fainter
@export var curves_always := true       ## they always show (off: only when your speed damage goes up, then they fade, like the health and dash ring)
@export_range(0.0, 10.0, 0.1) var curves_fade_after := 1.0   ## with Curves Always Show off: how long they stay after your speed damage last went up, in seconds, before they fade. Losing speed doesn't keep them longer
@export_range(0.0, 2.0, 0.05) var curves_fade_in := 0.0   ## with Curves Always Show off: how long they take to come up, in seconds. 0 = there at once. Only the curves: the ring has its own
@export_range(0.0, 3.0, 0.05) var curves_fade_out := 0.5   ## with Curves Always Show off: how long they take to go away once their time is up, in seconds. 0 = gone at once, more = they melt away. Only the curves: the ring has its own
@export_range(0.0, 6.0, 0.25) var curves_edge := 1.25   ## how thick the dark edge round them is, in pixels on each side (its colour is Crosshair Edge Color). 0 = none
@export var curves_yellow := true       ## they go from the crosshair's colour to yellow as your speed raises your damage: with the sword to its Top Speed Edge Color, with a gun always gold (off: always the crosshair's colour)
@export var curves_fill := false        ## they fill up from the bottom with your speed damage, like the health ring: empty while you run, full at top-speed damage (off: always whole)
@export var curves_empty_color := Color(1.0, 1.0, 1.0, 0.12)   ## with Curves Fill Up: the colour of the part that isn't full yet

@export_group("Moves")
@export var count_speed_once := true    ## moves that ARE speed (dash cut, slide sweep, plunge) get only the speed bonus, nothing extra on top (off: the old stacking: dash x1.25, sweep x1.2, plunge x2.5 growing with fall speed)
@export var dash_slash := true          ## slash during a dash (or just after) to cut everything along your dash's path
@export var dash_slash_grace := 0.12    ## a slash this many seconds after a dash ends still counts as a dash cut
@export var dash_slash_width := 1.6     ## how many metres either side of your path a dash cut reaches
@export_enum("held back till the dash ends", "the blade goes through with you") var dash_style := 1   ## how the dash slash looks and lands. Through with you: the blade comes out in front, sweeps across for the whole dash and cuts each enemy as you reach it, and no body stops you. Held back: the old one
@export_range(0.0, 0.2, 0.005) var dash_end_freeze := 0.07   ## the one freeze of a dash slash, in seconds, as it ends (only if it cut something). 0 = none
@export var dash_blood := true          ## blood flies back past you from each enemy a dash slash cuts, and the flick at its end throws it off the blade (off: only the flick)
@export var dash_slow := true           ## time slows down while you dash slash through a group, and snaps back after the last one
@export_range(2, 10) var dash_slow_from := 3   ## how many enemies have to be in the way of your dash for that. More = rarer
@export_range(0.05, 1.0, 0.05) var dash_slow_speed := 0.2   ## game speed during it (0.2 = 20% speed). Less = slower
@export_range(0.1, 2.0, 0.05) var dash_slow_time := 0.9   ## the longest it lasts, in real seconds (it ends sooner, after the last one is cut)
@export var dash_together := true       ## the ones you kill in that slow motion stay standing, then all come apart at once as time snaps back (off: each as you cut it)
@export var dash_kill_refund := false   ## a dash slash that kills gives you that dash back: one, however many it kills; nothing if nothing dies
@export var dash_slash_mult := 1.25   ## dash cut damage compared with a normal slash (only with count_speed_once off: the dash speed already counts)
@export var plunge := true              ## slash in the air while looking down to dive blade-first (like a slam, with the sword)
@export_range(10.0, 80.0) var plunge_pitch := 35.0   ## how far down you must look to plunge, in degrees
@export_range(0.0, 1.0, 0.05) var plunge_keep := 0.25   ## how much of your sideways speed a plunge keeps as it starts. 0 = straight down, 1 = all of it. Off the grapple rope you always keep at least half
@export var plunge_radius := 2.6        ## a plunge hits everything within this many metres of where you land
@export var plunge_mult := 2.5          ## plunge damage compared with a normal slash, growing with fall speed (only with count_speed_once off; on, the dive's fall speed is the speed bonus; the slam's shockwave hits too either way)
@export var slide_sweep := true         ## slash while sliding for a low, wide cut around your feet
@export_range(0.0, 360.0, 1.0) var sweep_width := 215.0   ## how wide the slide sweep cuts, in degrees across: more = wider (over 180 it reaches behind you, 360 = all round you)
@export var sweep_reach_bonus := 0.8    ## how many metres further the slide sweep reaches than a normal slash
@export var sweep_mult := 1.2   ## slide sweep damage compared with a normal slash (only with count_speed_once off: the slide speed already counts)
@export var grapple_strike := true      ## slash an enemy you've hooked (on the rope or just arrived) for a huge hit
@export var grapple_strike_mult := 1.5   ## grapple strike damage compared with a normal slash, on top of the speed the rope gave you (the rope speed counts as speed)
@export var grapple_strike_wait := 0.7  ## if you slash while still flying in on the rope, the strike waits up to this many seconds for you to arrive

@export_group("Cuts")
@export_range(-180.0, 180.0) var cut1_angle := 15.0    ## the first slash's angle in degrees: 0 = flat across, 90 = straight down (past 90 or -90: it runs the other way)
@export_range(-180.0, 180.0) var cut2_angle := -35.0   ## the second slash's angle in degrees; negative = it rises from low left to high right (past 90 or -90: it runs the other way)
@export_enum("from 12 to 6", "from 12½ to 6½", "from 1 to 7", "from 1½ to 7½", "from 2 to 8", "from 2½ to 8½", "from 3 to 9", "from 3½ to 9½", "from 4 to 10", "from 4½ to 10½", "from 5 to 11", "from 5½ to 11½", "from 6 to 12", "from 6½ to 12½", "from 7 to 1", "from 7½ to 1½", "from 8 to 2", "from 8½ to 2½", "from 9 to 3", "from 9½ to 3½", "from 10 to 4", "from 10½ to 4½", "from 11 to 5", "from 11½ to 5½") var cut1_line := 5   ## with Swing Style lines: the first slash's line across the screen, as on a clock face: the tip runs from that hour through your crosshair to the opposite one
@export_enum("from 12 to 6", "from 12½ to 6½", "from 1 to 7", "from 1½ to 7½", "from 2 to 8", "from 2½ to 8½", "from 3 to 9", "from 3½ to 9½", "from 4 to 10", "from 4½ to 10½", "from 5 to 11", "from 5½ to 11½", "from 6 to 12", "from 6½ to 12½", "from 7 to 1", "from 7½ to 1½", "from 8 to 2", "from 8½ to 2½", "from 9 to 3", "from 9½ to 3½", "from 10 to 4", "from 10½ to 4½", "from 11 to 5", "from 11½ to 5½") var cut2_line := 16   ## with Swing Style lines: the second slash's line, as on a clock face (from 8 to 2 = rising from low left to high right)
@export_enum("from 12 to 6", "from 12½ to 6½", "from 1 to 7", "from 1½ to 7½", "from 2 to 8", "from 2½ to 8½", "from 3 to 9", "from 3½ to 9½", "from 4 to 10", "from 4½ to 10½", "from 5 to 11", "from 5½ to 11½", "from 6 to 12", "from 6½ to 12½", "from 7 to 1", "from 7½ to 1½", "from 8 to 2", "from 8½ to 2½", "from 9 to 3", "from 9½ to 3½", "from 10 to 4", "from 10½ to 4½", "from 11 to 5", "from 11½ to 5½") var finisher_line := 0   ## with Swing Style lines: the finisher's line, as on a clock face (from 12 to 6 = a straight overhead chop)
@export_range(-180.0, 180.0) var finisher_angle := 90.0 ## the finisher's angle in degrees: 90 = a straight overhead chop, -90 = straight up
@export_range(60.0, 360.0) var cut_arc := 150.0     ## how many degrees the blade sweeps through in a slash (looks only)
@export_range(60.0, 360.0) var finisher_arc := 140.0   ## how many degrees the blade sweeps through in the finisher (looks only)
@export_range(-0.4, 0.4) var cut_height := 0.0      ## (not the slashes with Swing Style lines: they cross your crosshair) moves where the slashes cross, in metres above or below your crosshair (negative = lower)
## With Swing Style lines: each cut is one clean arc, edge first, crossing your crosshair along its angle.
@export_range(0.04, 0.3, 0.005) var cut_time := 0.1    ## with Swing Style lines: seconds the blade takes to sweep through a cut, and the time it can hit (less = a faster, snappier cut)
@export_range(0.0, 1.0) var speed_curve := 0.6   ## with Swing Style lines: 0 = the blade moves at one speed all the way; 1 = it starts and ends slow and is fastest as it crosses your crosshair
@export_range(0.8, 2.5) var cut_distance := 1.4   ## with Swing Style lines: how far in front of you (metres) the slide sweep, dash cut and hook strike cross the crosshair (the slashes follow their lines) (more = a flatter, wider-looking arc; less = closer, more round your head)
@export_range(0.0, 2.0) var hand_move := 0.15    ## with Swing Style lines: how many metres your fist travels along the cut while the blade turns (0 = it only turns round your hand)
@export_range(0.0, 1.0) var follow_through := 0.12   ## with Swing Style lines: how much further the blade carries on after the cut, as a share of its sweep, before it stops (0 = it stops dead)
@export_range(0.0, 1.0, 0.05) var hand_stays_in_view := 0.75   ## with Swing Style lines: how far out your hand ends up once a slash has cut, from the middle of the picture (0) to its edge (1): less = you see more of your hand and the sword after a slash. 1 = it goes wherever the slash takes it, out of the picture too. The slash itself is the same

@export_group("Motion")
@export var swing_camera := 1.0         ## how much the view rolls and turns with each slash (0 = only the blade moves)
@export var recover_time := 0.22        ## seconds the blade takes to come back to rest after a slash
@export var carry_pose := true          ## when you move fast, the blade trails low at your side
@export var speed_tempo := 0.15         ## how much faster swings get by x2 damage (0.15 = 15% faster). It goes by the damage your speed gives, so with Speed Adds Damage off it does nothing
@export var speed_trail := 0.8          ## how much longer and wider the glowing arc gets by x2 damage

@export_group("Feel")
## lines: each cut one clean arc round your hand along its angle (Cuts), the edge always first. Hold's whip,
## Hand Path, Hand Sweep, Tip Lead, Cross Lead, Hand Travel and Coil belong to snap and classic.
## snap: a quick coil back past the start, the blade fastest as it crosses the crosshair, the
## hand carried across your body. classic: the old swing (fastest at the start, turning in place).
@export_enum("classic", "snap", "lines") var swing_style := 2   ## how a slash moves. lines: one clean arc along each cut's angle, edge first (Cuts: Cut Time, Speed Curve, Cut Distance, Hand Move, Follow Through). snap: pulls back a little, then is fastest as it crosses your crosshair. classic: the original swing, fastest at the start
## trailing: the fist forward, the blade streaming back off the bottom-right corner; a cut is led by
## the fist and the blade whips through after it. raised: held up in front, swung from the shoulder.
## (The overhead finisher, slide sweep, grapple strike and plunge keep their own moves.)
@export_enum("raised", "trailing") var hold := 1   ## how the sword is held. trailing: fist forward, blade streaming back (with Swing Style snap or classic it also whips through after the fist in a slash). raised: held up in front, swung from the shoulder
## near: the hilt low in the bottom-right corner where a gun's grip sits, cut off by the screen edge;
## cuts sweep the hands through close and low. far: held out in front at arm's length.
## (hold still picks the pose: trailing = the fist low in the corner, the blade streaming back;
## raised = the blade rising up the right side.)
@export_enum("far", "near") var grip := 1   ## where the hands are. near: low in the bottom-right corner where a gun's grip would be. far: out in front at arm's length
@export_range(0.0, 1.0) var whip := 1.0           ## with the trailing hold, Swing Style snap or classic: how far the blade lags behind your fist before it snaps through (0 = no lag)
@export_range(0.0, 60.0) var cross_lead := 30.0   ## with the snap style and Hand Path on pivot: tilts the blade so it lies across the screen as it passes the crosshair, in degrees (0 = pointing straight ahead)
## through: the hands carry the handle across the screen, passing the middle as the blade crosses
## the crosshair (a real cut), whichever way it goes: across, down, up, diagonal, the low slide
## sweep. pivot: the blade swings round a point by your right shoulder.
@export_enum("pivot", "through") var cut_path := 1   ## with Swing Style snap or classic: how the hands move. through: they carry the handle across the screen, like a real cut. pivot: the blade swings around a point by your right shoulder
@export_range(0.1, 0.6) var hand_sweep := 0.46    ## with Swing Style snap or classic and the "through" path: how many metres the hands travel either side of the middle
@export_range(0.0, 1.0) var tip_lead := 0.5      ## with Swing Style snap or classic and the "through" path: how far ahead the tip points along the cut, in metres, so the blade lies across the view
@export var recover_under := true  ## after a slash the blade drops out of view and rises back into place (off: it sweeps back across the screen)
@export_range(0.0, 0.1) var far_windup := 0.05   ## if a slash starts far from where the blade is, it takes up to this many seconds to get there (0 = it jumps there). With Swing Style snap or classic it blurs on the way
@export_range(0.0, 0.4, 0.005) var body_dip := 0.035    ## how many metres the view dips into each slash, as if your body leans in (0 = no dip)
@export_range(0.0, 0.4) var coil := 0.14       ## with the snap style and Quick Cut off: how far the blade pulls back before the slash
@export_range(0.0, 0.4) var hand_travel := 0.2    ## with the snap style and Hand Path on pivot: how many metres your hand moves across your body during a slash
@export_range(0.0, 10.0) var speed_swing := 1.0    ## how much your speed changes the look of a slash: wider, longer, more view roll, all of it by x2 damage (0 = the same at any speed). It goes by the damage your speed gives, so with Speed Adds Damage off it does nothing
@export var blade_drag := 0.04       ## seconds the blade slows down while going through a body, so it feels like it bites before tearing free
@export_range(0.05, 1.0) var drag_speed := 0.2    ## how fast the blade moves while it's going through a body (0.2 = 20% speed)
@export var hit_kick := 1.0          ## the view jolts along the slash's direction when you hit (0 = a random shake instead)
@export var steer_cuts := true       ## flick the mouse as you click and the slash follows the flick's direction (not the finisher)
@export var steer_flick := 8.0       ## how big a mouse flick (in degrees) is needed to steer a slash; smaller = easier to steer by accident
@export var dash_cuts_each := true   ## a dash cut hits each enemy as you pass it, then one big hit at the end (off: all hits land at the end)
@export var reach_glint := true      ## the blade's edge flares when an enemy is within reach
## quick: the cut lands the instant you click: no coil, the blade leaves at full speed and crosses
## the crosshair ~2 frames in (snap/classic timing: ~6 frames). Overrides hit_start/hit_end/coil.
@export var quick_cut := true   ## the slash hits the instant you click, with no pull-back (about 2 frames instead of about 6). When the slash pulls you to an enemy it cuts as you get there: Lunge Time at the latest

@export_group("In your hands")
## How the blade sits in your fist and where the whole sword is in your view, on top of every pose
## (every hold, cut and move). Only the look: what a cut hits stays the same.
@export_enum("normal", "reverse") var hand_grip := 1   ## how your hand holds the handle. reverse: thumb at the end of the handle, the blade comes out by your little finger and trails behind your arm. normal: thumb by the blade. Only the hand and arm change: the sword and its cuts stay where they are
@export var reverse_grip := false   ## turns the sword end for end: the blade points the way the handle did. Not during a slash with Swing Style lines. How your hand holds it is Hand Grip
@export_range(-90.0, 90.0, 1.0) var grip_tilt := 0.0   ## leans the blade in your fist, in degrees: + tips it toward its edge, - toward its back (0 = as the poses hold it). Not during a slash with Swing Style lines
@export_range(-180.0, 180.0, 1.0) var grip_lean := 0.0   ## leans the blade in your fist toward you (+) or away from you (-), in degrees, the other way from Grip Tilt (0 = as the poses hold it). Not during a slash with Swing Style lines
@export_range(-180.0, 180.0, 1.0) var blade_turn := 0.0   ## turns the blade on its own length, in degrees, like twisting it in your fist: 180 = the edge where the back was (0 = edge leading)
@export_range(-0.5, 0.5, 0.01) var view_right := 0.0   ## moves the whole sword right (+) or left (-) in your view, in metres, in every pose and cut
@export_range(-0.5, 0.5, 0.01) var view_down := 0.0   ## moves the whole sword down (+) or up (-) in your view, in metres
@export_range(-0.5, 0.5, 0.01) var view_forward := 0.0   ## moves the whole sword away from you (+) or closer (-), in metres
@export_range(-45.0, 45.0, 1.0) var view_roll := 0.0   ## turns the whole sword and its cuts round the middle of the screen, in degrees (+ = clockwise). Not the slashes with Swing Style lines: they stay on their lines
@export_range(0.5, 2.0, 0.05) var view_size := 1.0   ## how big the sword looks (1 = as made); its trail grows with it

@export_group("Sway")
## The blade lives in your motion (the same HeldMotion every gun uses): it lags behind your look,
## leans and drifts with your speed, steps with you, breathes when still, drops behind on a jump,
## floats up as you fall, jolts on landings, dashes, hits and the hook, springing back.
@export var sway := true   ## the blade moves with you: it lags behind when you turn, leans when you run, drops when you jump, and springs back into place
@export_range(0.0, 3.0) var look_lag := 1.0      ## how far the blade trails behind when you turn the view
@export_range(0.0, 3.0) var move_lean := 1.0     ## how much running, strafing, dashing and jumping move the blade
@export_range(4.0, 40.0) var sway_spring := 16.0 ## how fast the blade springs back into place (lower = looser and floatier)
@export_range(0.0, 1.0) var sway_bounce := 0.35  ## how much the blade overshoots before settling (0 = no overshoot)
@export_range(0.0, 1.0) var sway_in_cut := 0.3   ## how much of that movement stays during a slash (low keeps slashes crisp) (not the slashes with Swing Style lines: they stay on their lines)
@export_range(0.0, 6.0) var step_bob := 1.0     ## how much each step shows on the blade (a figure-eight with a dip per footfall)
@export_range(0.0, 6.0) var breathing := 1.0    ## how much the blade drifts when you stand still (0 = frozen)
@export_range(0.0, 3.0) var jolts := 1.0        ## how hard jumps, landings, dashes, hits and the hook jolt the blade
@export_range(0.0, 10.0) var hit_jolts := 5.0    ## how hard getting hit knocks the sword in your hand, next to those other jolts (0 = it doesn't move)


## Its model, in your hands and in a friend's: a scene with a SwordModel on top.
func model_scene() -> PackedScene:
	return model if model != null else BURNING_BLADE


## One slash's damage: `speed_mult` (from your speed), times `bonus` (a finisher, a move), times
## the riposte's when it is one, up to max_total times the slash damage.
func cut_damage(speed_mult: float, bonus: float, riposte := false) -> float:
	var m := speed_mult * bonus * (riposte_mult if riposte else 1.0)
	if max_total > 0.0:
		m = minf(m, max_total)
	return damage * m


## Seconds into a slash before the blade starts cutting: at once with Quick Cut (a hair, so you see it start), else hit_start.
func first_hit() -> float:
	return QUICK_START if quick_cut else hit_start


## The settings that only do something with a switch set: the Lab shows each only then.
## {setting: {switch: [values it works with]}}.
func lab_needs() -> Dictionary:
	var old := [SwingStyle.CLASSIC, SwingStyle.SNAP]
	var old_styles := {swing_style = old}
	var lines := {swing_style = [SwingStyle.LINES]}
	var out := {
		cut_freeze = {clear_freezes = [true]}, kill_freeze = {clear_freezes = [true]}, cut_shake = {clear_freezes = [true]}, kill_shake = {clear_freezes = [true]},
		hitstop = {clear_freezes = [false]}, finisher_hitstop = {clear_freezes = [false]},
		hit_start = {quick_cut = [false]},
		hit_end = old_styles,
		cut1_angle = old_styles, cut2_angle = old_styles, finisher_angle = old_styles,
		cut1_line = lines, cut2_line = lines, finisher_line = lines,
		cut_time = lines, speed_curve = lines, hand_move = lines, follow_through = lines, hand_stays_in_view = lines,
		cut_path = old_styles,
		whip = {swing_style = old, hold = [Hold.TRAILING]},
		hand_sweep = {swing_style = old, cut_path = [CutPath.THROUGH]},
		tip_lead = {swing_style = old, cut_path = [CutPath.THROUGH]},
		cross_lead = {swing_style = [SwingStyle.SNAP], cut_path = [CutPath.PIVOT]},
		hand_travel = {swing_style = [SwingStyle.SNAP], cut_path = [CutPath.PIVOT]},
		coil = {swing_style = [SwingStyle.SNAP], quick_cut = [false]},
		far_windup = {quick_cut = [true]},
		dash_slash_mult = {dash_slash = [true], count_speed_once = [false]},
		sweep_mult = {slide_sweep = [true], count_speed_once = [false]},
		plunge_mult = {plunge = [true], count_speed_once = [false]},
		steer_flick = {steer_cuts = [true]},
		dash_cuts_each = {dash_slash = [true], dash_style = [DashStyle.HELD_BACK]},
		dash_style = {dash_slash = [true]},
		dash_kill_refund = {dash_slash = [true]},
		cut_shot_damage = {cuts_shots = [true]},
	}
	var speed_moves := [{dash_slash = [true]}, {slide_sweep = [true]}, {plunge = [true]}]
	var line_moves := [{dash_slash = [true]}, {slide_sweep = [true]}, {grapple_strike = [true]}]   # (with Swing Style lines only these are cut in a plane of their own)
	out["count_speed_once"] = {LabKnobs.ANY: speed_moves}
	out["cut_height"] = {LabKnobs.ANY: [old_styles] + line_moves}
	out["cut_distance"] = {"swing_style": [SwingStyle.LINES], LabKnobs.ANY: line_moves}
	for p: String in ["deflect_speed_mult", "deflect_damage_mult", "send_back_aim"]:   # (a slash that cuts shots uses them too)
		out[p] = {LabKnobs.ANY: [{guard_enabled = [true]}, {cuts_shots = [true]}]}
	for p: String in ["curves_distance", "curves_spread", "curves_length", "curves_thickness", "curves_thicker", "curves_turn", "curves_opacity", "curves_always", "curves_edge", "curves_yellow", "curves_fill"]:
		out[p] = {curves = [true]}
	for p: String in ["curves_fade_after", "curves_fade_in", "curves_fade_out"]:
		out[p] = {curves = [true], curves_always = [false]}
	out["curves_empty_color"] = {curves = [true], curves_fill = [true]}
	for p: String in ["dash_end_freeze", "dash_blood", "dash_slow"]:
		out[p] = {dash_slash = [true], dash_style = [DashStyle.THROUGH]}
	for p: String in ["dash_slow_from", "dash_slow_speed", "dash_slow_time", "dash_together"]:
		out[p] = {dash_slash = [true], dash_style = [DashStyle.THROUGH], dash_slow = [true]}
	for p: String in ["lunge_range", "lunge_cone", "lunge_speed", "lunge_time"]:
		out[p] = {lunge = [true]}
	for p: String in ["guard_perfect_window", "guard_rearm", "guard_width", "guard_block", "guard_reach",
			"perfect_shot_slash", "perfect_blow_slash", "perfect_heal", "riposte_window", "riposte_mult", "guard_move_mult",
			"guard_meter", "guard_refill", "guard_refill_delay", "guard_break_time", "perfect_refill", "guard_heavy"]:
		out[p] = {guard_enabled = [true]}
	out["guard_look"] = {guard_enabled = [true]}
	out["guard_spin_time"] = {guard_enabled = [true], guard_look = [GuardLook.SPIN]}
	out["perfect_damage_mult"] = {guard_enabled = [true], perfect_shot_slash = [false]}
	for p: String in ["dash_slash_grace", "dash_slash_width"]:
		out[p] = {dash_slash = [true]}
	for p: String in ["plunge_pitch", "plunge_keep", "plunge_radius"]:
		out[p] = {plunge = [true]}
	for p: String in ["sweep_width", "sweep_reach_bonus"]:
		out[p] = {slide_sweep = [true]}
	for p: String in ["grapple_strike_mult", "grapple_strike_wait"]:
		out[p] = {grapple_strike = [true]}
	for p: String in ["trail_time", "speed_trail"]:
		out[p] = {trail = [true]}
	for p: String in ["look_lag", "move_lean", "sway_spring", "sway_bounce", "sway_in_cut", "step_bob", "breathing", "jolts", "hit_jolts"]:
		out[p] = {sway = [true]}
	return out


## The Lab's line over its knobs: how many slashes take out the usual enemy, and how long that is.
func lab_readout() -> String:
	var parts: Array[String] = []
	for speed: Array in [["standing", still_mult], ["running", 1.0], ["at x2 speed", 2.0], ["at x3 speed", 3.0]]:
		var hp := TimeToKill.health()
		var dealt := 0.0
		var t := 0.0
		var n := 0
		while dealt < hp and n < 50:
			var fin := combo_hits > 1 and n % combo_hits == combo_hits - 1
			dealt += cut_damage(float(speed[1]), finisher_mult if fin else 1.0)
			n += 1
			if dealt < hp:
				t += swing_time * (finisher_time_mult if fin else 1.0)
		parts.append(("%s %s: 1 slash" % [speed[0], TimeToKill.text(cut_damage(float(speed[1]), 1.0))]) if n == 1 else "%s %s: %d slashes, %.2f s" % [speed[0], TimeToKill.text(cut_damage(float(speed[1]), 1.0)), n, t + first_hit()])
	return "Takes out %s:  %s" % [TimeToKill.whom(), "  ·  ".join(parts)]
