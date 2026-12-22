@icon("res://assets/editor_icons/sound_data.svg")
class_name SoundLayer
extends Resource
## One layer of a synthesized sound (SoundDef.layers): a tone or noise that slides from one
## pitch to another and fades out. Stack a few for a sound (a low thump + a noise burst + a
## high ring). The same as the game's own sounds (BankSound, resources/sounds/).

## The wave: sine (pure), square (hard, retro), saw (buzzy), tri (soft), noise (hiss, impacts).
@export_enum("sine", "square", "saw", "tri", "noise") var wave := "sine"
## Pitch at the start (Hz; not used by noise).
@export var from_hz := 440.0
## Pitch at the end (Hz): it slides there over the layer.
@export var to_hz := 440.0
## How long it lasts, seconds.
@export var duration := 0.3
## How loud (0..1).
@export_range(0.0, 1.0) var volume := 0.3
## Seconds it takes to come up (0.004 = a hard start; more = it swells in).
@export var attack := 0.004
## Seconds after the sound starts before this layer starts.
@export var delay := 0.0
## Wobble: how fast (Hz) and how deep (0.02 = 2% of the pitch). 0 = none.
@export var vibrato_hz := 0.0
@export var vibrato_depth := 0.0   ## (how deep the wobble is: more = a wavering, warbling sound)
## Noise only: how smooth (0 = harsh hiss, 0.9 = a deep rumble).
@export_range(0.0, 0.98) var smooth := 0.0


## As a layer of Sfx's recipe language.
func to_recipe() -> Dictionary:
	return {"w": wave, "f0": from_hz, "f1": to_hz, "dur": duration, "vol": volume, "a": attack,
		"d": delay, "vib": vibrato_hz, "vd": vibrato_depth, "lp": smooth}
