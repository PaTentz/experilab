@tool
class_name MusicZone
extends LevelZone
## Its own music while you're in it (docs/zones.md): another track, or quieter, or silence (a
## quiet zone: no track, loudness 0). Walk out and the place's music comes back. In zones inside
## zones, the one you walked into last plays. Only your own game's music changes (online, each
## player hears their own). Lab > Music zones switches them all off.

const GROUP := "music_zones"

static var _stack: Array[MusicZone] = []   ## the ones you're in, oldest first

@export_group("Placed")
## Its track (empty: the place's track keeps playing, only the loudness changes).
@export var track: AudioStream:
	set(v):
		track = v
		update_configuration_warnings()
## How loud the music is in it: 1 normal, 0.3 a murmur, 0 silent.
@export_range(0.0, 1.0, 0.05) var loudness := 1.0:
	set(v):
		loudness = v
		update_configuration_warnings()
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var enabled := true:   ## music zones change the music (off: the place's music everywhere)
	set(v):
		enabled = v
		if _stack.has(self):   # (switched while you're in it: it goes or comes at once)
			_apply()


func zone_color() -> Color:
	return Color(0.75, 0.45, 1.0)


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Nothing changes in it: give it a track, or make it quieter (Loudness)."]) if track == null and loudness == 1.0 else PackedStringArray()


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


## The newest zone you're in that's on sets the music; none: the place's.
static func _apply() -> void:
	_stack = _stack.filter(func(z: MusicZone) -> bool: return is_instance_valid(z) and z.is_inside_tree())
	var playing := _stack.filter(func(z: MusicZone) -> bool: return z.enabled)
	if playing.is_empty():
		Music.zone(null, 1.0)
	else:
		var top: MusicZone = playing[-1]
		Music.zone(top.track, top.loudness)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Music zones"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
