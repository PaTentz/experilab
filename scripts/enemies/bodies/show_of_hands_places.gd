class_name HandPlaces
extends Resource
## Where each cut-off hand of the SHOW OF HANDS holds on to the giant hand they make (ShowOfHandsRig). Made by tools/bodies/show_of_hands.js ("places").
## They are in such an order that the first ones, however many, are spread over all of it: so it stays a hand as it gets fewer.
## A place is counted from a joint of the giant hand: metres at its full size, its finger going along -Z, the back of the hand up.

@export var bone := PackedInt32Array()      ## which bone of the giant hand it's on: 0 = the palm, 1 to 12 = its fingers (three each), 13 to 15 = its thumb
@export var kind := PackedInt32Array()      ## which kind of hand is there (the rig's Kinds: 0 = the first)
@export var at := PackedVector3Array()      ## where, from the joint of that bone
@export var ahead := PackedVector3Array()   ## the way its fingers go
@export var out := PackedVector3Array()     ## the way its back looks: away from the giant hand
