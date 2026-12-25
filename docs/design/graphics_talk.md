# The graphics: the talk

Only a talk so far: nothing is built. Building waits until the Lab session's changes are finished.

## 2026-12-23: retro

**User:** "I 've seen lots of indie games turning to "retro" graphics, like 90s/00s and i would like to try (experiment) that too. what do you think"

**Checked by Claude (test pictures from a script outside the project, nothing changed in the game):** VERTIGO and the Headsman's arena drawn at a third of the resolution (about 360 lines) with
hard pixels, fewer colours and a dot pattern. The health bar and crosshair stay sharp.
- The dark arena looks good with it. VERTIGO's big shapes and lights hold up; its small signs can't be read any more.
- At about 240 lines, far things turn to mush.
- Not checked: moving fast, a fight, whether the red and white attack warnings still read.

**Claude's proposal (nothing agreed):** a filter over the whole game first, with a switch (off to start with) and settings for pixel size and number of colours. New chunky models and pixel
textures only if they like playing with the filter.
- Worst thing: far enemies and small signs get harder to read.
- Other games: ULTRAKILL has these same options; DUSK looks like this too.

**Asked by Claude:** is this the retro they mean, or the older, chunkier kind (blocky models, wobbly PlayStation 1 textures)?

**User (no answer to that yet):** "only graphics matter? or are there more stuff that make games feel retro? ( i have ultrakill in mind, AND some other games)"

**Claude's answer (nothing agreed):** no, graphics are maybe half of it. The rest: few animation frames and hard stops; the fight leaves a mess (bodies and blood stay); short loud
sounds and music; simple rules you read at a glance; levels with secrets and odd corners; no hand-holding. The game already has the speed, the simple rules and (decided in the places talk) secrets
nobody tells you about.
- **Checked:** today the pieces of a dead enemy go away after a few seconds (each kind of kill has its own time in the Lab), and no lasting blood stains were found in the code.
- **Claude's pick, next to the filter:** the mess stays, so a room shows the fight you had. Worst thing: too much of it hides enemies and attacks on the floor, and costs speed.
  Other games: old DOOM (bodies), ULTRAKILL (blood).

**Asked by Claude:** which other games do they have in mind?

**User (which other games):** "yeah fast and bloody like ultrakill"
**So:** the retro they mean is the fast and bloody kind, not the slow and creepy one.

**Checked:** every enemy already dies in its own colours (HASP acid green, WINCH purple, CHOIR pale mint, HEADSMAN dark red), but nothing of it stays.
**Claude's proposal (nothing agreed):** what stays on floors and walls is whatever that enemy was made of, not the same red blood for all. Fits their "not everything should be the "same"".
- Worst thing: red also means "only dodge". So the stains are dark and dull and never glow; attack warnings are always brighter and on top.
- Other games: blood that stays is ULTRAKILL's; Splatoon has floors full of colour. A different mess for each creature is less common.
- Order: 1. the retro filter, 2. the mess. Both with a switch and their own settings, after the Lab session's changes are finished.

**Asked by Claude:** is that the plan?

**User (no answer yet to "is that the plan?"):** "about the retro filter.. do you think thats the optimal way? or is there a better way to convey what we need?"
**Claude's answer: no, the filter is the fastest way, not the best one.** It blurs everything alike, also what you must see at speed: far enemies, thin edges, signs.
**Claude's new pick (nothing agreed): the pixels on the things, not on the screen.** Walls, floors and creatures get big pixels and fewer shades; edges, attacks, signs and the far view stay sharp.
As ULTRAKILL looks before you turn its filters on: simple shapes, coarse pictures on them, a sharp screen.
- **Tried (test pictures, Headsman's arena, a script outside the project; three shaders changed in memory only: level_stone, flesh, old_wood):** the floor and walls look properly retro up close, far
  things stay as clear as today. The Headsman still looks modern: his shape is smooth and full of detail. Retro creatures need simpler, blockier shapes too.
- What made it look right: about 16 pixels a metre on stone, 40 on flesh; fewer shades of brightness, not of each colour (that gave green blotches).
- Worst thing: more work than a filter. About 130 3D shaders in the game, so one place first, not all. Not checked: moving fast, speed.
- The screen filter can come later as an extra switch.
- New enemies could be made with simpler shapes from the start, so nothing has to be remade.

**Asked by Claude:** try it on one place first?

**User (about the three pictures):** "the hand and the sword appear normal so i cant judge normally"
**Done (test only, in memory, outside the project):** the sword and hand get the pixels too. Pixels alone didn't do it on them: they also needed flat sides and no metal shine (the light broken into a few
directions). The same on the Headsman makes him look a lot older too, without changing his shape. The outline of both is still smooth.
- A small test to play: the Headsman's fight, F10 switches between now, pixels on the things, pixels over the screen. It is in the shared notes folder, `retro-test/`; it saves nothing.

**User:** "on the things probably but it would have to be on hud and everywhere. but let me ask you something else too. would that graphics change do basically improve anything in how fast the game can run?"
**So: probably the pixels on the things, and then everywhere, the HUD too.** ("Probably": not final.)
**Measured (their PC, RX 6600, hidden window, one still view each, middle of three rounds):** time per frame, and the graphics card's part of it.

| | Headsman's arena | VERTIGO |
|---|---|---|
| now | 4.6 ms (card 4.2) | 6.3 ms (card 4.3) |
| pixels on the things | 4.1 ms (card 3.5) | 6.1 ms (card 4.1; most of VERTIGO's surfaces weren't changed in this test) |
| pixels over the screen | 4.0 ms (card 2.6) | 6.1 ms (card 3.1) |

**Claude's answer:** hardly on their PC. The card gets less to do, but the rest of the game's work each frame stays, and that sets most of the speed in VERTIGO. The look is the reason to do it, not speed.
Not measured: a real fight with many enemies, blood that stays, a weaker PC.
**Claude's proposal (nothing agreed):** one finished sample first: the Headsman's arena with everything in it changed, HUD, fire and effects too. Then the rest of the game.

