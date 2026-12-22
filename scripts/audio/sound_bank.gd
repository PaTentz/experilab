@icon("res://assets/editor_icons/sound_data.svg")
class_name SoundBank
extends Resource
## Every one of the game's own sounds, in the order the Lab's Sound tab shows them
## (resources/sounds/bank.tres; each sound its own file next to it). A new sound = a new
## BankSound file added here.

@export var sounds: Array[BankSound] = []
