# Level pieces: building levels in the editor

New here? [build_a_level.md](build_a_level.md) first: the steps, and a level to start from.

Levels are built from pieces you place, size and turn in the editor. (Parts that *do* something,
like doors, enemies, NPCs and the arcade, are in [level_parts.md](level_parts.md).)

## The pieces (scenes/level_kit/pieces/, or Add Node by class)

| Piece | What | Numbers |
|---|---|---|
| Box (BoxPiece) | a block, platform, pillar, post, beam (turn it) | size |
| Slab (SlabPiece) | a floor or roof with holes | size, holes (x/z rectangles from its middle) |
| Wall (WallPiece) | a wall with openings | length, height, thickness, openings (x from its middle, y up) |
| Ramp (RampPiece) | a slope toward -z | width, rise, run, thickness |
| Stairs (StairsPiece) | steps toward -z | width, height, depth, steps |
| Cylinder (CylinderPiece) | a pillar, a round platform, a basin; a cone with top_radius 0 (scenes: cylinder, cone) | radius, top_radius, height, sides |
| Ball (BallPiece) | a ball; with a lower height only its top: a dome | radius, height, sides |
| Hill (HillPiece) | a natural hill: comes softly out of the ground, no side like another. With a Path3D child a path goes up it (drag its points; the ground is levelled across it) | size, height, top (where: steep on that side), flat_top, uneven, variety, way_width, way_surface |
| Rock (RockPiece) | one of the carved rocks (crag, tooth, table, boulder, stone); goes on under its origin, so sink it into a slope | model, size |
| Fence (FencePiece) | a picket fence along x, solid as one thin slab | length, height, spacing |
| Tree (TreePiece) | a trunk and a crown of clumps (surface = bark, leaves = their colours) | trunk_height, trunk_radius, crown, variety, leaves |

