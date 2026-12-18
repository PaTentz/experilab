class_name HubLevel
extends Greybox
## A level you roam, with a door to each fight (VERTIGO). Its doors are Portals placed in the
## scene (mode_key = the fight; sealed ones are frames kept for fights that don't exist yet: all
## of VERTIGO's but THE BLADE's, for now). A fight's look (colour, a gate) comes from its ModeInfo, so it
## matches in every hub.
## Walk in: that boss (Run remembers the door and the hub, and brings you back out of it).


## Where each boss's door stands: mode key -> [position, yaw (radians), exit distance], in the
## level's space. Read from the placed doors.
func door_spots() -> Dictionary:
	var out := {}
	for d: Portal in _doors():
		if d.mode_key != "" and not d.sealed:
			var xf := _local(d)
			out[d.mode_key] = [xf.origin, xf.basis.get_euler().y, d.exit_distance]
	return out


## The sealed nooks: [[position, yaw], ...].
func reserved_spots() -> Array:
	var out: Array = []
	for d: Portal in _doors():
		if d.sealed:
			var xf := _local(d)
			out.append([xf.origin, xf.basis.get_euler().y])
	return out


func _doors() -> Array:
	return find_children("*", "Portal", true, false)


func _local(n: Node3D) -> Transform3D:
	return _rel(n)


## n's transform relative to this level (works before and after it's in the tree).
func _rel(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != self:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf
