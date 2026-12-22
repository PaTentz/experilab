@icon("res://assets/editor_icons/sound_data.svg")
class_name BankSound
extends Resource
## One of the game's own sounds (resources/sounds/, listed in the SoundBank): played by name
## (Sfx.play("shotgun")), with its own volume and pitch rows in the Lab's Sound tab. Made of
## SoundLayers (tones and noise, synthesized at start), or a sound file.

## Its name: what code, WeaponDefs and SoundDefs play it by. Never rename one in use.
@export var id := ""
## Which volume it goes under (the Lab's Sound tab): gun sounds, player sounds, enemy and
## boss sounds, UI + run sounds.
@export_enum("weapon", "player", "boss", "ui") var category := "weapon"
## The shortest time between two plays, in seconds (0 = every time): a lot of hits at once
## don't stack up into one loud blast.
@export_range(0.0, 1.0, 0.01) var min_gap := 0.0
## A sound file (.wav, .ogg, .mp3). Wins over the layers.
@export var file: AudioStream
## The sound, synthesized from these layers (stack a few: a low thump + a noise burst + a ring).
@export var layers: Array[SoundLayer] = []
## What it's for, when it plays (for whoever edits it).
@export_multiline var note := ""


## As Sfx's recipe: [category, min gap, layer, layer...].
func recipe() -> Array:
	var out: Array = [category, min_gap]
	for l in layers:
		if l != null:
			out.append(l.to_recipe())
	return out
