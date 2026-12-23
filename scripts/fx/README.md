# Effects

Call them through the autoload `Fx`: `Fx.explosion(at, 4.0, color)`, `Fx.shake(0.3)`, `Fx.hitstop(0.06)`. It is the front door and holds the shared settings. The work is here.

| File | Its job |
|---|---|
| `game_speed.gd` | hit freezes and slow motion. The only thing that sets the game's speed |
| `spark_burst.gd` | every burst of sparks, chunks and stones, on the graphics card |
| `shot_effects.gd`, `shot_trail.gd` | bullets, flashes, holes, empty shells; the ribbon behind a shot |
| `explosion_effects.gd`, `floor_break.gd` | explosions, rings on the ground, cracked floor |
| `kill_effects.gd` | how a body goes. `body_cutter.gd` cuts it, `thrown_body.gd` throws it, `burnt_body.gd` burns it away |
| `kill_moment.gd` | the moment a boss dies: your view turns, the end screen waits |
| `parry_glint.gd`, `edge_light.gd`, `air_glass.gd`, `through_light.gd` | what a parry looks like: the glint before it, the light on the blade, the cracked air |
| `hit_numbers.gd`, `dizzy_stars.gd` | damage numbers and words; stars round a stunned head |
| `effect_stage.gd` | where effects hang, and the meshes and materials they share. **Fire, smoke or a flash: `add_ball`**: say once how it grows, drifts and fades, the graphics card does the rest (`assets/shaders/ball_moves.gdshaderinc`) |
| `effect_book.gd` | the list of effects with a section of their own in the Lab |
| `looks/` | the kinds of look files: a kill, an explosion, a ring, sparks... |

**A look is a file** in `resources/fx/`: change it in the Inspector or in the Lab. To see them all without playing, open `scenes/fx/fx_preview.tscn` and press F6.

**A new enemy's death**: copy a file from `resources/fx/kills/`, point `FighterFeel.kill` at it, and add its line in `effect_book.gd`.

**A new explosion**: copy `other_explosions.tres` and `explosion_sparks.tres` in `resources/fx/explosions/` (they have the look all explosions have), put the second in the
first's `Sparks`, and point `ShotDef.explosion` or `Hazard.explosion` at it. Sparks fly as far as `Max Distance` says: about 1.7 times how far the blast reaches. A
barrel's or an enemy's also gets its line in `effect_book.gd`; a gun's shows with its shots by itself.

The test section `secondshot` finds one you forgot.