**User:** "dont start yet, discuss a bit more. i wanna do it as an experiment. can't we build it in a separate place (that doesnt affect our game). just a small sample place, with a sample enemy the basic hud (like the top right styles panel and the bottom left health panel) and the hand, sword and gun? an everything else that is needed for that small sample place with one enemy (visuals and stuff). would that be possible? and with the ability to revert or delete all that because i might not like it?"
**So: an experiment in a separate place that doesn't affect the game; a small place, one enemy, the style panel and the health panel, the hand, sword and gun; easy to delete. NOT STARTED: they want to talk more.**
**Claude's answer: yes. Proposal (nothing agreed):** a copy of the whole project in its own folder beside the game (`hostless-retro`), opening straight into one small new room. Don't like it: delete the folder.
- Why a copy and not a new empty project: moving, sword, hits and style already work in it, so only the look differs.
- The copy gets its own name in its project settings: settings and records in `user://` are shared by every project called EXPERILAB (checked). It gets its own copy of their Lab values.
- It starts from the last commit, so it doesn't have to wait for the Lab session. The project is about 240 MB without Godot's own cache; drive F: has 21 GB free (checked 2026-12-23).
- The room: small and blocky, with height, something to hook, torches. The gun: the pistol, his own arm already holds it.
- The enemy, Claude's pick: the Headsman rebuilt blocky, same moves, so only the look is different from the one they know.
- Not agreed either: blood that stays, tried there too, with a switch.
- Worst thing: if they like it, it isn't one click into the game: the finished looks are carried over piece by piece, and the copy gets older while the game goes on. So keep it small and short.

**Asked by Claude:** the Headsman rebuilt blocky, or a new enemy?

**User (about the copy of the project):** "isnt there a simpler way?"
**Claude's answer: yes, and it's the new pick (nothing agreed, not started):** no copy, no new room, no new models. Finish the small F10 test that already exists: a couple of small files outside the project that start
the game in the Headsman's arena and change the looks only while it runs. Still to add: the HUD (style panel, health panel), the pistol, fire, blood and the other surfaces in that arena.
- Don't like it: delete those files. F10 still switches between now and retro in the middle of a fight.
- Worst thing: shapes stay as they are, so the outlines of the Headsman and the room stay smooth. Blockier shapes only if they like this first.

**Asked by Claude:** finish that test?

