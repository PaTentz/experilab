@tool
class_name SkyZone
extends LevelZone
## Its own sky while you're in it (docs/zones.md): a sky look (a file in resources/skies/) fades
## in as you walk in and fades back out when you leave. A cave can be pitch dark, a shrine
## can glow; indoors, light_only darkens the room and leaves the sky outside alone. In zones
## inside zones, the one you walked into last shows. Only your own sky
## changes. Lab > Sky zones switches them all off.

const GROUP := "sky_zones"
const MOOD := "sky_zone"

static var _stack: Array[SkyZone] = []   ## the ones you're in, oldest first
static var _shown: Array[String] = []   ## sky moods this started that are still showing

@export_group("Placed")
## The sky in it: a sky look file (resources/skies/).
@export var sky: SkyLook:
	set(v):
		sky = v
		update_configuration_warnings()
## Only its light (indoors): the light everything gets, the moonlight, the haze and the glow
## change, the sky itself stays the place's (what you see through windows and doors).
## resources/skies/indoor.tres is a ready indoor light; scenes/level_kit/zones/indoor_zone.tscn uses it.
@export var light_only := false
## Seconds it takes to fade in and out.
@export_range(0.1, 10.0, 0.1, "suffix:s") var fade := 1.5
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var enabled := true:   ## sky zones change the sky (off: the place's sky everywhere)
	set(v):
		enabled = v
		if _stack.has(self):   # (switched while you're in it: it goes or comes at once)
			_apply()


func zone_color() -> Color:
	return Color(1.0, 0.6, 0.25)


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["It has no sky, so nothing changes in it: give it a sky look (resources/skies)."]) if sky == null else PackedStringArray()


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group(GROUP)
		add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


func _on_enter(p: Player) -> void:
	if p != Players.local():
		return
	_stack.erase(self)
	_stack.append(self)
	_apply()


func _on_leave(p: Player) -> void:
	if p != Players.local() or not _stack.has(self):
		return
	_stack.erase(self)
	_apply()


## The newest zone you're in that's on and has a sky shows it; the others fade out (each zone is its
## own sky mood, so going from one to the next blends).
static func _apply() -> void:
	_stack = _stack.filter(func(z: SkyZone) -> bool: return is_instance_valid(z) and z.is_inside_tree())
	var showing := _stack.filter(func(z: SkyZone) -> bool: return z.enabled and z.sky != null)
	var top: SkyZone = showing[-1] if not showing.is_empty() else null
	for m: String in _shown.duplicate():
		if top == null or m != top.mood_name():
			Skies.end_mood(m)
			_shown.erase(m)
	if top != null and not _shown.has(top.mood_name()):
		Skies.mood(top.mood_name(), top.shown_values(), {}, INF, top.fade, top.fade)
		_shown.append(top.mood_name())


## What it lays over the sky: all of its look, or (light_only) only the light.
func shown_values() -> Dictionary:
	var v := sky.values()
	if not light_only:
		return v
	var out := {}
	for k: String in SkyLook.LIGHT_KEYS:
		if k != "speed":   # (how fast the veins drift is the sky's, not the light's)
			out[k] = v[k]
	return out


func mood_name() -> String:
	return MOOD + str(get_instance_id())


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Sky zones"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
