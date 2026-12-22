@icon("res://assets/editor_icons/weapon_data.svg")
class_name SwordPoses
extends Resource
## Where the sword sits and how it moves (resources/weapons/sword/sword_poses.tres): every hold, the
## cut arcs, the guard poses, the moves' poses. All in camera space, metres: -Z is forward,
## +X right, +Y up. A "pos" is where the hand is; a "dir" is the way the blade points from it
## (any length: only its direction counts). The Sword reads these; its Lab knobs (grip, hold,
## cut angles, speeds) choose between them and time them.

@export_group("Cut arcs")
## Every cut swings the blade flat around this point, in front of your right shoulder. Lower
## or further out = cuts that sweep lower or further from you.
@export var arc_pivot := Vector3(0.2, -0.25, -0.35)
## The hand sits this far out from that point along the blade (more = wider arcs).
@export var arc_hand := 0.25
## Per cut (0 and 1: the combo, 2: overhead, 3: slide sweep, 4: dash cut, 5: grapple strike):
## 1 starts on the right, -1 on the left.
@export var cut_side: Array[float] = [1.0, -1.0, 1.0, 1.0, -1.0, 1.0]
## Per cut (and 6: a flick-steered cut): how much of the sweep comes before the crosshair
## (0.5 = it crosses what you aim at halfway through; more = it gets there later).
@export var cut_start: Array[float] = [0.45, 0.45, 0.45, 0.55, 0.45, 0.45, 0.45]
## Per cut: how the view follows it, [pitch, yaw, roll] in degrees (more = a bigger lurch).
@export var view_kick: Array[Vector3] = [Vector3(-0.4, 1.2, 2.6), Vector3(-0.4, -1.2, -2.6), Vector3(-2.2, 0.0, 0.6), Vector3(-1.5, 1.2, 3.5), Vector3(0.0, -1.8, -3.6), Vector3(-1.8, 1.4, 4.0)]
## The slide sweep's tilt in degrees (near 0 = flat, round your feet).
@export var sweep_angle := -4.0
## How low the slide sweep runs (more negative = lower).
@export var sweep_drop := -0.35
## The grapple strike's tilt in degrees (a heavy diagonal from up on the right).
@export var grapple_angle := 50.0
## The cuts the hands carry across your view (0 to 6, as above).
@export var through_cuts: Array[int] = [0, 1, 2, 3, 4, 5, 6]
## Where the hands pass as the blade crosses the crosshair (below it).
@export var through_mid := Vector3(0.05, -0.2, -0.42)
## In those cuts the tip aims along the cut line this far out (more negative = further).
@export var through_tip_depth := -0.9

@export_group("Held up (far grip)")
## At rest: the blade leans forward up the bottom-right diagonal, clear of the crosshair.
@export var rest_pos := Vector3(0.32, -0.38, -0.48)
@export var rest_dir := Vector3(0.3, 0.6, -0.74)   ## (the way it leans)
## At speed: it trails low at your side, edge forward, running off the right of the screen.
@export var carry_pos := Vector3(0.26, -0.22, -0.5)
@export var carry_dir := Vector3(0.8, 0.12, 0.05)   ## (the way it trails)
## After a cut, the way back to rest bows up and in by this much.
@export var recover_lift := Vector3(0.04, 0.16, 0.06)
## ...the blade pointing this way at the top of the bow.
@export var recover_dir := Vector3(0.1, 1.0, -0.3)

@export_group("Trailing hold")
## Trailing: the fist forward at the bottom right, the blade streaming back off the corner of
## the screen, tip behind you. Cuts are led by the fist; the blade trails, then whips through.
@export var trail_rest_pos := Vector3(0.26, -0.24, -0.5)
@export var trail_rest_dir := Vector3(0.85, -0.35, 0.4)   ## (the way it streams back)
## At speed it streams further back.
@export var trail_carry_pos := Vector3(0.24, -0.21, -0.47)
@export var trail_carry_dir := Vector3(0.7, -0.4, 0.6)   ## (the way it streams at speed)
## Dash cut: cocked back at your right side.
@export var trail_draw_pos := Vector3(0.34, -0.26, -0.38)
@export var trail_draw_dir := Vector3(0.6, -0.25, 0.76)   ## (the way it's cocked)
## After a cut, the way back dips low by this much (the blade turns under)...
@export var trail_recover_lift := Vector3(0.04, -0.06, 0.06)
## ...pointing this way at the bottom of the dip.
@export var trail_recover_dir := Vector3(0.1, -0.9, -0.3)
## The cuts the trailing hold leads with the fist (0 to 6; not the chop, sweep or strike).
@export var trail_cuts: Array[int] = [0, 1, 4, 6]

