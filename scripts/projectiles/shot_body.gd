@icon("res://assets/editor_icons/shot_data.svg")
class_name ShotBody
extends Resource
## What a shot looks like when it has no look scene of its own (ShotDef.body): one mesh shared by
## every shot that uses this file, tinted in the shot's colour. Files: resources/enemies/shot_bodies/
## (ball, bolt, disc); a new one = a new file with its mesh, no code.

## The mesh, about 1 m across (it is sized by the shot's width, below).
@export var mesh: Mesh
## Its size as parts of the shot's width (its radius x 2): x across, y up, z along. Ball = 1, 1, 1;
## a bolt is thin and long (0.6, 0.6, 2.2); a disc flat (1, 0.25, 1).
@export var size := Vector3.ONE
## It turns to point where it flies (a bolt, an arrow). Off = it keeps its turn (a ball, a disc).
@export var along_flight := false
## Its own material, given the shot's colour as "colour" (a shader with that instance uniform). Empty = it just glows in that colour.
@export var material: Material
