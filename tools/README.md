# Tools

Things that MAKE files of the game, or check it. The game never runs any of this, and none of it is in an export.
Each script's first lines say what it makes and the exact command. They need Godot and, for the `.js` ones, [Node.js](https://nodejs.org).
In a command, `"$GODOT"` is your Godot 4.8: [README.md, "Which Godot"](../README.md#testing) says how to set it. The `.sh` scripts find it by themselves
(`godot_path.sh`).

## Changing a model

Most models in `assets/models/` are `.res` files made by a script here, not by hand. You have two ways to change one:

1. **Use your own mesh.** Open the scene (`scenes/enemies/bodies/NAME_body.tscn`, `scenes/weapons/models/NAME_hands.tscn`),
   pick the part, and give its MeshInstance3D your own imported `.glb` mesh. Keep the node's name: the scripts that move
   the body find its parts by name.
2. **Change the script.** Edit the numbers in `tools/bodies/NAME.js`, then run its two halves:

   ```
   node tools/bodies/sculpt.js NAME <any folder outside the project>
   "$GODOT" --headless --path . -s tools/bodies/save_meshes.gd -- --lab-defaults <that folder>/NAME.json
   ```

   The second one also makes the lighter versions for far away and gives each part its material
   (`assets/materials/NAME/PART.tres`).

| What it makes | Script |
|---|---|
| Enemies' bodies | `bodies/beast.js` (Rawhide), `choir.js`, `deepmouth.js`, `headsman.js`, `hide.js` (Rawhide's empty skin), `knock.js`, `reunion.js`, `undertaker.js`, `witness.js`, `people.js` (faces, arms and hands the others use) |
| Bosses' bodies | `bodies/blade.js`, `groom.js` and `bride.js` (`wedding.js`: what the two share), `worn_body.gd` (the empty bodies in the Blade's hall) |
| Boss rooms | `bodies/chapel.js`, `guests.js` (the seated dead) |
| What's inside a dead body | `bodies/gore.js` (torn ends, holes, guts, lumps), `beast_open.js` (Rawhide's chest and belly, opened up). The stains of blood: `blood_stains.gd` |
| First drafts of a NEW enemy: its moves, animations and body scene | `bodies/first_draft.js` (never changes a file that is there, only adds missing animations) |
| Weapons | `bodies/hand_cannon.js` (the pistol), `ar.js`, `sword.js`. Kept, not in the game: `hand_cannon_bone.js`, `rifle.js` |
| Iron things | `bodies/props.js` (torch, meat hook, chain), `iron_pad.js` (the jump pad) |
| Your own arms | `bodies/player/view.sh`; the whole body, with pictures: `bodies/player/look.sh` |
| How the shapes are made | `bodies/sculpt.js` (flesh), `solid.js` (wood, iron), `hard.js` (machined metal), `player/kit.js` (plates and cloth) |
| VERTIGO's city, only looks | `city_shapes.gd` |
| The hook's launcher and claw | `hook_parts.gd` |
| The arcade machines | `grandma_cabinet.gd`, `ritual_cabinet.gd`, `tower_cabinet.gd` (`carving.gd`: what they share) |
| Pictures | `stone_textures.gd` (stone, bone, rust), `floor_cracks.gd` (what a slam does to the floor) |
| What is drawn in the comic: bodies, hands, weapons, walls | `comic/drawings/make.sh`: [docs/comic_look.md](../docs/comic_look.md#draw-something-again) |
| The comic's versions of the game's shaders | `comic/writer/` (the game runs it by itself while you work in the project) |
| VERTIGO's park, its people, the Consultant | `park/carve.js`, `park/save.gd` |
| Everything painted for the pixel look: walls, the Blade, your hands, the letters | `painted/`: [docs/pixel_look.md](../docs/pixel_look.md#change-what-is-painted) says which script draws what |
| The comic's letters, for people's words, your answers and the E | `comic/letters.js`: `node tools/comic/letters.js`, then open the project once |
| The wind you hear at high speed | `wind_loop.gd` |

## The rest

| Script | What it does |
|---|---|
| `new_enemy.sh` | Makes a new enemy that works, from the template: [docs/boss_kit.md](../docs/boss_kit.md#make-a-new-enemy) |
| `check_docs.js` | Checks the guides (`docs/`, every README, `CLAUDE.md`) against the project: files, links, `Class.member`, Lab places, test sections, and the code comments that send you to a page. `node tools/check_docs.js`; run it after moving or renaming something |
| `warnings.sh` | Lists what Godot's compiler warns about in our scripts. None is how it should be (the tests run it too) |
| `export_game.sh` | Makes the game friends get, .exe and zip: `bash tools/export_game.sh <folder>`. The new exe reads all its scripts before it takes the old one's place. With `--check`: only the pack, to look at what goes in |
| `shot.gd` | Takes pictures of a level from the spots you name |
| `quiet_run.ps1` | Runs Godot on a hidden desktop, so measuring speed doesn't disturb you |
| `sync_three_lemons.sh` | Copies THREE LEMONS in again from its own project (see `prototypes/README.md`) |
| `godot_path.sh` | Which Godot all of these use |