@export_group("Near grip")
## Near grip: the hilt low in the bottom-right corner (where a gun's grip sits), cut off by
## the edge of the screen. At rest the blade rises up the right side of the view.
@export var near_rest_pos := Vector3(0.3, -0.4, -0.36)
@export var near_rest_dir := Vector3(0.33, 0.79, -0.51)   ## (the way it rises, clear of the crosshair)
## Trailing: the fist a little up and in from the corner...
@export var near_trail_pos := Vector3(0.22, -0.33, -0.4)
@export var near_trail_dir := Vector3(0.92, -0.12, 0.3)   ## (...the blade streaming back off the right edge)
## At speed: low, streaming back past you.
@export var near_carry_pos := Vector3(0.3, -0.38, -0.32)
@export var near_carry_dir := Vector3(0.75, -0.15, 0.5)   ## (the way it streams)
## Dash cut: cocked back at your right side, close.
@export var near_draw_pos := Vector3(0.34, -0.34, -0.28)
## Guarding: where the hand holds the blade up across your view.
@export var near_guard_pos := Vector3(0.24, -0.2, -0.4)
## Where the hands pass in a cut (close, low).
@export var near_mid := Vector3(0.05, -0.3, -0.34)

@export_group("Back to rest under the view")
## With Recover Under on: after a cut the hand goes down out of view, this low (metres, negative = below your eyes)...
@export var under_height := -0.95
## ...this far ahead (negative = ahead)...
@export var under_depth := -0.12
## ...the blade hanging this way, then back up into rest.
@export var under_dir := Vector3(0.2, -0.9, 0.3)

@export_group("Moves")
## Diving: the blade points down ahead of you...
@export var plunge_pos := Vector3(0.14, -0.02, -0.5)
@export var plunge_dir := Vector3(-0.1, -0.85, -0.5)   ## (the way it points down)
## ...after starting raised overhead.
@export var plunge_raise_pos := Vector3(0.12, 0.12, -0.4)
@export var plunge_raise_dir := Vector3(0.05, 0.95, 0.3)   ## (the way it's raised, thumb by the blade)
@export var plunge_raise_back := Vector3(0.3, -0.85, 0.05)   ## (...held in reverse: the fist goes up, the blade hangs from it, ready to stab down)
## Seconds into a dive: raised by the first, pointing down by the second.
@export var plunge_times := Vector2(0.08, 0.17)
## How the view jolts as it starts, [pitch, yaw, roll] in degrees.
@export var plunge_kick := Vector3(1.6, 0.0, 0.0)
## The landing: the blade drives this much further into the ground...
@export var land_drive := Vector3(0.0, -0.11, -0.12)
## ...and gives back this much while it holds there.
@export var land_settle := Vector3(0.0, 0.02, 0.01)
## Seconds after landing: driven in by the first, coming back up from the second.
@export var land_times := Vector2(0.05, 0.26)
@export var land_kick := Vector3(-5.0, 0.0, 0.0)   ## (how the view jolts as it lands)
## Dash cut (held up): drawn back low at your left hip while you dash, released left to right.
@export var draw_pos := Vector3(-0.1, -0.4, -0.32)
@export var draw_dir := Vector3(-0.6, -0.2, 0.77)   ## (the way it's drawn back)
## Dash cut, the blade going through with you: the fist goes from the first spot to the second while the blade,
## flat and low, turns from the first angle to the second (degrees: 0 = straight ahead, + = to the right).
@export var dash_hand_from := Vector3(0.3, -0.27, -0.42)
@export var dash_hand_to := Vector3(-0.26, -0.27, -0.42)
@export var dash_turn := Vector2(58.0, -62.0)
@export var dash_rise := 0.05   ## (how much the blade points up)
## ...then the flick that shakes the blood off ends here.
@export var dash_flick_pos := Vector3(-0.2, -0.36, -0.4)
@export var dash_flick_dir := Vector3(-0.8, -0.2, -0.6)   ## (the way it points)
## Grapple strike: riding the rope in, the blade cocked back over your right shoulder.
@export var grapple_pos := Vector3(0.3, 0.06, -0.3)
@export var grapple_dir := Vector3(0.4, 0.6, 0.7)   ## (the way it's cocked)
## Perfect guard flick: the fist drives forward into the hit, the tip kicks up a little further round clockwise.
@export var flick_pos := Vector3(0.21, -0.14, -0.53)
@export var flick_dir := Vector3(-0.85, 0.55, -0.2)   ## (the way the blade points then)
## Seconds into it: the fist is there by the first, stays till the second, is back in the guard by the third.
@export var flick_times := Vector3(0.05, 0.13, 0.27)
@export var flick_kick := Vector3(0.6, -1.3, -3.2)   ## (how the view jolts with it)
## Guarding (held up): where the hand holds the blade up across your view.
@export var guard_pos := Vector3(0.3, -0.17, -0.5)

