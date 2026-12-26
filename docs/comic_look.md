# The drawn comic

The look of the whole game for now: black ink, flat paint, solid black shadows. Bodies, hands, weapons, walls and floors are drawn; it isn't a filter over the picture. The
talk it came from: [design/art_styles_talk.md](design/art_styles_talk.md). The ten new enemies are drawn a little differently: [comic_enemies.md](comic_enemies.md).

**Switch it off:** F1, Lab > World > Comic look > **Comic Look**. Everything is as it was at once, in the middle of a fight too. Then the [pixel look](pixel_look.md) is back in the fights that have it: only one of the two is on at a time.

**The Blade's hall comes in two:** the same section, **Drawn Arena**. On: drawn after the painted pixel hall. Off: the bare stone hall.

## What must stay true in it

- Nothing is made of dots or holes, not even a fade or a shadow.
- Red is "only dodge": who winds that up burns red in his own drawing. Blood is much darker, and doesn't shine in the light.
- The white glint, the crosshair and the ring round it stay clean and sharp. They aren't drawn on.
- In VERTIGO what the hook grips keeps its purple glow, and ledges and doors their mint line.

## How thick the black line is

Lab > World > Comic look, four sliders (user, 2026-12-25: "they should be specific and should be categorized", "we should work smart and "group" some stuff ;)"). 1 = as drawn, 2 = double, 0 = no line, up to 3. Only the line
round things changes, and it grows outwards (a house's corners and what is painted on its walls: both ways): the strokes drawn inside them stay, and nobody thin (or red) is eaten by it.

| Slider | What it's round |
|---|---|
| **Comic Line You** | you, your weapons, your hook, your slash |
| **Comic Line Enemies** | enemies, bosses, their bodies and pieces, their slashes, the hanged ones in the Pit, VERTIGO's people |
| **Comic Line Flying** | shots (theirs and yours), the splash and the spray of blood, sparks, dust, spent shells, the health that flies to you |
| **Comic Line Places** | houses, walls, floors, pillars, trees; in VERTIGO also what is painted on the walls (windows, signs) |

**Something new is in one of the four by itself:** `ComicWorld.whose_is` goes by what it hangs on (a `Fighter`, a `Projectile`, you; nothing of those = the place). Something that hangs on nobody and is still somebody's says so with
`metadata/whose` on its node (0 the place, 1 you, 2 an enemy or a person, 3 it flies). **A new shader for something solid must say it too,** or its line comes and goes by luck: include `kind.gdshaderinc`, and end it as `yours/hands.gdshader`
(always the same one) or `drawn_body.gdshader` (told by the game: `st_kind`) ends. Its `ROUGHNESS` ends below 0.77 or as `KIND_SHINES` (between that is a hall's own paint, which says nothing), and its `light()` goes by `st_true`. The test `comicfiles` finds one that doesn't. Something see-through draws its own black: its `uniform float line` is set by the game. The white edge round a tear or a thread you can send back isn't a black line: no slider changes it.

## Blood that stays

Who you hurt has a wound where you hit them, and it stays till the try ends: on them, on your sword, your hands and your coat, on the floor and the walls. A cut is a cut, a shot a hole,
your fist a dent with the skin split open, and blood runs down out of them. A dead or cut-up body keeps its wounds. When the Blade's hide comes off, what's under it is whole.

- **On and off:** Lab > World > Comic look > **Comic Blood**. How much flies: **Comic Blood Amount**. The splash when you punch: **Comic Punch Splash**. The spray that flies along your cut: **Comic Cut Spray**.
- **Who bleeds and how** is a `WoundLook` in its `FighterDef` (**Wounds**, `resources/enemies/NAME/wounds.tres`), the same file for the comic and the [pixel look](pixel_look.md#blood-that-stays).
  In the Lab: Enemies tab, its name, **Blood**.
- **It bleeds something else:** its **Color** there is the one colour of it, for its wounds, the spray, the drops, the puddles, your sword and your hands, alive and dead. Slime, oil, whatever it's made of.
  **Blood** at 0: it has none (stone, iron), it only gets marks. **Inside** is what shows in an open wound: change that too for something that isn't meat.
  Pick a dark one, the comic paints it lighter (`blood_paint.gdshaderinc`). Every red comes out as the same dark red, so none can be taken for "only dodge", and nothing as light as a parry's white.
- In a script, `Fighter.bleed()` throws its blood in its own colour. A puddle (`Fx.blood.pool`, `splash`) is drawn by `effects/pool.gdshader`; its shapes are made by `tools/comic/pools.gd`.
- Nothing is painted for it: a wound is a few numbers in a small sheet (`ComicWounds`), and the body's own shader draws it (`wounds.gdshaderinc`), sharp from any distance. A shader of a new kind of
  body includes that file, sets `st_on` and `st_out` in `vertex()` and calls `st_wounded()` before the ink is laid on. What's yours does the same with `yours/blood.gdshaderinc`.

## Change how something is painted

Open its material and change the colours: the game shows it as soon as you save.

| What | Where |
|---|---|
| a body, a hand, a weapon | `assets/materials/comic/NAME/PIECE.tres` (its own model is `assets/models/NAME/PIECE.res`) |
| walls and floors that are drawn | `assets/materials/comic/places/NAME.tres` (stands in for `assets/materials/NAME.tres`) |
| slashes, sparks, the health that flies to you | `assets/materials/comic/effects/` |
| the dust as you land hard | `scenes/fx/land_dust_drawn.tscn` (stands in for `scenes/fx/land_dust.tscn`) |
| the lines and shadows over the whole picture, and how dark a place is | `assets/materials/comic/screen.tres`; places with one of their own: `screen_*.tres` |

A piece is drawn when it has such a file. Delete the file, and it's in flat paint with a line round it, like everything nobody drew.

The drawing itself is one picture a piece, its **sheet**: `assets/textures/comic/NAME/PIECE.webp`. Red is the ink (over a half is black), green the strokes light breaks up into, blue how light the paint is. You can paint in it.

## Draw something again

`bash tools/comic/drawings/make.sh blade chest` draws the Blade's chest again and puts it in the game. Its first lines list what it can draw. It draws over what you painted by
hand; your colours stay.

| Script (`tools/comic/drawings/`) | What it draws |
|---|---|
| `draw.js` | the Blade, and what the others draw with |
| `raw.js` | raw flesh: the Headsman, Rawhide, the Family Reunion, the Undertaker |
| `things.js`, `things.json` | the other enemies: wood, iron, wax, lace, empty skin... |
| `hands.js` | your arms, hands and sword, the pistol, the hook, the AR |
| `body.js` | all of you, as seen from behind |
| `arena.js`, `hall.js` | the Blade's two halls |
| `places.js` | the Pit's and VERTIGO's walls and floors |
| `unwrap*.gd` | lay a model out flat, so it can be drawn on |
| `into_game.gd` | makes files of the game of all that; the shape of an enemy that gets cut or burnt has its points in its file too (`points=1`: only that, for the shapes there are) |

## A new enemy, weapon or place

It gets flat paint, black shadows and a line round it by itself. To draw it too, for an enemy whose models are in `assets/models/NAME/`:

1. Say in `tools/comic/drawings/things.json` what each of its pieces is made of.
2. `bash tools/comic/drawings/make.sh NAME`.
3. Give each piece its paints: copy a material of something like it to `assets/materials/comic/NAME/PIECE.tres` and give it the new sheet.

A place says in its file in `resources/modes/` how the comic draws it: **Comic City** (as VERTIGO: a line round everything painted on a wall, colours stay colours in the shade) or
**Comic Dark** (as the Blade's hall, with his two halls).

**How dark a place is** (user, 2026-12-25: with the comic some places had become "more bright", then "Yes, darker"): as dark as it is with the comic off. The numbers are in the file
of its last pass, open it in Godot:

| File | Places |
|---|---|
| `screen.tres` | the Pit, and every place that says nothing: dark, warm shadows |
| `screen_arena.tres`, `screen_bare.tres` | the Blade's two halls: nearly black and blue |
| `screen_city.tres` | VERTIGO: dark streets, what shines stays as bright (**Town Low**: less = blacker streets) |
| `screen_throat.tres` | the Throat: dark, keeps its orange |
| `screen_halls.tres` | THE NEW ONES' hall, the endless hall, the third person place: as before |

**Dark**: how much light it takes before a spot isn't in the shadow (more = more shadow). **See Into**: how much you see in the shadows. **Shade Hue**: their colour. **Lit Tones**: how light
the stone is with little light, enough, a lot. Another place that needs its own: copy one of these files, and choose it as **Comic Screen** in the place's file in `resources/modes/`.

**A new shader needs a comic version.** `tools/comic/writer` writes it out of the game's own, into `assets/shaders/comic/world/`. In the project that happens by itself when the
game starts and the shader has changed. The `comicfiles` test says when one is old. If its text can't be changed by the rules in `writer.gd`, write the version by hand, without
the writer's first line: then the writer leaves it alone (`assets/shaders/comic/world/city/park.gdshader` is one).

## How it works

`ComicLook` (`scripts/comic/`) is a part of the autoload `Look` (`Look.comic`).

- `ComicWorld`: a shader of the game gets the comic's text while it's on, and its own back after. A plain material gets a stand-in, only in what is drawn: the material itself isn't changed. What it did change on a node it wrote down, and puts back.
  The stand-ins for VERTIGO are made while you're still in the menu or a fight (`expect_city()`), and kept. A plain material made in a script is looked at every frame, in case its colour changes:
  if it never does, say so (`m.set_meta(ComicWorld.STAYS, true)`), and give things that look the same the same one.
- `ComicPieces`: which piece has a drawing. They are read **before the one who wears them is there**: `ComicLook.expect(scene)` asks for all an enemy's scene is drawn with. The endless arena says it as it picks a wave, a fight with several and a level's group as they are set up, an arrival as its sign comes. A new way to bring an enemy in: say it there too, as early as you know who comes. Read in the frame it stands there, that frame took 70 to 120 ms.
- `ComicEffects`: what fades in the game shrinks here, so nothing is ever half see-through.
- Who is burnt away burns in his own drawing: `ComicPieces` hands the fire his sheet and his paints.
- What shines by itself (the hook's rings, lamps, fire) keeps its colour, and no line is drawn over its light.
- The last pass, a sheet over the picture: the lines round things, black in the shade. Whose a thing is (for its line) it reads out of the direction its side looks: each shader turns that by less than 3 degrees, to one that means "an enemy", "you"... (`kind.gdshaderinc`).

**Enemies you see through (third person).** Half see-through, a thing is drawn after the last pass, and that then makes nothing of it: no flat light, no lines, and you see its insides. So
an enemy between the camera and her is solid, in a picture of its own with a last pass of its own (`SeeThroughPicture`, `scripts/third_person/`; its shaders are in
`assets/shaders/comic/see_through/`), and that picture is laid over yours as thinly as Lab > Camera & controls > Third person > **Enemy See Through** says (user, 2026-12-26: "Keep it drawn"). It works for every enemy by
itself, a new one needs nothing. `#ifdef ALONE` in `screen.gdshaderinc` is that second pass: change the last pass, and it changes too. A see-through paint of an enemy (glass) writes `ALPHA *=`, not `ALPHA =`, or it never goes thinner.
Its shadow stays in yours (`SeeThroughPiece`: a shape that only throws a shadow). In the picture a light would shine through every wall, as nothing of the place is in it: so each piece of an enemy gets only the lamps and the sun that nothing
solid stands in front of (`SeeThroughLights`: each of those lights has a drawing layer of its own meanwhile, from 1 << 20 up). `bash tests/see_through.sh` looks whether they're still drawn as when they're solid. Not in the picture:
the cracks of a part about to break, if they're laid over it (only the Test Dummy's arm). Something solid with nothing to see that a light shines through (an invisible lid): `set_meta(Layers.NO_SHADOW, true)`.

Whoever asks a node for its material gets the comic's while it's on. Ask `ComicLook.own(material)` for the game's.

## The park

VERTIGO's park, its people and the Consultant are carved anew too, in both looks. Switch: Lab > World > The park > **New Park** (it shows the next time you come into VERTIGO). Under it **Park Wind**: how hard the wind blows
through what grows there. It blows harder in an aurora storm, hardest in a lightning storm.

- `scenes/levels/vertigo/park.tscn` still says where everything stands and what is solid. Move a tree or a bench there, and the new one moves along. In the editor you see the old shapes.
- `ParkLook` puts the new things where the old ones stood, `ParkGrass` sows the lawn while you play (a few thousandths of a second at a time), `ParkWind` moves all of it with one wind.
- `WildMan` is a leprechaun: which head, body, hair and stick, by what the game gave him. `ConsultantBody` is the Consultant.
- Their shapes are in `assets/models/park/`, listed in `resources/park/` (`ModelPack`). To carve one again:

  ```
  node tools/park/carve.js tree <any folder outside the project>
  "$GODOT" --headless --path . -s res://tools/park/save.gd -- --lab-defaults <that folder>/tree.*.json
  ```
- The hill (2026-12-26) is a HillPiece with RockPieces on it ([level_pieces.md](level_pieces.md)): what you see in the editor is what you get. Its rocks are carved the same way (`rocks` in place of `tree`; `tools/park/rocks.js` says
  how each is made and what of it is solid).
