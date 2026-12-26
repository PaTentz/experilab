# Keres, the main character

She began as an experiment ("just to experiment"). Since 2026-12-25 she is who you play; the hunter (`player_body.md`) is in the freezer. For now on the branch `claude/third-person-fb853b` only.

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
- 2026-12-25: "we wont be using any other style other than comic/cartoony for the time being"
- 2026-12-25, about the list of small flaws below ("Still to do", as it was then): "Fix them"
- 2026-12-25, with a drawing (a pair of heavy machine boots: a big round toe cap, a thick sole with tread, a solid heel block with two bolts, a wide strap with a square buckle, a round roller and a gear at the ankle, a tall plated shaft with a big round disc on its outside, a spring behind): "i have to mention that i really dislike her "feet". i got a sketch of how the feet could look. i know the image has too many details and we dont need ALL these of course. this is just an example"
- 2026-12-25, about how she stands: "dude why does she look like a gorilla pose or something? xD"
- 2026-12-25, after she stood up straight, the boots not on her yet: "her arms still look like gorilla pose, and where are the boots?"
- 2026-12-25: "i would like her hands to be bigger (the hands only, not the whole arm). in my mind i am trying to make her appear more "cartoony" in a way, and i think that would fit. what do you think?"
- 2026-12-25: "i have to remind you that some "types" of movements dont "exist now, because of the current settings, but that doesnt mean they shouldnt have relevant animation if needed (like for example, ground deccel, or stuff like that?)"
- 2026-12-25 (Claude had been calling her Ash): "SHES NOT ASH, SHE'S KERES"
- 2026-12-25: "also i see you are always checking her with her HOLDING the weapons, YOU HAVENT checked without her holding anything"
- 2026-12-25: "also dude, check please how the fuck she holds stuff,because i thought i saw some bullshit......."
- 2026-12-25: "you can also use the slow motion if it helps with pictures sometimes ;)"
- 2026-12-25: "(oh now that you mentioned the other guy, i want KERES to be the main character, not the hunter)"
- 2026-12-25: "also lets put the hunter in the freezer, i wont be playing him for the time being"
- 2026-12-25: "also one more detail, if possible, the default should be to hold nothing in the left hand. the grappler should appear and disappear upon use (at least for the time being)"

## What follows from them (mine)

- Normal armoured arms and hands: she holds the same weapons he does.
- The ring behind her head isn't made: seen from behind it would sit right in the view.
- Her hair is hair: soft, a little weightless, as under water. No stretching, no glow, no trail effect.
- Her moves, the way cartoons and good action games do it: a clear wind-up, a fast snap into a strong pose, a little too far and back again, and the loose parts (arms, hair, cloth) arrive later. A cut still hits when it always did: the
  wind-up is in how one cut flows out of the last, never a wait.
- Nothing you see on her is the hunter's: body, armour, hands, mask, boots and hair are made new. She only shares his hidden joints, so every weapon and move fits her.
- All of her is drawn as a comic, what she leaves in the air too: her cuts a flat torn blade shape with a pale edge (orange: plain red says "only dodge"), her dashes ink shapes of her that tear into brush strokes along the way she went. The hunter keeps his own.

## Where she is

- She is who you play. (The hunter is in the freezer: `HUNTER_FROZEN` in `scripts/player/body/player_body.gd`.) In first person you see her arms, in third person (F5) all of her. She fights exactly as he does: same speed, same reach, a cut hits in the same moment.
- Her arms in first person: `scenes/player/body/arms_keres.tscn` (his: `arms_hunter.tscn`), on the same joints as his, with her own armour and hands. She has no legs there; the two legs settings are the hunter's.
- `scenes/third_person/keres.tscn`: her body on the hunter's bones. Its settings in Godot: how lively she is (0 = stiff as a doll), whether she turns right round after a combo, whether she plays with the sword when left standing, and for hair and cloth how heavy and how loose they are.
- Her colours: `assets/materials/keres/body.tres`, `hair.tres`, `sash.tres`, and `your_arms.tres` for her arms in first person (lighter); what a dash leaves behind: `ghost.tres`, `ghost_hair.tres`, `ghost_sash.tres`.
- Her poses, one file each: `resources/third_person/keres/poses/`.

## How she's made (mine)

