# A second body to play: Ash (a trial)

An experiment, on the branch `claude/third-person-fb853b` only. "Ash" is a working name.

## The user's words

- 2026-12-25, with a picture (black plated armour over pale, a dark face with red eyes, long white hair blown to one side, blades along the arms, torn dark cloth, a broken red ring behind): "can we try creating another type of playable main character? (just to experiment), with cool animations and everything, and i want the hair (i dont know i f i can describe it correctly) to move along, and look cool, kinda like a "trail" lets say haha. This is something like a rough sketch i have. kinda"
- 2026-12-25, about the hair: "(dont overexaggerate what i said about the hair please. it should still look like hair. maybe how they would move in water? something like that? i dont know dude i am not an expert and i dont know if i am describing it correctly)"
- 2026-12-25: "(also the picture i sent you was just something rough. which means, and be care ful here, her hands dont need to be blades. we already have weapons....)"
- 2026-12-25, about her moves: "not only give her her own animations, but IMPROVE them, also. to feel more alive, and "cartoony" movement? i dont know if im describing it correctly"
- 2026-12-25: "i hope you won;t copy paste the previous "figure" we had made for the previous character"
- 2026-12-25, about a picture of her armour without the hair: "i hope you improve stuff because from the screenshot i saw see looks like a robot, and not a lot like the one i sent you. she doesnt look like this awesome powerful female (maybe android or something)"
- 2026-12-25: "does it matter if i remind you that we are doing the comic art style?"
- 2026-12-25, about her moves: "(also one more note for when you reach that step: that the animations should make you feel how awesome and powerful she is. i dont know if i m describing it correctly)"
- 2026-12-25: "(continuing my last message: ....like it would feel in a comic or a cartoon, or something. still, i dont know if i m describing it properly)"
- 2026-12-25: "(oh also one more thing i just remembered, we have some movements that are switched off. check them too)"
- 2026-12-25, for the whole game (said to the session "Godot project architecture review", passed on by it): "we will be using the drawn comic/cartoony art style from now on? we are still experimenting, but for the time being we are going with that style"

## What follows from them (mine)

- Normal armoured arms and hands: she holds the same weapons he does.
- The ring behind her head isn't made: seen from behind it would sit right in the view.
- Her hair is hair: soft, a little weightless, as under water. No stretching, no glow, no trail effect.
- Her moves, the way cartoons and good action games do it: a clear wind-up, a fast snap into a strong pose, a little too far and back again, and the loose parts (arms, hair, cloth) arrive later. A cut still hits when it always did: the
  wind-up is in how one cut flows out of the last, never a wait.
- Nothing you see on her is the hunter's: body, armour, hands, mask, boots and hair are made new. She only shares his hidden joints, so every weapon and move fits her.
- All of her is drawn as a comic, what she leaves in the air too: her cuts a flat torn blade shape with a pale edge (orange: plain red says "only dodge"), her dashes ink shapes of her that tear into brush strokes along the way she went. The hunter keeps his own.

## Where she is

- Lab (F1) > Camera & controls > Third person > Him > Who: "Ash". You see her in third person (F5). She fights exactly as he does: same speed, same reach, a cut hits in the same moment.
- `scenes/third_person/ash.tscn`: her body on the hunter's bones. Its settings in Godot: how lively she is (0 = stiff as a doll), whether she turns right round after a combo, whether she plays with the sword when left standing, and for hair and cloth how heavy and how loose they are.
- Her colours: `assets/materials/ash/body.tres`, `hair.tres`, `sash.tres`; what a dash leaves behind: `ghost.tres`, `ghost_hair.tres`, `ghost_sash.tres`.
- Her poses, one file each: `resources/third_person/ash/poses/`.

## How she's made (mine)

- `tools/bodies/ash/`: her parts are sculpted by scripts (`trunk.js`, `head.js`, `arms.js`, `hands.js`, `legs.js`), laid flat, and then drawn on: ink, flat paint, pale edges. `bash tools/bodies/ash/ash.sh` makes her anew (about 2 minutes), `bash tools/bodies/ash/ash.sh <folder>` only into a folder, to look at with `photo.gd`. Hair and cloth: `hair.js`, `sash.js`, `bash tools/bodies/ash/hair.sh <folder> hair` (or `sash`: only that one; straight into the game).
- Hair and cloth: 23 and 5 strands of points that drag each other along as in thick water (`scripts/third_person/flowing_strands.gd`); the graphics card draws the locks along them.
- How the look got here: the first body was a black box of small plates ("looks like a robot"). What helped: few big shapes instead of many small ones, pale thighs and arms against black, a narrow waist under a folded chest plate, one big shield at each hip, pale lines only on edges that catch light, hair to one side so her back and neck show.
- What was hard: in a jump gravity slowed her but not her hair, so it stood up over her head like a mop. Now both slow together, and it never rises past her faster than 1.6 m/s.

## Still to do (found in the last check, 2026-12-25)

- Bowed deep (looking steeply down, dead on her knees) her long hair stands out level behind her: its rest should turn upright, only its roots follow the head (`flowing_strands.gd`, `_move`).
- Dashing straight ahead, her own ink shapes flicker in front of her (`third_person_ghosts.gd`, `_fade`: less of those that lie on the line from the camera to her).
- Shooting doesn't move her body. Climbing up an edge and vaulting still use the hunter's poses; her open left hand is inside out there (`save_ash.gd`: `hand_open_r` for the left too).
- She costs about 0.4 to 0.65 ms a frame more than he does, nearly all of it her hair. The hair moves a little differently at 60 and at 180 pictures a second when she starts and stops.
- Closer to the picture: heavier forearms and shins, in broken black layers with warm light between them.
- No tests yet for: the sword gliding back when she runs off while turning it over, the second of two equal jumps stretching her, the see-through fade without the warm insides, her cut never covering her.
