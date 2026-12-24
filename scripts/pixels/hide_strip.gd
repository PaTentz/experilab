class_name HideStrip
extends Marker3D
## Where one long torn strip of hide hangs off a body in the pixel look (HideStrips: how they move). Put it on the piece of the body it hangs from, in the
## body's scene; it leaves the body the way its blue arrow (Z) points. In the old look there is none.

@export_range(0.5, 6.0, 0.1) var long := 3.0       ## how long it is, metres
@export_range(0.05, 1.0, 0.01) var wide := 0.36    ## how wide it is where it hangs, metres (its picture makes it narrower toward the end)
@export_range(0, 4) var drawn := 0                 ## which one of the five in the picture, from the left
@export var look: ShaderMaterial                   ## the picture they're drawn from. All strips of one body wear the same
