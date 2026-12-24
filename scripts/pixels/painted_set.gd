class_name PaintedSet
extends Resource
## Everything painted by hand for one place (its walls, who fights there), or for you (what's in your hands): resources/pixels/.
## A place names its own in its ModeInfo; that's also what switches the pixel look on there.

@export var things: Array[Painted] = []
