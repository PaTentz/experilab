@icon("res://assets/editor_icons/player_part.svg")
class_name HandHold
extends Marker3D
## Where your hand holds a thing (a weapon, the hook's launcher): put one named "Hand" in its scene and your arm
## reaches for it wherever it goes (BodyArm). It sits in the middle of the grip: its X (red) is the way your thumb
## side faces along the grip (a blade: toward the blade), its Y (green) the way your wrist is.

@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "round,gun,open,fist,claw") var pose := &"round"   ## how the fingers close: one of the hands under Hands in the arm's scene. Your right arm (arm_right.tscn: what you hold) has round (a thin round handle), gun (a pistol grip) and open; your left one (arm_left.tscn: the hook, the punch) has round, fist and claw
@export_range(0.3, 4.0, 0.01) var size := 1.0   ## how big the hand is next to the thing it holds (1 = a life-size hand if the thing is life-size). Make it fit the grip
@export var turns := false   ## on: the hand can turn round the handle, so your arm always comes from your own side (a round handle: the sword). Off: it sits as the marker says (a gun)
@export var reverse := false   ## on: the hand is turned end for end: the little finger is where the thumb was (a blade held in a reverse grip). The sword sets it from its Hand Grip setting
