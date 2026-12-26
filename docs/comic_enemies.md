# Enemies drawn as a comic

How the new enemies are made: black ink, flat paint, few colours. The fight itself is the same as for every enemy: [boss_kit.md](boss_kit.md). This page is only what is
different, with Sidekick as the example (`scenes/enemies/sidekick.tscn`; every file of it has his name).

The ten come in the endless mode ([endless_mode.md](endless_mode.md)), the six small ones not yet. One kind at a time: Lab (F1) > PLAY > "THE NEW ONES (you choose who you fight)". Page Down / Page Up = the next / the one before, Home = the same again.
The whole game is drawn like that too ([comic_look.md](comic_look.md)). With that switched off these enemies stay drawn: flat paint and ink with a black line round them.

## The ones there are

What each one is and how it fights: its `about` and `hurt` in `resources/enemies/NAME/NAME.tres`. What is special in how it's made:

| | Gets around by | Of its own |
|---|---|---|
| `sidekick` | `BesideMover`: beside whoever it's after, a little ahead, at any speed | |
| `tapeworm` | `TapewormMover`: along the way you went | `tapeworm.gd`: a cut through it takes off all that's behind |
| `high_horse` | `TallMover`: walks, round gates and ledges lower than itself; its rig finds a spot for each hoof | each leg is a part that breaks; `HighHorseLegs` tells the friends' games which leg goes where |
| `show_of_hands` | `ShowOfHandsMover`: flies | its hands are many instances of a few meshes; the ones you cut off lie about (`show_of_hands_fallen.gd`) |
| `cold_cuts` | `ColdCutsMover`: is gone, and there again | slices that grow and shrink; only the big ones can be hit |
| `crybaby` | `CrybabyMover`: sits, then flies to another dry place | its tears spread on the floor (`SpreadDef`) |
| `milk_teeth` | `MilkTeethMover`: a pack that runs, hops and trips | they come ten at a time (`WaveEnemy.how_many`) |
| `backbreaker` | `BackbreakerMover`: rolls to a place it can shoot from, never under what it doesn't fit under | sent back, its rib nails it to the wall |
| `windbag` | `BagMover`: hops; cut while full, it flies about; nails sent back take off him at most `own_nails_most` in one go | its nails (`windbag_nails.gd`) |
| `scapegoat` | `ScapegoatMover`: keeps away from you, runs when you come | `ScapegoatBears`: takes your hits on the others |

The small ones, to kill for fun: one blow kills most of them, they come in crowds, and the best of each is how it dies. A try (2026-12-25): only in the hall where you choose who you fight.

| | Gets around by | Of its own |
|---|---|---|
| `headless_chicken` | `HeadlessChickenMover`: runs at you, on past you, and comes again; you run: he cuts you off | dead by a cut or a shot he runs on without his head (`AfterDeath`); his rig feels about with his arms, and goes soft in the knees at the end |
| `jack` | `HopMover`: only hops, never a step | `JackBounces`: whatever is left of him goes on bouncing, each time lower; a hit of yours sends it up again |
| `big_mouth` | `BigMouthMover`: waddles to a place where it sees you, plants its feet and stays; spits only from there | its lump sent back flies into the mouth it came from (`big_mouth_lump.gd`) and it chokes on it (`AfterDeath`, only after its own shot); dead, it loses teeth with every hit (`BigMouthTeeth`) |
| `tenpin` | `MarchMover`: marches in step, in a triangle of ten with its point at you; leaps up to where you are, onto a small block too | all of a triangle headbutt on one beat, as one blow, and one parry answers it. `KnockedOver`: you slide or dash into one, and it flies and knocks over the others (both work under any fighter). `TenpinRolls`: dead, they roll and clack. They all fly out before one is taken away (`DeadBodyLook`, **Flies Out**) |
| `potluck` | `PotluckMover`: thrown about by what's inside it; down any drop up to 12 m | what falls out of it (`potluck_things.gd`) flies, lies about, can be hit again, and goes when the bodies go (the group `DeadBodies.LEFTOVERS`); the empty sack is `potluck_rag.gd`. The sack is one skin in three shapes, full to empty, made by `tools/bodies/potluck_sack.sh` |
| `heartthrob` | `HeartthrobMover`: runs in packs of four in circles round you, along with you as you run; on another floor it comes to you | `HeartthrobBomb`: its heart, thrown at you or down in your way, beats faster and faster and blows up; sent back it goes after the pack you aimed at. `HeartthrobBones`: dead, its own heart beats on, slower and slower. Its thin bones get thicker far off (its rig, **Far off**), or they would be all outline: do the same for anything else that thin |

How many of a kind may attack you at once in the hall: **At Once** in its line-up (`resources/lineups/`). 0 = as many as the hall says.

Three things in the shared kit that came with all of them:

- **Another one takes the hit** (`Fighter.bears`): asked before a hit costs an enemy anything. Who answers yes has taken it: `HitResult.borne` is set and the one you hit felt nothing.
- **It isn't done yet** (`AfterDeath`): dead, and still running, or kicking. [boss_kit.md](boss_kit.md), "Feel and dying".
- **A mover with a way of its own** often doesn't use all of its `FighterDef`'s "Moving" settings: list those in `unused`, and the Lab doesn't show them.

## The look

- Solid black ink, flat paint in three tones, a thick line round everything, a brushed edge where light ends. **No printed dots, anywhere.** No soft shading, no noise that looks like a photo.
- One strong colour of its own for each, seen from far off against dark stone. Never red: red is "only dodge". Raw flesh and blood are much darker than that red.
- What shines by itself (eyes, a fire inside) is pale or orange, never red, and small.
- It must read as one clear shape in black from 30 metres, moving. Few big forms first, then a few small ones (teeth, straps, buckles). Big areas stay calm.

