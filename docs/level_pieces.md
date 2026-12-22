# Level pieces: building levels in the editor

Systems plan #6 part two (2026-12-11). Levels are built from pieces you place, size and turn in
the editor, instead of code. (Parts that *do* something, like doors, enemy spots, NPCs and the
arcade, are in docs/level_parts.md.)

## The pieces (scenes/level_kit/pieces/, or Add Node by class)

| Piece | What | Numbers |
|---|---|---|
| Box (BoxPiece) | a block, platform, pillar, post, beam (turn it) | size |
| Slab (SlabPiece) | a floor or roof with holes | size, holes (x/z rectangles from its middle) |
| Wall (WallPiece) | a wall with openings | length, height, thickness, openings (x from its middle, y up) |
| Ramp (RampPiece) | a slope toward -z | width, rise, run, thickness |
| Stairs (StairsPiece) | steps toward -z | width, height, depth, steps |
| Cylinder (CylinderPiece) | a pillar, a round platform, a basin; a cone with top_radius 0 (scenes: cylinder, cone) | radius, top_radius, height, sides |
| Ball (BallPiece) | a ball; with a lower height only its top: a dome, a hill (scenes: ball, hill) | radius, height, sides |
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
the file and every piece with it changes. Also: steel, sky, grass, path, stone, hedge, wood, white_wood,
bark, leaves_1-4, iron, bronze, water, roof_red, gold, lamp_glow, lily_pad, seat_red, basket,
sign_green (their materials are in assets/materials).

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

To give one kind of piece a rule, make a new surface file (e.g. steel_no_hook.tres: same
material, no_hook on) and use it on those pieces; changing steel.tres itself changes every
steel piece in the game. Nothing in the game has a rule on yet.

A surface's `hook_post` (on in hook.tres): a box made of it, 1.9 m tall or more, is a hook post;
its top goes in the level's hook points (the tests and the debug view find posts by this).

How it works: every solid shape a piece becomes (merged into a level, on a mover, or its own
body) remembers its surface, so whatever a move touches can ask it (Surface.of / allows_hit).
A new rule = a "no_<move>" switch and its "no_<move>_look" in scripts/levels/pieces/surface.gd,
its name in Surface.RULES, and the move asking allows(&"<move>"). Lab > World > Surfaces > surface_rules
off: every surface allows everything (to compare; the marks stay).

## In the game

A level is a scene whose root is a Level (scripts/levels/level.gd: spawn, spawn_yaw,
wants_nav, shadow_distance are on the scene). Its pieces become its geometry at the start:
one solid body (layer 1: you stand on it, the hook catches it), the looks merged into a mesh
per surface per 48 m patch (as fast as the code-built levels), the enemy paths baked from it
when wants_nav is on. The piece nodes are gone after. A piece outside a Level (an arena)
builds its own solid body. A piece under a LevelMover (docs/hazards.md) is not merged: it
becomes the mover's own shape and moves with it.

Example: tests/levels/piece_test.tscn (tested: tests/smoke/places.gd, section "pieces").

## Grass and flowers (Scatter, scenes/level_kit/props/)

Lots of small things sprinkled over a patch: grass tufts or flowers (kind). A round patch
(radius, with an optional clear middle: hole) or a rectangle (size, when radius is 0); count,
colours, sizes; variety shuffles where they go. Looks only, drawn in one go. Keep places clear
with ScatterHole children (a circle or a rectangle, pale red in the editor). On a hill (a
BallPiece cut to a dome, in the same scene) they sit on its slope.

## Props (scenes/level_kit/props/)

Ready-made groups of pieces: bench (seat and back solid, legs only a look), lamp_post (solid
as a thin pole), picnic (blanket and basket, looks only). Drop one in and turn it.

## The movement ruler (MovementRuler)

Drop one into a level (Add Node > MovementRuler) and move it to a gap or a ledge. It draws,
from where it stands, how far you get with the movement numbers in use: the scripts' defaults
with the Lab's saved changes on top (res://lab/active.json; it re-reads it every second, so a
Lab change shows at once):
- rings on the floor: a running jump, a double jump, a double jump with your dashes (flat to
  flat, about), a wall-run's length, the hook's range;
- marks going up: a jump, a double jump, the highest ledge you can still climb onto.
Editor only; `show_in_game` keeps it while playing. Tested against a real jump.