- `tools/bodies/keres/`: her parts are sculpted by scripts (`trunk.js`, `head.js`, `arms.js`, `hands.js`, `legs.js`), laid flat, and then drawn on: ink, flat paint, pale edges. `bash tools/bodies/keres/keres.sh` makes her anew (about 2 minutes), `bash tools/bodies/keres/keres.sh <folder>` only into a folder, to look at with `photo.gd`. Hair and cloth: `hair.js`, `sash.js`, `bash tools/bodies/keres/hair.sh <folder> hair` (or `sash`: only that one; straight into the game).
- Hair and cloth: 23 and 5 strands of points that drag each other along as in thick water (`scripts/third_person/flowing_strands.gd`); the graphics card draws the locks along them.
- How the look got here: the first body was a black box of small plates ("looks like a robot"). What helped: few big shapes instead of many small ones, pale thighs and arms against black, a narrow waist under a folded chest plate, one big shield at each hip, pale lines only on edges that catch light, hair to one side so her back and neck show.
- What was hard: in a jump gravity slowed her but not her hair, so it stood up over her head like a mop. Now both slow together, and on her way up it never rises past her faster than 0.7 m/s; only in a real fall it streams up (2.6 m/s).

## Fixed after the last check (2026-12-25)

- Her head bowed (looking steeply down, dead on her knees), her hair hangs: only its roots follow the head. In a fall it streams up past her.
- Dashing straight ahead, no ink shape of hers stands between her and the camera; sideways they show as before.
- A shot goes through all of her: chest, hips, head and the free arm, about twice as much with a full charge. Where the gun points doesn't change by it.
- Climbing an edge and vaulting are her own poses now, and her open left hand is a left one.
- Hair and cloth are worked out beside the game, not in it: a frame costs the same with her as with him (0.55 against 0.52 ms for the body, middle of three runs each). They move the same at 30, 60 and 180 pictures a second.
- After a cut her chest goes with the arm, so the arm isn't stretched longer than it is.
- Played as her with a gun in the hand, the first shot came from where his hand had been. Fixed.
- Standing she was low, knees out, elbows out ("a gorilla pose"). Now she stands tall: legs nearly straight, feet close, shoulders back, both arms hanging long and close to her; running, the free arm swings at her side and the sword arm trails low behind her. Setting off she doesn't duck to the floor any more.
- Her thin pointed feet are gone. She wears heavy machine boots after the drawing: a big round steel toe cap, a thick sole on blocks, an own heel block with two bolts, a strap with a square buckle, a roller and a gear at the ankle, a plated shaft with a round disc on its outside, a spring behind that presses together as her foot bends. Left out: the oval window, the small screws, the pin on top.
- Her shins and forearms are thick torn black shards with light in a few gaps, closer to the first picture; before they were smooth and thin.

## Bigger hands, and moves for settings that are off now (2026-12-25, mine)