Every piece also has **solid** (off: a look only, like a path on the grass or a lamp's glass)
and **drawn** (off: an invisible wall, or the rough solid shape of something other pieces draw,
like a statue's body; the editor shows it pale). Few sides (3-12) make a faceted cylinder or
ball: what you stand on is what you see. Round pieces merge with the boxes like any piece.

- **Origin:** the middle of its bottom (a ramp: its low end), so it sits on what you snap it to.
- **Sizes** step by 0.5 m in the Inspector (typed numbers can be anything). Turn pieces with
  the node's rotation; don't scale them (set the size instead).
- **Live:** the editor redraws a piece as you change its numbers.

## Surfaces (resources/surfaces/)

What a piece is made of: one file per kind (floor, wall, ramp, platform, block, hook). Change
the file and every piece with it changes. Also: steel, sky, grass, path, stone, rock, hedge, wood, white_wood,
bark, leaves_1-4, iron, bronze, water, roof_red, gold, lamp_glow, lily_pad, seat_red, basket,
sign_green (their materials are in assets/materials). The ones that start with a place's name (blade_, pit_, chapel, the throat folder) are for that place.

### Surface rules

A surface file also says what you can't do on it (group Rules, in the Inspector):

- **no_hook**: the grappling hook can't catch it. Aimed at it, nothing is picked (the
  crosshair says so, the aim help looks for something else near the crosshair); a miss
  flying past doesn't snag on it. A hookable top above a no-hook wall still catches.
- **no_wall_run**: you can't wall-run on it or kick off it.

Each rule has its own mark drawn over the look (no_hook_look: dark diagonal stripes;
no_wall_run_look: thin level lines; assets/materials/markers/, shader
assets/shaders/surface_marker.gdshader), so you can tell from across the room. Clear a
rule's look to have no mark, or point it at another material. The editor shows the marks too.

To give one kind of piece a rule, make a new surface file (a copy of steel.tres with
no_hook on) and use it on those pieces; changing steel.tres itself changes every
steel piece in the game. Nothing in the game has a rule on yet.

A surface's `hook_post` (on in hook.tres): a box made of it, 1.9 m tall or more, is a hook post;
its top goes in the level's hook points (the tests and the debug view find posts by this).

How it works: every solid shape a piece becomes (merged into a level, on a mover, or its own
body) remembers its surface, so whatever a move touches can ask it (Surface.of / allows_hit).
A new rule = a "no_<move>" switch and its "no_<move>_look" in scripts/levels/pieces/surface.gd,
its name in Surface.RULES, and the move asking allows(&"<move>"). Lab > World > Surfaces > surface_rules
off: every surface allows everything (to compare; the marks stay).

## In the game

A level is a scene whose root is a Level (scripts/levels/level.gd: wants_nav, nav_radius, shadow_distance).
Where you appear is a PlayerStart placed in it. Its pieces become its geometry at the start:
one solid body (layer 1: you stand on it, the hook catches it), the looks merged into a mesh
per surface per 48 m patch, the enemy paths baked from it
when wants_nav is on. The piece nodes are gone after. A piece outside a Level (an arena)
builds its own solid body. A piece under a LevelMover (docs/hazards.md) is not merged: it
becomes the mover's own shape and moves with it.

Example: tests/levels/piece_test.tscn (tested: tests/smoke/places.gd, section "pieces").

## Grass and flowers (Scatter, scenes/level_kit/props/)

Lots of small things sprinkled over a patch: grass tufts or flowers (kind). A round patch
(radius, with an optional clear middle: hole) or a rectangle (size, when radius is 0); count,
colours, sizes; variety shuffles where they go. Looks only, drawn in one go. Keep places clear
with ScatterHole children (a circle or a rectangle, pale red in the editor). On a hill (a
HillPiece, or a BallPiece cut to a dome, in the same scene) they sit on its slope.

## Props (scenes/level_kit/props/)

Ready-made groups of pieces: bench (seat and back solid, legs only a look), lamp_post (solid
as a thin pole), picnic (blanket and basket, looks only). Drop one in and turn it.

## The movement ruler (MovementRuler)

Drop one into a level (scenes/level_kit/gameplay/movement_ruler.tscn) and move it to a gap or a ledge. It draws,
from where it stands, how far you get with the movement numbers the game starts with: the scripts' defaults with your
saved Lab changes on top (`lab/active.json`), or with MAIN (`lab/presets/MAIN.json`) if you have
none yet. It looks at both files every second, so a Lab change shows at once:
- rings on the floor: a running jump, a double jump, a double jump with your dashes (flat to
  flat, about), a wall-run's length, the hook's range;
- marks going up: a jump, a double jump, the highest ledge you can still climb onto.
Editor only; `show_in_game` keeps it while playing. Tested against a real jump.

## VERTIGO

scenes/levels/vertigo/vertigo.tscn, the main place. scripts/levels/vertigo.gd says how the city is laid out. Open the scene in the editor and change anything:
- **Blocks:** the pieces, grouped by district (Street, Outer walls, Bridges, Northeast...,
  Offices, Alley, Cover), and in it by building (Building, Frame, Crane: its body, ledges, posts,
  decks). Walls keep their openings, the street slab its holes. **Skin** is what's drawn over them:
  looks only, a scene for each part of the city (scenes/levels/vertigo/vertigo_city.tscn holds them). Its rules: docs/design/vertigo_look.md.
- **Updrafts** (Updraft: height, radius in the Inspector; you see the column in the editor),
  **FoundryLava** (a Liquid of the lava kind: its rectangles and top; see docs/liquids.md),
  **Lights**, **Arcade** (walls are pieces; carpet, sign, lights, the cabinet part).
- **Doors** (boss door parts; Reserved = sealed), **EnemySpots**, **PlacesForLater** (good places
  for later enemies, only in the editor; Odd: the ones in strange places), **EnemyJumps** (NavigationLink3D: the jumps walkers take up to roofs),
  the **Consultant**. See docs/level_parts.md.
- **Park:** the leprechaun park is its own scene, scenes/levels/vertigo/park.tscn, placed here (see
  below).
- Still built by code (scripts/levels/vertigo.gd): the model city in the
  spire (made from the pieces, so it always matches), the haze (the Lab's fog).
- The few facts the tests check (the water tower, the alley line, the office rooms, the arcade)
  are in tests/smoke/places.gd (VG_...): move one of those in the editor and update it there.
- Hook points (tests) come from the purple boxes 1.9 m or taller.

## The leprechaun park

scenes/levels/vertigo/park.tscn. Open it on its own or
inside VERTIGO. Groups: Ground (Lawn: a slab whose first hole is the pond; PondFloor), Walls,
Hedges, Paths (look-only), Statue (bronze looks over an invisible solid body), Fountain (with
its spray), Gazebo (the bandstand), Pond, Hill (its path is the Way under it), Rocks (on the hill), Swings, Benches, Picnics, Fences, Trees, Lamps,
Flowers (OnTop and ByTheRocks are on the hill), Grass (with its holes), Rainbow, Sign (TIMES CAUGHT, the number is Count), Spots,
LeprechaunPark (the leprechauns, their splatters, the green-out).
- **The leprechauns follow the scene:** the lawn and the pond (the Lawn's first hole) are read
  from it when it loads, so moving or resizing those moves where they walk and where they climb
  out of the pond. No hole: no pond for them, and no ducks.
- **Pond:** its water is a Liquid (water kind, 0.8 m deep: you wade through it).
- **Spots** (ParkSpot): where they spend their time: act (picnic, fish, jig, swing, nap,
  wander), facing the node's way; an "Exit" child is where they step off to; swing spots
  say which swing. Add, move or delete them.
- **Leprechauns** (LeprechaunPark/Leprechauns): each is a scenes/npc/leprechaun.tscn with its
  kind and its spot in the Inspector; its name is the node's: its looks come from the
  name, and what it remembers of you is saved under it.
  The crowd's settings are on LeprechaunPark (and in the Lab: World > Leprechauns).
- **Swings** are nodes in group "swings" with a Seat child (they move, so not pieces);
  **benches** are bench props (group "benches"); the sign's number is the Label3D in group
  "park_count".

- **What you see in the game isn't these shapes** but the carved ones that take their places as it loads (scripts/levels/park/,
  [comic_look.md](comic_look.md#the-park)). What you move, turn or delete here moves, turns or goes with them. Lab > World > The park > New Park
  off: these shapes.
- Still code (scripts/npc/leprechaun_park/): the ducks and pigeons, and what a leprechaun looks
  like (wild_man.gd builds it from its name).

## Whole: many pieces, one surface

A level that should look grown or carved, not stacked: put its pieces under a **Whole** (scenes/level_kit/pieces/whole.tscn) and press its
**Bake** button. All of them melt into one closed surface, saved as a file (assets/models/levels/). The pieces stay: move one, bake again
(the test "whole: ... baked as its pieces are now" tells you when you forgot). scenes/levels/throat.tscn is the example.
- **Four pieces are made for it** (scenes/level_kit/pieces/): round_room (a round shaft), tunnel (a way through: `to` is where it ends, `bend`
  how far it curves), arch, buttress (a support that swells out of a wall). Boxes, ramps and cylinders melt too. A piece can be solid or dug out
  of the rock (**carves**).
- **joint** (each piece): how softly it runs into the others. A top that should be level with the floor beside it: 0.1 to 0.5, or it swells there.
- **wander**: how far walls stray from straight. Sideways only: floors stay exactly flat.
- **surface** (resources/surfaces/throat/): what a piece is made of; where two meet there's a clean line.
- **openings** (on the Whole): boxes where no surface is made, so two Wholes can meet there (the bone hall into the cathedral). Let them
  overlap about 0.3 m.
- **For running:** no buttress on a wall you're meant to wall-run along. **For enemies:** ramps of 17 degrees or less, or they can't walk them.
- Speeds are the same on it as on plain pieces (run, slide, jump, wall-run, climb: checked by `--only=whole`).
