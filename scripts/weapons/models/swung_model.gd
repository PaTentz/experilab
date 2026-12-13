class_name SwungModel
extends WeaponModel
## A swung weapon's model (the hammer, the whip): the same scene in your hands and in a friend's
## (docs/weapons.md "Swung weapons"). On top of what every WeaponModel holds:
##   - "Moves" (an AnimationPlayer): one animation per swing, named as its SwingDef's id (and
##     "charge": held while you charge, if the weapon charges). Its method track calls tell(),
##     strike_on("Shape"), strike_off("Shape"), step(forward, side), chain() and recover() on
##     this node, which hands them to whoever works it (yours: the Swinger). A friend's copy has
##     nobody to hand them to: it only plays the look.
##   - hit shapes (HitShape: an Area3D with a CollisionShape3D child) anywhere under it, by name.
##     Yours sits at your camera, so a shape 2 m in front of the scene's origin is 2 m in front of
##     you. They only count while the animation has them on.

## Who works it (yours: the Swinger). Null on a friend's copy.
var handler: Node


## Its moves player (null: none).
func moves() -> AnimationPlayer:
	return get_node_or_null("Moves") as AnimationPlayer


## Its hit shape named `n` (anywhere under it), null if there's none.
func shape(n: StringName) -> HitShape:
	for h in find_children(String(n), "", true, false):
		if h is HitShape:   # (only hit shapes: a mesh of the same name is skipped)
			return h
	return null


## Play animation `id`'s look (a friend's copy, told by their game): a swing, "charge"; &"" = back
## to rest. False: it has no such animation.
func play_look(id: StringName) -> bool:
	var m := moves()
	if id == &"":
		rest()
		return m != null
	if m == null or not m.has_animation(id):
		return false
	m.stop()
	m.play(id)
	return true



## Back to how it rests (a swing stopped half-way, a wind-up dropped): its "RESET" animation's
## pose (the editor keeps that one as the rest pose), else the first frame of what played last.
func rest() -> void:
	var m := moves()
	if m == null:
		return
	var a := &"RESET" if m.has_animation(&"RESET") else m.assigned_animation
	m.stop()
	if a == &"" or not m.has_animation(a):
		return
	m.play(a)
	m.seek(0.0, true)
	m.stop(true)

# Called by the Moves animations' method tracks (handed to the Swinger):

func tell() -> void:
	if handler != null:
		handler.call("tell")


func strike_on(s: StringName) -> void:
	if handler != null:
		handler.call("strike_on", s)


func strike_off(s: StringName) -> void:
	if handler != null:
		handler.call("strike_off", s)


func step(forward: float, side := 0.0) -> void:
	if handler != null:
		handler.call("step", forward, side)


func chain() -> void:
	if handler != null:
		handler.call("chain")


func recover() -> void:
	if handler != null:
		handler.call("recover")
