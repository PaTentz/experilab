class_name WoundLook
extends Resource
## How an enemy bleeds in the pixel look (Wounds): what flies out of it when you hurt it, and how red it gets.

@export_range(0.0, 3.0, 0.05) var blood := 1.0   ## how much blood flies out of it when you hurt it. 0 = none
@export var color := Color(0.2, 0.02, 0.025)     ## what colour its blood is where it lies. Keep it dark: bright red means "only dodge", white "parry now"
@export_range(1.0, 50.0, 0.5) var normal_hit := 16.0   ## a hit that takes this much health off it is a normal one. A weaker hit makes a smaller wound, less blood flies and your sword gets less red; a stronger one more of all three (it counts as twice as strong at most, a third as strong at least). Low for one that dies in a few hits, high for a boss
@export_range(0.0, 1.0, 0.05) var most_red := 0.45   ## how much of each side of it can be red at most. From there new cuts only go over the old ones, so its own hide still shows between them. More = redder