**User:** "Yes, finish it"
**Built (outside the project, in the shared notes folder, `retro-test/`: `play.gd`, `looks.gd`, `hud.gd`; delete them and it's gone):** the Headsman's fight in retro, F10 = retro / as it is now. "Pixels over the screen" is
no longer in it: they leaned to the things.
- Pixels, fewer shades, less shine on: floor, walls, wood, the Headsman, sword, hand, pistol and its little screen, fire, smoke, flashes, light shafts, cut bodies, the hook's chain. Shadows have hard edges.
- HUD: style panel, health panel, crosshair, ring, damage numbers and the "TRY 2" screen are drawn at 360 lines and shown big, with the pixel font that was already in the project (PixelOperator8). It's about a tenth smaller.
- Left as they are: the pause menu, the Lab, the shapes of everything.
- **Checked in the game:** sword and pistol, white glint, red body, white and red ring marks (the Headsman has no attack you can only dodge: his were made red for the picture), starting over after dying, F10 both ways.
- Slowly moving view: a bit more flicker than now in all three measurements (0.6 to 0.8% of the picture against 0.2 to 0.7%). Whether it bothers you, only playing tells.
- Speed, one still view, hidden window (2880x1620): the card's part 3.1 ms, now 4.1.
- Not checked: how it feels in a real fight.
- Nothing changed in the Lab there is kept, and a preset saved there goes into a copy beside the test (`retro-test/presets/`), never into theirs.

**User:** "SO IN there all graphics will be pixelated or whatever? so i can judge?"
**Claude's answer:** no, not all: shapes, far away things, small stuff (chains, blood pools, sparks), menus and small text were not.

**User:** "the small stuff too i think. basically whatever i will see in there"
**Built (same test, `retro-test/`, now also `menus.gd`; F10 as before):**
- Pixels on: chains, hanging hooks, blood pools, sparks and chunks, bullets and their trails, the sword's swing trail, the slam's floor cracks, the hook's lights, the sky, the pad's light. The gun, hand and Headsman show their pixels more.
- Menus: pause, loadout, settings, codex and the small numbers in the corner have the pixel font and square corners.
- The soft glow round bright things is off in retro.
- Left as they are: the Lab (F1) and the console, the smooth shapes, soft shadow edges; far away things still lose their pixels.
- The hard shadows of the first version are gone: they cut the moonlight into stripes.
- The first version ran without their frame limit and screen sync: now both are as in the game.
- **Checked:** sword, pistol, slam, hook, all menus, starting over twice, white glint, red body, ring marks; F10 back to now: 1422 things compared, none different. Three separate checkers looked at the pictures and the code; what they found that a player
would notice was fixed. Small things left: the key list (H) breaks some keys from their words, the big D of the style rank looks a bit like a 0, F10 in the middle of a fight can hitch.
- Speed, one still view, hidden window: the card's part 3.0 ms, now 4.1.
- Not checked: how it feels in a real fight.
**Waiting for:** the user playing it and saying what they think.

**User (2026-12-23), after seeing it:** "ITS LOOKS pretty sick eh? 😃 would it have better performance than before?"
**Claude's answer:** a bit: the card had 3.0 ms of work a frame against 4.1, in one still view. Not measured in a real fight or in VERTIGO.

**User:** "could we try doing something similar to the boss fight? (at least phase 1) (and also the hand cannon too)"
**Built (same test, same folder, nothing in the project changed):** THE BLADE's fight in retro: `mode=29` at the end of the command.
- His hall, the hole he comes in through, his flying cuts, the cuts left in the wall and their light, the hanging bodies, his body and blade. Phases 2 and 3 have it too.
- The hand cannon was already mostly in pixels; now its red glass is too.
- For both fights: far away things keep their pixels (the blocks get bigger with distance), and the small cross crosshair no longer turns dark.

**User:** "should the lights and all the "ambient" stuff be blocky too? :/", then "no", then "we are making a modern game with retro graphics", then "so what would the best decision be?"
**Claude** first picked blocky light, then tried both on the same moments: smooth is better. In blocks the light on his hall's floor turns into rays; the red is as clear either way. **So: smooth light, as the user said.** The blocky light is out of the test.
The soft glow round bright things is back on in retro: the pixels stay sharp and the gun's screen and flash look hotter.

- **Checked:** him coming in, cross / wheel / wide cuts, cuts in the wall, phases 2 and 3, starting over twice, F10 back to now (his hall: 1101 things compared, none different). Speed in his hall, one still view: the card 2.9 ms, now 3.6.
- Not checked: how it feels in a real fight. Outlines of shapes are still smooth.
**Waiting for:** the user playing it.

**User (2026-12-23):** "LET ME ASK YOU MORE technical question which i m not sure i m expressing correctly. do we use many polygons or few?"
**Counted (triangles):** many. THE BLADE 61,000, the Headsman 66,000, the Groom 168,000 (the most), the hand cannon 52,000, the sword 14,000. On screen at once, one view: 274,000 in the
Headsman's pit, 395,000 in the Blade's hall. In the pit another 1.6 million are drawn only for the shadows. The retro test changes none of this: it changes surfaces, not shapes. That's why outlines stay smooth.
**Claude's proposal (nothing agreed):** try one enemy with few polygons in the retro test, the Headsman, and compare.

**User (2026-12-23):** "Try it" (the Headsman with few polygons).
**Built (same test, nothing in the project changed):** in the Headsman's fight he now has 4,600 triangles instead of 66,000, with his own muscles, bones and face painted on in blocks. F8 switches few / many polygons, F10 as before.
Only he has few: the pit, the sword, the hand cannon and your arms are as they were.
- **Speed (hidden, one still view, him standing there):** the card about 3.8 ms now, 3.0 retro, 3.1 retro with few polygons. So on him alone few polygons save nothing you can measure: it is about the look. With many enemies at once: not measured.
- **Checked:** F8 and F10 in every order, starting over twice, his own shapes back after F10 (1,823 things compared, none different), cut in two, burnt, seen from all sides, the white glint. Two reviewers looked too: strips that had shrunk to threads and a white flash while he burns (white means parry) are fixed.
- Not checked: a real fight.
**Waiting for:** the user playing it: few or many.

**User (2026-12-23):** "hmmm i think i dont really like THAT few polygons... also i think at the crosshair and croshair rings, i dont like the retro style", then "also i think the lighting should look good and not blocky".
**Changed (same test, nothing in the project changed):**
- **The Headsman:** 18,000 triangles instead of 4,600 (his own: 66,000), and light rolls round him instead of lighting each flat side on its own. F8 still switches to his full shape.
- **Crosshair, its rings, the hit X, the attack ring, the sword's corner brackets, the hook's speck:** as in the normal game with retro on, same size and place. The rest of the HUD stays pixels.
- **Light:** the game's own on every surface: shine, wet floors, bumps, metal, light beams, the glow of the cuts. Pixels are only in the colours of things.
- **Still in pixels, by Claude's choice:** explosions, fire, muzzle flashes and the sweep behind blades. The user hasn't said about these.
- The explosions fit the game's new explosion shaders again (they changed the same day).
- **Speed (hidden, one still view, the Headsman's pit):** the card 3.8 ms now, 3.9 retro. So retro is no longer faster: what it saved came from the simpler light.
- **Checked:** both fights start without errors, F8 and F10, starting over, everything back after F10 (1,826 and 1,359 things compared, none different), crosshair and rings compared dot by dot at two window sizes, the white glint and the red, no extra flicker.
- Not checked: a real fight.
**Waiting for:** the user playing it.

**User (2026-12-23):** "i think there are still stuff in the blade fight that are not "retro" like the walls, and some parts of the ground? i dont know"
**They were right.** Making the light smooth had brought the fine realistic bumps back, and in his dark hall the bumps are nearly all you see of the walls and the ground.
**Changed (same test, nothing in the project changed):**
- **Walls, ground, ceiling:** no detail smaller than a pixel. The bumps are painted into the pixels, puddles have pixel edges, the light on them stays smooth. The Headsman's pit has the same stone, so it changed too.
- **Also found, not named by the user:** the Blade's own skin and stitches, the metal hand, the hand cannon's hoses. Pixels now too.
- Turning your head no longer changes the size of the pixels on stone, only going nearer or further.
- **Speed (hidden, one still view, the Headsman's pit):** the card 3.75 ms now, 3.3 retro. The Blade's hall: not measured this time.
- **Checked:** both fights start without errors, all three phases of the Blade looked at, F8 and F10, starting over, everything back after F10 (1,826 and 1,359 things compared, none different), the red and the white signals, flicker about as in the normal game.
- Not checked: a real fight. Still smooth: outlines of shapes, and the bodies hanging far away show hardly any pixels.
**Waiting for:** the user playing it.

**User (2026-12-23):** "ok lets discuss a bit more now. look what i had in mind, was a game that would fell both retro but modern too. like its an artistic choice if you know what i mean."
**Claude's answer (nothing agreed):** yes. It looks like a choice when it's clear what is old and what is new, and it's the same everywhere. From what the user already said: old = what is painted on things (and the HUD panels);
new = light, shapes, crosshair and rings, speed.
- **What's missing in the test, looking at its pictures again:** the pixels are the game's own realistic dirt and noise turned into squares by a rule. Nobody chose what is on a wall, so it still looks like a filter. The Blade himself looks almost the same in both.
- **Claude's pick:** pictures drawn on purpose for each thing: few colours for each place, big clear marks, and red and white kept for attacks. Not tried yet.
- Worst thing: much more work, each surface needs its own picture. So one wall and floor first.
- Other games: Prodeus and ULTRAKILL mix old looks with modern light or speed; Octopath Traveler has pixel people in modern light. The mix isn't new; the creatures and what is drawn on things would be the game's own.

**Asked by Claude:** is that the mix they had in mind?

**User (2026-12-23):** "ultrakill was what i had in mind"
**Checked by Claude (ten of the pictures on ULTRAKILL's Steam page, its wiki, `docs/design/ultrakill/`), beside the test's pictures:**
- **The same already:** a sharp screen with the pixels on the things, smooth light, pixel letters.
- **Missing in the test, 1: drawn pictures.** Theirs are patterns and signs somebody drew: square spirals on walls, tiles, a horned skull on the floor. Their level textures are made by named artists (wiki, Developer Museum). Ours are random dirt.
- **Missing, 2: a strong colour.** Each place there is one or two strong colours. The Blade's hall is nearly black and grey.
- **Shapes:** their hands, guns, rooms and trees have clear straight edges; their pale human bodies are fairly smooth. The Headsman with 4,600 triangles was cut down by a script from a detailed body, not built simple by hand, so the user not
  liking him says little about ULTRAKILL's kind.
- Not found: how many triangles or how many pixels they use.
**Claude's pick (nothing agreed, not tried):** drawn pictures and strong colour like ULTRAKILL, but in this game's own dark: wet floors, shadows, light that falls on them. First only one wall and the floor of the Blade's hall, in a cold blue: he is pale and his attacks are red, so both stand out.
- Worst thing: drawn pictures get lost in the dark, so the hall has to be a bit lighter than now. And no place can be all red as in ULTRAKILL: here red means "only dodge".

**Asked by Claude:** try it on that wall and floor?

**User (2026-12-23):** "i have it in my pc. in downloads if it helps any"
**Measured by Claude in ULTRAKILL's own files (only read, the game not started, nothing taken into ours):**

| | ULTRAKILL | Ours |
|---|---|---|
| A boss, triangles | Gabriel 4,482, Minos Prime 1,647, Cerberus 3,176 | the Headsman 66,000 (retro test 18,000), THE BLADE 61,000 |
| The player's gun | pistol 2,390 | hand cannon 52,000 |
| A wall's picture | mostly 32x32 or 64x64 | no picture: made by a rule |
| Pixels as tall as the player, on a wall | 22 in most levels, 90 in a later one (7-1) | 29 up close, bigger ones further away |
| A creature's or gun's picture | mostly 256x256 | no picture: made by a rule |

- About 12 colours make up nine tenths of a small wall picture (32x32).
- 13 to 33 pictures cover nine tenths of a whole level (four levels counted: 1-1, 3-1, 6-2, 7-1).
- None of the 1,752 lights placed in six of its levels is set to cast shadows. Ours do.
- The user's own settings there: pixelization 0, both warpings 0, dithering 0.2. So the look they know is the clean one, without its screen filters.
**What that changes:**
- The few-polygon Headsman the user didn't like had 4,600 triangles, about as many as Gabriel. So the number wasn't the problem: his was cut down by a script from a detailed body, Gabriel's is built simple. Simple shapes are for new things, built that way from the start; not a reason to cut down the old ones.
- The size of our pixels is already about right.
- The drawing is less work than Claude feared: a few dozen small pictures for a place.
- Light and shadows are where this game can be the modern one of the two.
**Claude's pick stays (nothing agreed, not tried):** one wall and the floor of the Blade's hall, now with 32x32 and 64x64 pictures of about a dozen colours each, drawn on purpose, in a cold blue, with the game's own light and shadows on them.

**Asked by Claude:** try it on that wall and floor?

**User (2026-12-23):** "Try it"
**Built by Claude, in the retro test only (outside the project; F10 = retro / as it is now, F8 in the Blade's fight = drawn pictures / the retro stone of before):**
- His hall is one round wall, so it's the whole hall: a picture all the way round the wall (2400x276), one for the floor (768x768), plain stone for the roof and for the hole of phase 2. About 32 colours each; 8 make nine tenths of the wall, 6 of the floor. Not the 32x32 and 64x64 pieces Claude had said: the pictures are drawn for this one place.
- What is drawn (Claude's ideas, nothing agreed): niches with himself as a saint, seven blades behind his head; swords as big as trees with sewn bodies bent over in front of some; bodies hung by the feet, cut open, bled out; niches sewn shut. The floor: his eyeless face sewn shut, a ring of 16 swords, and a big seam exactly where he cuts the floor out in phase 2.
- 12 pixels a metre, about as big as ULTRAKILL's. The light and the shadows are the game's own, smooth.
- The pictures are plain .png files in `retro-test/pictures/`: they can be painted over by hand.
**Changed after three reviews of the first version:** it was too bright and too blue, the kneeling bodies looked like snowmen, the face like a rugby ball, puddles made a white spot that looked like the parry glint, and the phase 2 wall still had the old stone.
**Checked by Claude in the game:** all three phases and the fall; red, the white glint and the ring all show on it; F10 puts everything back; starting over keeps it; no script errors; nothing of the user's saved values changed. Speed in his hall (graphics card, one frame): now 3.4 ms, retro stone 3.0 ms, drawn 2.4 ms.
- Not checked: a real fight played by a person.
- Worst thing: he, the hand and the weapons still have the pixels made by a rule. Only the place is drawn.

**Asked by Claude:** is this what they had in mind?

**User (2026-12-23):** "do you think there is anything else?"
**Claude's answer (nothing agreed, not tried):** yes, one big thing: him. He is what you look at the whole fight, and he is the only thing left there that nobody drew: few colours, big clear stitches and stains, pixels as big as the wall's. The bodies hanging from the roof and the grey hole he comes in through go with him. Your hand and weapons after that.
- Smaller: the niches are painted on a flat wall, and very close up you can tell. Claude would leave that.
- First the user plays the hall: if they don't like it, drawing him is wasted.

**User (2026-12-23):** "go on then"
**Built by Claude, in the retro test only (outside the project; F10 and F8 as before):**
- Him: his hide, the raw meat of phase 3 and his blade, in drawn pictures of few colours (about 38 for all of him; 19 make nine tenths of it). His shape, his moves, his real stitches and the light on him are the game's own.
- Claude's ideas in it, nothing agreed: two black holes where eyes would be, pieces of somebody else's hide sewn in, old dried blood on his fingers, his toes and the arm that became the blade.
- The bodies on the ropes: drawn the same way.
- The hole he comes in through: broken stone, and a dark room behind it with more bodies hanging in it (Claude's idea). When the light is behind it you see them as shadows.
- His pixels are smaller than the wall's (64 a metre, the wall 12). Claude had said the same size: his face would have been a few squares.
- The pictures are plain .png files too, in `retro-test/pictures/` (him.png, him_under.png).
**Changed after two reviews of the first version:** the hide looked like army camouflage, the eyes like dirt, the blade like bark, the hole like a picture on the wall. A red attack came out partly pink: he now goes dark under the red, so it is clean red.
**Checked by Claude in the game:** all three phases, the red and the white glint, both ways he dies (cut, burnt) with and without his hide, F8 and F10 put everything back, starting over keeps it, no script errors, nothing of the user's saved values changed. Speed in his hall (graphics card, one frame, measured one after the other): now 3.7 ms, drawn 2.8 ms.
- Not checked: a real fight played by a person.
- Worst thing: the hand, the sword and the guns are now the only things there that nobody drew.

**User (2026-12-23):** "anything else?"
**Claude's answer:** your hand and the sword, only those two for now; the guns wait. After that, play it and judge the whole look.
**Asked by Claude:** should I draw your hand and sword while you play?

**User (2026-12-23):** "and hand cannon?"
**Built by Claude, in the retro test only (outside the project; F10 and F8 as before):**
- Both his arms and hands, the sword and the hand cannon, in drawn pictures. Their shapes, their moves, everything that burns in them and the light on them are the game's own. The other guns are not touched.
- Dark worn metal, light where the edges are worn; a light edge on the sword under the red one, a few nicks and old blood near its tip; black in the old brass; the hoses dark red.
- The cannon's flash when it fires: in the retro look it was two grey squares, now it is the game's own burst in clear pixels.
- 320 pixels a metre on the arm and the sword, 240 on the cannon, 445 on the hand that holds it (the wall 12, him 64): they are so near your eye that with bigger ones a hand would be a few squares.
- The picture is a plain .png file too: `retro-test/pictures/arms.png`.
**Changed after two reviews of the first version:** too light, the hand like camouflage, the arm like plastic, the sword without an edge, the cannon's edges like a saw, its brass like new and its hoses without blood.
**Checked by Claude in the game:** standing, swing, block, punch, shot, charge, changing weapons, 24 seconds of the fight by a script; F8 and F10 put everything back, starting over keeps it, no script errors. Speed in his hall (graphics card, one frame, three times each while other tests were running): now 3.5 ms, drawn 2.4 to 2.6 ms.
- Not checked: a real fight played by a person.
- Worst thing: this look needs somebody to draw every place and every enemy. This is one hall and one boss.

**User (2026-12-23):** "i dont know exactly what stuf are affected by that, but i think, i dont like that my swords slices appear with empty pixels. i dont know if i m describing it correctly"
**What it was:** the slash was see-through by leaving pixels out in a grid (dithering, an old games' trick).
**Changed by Claude, in the retro test only:** no holes: whole pixels that fade in a few clear steps, as wide as the game's own slash until it's gone. The same for everything drawn that way: your slash, the enemies' slashes, the trails behind shots that have one. Nothing else in the test is drawn with holes.
**Checked by Claude in the game:** your slash at five moments of a swing and the Blade's from near and far, each next to the game's own; the fight by a script; F8 and F10 put everything back.
- Not checked: the trails behind shots (nothing in this fight leaves one; it is the same drawing).

**User (2026-12-23):** "is there anything else we can do for the modern-retro style? discuss"
**Looked at by Claude in the test:** 32 hits on the Blade in 30 seconds by a script. A hit makes him flash white and a few specks fly. Afterwards nothing shows it: the floor, him and the sword are as clean as before. It's the same in the game now.
**Claude's pick (nothing agreed, not tried):** blood that stays, painted into the drawings themselves, in their own pixels: on the floor and the wall where it lands, on him where you cut him, on your sword and hand. So the hall and he show the fight you had.
- Claude said "the mess stays" once before, at the start; the user never answered. What's new: now everything there is a drawn picture, so the blood can be part of it instead of something laid on top.
- His blood nearly black: he is a dead body worn by a blade. And red stays for "only dodge".
- Worst thing: a long fight could cover the drawings, and wet spots must not shine white (white = parry).
- Other games: blood that stays is ULTRAKILL's.
- Not measured: what it costs in speed.
- Smaller, after that: explosions and flashes are still squares made by a rule, as the slash was.
**Asked by Claude:** try the blood in the Blade's fight?

**User (2026-12-23):** "ok"
**Built by Claude, in the retro test only (outside the project; F7: blood / no blood, F10 and F8 as before):**
- Blood that stays, painted into the drawings in their own pixels: on the floor and the walls where the drops land (on a wall it runs down), on him where the cut goes through him, on your sword and your hands, a little more with every hit.
- A cut on him is a black slit in dark red flesh, along your swing. A hit when he isn't open leaves only a thin red line and a few drops; a real cut bleeds much more. A shot leaves a hole and sprays out behind him. The last hit bursts out of him both ways.
- The floor that falls takes its blood along. When his hide comes off, the raw meat under it starts clean. A new try starts clean.
- Dark red, nearly black where it's thick (the proposal said nearly black: on this floor that looked like holes in the stone). It never shines, so it can't look like the white glint. His stitches stay black.
- Claude's own, nothing agreed: at most about half of each side of him gets red; from there new cuts only go over old ones, so his pale hide still shows.
**Changed after two reviews:** the drops in the air looked like red bricks, the blood on the floor like black holes, many cuts on his chest like camouflage. His own blade and the hanging bodies were bloody from the start, and dying and trying again didn't clean anything: both fixed. After a very long fight he was red almost all over: his pale hide shows again.
**Checked by Claude in the game:** the fight by a script, all three phases, his death by the sword, 300 staged hits, F7, F8 and F10 put everything back, starting over and trying again start clean, no script errors from it, nothing of the user's saved values or fight records changed. Speed in his hall (one picture, three times each): now 3.7 ms, drawn 2.8 ms, drawn with blood 2.8 ms.
- Not checked: a real fight played by a person; shotgun pellets and explosions on him.
- Worst thing: it's made for this one hall and this one boss. Every other place and enemy would need its own.

**User (2026-12-23), after the blood:** "dude you know what? i think i fucking love this kind of aesthetic we are building. and i think i want the whole game. what do you think?"
**Tried by Claude before answering (test pictures of VERTIGO, in memory only, nothing in the game changed; `vertigo_now_left_retro_right.png` in the shared notes folder):** VERTIGO's houses are drawn by rules, in metres,
so one rule puts nearly all of them in pixels (16 a metre), each keeping its own drawing. Neon lines and shop signs stay sharp.
- The people in the far windows turn to mush at 16 a metre: small drawings need smaller pixels.
- Seven of the city's 60 shaders don't take that rule (among them Arrivals' walls and ceiling, the palace front, steam, light beams).
- Speed there: about 8% slower in this rough try (six spots, 1080p), not faster as in the Blade's hall. Not measured properly.
- Not checked: running through it.
**Claude's answer (nothing agreed):** yes, the whole game. It fits fast and bloody, and one pixel size makes places as different as the neon city and the dark halls look like one game.
- What stays modern everywhere: the light, the shapes, the crosshair and its ring, the signs (the user's own words on the first three, above).
- By rule: VERTIGO's houses, plain stone and metal. Drawn for them: what you look at up close (your arms, the weapons, the bosses, the main walls and floors). New enemies are drawn this way from the start.
- Worst thing: half done looks worse than not done. So place by place, each finished, with a switch.
- Other games: big pixels under modern light is known (ULTRAKILL, Prodeus; from memory). Less common, not looked up: blood and cuts in the drawings' own pixels, exactly where you hit.
- Order: 1. VERTIGO in the test, to run around in. 2. If they love it there too: the look goes into the game for real, the Blade's hall first, then VERTIGO, the weapons, the rest.
**Asked by Claude:** make VERTIGO playable in this look first?
**Tried by Claude (test pictures, in memory only):** this look together with the bent VERTIGO of the places talk. They fit: the pixels bend along with the houses. The look changes only the colours, the bend only the shapes, so either can come first.
Picture: `vertigo_pixels_left_and_bent_right.png` in the shared notes folder. Still wrong with the bend: some signs sink into the walls, and the inside of the Blade's door leans out of its straight frame.

**User (2026-12-23), to the picture of VERTIGO in pixels and bent:** "no bends yet. why did you pick bends? discuss more"
**So: no bends for now.** They came from the places talk, as an answer to the user's "everything looks plain and straight and static".
**Claude's answer (nothing agreed):** those are three things, and bends only change "straight". ULTRAKILL's levels are about as straight as VERTIGO (74% and 76% of the surface, counted in the places talk, not in exactly the same way), so straight alone isn't what makes a place plain.
- "Plain" is what this look can change, if the big empty surfaces get drawings, as the Blade's hall did. The rule alone only turns VERTIGO's own drawings into pixels: its houses have plenty, its street is nearly black and empty in the test pictures.
- "Static": blood that stays is a start (the place shows what you did). The rest belongs to the places talk.
- Claude's pick: no bends; VERTIGO in this look with its street drawn too; then see if it still feels straight.
**Asked by Claude:** is it more the straight shapes, or that there's nothing on them?

**User (2026-12-23), to that answer:** "dude what the fuck does this have to do with what we were talking about? i told you "dude you know what? i think i fucking love this kind of aesthetic we are building. and i think i want the whole game. what do you think?""
**So:** the talk is about this look for the whole game. Bends, straight walls and drawing VERTIGO's street are off the table here: Claude brought them in, not the user.
**Claude's answer (nothing agreed):** yes, the whole game. No more separate tests: put it in the real game with a switch, the Blade's fight first (it's finished and they love it), then the weapons, VERTIGO, the other places and enemies. New enemies made this way from the start.
**Asked by Claude:** start putting it in the real game, with the Blade's fight?

**User (2026-12-23):** "when you say round shapes what do you mean?" **Claude:** the models stay as they are (many polygons), only what is painted on them is in pixels.
**User (2026-12-23):** "do we first need to take any desicions?" **Claude:** only one, whether the old look stays for good once everything is done (Claude's pick: no, or everything has to be made twice). No answer yet; it can wait until the end.
**User (2026-12-23):** "about what stays "smooth" and what doesnt? do you have maybe a different opinion? are there any other stuff we are missing?"
**Looked at by Claude in the test (pictures of an explosion, a parry and the glint, each look):** the explosion is the ugliest thing in it: its glow is a flat orange shape with jagged edges. The parry glint is blocky and its long points are shorter than in the game.
**Claude's opinion (nothing agreed): one rule.** What is painted on a thing is in pixels. Light, and everything you have to react to, is smooth. The user's own choices already fit it: smooth light, sharp crosshair and ring.
- Three things in the test break it: the glow of explosions, flashes and fire (it's light); the white parry glint; enemy shots.
- Tried in pictures: a smooth glow with the hard pieces as they are, and the game's own glint. Both clearly better. Picture: `explosion_test_now_left_smooth_glow_right.png` in the shared notes folder. Enemy shots: not tried.
**Missing until now (Claude's picks, nothing agreed):**
- How things move: smooth, as now. Old games moved in few steps, but here you read an attack from the movement.
- Letters: big words and numbers in pixels, long texts (codex, settings) in normal letters. In the test's font 0 has a line through it, so 100 is hard to read.
- Small drawings get smaller pixels (the people in VERTIGO's windows turned to mush).
- Blood: the enemies talk is building blood for dead bodies in the real game now. It has to become one blood with this look's; told that session.
**Asked by Claude:** is that the rule?

**User (2026-12-23):** "i agree with the glint, but the rest i think i like them with the not smooth style. the remind me me crash bandicoot xD"
**So:** the white parry glint is smooth, exactly as in the game. Explosions, flashes, fire and enemy shots stay as they are in the test, hard edges and all. Claude's rule ("light and everything you react to is smooth") is out.
**Smooth, all of it:** the light on things, the models' shapes, the crosshair and its ring, the parry glint, how things move (as now). **Not smooth:** everything painted, all effects, the sky, the health bar, the menus and their letters (Claude reads "the rest" as the letters too).
**Changed by Claude, in the retro test only:** the glint. Checked: staged and three real ones in the Blade's fight, F10 puts everything back (1,356 things compared, none different), no script errors.
**Asked by Claude:** start putting it in the real game, the Blade's fight first?

**User (2026-12-23), to that question:** "ok but i m not sure yet i like all about the hud yet, because letters and sutff are too big and "clumsy" :/"
**So (as Claude reads it):** yes to the real game, the Blade's fight first. The HUD stays out of it until the user likes it. It starts when the Enemies session has committed its change in the same files.
**Why it was clumsy:** the letters came from an old arcade font (every letter a fat square, 0 with a line through it), and the HUD's blocks were 3 screen pixels big, so small text couldn't be small.
**Changed by Claude, in the retro test only (not seen by the user yet):**
- The HUD's blocks are 2 screen pixels at 1080p (were 3).
- New small letters drawn for this game: narrow, plain 0. A stronger one for the HUD, a thin one for the menus, the death screen and the numbers in the corner.
- The big things (style letter and its word, the sword's speed number, titles) are the game's own letters in pixels, leaning as in the game, about as big as in the game.
- The crosshair and its ring: not touched.
**Checked:** a fight, the sword's number at speed, style lines, the death screen, pause, loadout and settings, starting the fight over; F10 puts everything back (1,360 things compared, none different). Only at 1920x1080. A gun's ammo number wasn't on screen with any gun tried.
Pictures in the shared notes folder: `hud_game_left_before_middle_new_right.png`, `hud_new_whole_screen.png`.
**Asked by Claude:** do the letters fit now?

**User (2026-12-24), to the new letters:** "they are better we can keep for now"
**So:** the new HUD letters stay, for now. The HUD can go into the real game with the rest of the look (Claude's reading of "keep").

**User (2026-12-24):** "lets discuss until the others are done. do you think that the boss, or the enemies lets say, appear pretty plain? do they need some kind of aura or something like that? i dont have something specific in mind, i m just saying random stuff, you can research if wha ti say makes somes sense"
**Looked at (pictures of the Blade in his fight, and of 12 enemy bodies standing still):** still, most of them are full of detail. The Blade is plain for two reasons:
- Whenever his attack is dodge-only, his whole body turns one flat red in the retro test: no face, no ribs, no stitches (in the game now you still see some). That was about 55% of the time in an earlier measurement (somebody circling at 9 m).
- Apart from his limbs almost nothing on him moves: the strips at his waist hang stiff.
**Auras elsewhere:** in ULTRAKILL they mean something (red = enraged, bluish = protected by an Idol; our own notes), and Artorias' dark one comes before his explosion (Dark Souls wiki).
**Claude's answer (nothing agreed): no glowing aura.** Red, white, light blue and purple already mean something here, and a glow round him lies over exactly what you have to read. In the test picture it covers him, and stays behind when he moves.
1. **The red keeps his drawing.** As red as now, but his lines, ribs and stitches stay. Tried in pictures: clearly better.
2. **Each enemy gets one thing of its own that never stops moving,** made of what it's made of. The Blade: long torn strips of his own hide from his back, flying behind him. Tried in pictures: the idea works, the strips are still rough. Worst thing: they could hide his swing, so only on his back.
Pictures in the shared notes folder: `blade_red_now_left_drawn_middle_strips_right.png`, `blade_calm_now_left_aura_middle_strips_right.png`.

**User (2026-12-24), to a picture of the plain grid sky in the test:** "also just to be clear, because i saw this image. do you really think that shaders like these (or similar you know what i mean, like the vertigo sky or whatever) should be smooth or not? honest opinion."
**Claude's opinion (nothing agreed):** not smooth, with their movement smooth. Looked at in VERTIGO: the sky fits the houses better in pixels, but whatever is thinner than one pixel breaks: the red swirls get crumbly, long thin lines turn into stairs, and the dark part of the sky gets hard round edges. So skies need lines at least two pixels thick and softer steps in the dark, not only the pixel rule.
Picture: `vertigo_sky_smooth_left_pixels_right.png`.
**Asked by Claude:** try the red and the strips in the retro test?

**User (2026-12-24):** "Yes, both" (the red that keeps his drawing, and the strips of hide).
**In the retro test now (not in the game):**
- **The red:** when the Blade burns red, his stitches, ribs and lines stay black and his hide is the bright red. In all three phases. The game's own rule and strength are the same.
- **The strips:** five long torn strips of his hide, three from his back and two from his waist: pale outside with stitches, raw meat inside. They fly behind him as he moves and never hang quite still. They're kept behind him, so they don't cover his swing. They burn red with him. In phase 3 they fall off with the rest of his hide and lie on the floor. F6 turns them on and off.
- Cost: under 0.1 ms a frame, no difference seen on the graphics card.
- Worst thing: their raw side is dark red, and red means dodge here. It's much darker and doesn't glow, but it has to be judged in the fight.
Picture in the shared notes folder: `blade_strips_in_the_fight.png`. **Not judged by the user yet.**

**For putting the look in the real game (from the enemies session, 2026-12-24, commit 88589702):**
- The big stains and the drops: `blood_mark.gdshader` and `blood_drop.gdshader`; `at` in them is in metres, so the pixel grid can go on it.
- What someone bleeds has one colour in one place: `DeadBodyLook.blood_color` (per enemy, on its KillLook; so far only Rawhide's, `resources/fx/kills/beast.tres`).
- Cuts on living ones: `Fx.bleed(...)` throws drops that stay where they land, `Fx.blood.pool()` and `.splash()` make the big stains (`docs/boss_kit.md`, "A body that stays").

**User (2026-12-24), to starting it in the real game:** "Start now"
**In the real game now, the Blade's fight only** (what it is and how to use it: `docs/pixel_look.md`):
- His hall, himself, your arms, the sword and the hand cannon are painted. Explosions, flashes, shots and the sky are in pixels. Its HUD and its menus too. The crosshair, its ring and the parry glint are as they were.
- Blood stays where you hit him, on your sword and hands, and on the floor and walls, until the try ends.
- The switch: Lab (F1) > World > Pixel look. Off, it's the old look, in the middle of a fight too. The blood has its own switch and settings there.
- Every other place looks as it did. A place gets the look when its file names what's painted for it.
- Speed: measured on the same fight, not slower than before.
- Tested, looked at in the game, committed (79e6763d), not pushed.
**Not in the game at first:** the red that keeps his drawing, and the strips of hide. The retro test was then the real game with only those two added.

**User (2026-12-24), to the red and the strips in the retro test:** "both in. but to be honest i also like the comic look just so you know"
**In the real game now, both:**
- Their switches: Lab (F1) > World > Pixel look, **Painted Red** and **Strips Of Hide**. With the pixel look off there's neither.
- As they were in the test, with one mistake out: in phase 3 the strips that already lay on the floor still turned red with him. Now only what hangs on him does.
- When he lies open, the strips light up in the same light blue as he does.
- The red follows the Lab's Only Dodge Color and Body Burn Strength, as it always did.
- Speed: both together cost 0.1 ms a frame.
- Where each strip hangs, how long and how wide it is, can be changed in his body's scene in Godot (`docs/pixel_look.md`).
- The retro test has nothing left that the game doesn't have.
**The comic look:** said for information, nothing was asked. It's being tried in a talk of its own.

**Asked by Claude:** VERTIGO next, or the other weapons first?
**User (2026-12-24):** "can you instead do some of the enemies, and the pit?"
**In the real game now: the Pit, with three of its enemies** (picked by Claude: Rawhide, the Headsman, the Family Reunion):
- The Pit is painted anew: giant bones, skulls, hands and claw marks in its walls, slabs and drains in its floor, iron decks, pillars, ragged pools of blood. Its fire, its breath and
  the torn skin hanging in it are in pixels too. It's as dark as it was.
- The three keep their shapes, their colours and how they move. Each is painted by its own, in all its pieces.
- Everybody has their own wounds, where you hit them, and keeps them when they die: burst into pieces, cut in two, or lying there. The Headsman's blade doesn't bleed.
- What comes out of Rawhide's dead body when you go on is painted too: ribs, guts, the inside where you cut.
- The Pit's other eight fights look as they did, the Pit in them too: a fight has the look only when its enemy is painted.
- Same switch: Lab (F1) > World > Pixel look.
- **Speed (2026-12-24, hidden, 1920x1080, circling close and cutting, the two looks by turns):** a frame takes about 3.2 to 3.9 ms, 3.9 to 4.4 ms in the old look; the
  graphics card alone 0.4 to 0.8 ms less than in the old look. The slowest frame as one of them dies: 11 to 17 ms, as in the old look (8 to 15). One run of the Headsman came out
  slower in both looks (5.5 and 5.1 ms; its two slowest frames 17 to 19 ms): the PC was busier then.
- **Not judged by the user yet.**

**User (2026-12-25, said in another session), to which look the game gets:** "we will be using the drawn comic/cartoony art style from now on? we are still experimenting, but for the time being we are going with that style"
**So, for now:**
- No further place, enemy or weapon gets the pixel look. What was next for it (the Pit's other enemies, VERTIGO, the other weapons, the rest) is off.
- What has it stays as it is, with its switch, until the user says: the Blade's fight, and the Pit with Rawhide, the Headsman and the Family Reunion.
- The comic look has its own talk: [art_styles_talk.md](art_styles_talk.md); the comic enemies: `docs/comic_enemies.md`.
- **In the game since 2026-12-25** ("put it in the game"), on from the start. What has the pixel look shows it when the comic is off: Lab (F1) > World > Comic look > Comic Look.
