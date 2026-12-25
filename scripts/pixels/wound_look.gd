class_name WoundLook
extends Resource
## How an enemy bleeds when you hurt it, in the drawn comic (ComicWounds) and in the pixel look (Wounds): what flies out of it, and what stays on it.

@export_range(0.0, 3.0, 0.05) var blood := 1.0   ## how much blood flies out of it when you hurt it. 0 = it has none: only marks stay on it, nothing flies or runs out of it and nothing gets on you (wood, iron, stone)
@export var color := Color(0.2, 0.02, 0.025)     ## the colour of what it bleeds, everywhere: its wounds, what flies out of it, the floor, your sword, its dead body too. Red, slime, oil, whatever it's made of. The comic paints it lighter than it is here; all red comes out as the same dark red there ("only dodge" is bright red), and nothing as white
@export_range(1.0, 50.0, 0.5) var normal_hit := 16.0   ## a hit that takes this much health off it is a normal one. A weaker hit makes a smaller wound, less blood flies and your sword gets less red; a stronger one more of all three (it counts as twice as strong at most, a third as strong at least). Low for one that dies in a few hits, high for a boss
@export var inside := Color(0.52, 0.17, 0.16)   ## the comic: what you see inside a wound, round its black middle. Lighter = you see its wounds better; keep it far from bright red and from white
@export_range(0.0, 1.0, 0.05) var most_red := 0.45   ## the pixel look: how much of each side of it can be red at most. From there new cuts only go over the old ones, so its own hide still shows between them. More = redder


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {"color": {"blood": [LabKnobs.SOME]}, "inside": {"Comic look/comic_look": [true]}, "most_red": {"blood": [LabKnobs.SOME], "Comic look/comic_look": [false], "Pixel look/pixel_look": [true]}}
