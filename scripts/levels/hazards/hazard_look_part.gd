@tool
class_name HazardLookPart
extends Node3D
## A piece of a hazard's look (scenes/hazards/looks/<style>.tscn: a mesh, a light, an
## emitter or a holder). Make it for a hazard 1 x 1 x 1 m with a 1 m radius; these say how it
## fits the hazard it ends up on (Hazard size and radius). Named pieces the hazard moves:
## Spin (turns: saw; rises: spikes), Rock (what falls), Light (fire glow, warning blink),
## Flames and Sparks (fire emitters).

enum Shows { ALWAYS, IN_GAME, IN_EDITOR }

## Which of its own axes grow with the hazard's size (x with its width, y with its height,
## z with its depth). A block: all three; a floor plate: x and z, never thicker.
@export_flags("x", "y", "z") var stretch_with_size := 0
## Which of its own axes grow with the hazard's radius (a saw's disc: across, not thicker).
@export_flags("x", "y", "z") var stretch_with_radius := 0
## Which parts of its position grow with the hazard's size (a stripe at 40% of the height stays
## at 40% of any height).
@export_flags("x", "y", "z") var place_with_size := 0
## Its position grows with the hazard's radius.
@export var place_with_radius := false
## Seen in the game, only while you place it in the editor (a stand-in for what only the
## game shows, like flames), or only in the game (lights, emitters).
@export var shows := Shows.ALWAYS
## A light: its reach is its own plus the hazard's widest side (a bigger fire lights more).
@export var reach_adds_size := false
## An emitter (GPUParticles3D): spreads over the hazard's floor, flies up as high as it is tall,
## and this many particles per square metre of floor (6 to 220).
@export var emit_per_m2 := 0.0

@export_group("Copies")
## Once: as it is. Ring: copies all around the radius (a saw's teeth), on its own flat plane.
## Grid: copies spread over the hazard's floor (spikes).
@export_enum("Once", "Ring", "Grid") var copies := 0
## Ring: copies per metre of radius (more = teeth closer together).
@export var ring_per_m := 14.0
## Ring: never fewer copies than this.
@export var ring_min := 8
## Ring: never more copies than this.
@export var ring_max := 40
## Ring: each copy's extra turn, in radians (tilts the teeth so they rake).
@export var ring_turn := 0.0
## Grid: metres between copies (less = packed tighter).
@export var grid_every := 0.35
