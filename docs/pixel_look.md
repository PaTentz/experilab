# The pixel look

Everything painted is in big pixels, as in old games. The light on it, the shapes and how things move stay smooth. The talk it came from:
[design/graphics_talk.md](design/graphics_talk.md).

**It shows only with the drawn comic off** (Lab > World > Comic look > Comic Look; [comic_look.md](comic_look.md)): the comic is the look of the whole game for now.

**Switch it off:** F1, Lab > World > Pixel look. That puts everything back as it was, in the middle of a fight too. The same section has the blood,
the red of who burns (**Painted Red**) and the Blade's strips of hide (**Strips Of Hide**), each with a switch of its own.

So far these fights have it, with their HUD and menus: the Blade's, and in the Pit Rawhide's, the Headsman's and the Family Reunion's. The Pit's other fights and every
other place look as they always did.

## What is in pixels and what isn't

| Smooth | In pixels |
|---|---|
| the light on things | everything painted: walls, floors, bodies, your hands and what's in them |
| the shapes | blood, explosions, flashes, fire, shots |
| how everything moves | the HUD's bars and letters, the menus |
| the crosshair and its ring | |
| the white glint (parry now) | |

The Lab and the console stay plain.

## Give it to another place

A place has the look when its file in `resources/modes/` names what is painted for it: **Painted**, a `PaintedSet` from `resources/pixels/`. That is a list, and each row
(`Painted`) says:

- `own`: the material the thing wears in the old look
- `on_shape`: only on this shape (empty = on everything else that wears it)
- `look`: the painted material it wears instead

What isn't in the list still gets pixels by itself: a plain colour gets a few shades of it, a picture gets fewer pixels, a ribbon of light gets hard edges. So a place can start
with a short list: its walls and its floor. `resources/pixels/hands.tres`, the hunter's arms and your weapons, comes along everywhere (Keres's arms aren't painted: `docs/design/second_body_talk.md`).

## Change what is painted

The pictures are in `assets/textures/painted/`. Open one in any paint program, paint, save: it's in the game. Nothing else has to run.

They were first drawn by scripts in `tools/painted/`. Running one again paints over what you painted by hand. `pit.js` and `meat.js` take a name, so only that one is
painted again: `node tools/painted/pit.js floor`, `node tools/painted/meat.js headsman`.

| Script | What it draws |
|---|---|
| `tools/painted/hall.js` | the Blade's hall: wall, floor, stone |
| `tools/painted/pit.js` | the Pit: wall, pillar, flesh, rock, floor, iron deck |
| `tools/painted/board.js` | what `hall.js` and `pit.js` draw with |
| `tools/painted/meat.js` | the ones without skin (Rawhide, the Headsman, the Family Reunion), and what comes out of them |
| `tools/painted/blade.js` | the Blade: his hide, what's under it, his blade |
| `tools/painted/strips.js` | the Blade's long strips of hide |
| `tools/painted/hands.js` | your arms, the sword, the hand cannon, and where blood gets on them |
| `tools/painted/letters.js` | the letters: three fonts in `assets/fonts/` |
| `tools/painted/materials.js` | writes the lists in `resources/pixels/`, after `blade.js`, `hands.js` or `meat.js` |
| `tools/painted/shapes.gd` | reads the shapes the three of them paint, when a model is made anew |
| `tools/painted/signs.gd` | reads the big letters `letters.js` draws from |

## Paint another enemy without skin

1. `tools/painted/shapes.gd`: add its folder of models to `MEAT`, and run it.
2. `tools/painted/meat.js`: its colours in `WHO`. Run it with its name: it paints its picture.
3. `tools/painted/materials.js`: a line for it, as the others have. Run it: its list is in `resources/pixels/`. A weapon in its hands: **Bleeds** off in its row, or your
   hits leave wounds on it.
4. Its place in `resources/modes/`: **Painted** = that list.
5. So it bleeds: a `WoundLook` in its `FighterDef`.

## Blood that stays

Who you hurt bleeds where you hit it, and it stays till the try ends: on them, on your sword and hands, on the floor and the walls. How somebody bleeds is a `WoundLook` in its
`FighterDef` (**Wounds**; the Blade's is `resources/enemies/blade/wounds.tres`). Without one, nothing comes out of it. **Normal Hit** in it is
how much health a normal hit takes off it: low for one that dies in a few cuts, high for a boss. A weaker hit makes a smaller wound and less blood, a stronger one more.

The drawn comic has it too, from the same files ([comic_look.md](comic_look.md#blood-that-stays)): what counts is shared (`Bleeding`), how it looks is each look's own (`Wounds` here).

Everybody has their own wounds: of two that look the same only the one you hit is cut. A dead body keeps them.

It lands as the game's other blood does (`Blood`), so it's one blood, not two.

## Who burns red

Red means the same as everywhere: you can only dodge it. When and how strongly is the game's own ([boss_kit.md](boss_kit.md#what-the-colour-of-an-attack-means)). Only how it's
drawn is different: a painted body turns red in its own drawing, so its dark lines stay. Every body painted with `hide.gdshader`, `nerved_steel.gdshader` or `raw_meat.gdshader` does it by itself. A new
shader for bodies includes `body.gdshaderinc` and calls `burn_red()`.

## Strips of hide

Long torn strips that fly behind a body as it moves. The Blade has five. Each is a `HideStrip` in the body's own scene (his: `scenes/enemies/bodies/blade_body.tscn`), on the piece it
hangs from. Move it, turn it (the blue arrow is the way it leaves him), or change how long and how wide it is. One body can have five at most.

They stay behind him, so they don't hide what he does. They light up as he does, and fall off when he sheds his hide. On the floor they don't light up any more: there's nothing to dodge there.

## A new shader or effect

- **A shader of ours** includes `assets/shaders/pixels.gdshaderinc` and asks `pixel_look`. Off, it must draw exactly what it drew before.
- **A plain material, a decal, a `Label`, a menu page** gets it by itself, also when it comes in the middle of a fight.
- **HUD code that writes with a size of its own** asks `PixelHud.text()` for it: off, it gets back the same number.
- **A material made out of another** at runtime starts from `PixelLook.own()`, or says `PixelLook.copied()`.
- **A body that's copied or cut** says for each new piece which one it was: `PixelLook.part_of()`. A piece that gets another shape: `PixelLook.paint_as()`.

Who does what: `scripts/pixels/pixel_look.gd`, at its top. The tests: `bash tests/run_smoke.sh --only=pixellook,pixelplaces,pixelpit,pixelwounds,pixelblood,pixelred,pixelstrips,pixelhud,pixelfiles`.
