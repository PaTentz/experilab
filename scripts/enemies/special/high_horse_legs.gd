class_name HighHorseLegs
extends Node
## High Horse's legs, for the friends' games (online: FighterStrings): what each can still take, and where the hoof comes down. Its body keeps all that
## itself (HighHorseRig).

@onready var _rig: HighHorseRig = $"../Body/Rig"


func tells() -> Array:
	return _rig.legs_now()


func shows(what: Array) -> void:
	if not NetLink.fits(what, [NetLink.NUMBER, NetLink.NUMBER, NetLink.NUMBER, NetLink.NUMBER, TYPE_INT, TYPE_TRANSFORM3D]):
		return
	var on := (what[5] as Transform3D).origin
	if on.is_finite() and what[4] >= -1 and what[4] < 4:
		_rig.legs_have(what.slice(0, 4), what[4], on)
