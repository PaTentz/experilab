class_name Painted
extends Resource
## One thing painted by hand for the pixel look: what wears `own` wears `look` instead while that's on (PixelLook).

@export var own: Material          ## what it's made of in the old look
@export var on_shape: Mesh         ## only on this shape. Empty = on every other shape that wears it
@export var look: Material         ## the painted one
@export var bleeds := true         ## a hit leaves a wound on it. Off for a weapon in somebody's hands: the wound goes on the body behind it
