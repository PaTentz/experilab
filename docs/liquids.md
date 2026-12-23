# Liquids and swimming

Water you swim in, lava that burns you, and any liquid you make up: one system.

## Putting one in a level

Drop `scenes/level_kit/liquids/water.tscn` or `scenes/level_kit/liquids/lava.tscn` into a level and set, in the
Inspector:
- **rects**: its area, as x/z rectangles from its position (an L-shaped pool = two).
- **top**: its surface height (from its position).
- **depth**: how deep it goes under the surface. For water: at least down to the pool's floor
  (more does no harm).
- **walkers_go_round**: enemies' paths go round it (off: they wade straight through, like a
  puddle). Only counts for water deeper than 0.9 m; lava is always left out.

You see it in the editor: its surface in its look, and a thin box down to its depth.

**Water doesn't bring a basin**: build the pool round it with pieces (a slab with a hole for
the deck, a box for the floor). **Lava brings its own floor** at its surface (outside the
level's geometry, so the hook still catches it and enemies' paths leave it out): leave its
area out of your floor.

Test level: `tests/levels/liquid_test.tscn` (a pool 2.8 m deep, waist-high water to wade
through, a lava patch).

## Kinds (res://resources/liquids/)

What a liquid IS lives in its kind file (LiquidKind). Change the file and every liquid of that
kind changes. A new liquid (acid, slime, tar) = a new file, no code.
- **Look**: its surface material (empty = the Lab's lava look); the colour of the view while
  your eyes are under it (alpha = how thick); the splash colour; sparks rising off it.
  (Each rectangle wears scenes/level_kit/looks/liquid_area.tscn: its surface and embers; docs/zones.md.)
- **Body**: **swim** (on: you sink in and swim, like water; off: you stand on it, like lava);
  wade_speed (walking in it up to your chest: your speed times this); swim_speed (swimming
  speed times this: thicker = slower).
- **Harm**: damage, how often, an upward kick (lava's hot foot), what can't stop it (dash, guard,
  parry: lava, the first two), what got you in words, the HUD's warning ("LAVA!").
- **Conditions**: what being in it builds up on you and on kit enemies (`gives`, `gives_per_s`):
  water makes you wet, lava sets you burning (docs/conditions.md). A hurting liquid only gives it
  to enemies it may hurt.

Water: `water.tres` (look: `assets/materials/water_surface.tres`, the shader
`assets/shaders/water.gdshader`: see-through when shallow, darker over deep water, ripples).
Lava: `lava.tres` (12 damage every 0.4 s, 10 m/s kick, "LAVA!").

## Swimming (you)

In water deeper than your chest (1.3 m) you swim:
- you go where you look (look down and push forward to dive); jump rises, crouch sinks;
- with no keys you drift up and float, eyes just above the surface;
- jump at the surface pushes you up out of it; swim into an edge up to ~0.25 m above the water
  and you climb out by yourself (higher edges: jump, then climb);
- falling in is soft (the water takes most of the fall) and splashes; your air jumps are back
  when you come out;
- the dash still works (a burst), the hook pulls you out, the slam doesn't work in water;
- under the surface the view takes the water's colour and sounds go muffled.

Shallower than your chest you wade: slower the deeper it is (the kind's wade_speed at chest
height). Lab > Movement > **Swimming**: speed, how snappy, rise/sink speed, floating, look
steering, the leap out, how deep before you swim, how soft falling in is, the under view.

## Enemies

In deep water they float (their middle at the surface); wading slows them like you. Their
paths go round deep water. Hurting liquids hurt them too.

**Unaffected by** (an enemy's data file, FighterDef, group Surroundings): drop liquid kind
files in and those liquids do nothing to it. Lava on the list: lava doesn't burn it, and its
paths go straight across lava (it gets its own navmesh with lava's floor walkable, on its
own navigation layer, made only when such an enemy shows up in a level with lava), so it can
chase you over lava or wait in the middle. Water on the list: it doesn't float or slow down,
it walks along the bottom (its paths still go round deep water: it couldn't climb out). A
copy of a kind made in code, with other numbers, still counts as that kind. Empty list:
everything affects it like everyone else.

## Lab > World: liquids

Hurting on/off and damage scale (both go for the fire lava sets you on too; water still wets), whether enemies get hurt, splashes on/off.