@export_group("Knocked away")
## An enemy caught your blade: it is thrown back from where the dash cut is drawn, by this much...
@export var caught_back := Vector3(0.10, 0.10, 0.16)
@export var caught_turn := Vector3(0.5, 0.7, 0.5)   ## (the blade turned toward this)
## ...in this many seconds...
@export var caught_time := 0.05
## ...then drifts to this while you can't slash.
@export var caught_back_after := Vector3(0.06, 0.04, 0.10)
@export var caught_turn_after := Vector3(0.3, 0.5, 0.3)   ## (the blade turned toward this)
@export var caught_kick := Vector3(2.4, 1.6, 3.0)   ## (how the view jolts)
## The guard broke: the blade is knocked out wide and low, to here...
@export var broken_pos := Vector3(0.62, -0.5, -0.3)
@export var broken_dir := Vector3(0.45, -0.85, 0.25)   ## (the way it points there)
## ...in this many seconds...
@export var broken_time := 0.07
## ...and sags this much further before he brings it back up.
@export var broken_sag := Vector3(0.0, -0.06, 0.04)
@export var broken_sag_dir := Vector3(0.5, -0.8, 0.3)   ## (the way it points then)
@export var broken_kick := Vector3(3.0, -1.6, -2.4)   ## (how the view jolts)

@export_group("Guard poses")
## Every block moves the blade to another guard pose (a hit from above raises it, from low
## drops it, from a side turns it there). Per pose: the hand's offset from the guard spot...
@export var guard_hand: Array[Vector3] = [Vector3.ZERO, Vector3(-0.02, 0.05, 0.02), Vector3(0.02, -0.05, 0.0), Vector3(0.05, -0.02, 0.0), Vector3(-0.03, 0.02, 0.0), Vector3(0.04, 0.03, 0.01)]
## ...and the blade's direction (the first: across, a little up; then higher and flat, lower
## and steeper, hand right blade rising, hand in tip dipping left, angled tip pushed ahead).
@export var guard_dir: Array[Vector3] = [Vector3(-1.0, 0.22, -0.12), Vector3(-1.0, 0.04, -0.25), Vector3(-1.0, 0.42, -0.05), Vector3(-0.85, 0.5, -0.25), Vector3(-1.0, -0.08, -0.1), Vector3(-0.95, 0.32, -0.38)]
## Which guard poses a hit from above moves the blade to (numbers into the lists above, from 0).
@export var poses_above: Array[int] = [1, 5]
@export var poses_below: Array[int] = [2, 4]   ## (from below)
@export var poses_right: Array[int] = [3, 5]   ## (from the right)
@export var poses_left: Array[int] = [4, 0]    ## (from the left)