## VERTIGO is a scene now

scenes/levels/vertigo/vertigo.tscn (2026-12-11, converted from its old code; the conversion was
checked against the code version: ~53,000 rays, the enemy spots, jumps, updrafts, lava and
doors all the same). Open it in the editor and change anything:
- **City:** the pieces, grouped by district (Street, Outer walls, Bridges, Northeast...,
  Offices, Alley, Cover). Walls keep their openings, the street slab its holes.
- **Updrafts** (Updraft: height, radius in the Inspector; you see the column in the editor),
  **FoundryLava** (a Liquid of the lava kind: its rectangles and top; see docs/liquids.md),
  **Lights**, **Arcade** (walls are pieces; carpet, sign, lights, the cabinet part).
- **Doors** (boss door parts; Reserved = sealed), **EnemySpots**, **SetPieces** (Odd: the ten
  in strange places), **EnemyJumps** (NavigationLink3D: the jumps walkers take up to roofs),
  the **Consultant**. See docs/level_parts.md.
- **Park:** the leprechaun park is its own scene, scenes/levels/vertigo/park.tscn, placed here (see
  below).
- Still built by code (scripts/levels/vertigo.gd): the model city in the
  spire (made from the pieces, so it always matches), the haze (the Lab's fog), the encounters.
  That's all: the old code's numbers (district rectangles, sewer holes, gate sizes...) are
  gone (2026-12-12). Each enemy spot says its own district (EnemySpot.district). The few
  facts the tests check (the water tower, the alley line, the office rooms, the arcade) are
  in tests/smoke/places.gd (VG_...): move one of those in the editor and update it there.
- Hook points (tests) come from the purple boxes 1.9 m or taller.

A level can be a scene: a mode's `arena_scene` (ModeInfo), its root a Level (or a script
extending one).

## The leprechaun park is a scene

scenes/levels/vertigo/park.tscn (2026-12-11, converted from its old code and checked against it:
~99,000 rays, every leprechaun spot, bench, swing and the sign the same). Open it on its own or
inside VERTIGO. Groups: Ground (Lawn: a slab whose first hole is the pond; PondFloor), Walls,
Hedges, Paths (look-only), Statue (bronze looks over an invisible solid body), Fountain (with
its spray), Gazebo (the bandstand), Pond, Hill, Swings, Benches, Picnics, Fences, Trees, Lamps,
Flowers, Grass (with its holes), Rainbow, Sign (TIMES CAUGHT, the number is Count), Spots,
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
- Changed on the way: the hill is a little rounder to stand on (up to 14 cm), the fountain's
  basin is solid out to its drawn edge, and the bandstand's railings run between its posts
  (the old code turned them sideways, so they stuck out as invisible 3 m walls).
- Still code (scripts/npc/leprechaun_park/): the ducks and pigeons, and what a leprechaun looks
  like (leprechaun_look.gd builds it from its name).

## Whole: many pieces, one surface

A level that should look grown or carved, not stacked: put its pieces under a **Whole** node (scripts/levels/whole/whole.gd) and press its
**Bake** button. All of them melt into one closed surface, saved as a file (assets/models/levels/). The pieces stay: move one, bake again
(the test "whole: ... baked as its pieces are now" tells you when you forgot). scenes/levels/throat.tscn is the example.
- **Four new pieces** (scenes/level_kit/pieces/): round_room (a round shaft), tunnel (a way through, along points you drag), arch, buttress (a support
  that swells out of a wall). Boxes, ramps and cylinders melt too. A piece can be solid or dug out of the rock.
- **joint** (each piece): how softly it runs into the others. A top that should be level with the floor beside it: 0.1 to 0.5, or it swells there.
- **wander**: how far walls stray from straight. Sideways only: floors stay exactly flat.
- **surface** (resources/surfaces/throat/): what a piece is made of; where two meet there's a clean line.
- **openings** (on the Whole): boxes where no surface is made, so two Wholes can meet there (the bone hall into the cathedral). Let them
  overlap about 0.3 m.
- **For running:** no buttress on a wall you're meant to wall-run along. **For enemies:** ramps of 17 degrees or less, or they can't walk them.
- Speeds are the same on it as on plain pieces (run, slide, jump, wall-run, climb: checked by `--only=whole`).