- Her hands are 1.5 times as big as her arms ask for (2026-12-26: "her hands should be a tad smaller"; 1.7 before; tried 1, 1.4, 1.5, 1.6, 1.8 and 2.1: at 1.4 they begin to look like anybody's, at 2.1 the sword's handle looks like a toy). Lab (F1) > Camera & controls > Your body > Hand Size, for first and third person. Only the hands grow, from the wrist.
- What was missing for settings that are off or different now, turned on one by one and looked at. The hunter has none of these: he goes on as he was.
  - Instant Ground off, a slow Ground Decel: let go of the keys she turns side on, front boot dug in, the sword's tip dragging sparks behind her, till she stands. Before, she ran on the spot.
  - Turning right round with a slow Ground Accel: she whips round at once, slides on backwards low with a hand on the floor, and shoots off out of it.
  - A slow Ground Accel: she leans into it, low, till she has her speed.
  - Slow enough to walk (Run Speed, Sprint Mode, aiming, a raised guard): a walk of her own, tall and from the hips.
  - Instant Air off: pushing back against her flight she turns round in it. Turning in the air she leans into the turn (with today's settings too).
  - Dash Where You Look: all of her points up or down along the dash. A slam that keeps its speed ahead: feet first. Up or down a wall she runs the way she goes.
  - Thrown by a hit with a soft stop: she skids till she has caught herself, facing where she looked. Hit in the air she is flung: arms and legs trail, then she gathers herself.
  - Hold To Hang: hanging on the hook she swings a little and her legs drift. Pulled along the floor by the hook with a slow Ground Decel, she is dragged, sitting back against it.
  - Sprint Mode: without the sprint key she walks at 0.6 of the run, by a walk of her own.
  - A long Dash Time, a slow slam: she isn't frozen in one pose any more, hair, cloth and body go on working.
  - A slide off an edge: she stays down in it until she is really falling.
  - Water: she swims, floats upright and dives, her hair weightless.
- Looked at and fine as they were: a slide that slowly loses speed, a slow climb, crouched walking.

## How she holds things (2026-12-25, mine)

What was wrong, seen after the user asked:
- Her fingers were drawn for a small hand; made bigger they left a gap round the sword's handle. They now close round what is really there, at 1.7.
- The thick front part of a gun has a left hand of its own (`hand_wide`).
- Empty hands had never been looked at: her right arm just hung there whatever the rest of her did, and in a jump both arms hung from raised elbows like a puppet's. Now every move was looked at with empty hands too.

In first person:
- The handle was drawn over her fingers: her material didn't know that what's in your hands is drawn in front of the world. The `yourbody` test looks at it now.
- Her fist is shut: fingertips in the palm, no light through it, and it stops under the crosshair as his does.
- The hand that tears a heart out (`hand_claw`) has its thumb along the side, above the heart: you see what she holds.

## In the drawn comic (2026-12-25, mine)

- She was drawn by hand from the start, so the comic look leaves her own drawing as it is and only adds what it adds to everything: flat light and the black line round things. What draws her lies with the comic's own files, `assets/shaders/comic/keres/`: there the comic never writes a version of its own over it, so she is never painted twice. She looks the same with the comic look off, but for that line.
- In first person her glove was one black lump: right for a body seen from behind, too dark right before your eyes. Her arms have lighter paint there, every finger its own flat sides, and there is ink between the fingers.
- The new punch, looked at from the side and through her eyes: she steps into it, chest and hips behind the fist, the sword arm flung back.
- Looked at in the comic: standing, running, dashing, the three cuts, the punch, the pistol, the hook; in VERTIGO, the Blade's hall and the third person place.
- Checked again after `main` came in, and fixed: rings of tiny black dots flashed on her forearm in first person (hair cracks between two faces of the armour: they are cut alike now, `cut` in `arms.js`); a soft grey smear on the white plate of her sword hand (light on her has one strength now, no slope); the sword was missing in the shapes a dash leaves.

## Her left hand (2026-12-25, the user's)

- It holds nothing. The hook's launcher pops into it as she throws the hook (a tenth of a second, a little too big at first) and shrinks away once the hook is back and her arm is down (0.28 s). It hangs nowhere on her in between. First person had it like that already.
- The chain comes out of that launcher from the first moment (its links were counted from the first person one: for one picture it began in the air beside her).
- Empty, the hand hangs open beside her; running it is a fist, as the right one is with nothing in it.
- `_bring_launcher` in `scripts/third_person/third_person_figure.gd` ("at least for the time being": to have it in her hand all the time again, `_out` stays 1).

## All of her once more (2026-12-25)

The user: "are you sure there is nothing else to do to her? her animations, her limbs, the animation transitions or whatever else is needed?" There was. To the list of it: "Fix them". What is different now (the third cut, the run's legs, the stops, the start of the slide and the punch were good and stayed):

- Guard: the sword never leaves her hand, she takes the handle round in her fist (before, it hung beside an open hand). Running, the guard sways with her steps.
- Slam: sword drawn back over her head, knees up, and it all comes down into the floor; she goes down on wide legs. A slash out of it starts from there.
- Jump: going up, at the top and coming down are three poses. The leg in front is the one that was in front in the run. In it both legs show from behind too.
- Hair: it streams out behind her in one piece as she runs, isn't thrown over her head at the top of a jump, and stays out of her face.
- A hit goes through all of her, standing, running, in a slide and in the air. In first person it knocks the sword or the gun in your hand.
- On the hook her legs hang apart.
- A slash that goes all round her turns her with it in the air and in a slide, never on her feet.
- No arm, leg, hand or sword turns over from one picture to the next. Out of a wide stance she steps a foot at a time. In a slide her boots lie on the floor, not in it.
- The cloth at her hip is curved round it: no thin line from any side.
- First person: after a slash your hand stays in the picture, and the arm goes down out of it, not up over your health.
- Landing hard throws up a drawn cloud of dust (`scenes/fx/land_dust_drawn.tscn`); with the comic look off it's the white cubes again.

New settings:
- Lab (F1) > Weapons > Sword > Angles and width of the cuts > Hand Stays In View (0.75; 1 = the hand goes as far out as the slash takes it, as it was).
- Lab (F1) > Weapons > Sword > Sway > Hit Jolts, and Lab (F1) > Weapons > All weapons: how they look in your hands > Guns: sway > Hit Jolts (both 5; 0 = a hit doesn't move it). Jolts goes on for jumps, landings, dashes and the hook. The sword used to have hits in Jolts too; with a stiff Sway Spring you never saw one, so hits have a spring of their own.

The `secondalive` test holds all of this.

## In the main game (2026-12-25)

"Do I put Keres into the main game now?" The user: "Put her in".

- The black line round her (body, hair, cloth, her cut) goes by Lab (F1) > World > Comic look > Comic Line You, like everything of yours; her landing dust by Comic Line Flying. Her shaders say so (`assets/shaders/comic/keres/`).

## Her arms and her black hair (2026-12-26, the user's)

"i played and there is something wrong with the hair man....", "also dude.. the fucking arms, elbows and shoulders... what the fuck is that movement.......", "the wrists are crap too...."

- **Hair:** something close behind her pushes the camera near her, she goes see-through, and see-through she was drawn after the comic's last pass: only her black outline was left. Now her shaders paint her themselves while she's see-through (`fading`, `by_itself()` in `assets/shaders/comic/keres/paint.gdshaderinc`), body, hair and cloth. With the comic look off her paint stays as it is (`fading` below 0). Your own arms have a shader of their own (`your_arms.gdshader`, the same paint): see-through, they don't cut a piece out of a splash behind them.
- **Arms:** her hands went from place to place in straight lines, right past her shoulders, so the arm folded up and threw its elbow out and over; leaning into a run, "elbow behind her" was up in the air. Now each hand goes round its shoulder in an arc (`Arc` in `scripts/third_person/keres_figure.gd`) and never nearer to it than an arm folds there; the elbow turns along with the arm (`_elbow_way`).
- Running, a hand with nothing in it swings from the shoulder with the elbow bent, against her legs, a fist at the end of it (both hands have one now). The sword arm swings only a little along her side (a little more since the evening, see "The hand cannon" below), the blade lying level behind her: it used to pump with every step and the blade beat up and down 40 degrees with it.
- In a cut and in the guard the free arm is flung out to balance her. Its hand goes on from the forearm and bends back a little; it doesn't hang off it like a claw.
- Nothing of her arms jumps from one picture to the next any more, whatever move follows whatever move: dying in the air or in a slide, guarding out of a run or a dash (the blade came round to the other side of her in one picture), throwing the hook again right after a miss (the hand went straight through her shoulder: the launcher's hand goes in an arc too now), letting go of the hook.
- Measured at their settings, 180 pictures a second. In a run the blade moves 10 degrees (48 before), the sword's upper arm 22 (44 before). All 346 changes from one move to another: 324 jumps of more than 18 degrees between two pictures before, 145 now, most of them the first moment of a cut, which is meant to snap.
- An elbow thrown out over its hand, over 30 moves: up to 80% of a move before, now none in most. An arm folded right up: 32% before (cuts), now 5% at most.

2026-12-26, 01:15, with the old arms still in their game and test windows of both on their screen: "still her moves espcedially the fucking arms. i dont know what the fucking problem is and why it is so hard.  feel kinda unnatural. they dont feel how arms would work..... i dont know how to describe it....", "if you need to reword anything its ok. i dont know what would be best", and then "oh ok then. so maybe indeed i saw something else". So it's open until they have played with the new ones. What isn't like a real arm yet, by the code: her shoulders were fixed to her chest (no collarbone, a real one rises and goes along with the arm: since the evening hers do, `_shoulder` in `keres_figure.gd`), and her hand goes first and the arm follows it, where a real arm starts at the shoulder.

The `secondarms` test holds all of it, at 180 pictures a second too (8 of its first 13 checks failed on the arms from before).

## The hand cannon, and whether her moves make sense (2026-12-26, the user's)

- "when i last played, in 3rd person, the way she holded the hand cannon, and her arms looked really weird"
- "also i think you talked about her torso before? or something like that? check if there are still stuff that could be imporved in her animations 😉 smartly"
- "her movements in general need to make sense. or at least cartoony sense. if what i say makes sense"
- "you can do the sword test while holding the sword normally too if you want, because i can see it's hard for you with, backhand hold :/"

Shown to them as pictures, before and after, then filmed on their monitor: "i saw it to be honest while you filmed it. so we are cool. yeah i kinda liked it its ok i think for now. unless you have objections". So it's in the game.

What is different (how it is made is mine):

- **The hand cannon** hangs down by her side as she goes, and that arm swings a little with her steps. A shot has it up at the crosshair in the very picture of the shot, on a long arm, her right shoulder ahead; it kicks the
  whole arm up and goes down again after about a second. Charging a shot keeps it up. Its numbers: `resources/player/carry/one_hand.tres`, "Down by her side" (how far the arm swings, how long it stays up, how hard it kicks).
  The boomerang goes the same way: by her side, up as she throws it. Guns for two hands point at the crosshair all the time, as before. The bullet leaves from the gun held up, also right after taking it up (`Gun.fires`).
- **No scarecrow:** an arm that does nothing is bent, or hangs. It used to be held out straight at the height of her shoulder in a jump, a fall and when she was hit.
- **Her shoulders** go along with her arms.
- **Running with the sword** that arm swings a little too (half as far with Hand Grip on normal: that way round the blade would beat up and down with it).
- **A slam:** the sword is up over her where you see it, her other hand is down. (Both hands were up and the blade was hidden behind her.)
- **Hit as she stands** she's thrown back with her face to it. She used to turn her back on it.

## Not made

- Blood on you (the comic look) shows on the hunter's materials only, not on hers: not asked yet.
