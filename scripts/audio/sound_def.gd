@icon("res://assets/editor_icons/sound_data.svg")
class_name SoundDef
extends Resource
## A sound a fighter makes (a move's wind-up, its swing, its entrance), as data: one of the
## game's own sounds by name, a recipe of your own (layers, synthesized like the game's), or
## a sound file. The first one set is used: file, then layers, then name.

## A sound file (.wav, .ogg, .mp3). Wins over the rest.
@export var file: AudioStream
## A sound of your own, synthesized from these layers.
@export var layers: Array[SoundLayer] = []
## One of the game's own sounds (the console's `sound` command lists them: "windup", "draw").
@export var named := ""
## How loud, times the boss sounds' volume.
@export_range(0.0, 2.0) var volume := 1.0
## Pitch, times (0.8 = lower and slower, 1.3 = higher).
@export_range(0.25, 4.0) var pitch := 1.0


## Can it be heard at all (something is set)?
func is_set() -> bool:
	return file != null or not layers.is_empty() or named != ""
