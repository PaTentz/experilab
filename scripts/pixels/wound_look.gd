class_name WoundLook
extends Resource
## How an enemy bleeds in the pixel look (Wounds): what flies out of it when you hurt it, and how red it gets.

@export_range(0.0, 3.0, 0.05) var blood := 1.0   ## how much blood flies out of it when you hurt it. 0 = none
@export var color := Color(0.2, 0.02, 0.025)     ## what colour its blood is where it lies. Keep it dark: bright red means "only dodge", white "parry now"
@export_range(0.0, 1.0, 0.05) var most_red := 0.45   ## how much of each side of it can be red at most. From there new cuts only go over the old ones, so its own hide still shows between them. More = redder
