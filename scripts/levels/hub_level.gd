class_name HubLevel
extends Level
## A level you roam, with a door to each fight (VERTIGO). Its doors are Portals placed in the
## scene (scenes/level_kit/gameplay/boss_door.tscn: mode_key = the fight; sealed ones are frames kept for
## fights that don't exist yet). A fight's look (colour, sign, sky) comes from its ModeInfo, so it
## matches in every hub.
## Walk in: that boss (Run remembers the door and the hub, and brings you back out of it).


## Where each boss's door stands: mode key -> [position, yaw (radians), exit distance], in the
## level's space. Read from the placed doors.
func door_spots() -> Dictionary:
	var out := {}
	for d: Portal in find_children("*", "Portal", true, false):
		if d.mode_key != "" and not d.sealed:
			var xf := _rel(d)
			out[d.mode_key] = [xf.origin, xf.basis.get_euler().y, d.exit_distance]
	return out


## n's transform relative to this level (works before and after it's in the tree).
func _rel(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != self:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf
