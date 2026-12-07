class_name HubLevel
extends Greybox
## A level you roam, with a door to each boss (CIRCUIT, VERTIGO). The subclass builds the
## level and says where each door stands (door_spots); this places them. A boss's look
## (colour, PIQUE's gate) comes from its ModeInfo, so it matches in every hub.
## Walk in: that boss (Run remembers the door and the hub, and brings you back out of it).
## reserved_spots are sealed nooks kept free for bosses that don't exist yet.

## Shadows reach this far in this level (0 = the scene's default). Big levels need more.
var shadow_distance := 0.0


func _ready() -> void:
	super._ready()
	_place_doors()


## Where each boss's door stands: mode key -> [position, yaw (radians), exit distance].
## Bosses without a spot simply have no door here. Override.
func door_spots() -> Dictionary:
	return {}


## Nooks kept for future bosses: [[position, yaw], ...]. Each gets a sealed door frame.
## Override.
func reserved_spots() -> Array:
	return []


func _place_doors() -> void:
	var spots := door_spots()
	for m in Modes.LIST:
		if m.is_boss() and spots.has(m.key):
			var s: Array = spots[m.key]
			var d := Portal.new()
			d.name = "Door" + m.title.capitalize()
			d.target_mode = m.id
			d.title = m.key
			d.color = m.door_color
			d.exit_distance = float(s[2]) if s.size() > 2 else 3.0
			d.gated = m.door_gate
			d.add_to_group("quiet_zones")   # nothing is sent in right by a door (Portal.quiet_radius)
			d.beacon = true   # a beam of light above it: findable from anywhere
			add_child(d)
			d.position = s[0]
			d.rotation.y = s[1]
	for i in reserved_spots().size():
		var r: Array = reserved_spots()[i]
		var d := Portal.new()
		d.name = "Reserved%d" % (i + 1)
		d.sealed = true
		d.color = Color(0.5, 0.5, 0.6)
		add_child(d)
		d.position = r[0]
		d.rotation.y = r[1]