## Its body

1. **Sculpt**: `tools/bodies/NAME.js`, with the shapes of `tools/comic/kit.js` (soft muscles melted together, straps, bars, spikes, boxes, eyes). `exports.build()` gives its pieces, one
   for each thing that moves by itself or can come off. A piece's origin is the joint it turns round. Metres; it looks along -Z, up is Y. `mirrored('arm_r')` = the same piece on the other side, with the same drawing.
   Each part gets a material number (0 to 7).
2. **Drawing**: `exports.comic` in the same file. `paints`: for each material its dark, its own and its light paint (and how much it shines by itself). `ink`: how much black
   (`shut`: how fast hollows go black, `black`: more = more ink, `nicks`: loose strokes, `folds`, `forms`), for all of it, per piece (`pieces`), per material (`mats`). `hand(q, S, tools)`: strokes of your own.
   `texel`: metres per dot of the sheet. Pick it so the sheet stays at 4096 or less and is drawn in under a minute: 0.003 for a man of 3.5 metres, more for bigger ones.
3. `bash tools/comic/make.sh NAME` makes the meshes (`assets/models/NAME/`), the sheet (`assets/textures/comic/NAME.png`) and, once, its colours (`assets/materials/comic/NAME.tres`: yours to change in Godot;
   `make.sh NAME paints` writes them again).

Its shader is `drawn_body.gdshader`. (One of its own, like the sack's `drawn_sack.gdshader`: its last two lines say whose it is, for [the black line round it](comic_look.md#how-thick-the-black-line-is).) What a script can set on each mesh (`set_instance_shader_parameter`): `over` and `burn` (red for "only dodge", white when you hit it, in its own paint so its black lines stay: the game does both, `FighterFeel`), `swell` (metres it swells out by, where the sculpt said `swell`),
`cuts` (0 to 1: wounds open on it), `shine` (its glow), `floor_y`.

## Its files

`tools/bodies/first_draft.js` writes all of it once out of a recipe, with the helpers in `tools/comic/files.js` (`enemy`, `piece`, `hits`, `kill`, `hitList`, `moveList`). After that the files in Godot are the truth.

- `scenes/enemies/bodies/NAME_body.tscn`: Body > Rig > its pieces, each with a `Part` (`BodyPart`) where your hits land, and its hit shapes.
- `scripts/enemies/bodies/NAME_rig.gd`: moves it. A man or a beast: extend `FleshRig` (`sidekick_rig.gd`). Anything else: a `Node3D` with a few pose numbers the animations key.
- `resources/enemies/anims/NAME_body.tres`: its moves, `down`, `flinch`, `RESET`. A move's calls (`tell`, `strike_on`, `shoot`, `recover`) are its timing.
- `resources/enemies/NAME/`: what it is (`FighterDef`), its moves (`MoveDef`), its sounds, its shots, and `wounds.tres`: how it bleeds and what shows inside a cut (a `WoundLook`, in its `FighterDef`'s **Wounds**; [comic_look.md](comic_look.md#blood-that-stays)).
- `scripts/enemies/movers/`: a mover of its own only if none there does it.
- `resources/fx/kills/NAME.tres`: how it dies. Its body stays (`body`), its torn ends wear `gore`: a drawn material (`assets/materials/comic/gore.tres` is dark meat; `horsehair.tres`: the same shader, other colours).
- `scenes/enemies/NAME.tscn`: all of it together. `scripts/fx/effect_book.gd`: one line, so its death is in the Lab.
- `resources/lineups/NAME.tres`: who comes in with it in the hall; listed in `scenes/enemies/arenas/pick_arena.tscn`.
- `tests/smoke/NAME.gd`, on `tests/helpers/comic_suite.gd`.
- It bleeds slime, or oil, or nothing? **Color** and **Blood** in its `wounds.tres` ([comic_look.md](comic_look.md#blood-that-stays)). In a recipe: `wounds` in `tools/comic/files.js`.

## For the frames a second

The picture is drawn on a processor core of its own (since 2026-12-26; Project Settings > Rendering > Driver > Threads > Thread Model: Separate, and the game started again). So two things are musts (the `apart` section of the tests finds them):

- **Many small things drawn as one that move** (hands, nails, drops): a `Swarm` (`scripts/fx/swarm.gd`), not a plain `MultiMesh`: `put()`, `jump()`, `tell()`, `drawn_by()`.
- **Never ask the renderer something back** (`RenderingServer...get...`, `get_instance_shader_parameter`, a MultiMesh's own numbers): keep what you told it, or let `PaintTold` (`scripts/fx/paint_told.gd`) hand it on.

A list or cache of your own that keeps looks (materials, shapes) gives them to `LetGo.later()` (`scripts/fx/let_go.gd`) as it lets go of them; so does whoever takes a look off a node that stays. What a node wears as it leaves is seen to by itself.

Particles (`GPUParticles3D`) on something that is shown and hidden while you play: hidden themselves to begin with, then `WithThePicture.shows()` (`scripts/fx/with_the_picture.gd`), or the game waits for the picture each time they come. Ones that only start and stop need nothing.

`bash tests/perf/apart.sh 34` plays them like mad that way for a minute and says what went wrong.

## What each has to do

- It works at your real speed (15 m/s running, 12 jump, a dash of 60): made for you never standing still.
- You can tell what it's doing from its body alone, from any side: at ease, about to strike, striking, open, hurt, dead.
- Its attacks say red or white by themselves (the hit's flags decide). It makes no sign of its own.
- It dies by the sword, a gun, a fist and a blast, and its body stays to go on hitting.
- What flies off or is thrown ends, in distance and in time, both settings.
- Every number is an `@export` with one plain line that says what more or less of it feels like. Nothing is held back in the code.
