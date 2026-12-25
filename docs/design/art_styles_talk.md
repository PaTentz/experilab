# Other art styles: the talk

It began as trials. One of them, the drawn comic, is the look of the game now: what it is and how to change it is in [comic_look.md](../comic_look.md). The others (black ink, Sin City) and all that made the trials playable are only in the branch `claude/art-styles-2fdce3`, in its `trials/art_styles`: every path below that starts with `trials/` is there. The pixel look has its own talk (`graphics_talk.md`).

**User (2026-12-24):** "hey can we create a new session that will make trials (like the "talk about graphics" session did) and experiment with OTHER graphic art styles?"

**First tried by Claude (rough, in the real game):** black ink, clay, a dark comic, oil paint.

**User (2026-12-24):** "(no clay. it is not needed, replace with something else)"

**User (2026-12-24):** "ink and comic sound interesting. the other 2 replace them"

**Claude then tried:** stained glass and carved stone.

**User (2026-12-24):** "no stained glass and carved stone. maybe something like the sin city movie"

**So the three are:** black ink, the comic, Sin City. Out: clay, oil paint, stained glass, carved stone.

## What a style is here (Claude)
Not a filter over the screen: what surfaces, light, lines, blood, slashes, flashes, the HUD, the hand and the sword all do together. In every one: red = only dodge, a white glint = parry now, the crosshair and its ring are untouched. Blood is darker than the red of an attack.

## The three (Claude's words, written before the user picked one to play)

The pictures, each with today's look beside it (today's = without the new pixels): shared notes folder, `art-styles/`.

### Black ink
- **What it is:** an old book engraving: everything is black, with white lines cut in where the light falls. Only blood and what glows has a colour.
- **Why it fits:** he is a pale drawing on black, and red has the whole screen to itself. In VERTIGO only the neon keeps its colour.
- **Worst thing:** a lot of thin lines. At full speed they may flicker and tire the eyes. Dark floors show little, so where you land is harder to see. (Both worked on since: see "The playable trial".)
- **Who looks like that:** black and white games with drawn lines exist (Return of the Obra Dinn, slow, no fighting). Claude found no fast first-person game that looks engraved.
- **Work:** walls, floors, enemies and weapons get it by themselves, new ones too. See-through effects are redrawn one by one. Every place needs its lights set again.

### Comic
- **What it is:** a dark comic page: flat colours, solid black shadows, a thick black line round everything. (The first version had printed dots at the edge of the shadows. Out: the user doesn't want them on anything, see "The Blade, drawn".)
- **Why it fits:** the easiest to read, and it keeps every colour the game has.
- **Worst thing:** the least new. Borderlands, XIII and Hellboy Web of Wyrd look like that, and VERTIGO is close to it already. The hall is a bit even: one blue all round.
- **Work:** as ink, and each place and enemy also needs its own few colours picked.

### Sin City
- **What it is:** filmed in hard black and white: real light, pure black where it doesn't reach, a white edge of light round whoever stands in front of the dark. Only red has a colour.
- **Why it fits:** the most brutal of the three, and blood and a red attack are the only colour there is.
- **Worst thing:** VERTIGO loses its neon, and with it every colour that says something, other than red. Every place gets the same black and white, so 20+ enemies must differ by shape alone.
- **Who looks like that:** MadWorld is this look (third person, Wii), Betrayer is black, white and red in first person.
- **Work:** the least: effects lose their colour by themselves. Every place needs its lights set again, since light is all there is.

## Speed
The graphics card's time for one frame at 1920x1080 on their PC (60 fps = 16.7 ms), a frozen moment, mean of 240 frames. A whole fight in ink: "The playable trial".

| | now | ink | comic | Sin City |
|---|---|---|---|---|
| the Blade's hall, him close | 4.4 ms | 6.3 ms | 7.4 ms | 4.3 ms |
| VERTIGO, the street | 3.1 ms | 3.1 ms | 3.4 ms | 2.8 ms |
| VERTIGO, high up | 3.7 ms | 3.9 ms | 4.2 ms | 3.5 ms |

The comic here is the first version, with the dots. The hall was measured twice; the other time everything was about a fifth faster, in the same order (3.5 / 4.9 / 5.7 / 3.5).

## Claude's pick
Black ink. It's the only one of the three that is as strong in VERTIGO as in the Blade's hall, and the one the fewest games look like. Sin City is the strongest in the Blade's hall, but it takes the colour out of VERTIGO.
**Asked by Claude:** which one becomes playable (the Blade's fight, phase 1, with a key that switches between today's look and the new one)?

**User (2026-12-24):** "Black ink"

## The playable trial: black ink (2026-12-24, the user hasn't played it yet)
The Blade's fight from phase 1. **F10** switches between ink and the look without it, any time, in the middle of a fight too. It plays with their own tuning and settings (read only) and saves nothing: no tries, no records, no settings.

(It was only in the trial's own branch, `claude/art-styles-2fdce3`; how to start it stands in that branch's version of this page.)

"Without it" = the look without the new pixels: those aren't in this copy.

What Claude changed for moving:
- Lines split in two without a seam when you come closer.
- Lines that cross the screen faster than the eye can follow sink into a dark grey wash; those along the way you go stay sharp. At 15 m/s round the Blade the picture changes about 45% less from one frame to the next than with sharp lines everywhere.
- A floor always has a few lines, however dark it is there.
- The pistol's shot and the swing's trail are cut in ink too. The trail is shorter than in the game, so its black never covers half the view.

Looked at in ink: phases 1 and 2, sword and pistol, red attacks, the parry glint, dying and starting over, the pause menu, the Lab, the key hints. Not looked at: phase 3, the other guns, other enemies' own effects, VERTIGO while moving.

A whole fight (16 seconds in each look, by turns, running round him and cutting, 1920x1080 on their PC, hidden window):

| | without it | ink |
|---|---|---|
| graphics card, a frame | 4.1 ms | 5.5 ms |
| a frame, on average | 6.6 ms (151 fps) | 6.9 ms (146 fps) |
| frames slower than 60 fps | 32 of 2413 | 35 of 2338 |
| the slowest frame | 23 ms | 26 ms |

## After the playable trial
**User (2026-12-24):** "to be honest the ink looks pretty cool, but the comic one is REALLY rad"

**Claude looked at the comic moving (phase 1, sword and pistol, running round him):**
- Strong: the Blade himself, him turning red, the bursts (a real comic explosion), the red slash with its dots.
- Weak: the hall. Floor and walls are the same dark blue with the same dots everywhere, so it looks like wallpaper and the dots say nothing about the light.
- Not drawn yet: the pistol's shot is still a soft white smear.

**Claude's proposal (not built, waiting for the user):** draw the hall like a comic page: big solid black shadows, a few strong pools of coloured light, dots only where light turns into shadow. And draw the pistol's shot.

**User (2026-12-24):** "these are only filters though eh? not drawings? like the retro stuff we did. is that right?"

**Claude's answer:** yes. Nothing in the three styles is drawn: they are rules that redo the surfaces, the light and the effects the game already has. In the retro look the Blade's hall, the Blade, the arms, the sword and the hand cannon have real pictures painted for them. That is also why the comic's hall is weak: nobody chose what is on its walls.

**Claude's proposal now (not built, waiting for the user):** real drawings for the comic, first only the wall and the floor of the Blade's hall, made for the comic: thick ink lines, big black shapes, few flat colours. The comic's rules for light, dots and outlines stay on top. Worst thing: as with the retro look, every place and every enemy then has to be drawn.

## The Blade, drawn
**User (2026-12-24, in the art styles session):** "these are only filters though eh? not drawings?"

**Claude's proposal:** "I'd try it on the Blade alone first, with drawings made by code, and put him next to the one you just saw. Want me to do that?"

**User:** "yes"

**User, while it was being made:** "dont use that holes thing you are using ( idont know how to describe it.)... dont use it on anything please..."
Claude takes that to be the printed dots. They are out of the comic everywhere: him, walls, floor, slashes. The other two styles never had them. Claude's older proposals above that mention dots no longer count.

**What was made (trial only):** ink drawn onto the Blade's body and sword: his stitches with the skin pulled round them, ribs, creases, lines running to the seam of his head, and on the sword a black back, scratches and nicks. Shadow on him is a flat violet with a brushed edge, so black is only the ink. It is drawn by code, not by hand. His shape and his moves are the same.
- **Red (only dodge):** the first try was too dark from afar, the ink ate the red. Now all of him goes flat red far away, and the lines come back when he is close.
- **Phase 3 (his hide comes off):** the bare flesh is the plain comic, not drawn. Made darker, so it isn't taken for the dodge red.
- **Switching with F10, dying and starting over:** work.

A whole fight (16 seconds in each look, by turns, 1920x1080 on their PC, hidden window; measured on another moment than the ink's fight above, so compare only inside this table):

| | without it | comic, the Blade drawn |
|---|---|---|
| graphics card, a frame | 3.0 ms | 4.6 ms |
| a frame, on average | 3.7 ms (270 fps) | 4.9 ms (203 fps) |
| frames slower than 60 fps | 1 of 4312 | 0 of 3248 |
| the slowest frame | 21 ms | 10 ms |

**What Claude finds weak:** from far away he looks almost the same as the comic without drawings; it shows from a few steps on. His back and the inside of his limbs have few lines. The hall and the player's hand and sword are not drawn, and next to him the hall now looks emptier than before.

## The hall, drawn
**Claude's proposal:** "My pick for next is his hall. Next to him it now looks empty: dark blue walls and floor with nothing drawn on them. I'd give it cracks, stone edges and big black shapes, with no dots. The catch is that every place and enemy would need its own drawings like this."

**User (2026-12-24):** "Draw the hall"

**What was made (trial only):** ink drawn onto the floor, the wall and the roof of the Blade's hall, by code. Floor: big stone slabs, each brushed its own way, some sunk with a black side, cracks, broken corners. Wall: tall rock faces with black gaps, cracks and tool marks, and solid black pouring down from the roof. No dots. The stone keeps its own colours (violet floor, blue wall) in a few flat steps of light; a red attack dyes it red, in flat steps too. The hole he takes you down in phase 2 has the same drawing, another side of it.
- **Phase 3 (he drinks the light):** the hall goes black, as in the game. His red is then the brightest thing there is.
- **While running:** lines far away get paler instead of breaking up into bits. The picture still changes about twice as much from one frame to the next as without the look, because there is more on the walls.
- **His red cuts that fly at you:** since the Blade was drawn they had been grey in both comic looks, a mistake of Claude's. They are flat red with a white edge now.

The picture beside the last one: shared notes folder, `art-styles/comic_hall_drawn.png`.

A whole fight (16 seconds in each look, by turns, 1920x1080 on their PC, hidden window; compare only inside this table):

| | without it | comic, the Blade and his hall drawn |
|---|---|---|
| graphics card, a frame | 3.2 ms | 3.8 ms |
| a frame, on average | 3.7 ms (272 fps) | 4.6 ms (216 fps) |
| frames slower than 60 fps | 1 of 4351 | 0 of 3458 |
| the slowest frame | 19 ms | 13 ms |

Looked at: all three phases, the fall between them, the sword, the pistol, his red cuts, the parry glint, blood on the floor, dying and starting over, F10 in the middle of the fight.

**What Claude finds weak:** the player's hand and sword are not drawn, and they are on screen all the time. The pistol's shot is still a soft white smear. The bodies hanging from the roof are only thin pale outlines. His bare flesh in phase 3 is not drawn.

## The hand and the sword, drawn
**Claude asked:** "Should I draw your hand and sword the same way next?"

**User (2026-12-24):** "Draw them"

**What was made (trial only):** ink drawn onto the player's arms, hands and sword, by code, every pose of the hands. Dark blue metal: black in the gaps and along the shadow side of each plate, strokes running out of it, hard pale edges, a few scratches. Wrapped handle, gold bands. No dots.
- **The fire in the sword (Claude's choice, not asked for):** much brighter than in the game, flat tongues from dark ember to orange. In the game's own look it's a dim dark red; thinner than a pixel it came out as dots here, so it is a solid ribbon now. It is orange, not red, so it can't be taken for "only dodge"; it gets nearly white only when the sword is swung.

The picture beside the last one: shared notes folder, `art-styles/comic_hands_drawn.png`.

A whole fight (the same check as for the hall; compare only inside this table):

| | without it | comic, everything above drawn |
|---|---|---|
| graphics card, a frame | 3.4 ms | 3.8 ms |
| a frame, on average | 4.2 ms (238 fps) | 4.5 ms (224 fps) |
| frames slower than 60 fps | 1 of 3813 | 0 of 3577 |
| the slowest frame | 20 ms | 10 ms |

Looked at: held, cutting, guarding, the fist, all three phases, dying and starting over, F10 in the middle of the fight.

**What Claude finds weak:** the pistol is not drawn, only its hand is, and its shot is still a soft white smear. The hanging bodies and his bare flesh in phase 3 are not drawn.

**Found in the game while doing this (not changed):** the sword's blade is built inside out, you see its far side from within. Nobody notices, and it's why the fire inside shows.

## The pixel arena as a comic: a second version of the fight
**User (2026-12-24, while the hand and sword were being drawn):** "after you finish, can you also make another comic version of the boss fight, but with the pixel images? (obviously converted to comic) i liked how the arena looked with the drawn pixel art."

**How Claude took it:** "the pixel images" = the drawn pixel art of the Blade's arena from the "Talk about graphics" session. Said so to the user; no correction so far.

**What was made (trial only, `look=arena`):** that arena drawn again as a comic, not a filter over the pixels. What is in it, where and how big comes from that session's own numbers (its `draw.js`, copied from, not changed): the arches with the crowned sewn figure, the giant swords with the kneeling ones, the bodies hung by their feet, the corded slabs, the stitched band, his sewn face in the middle of the floor, swords laid in the floor all round, plain blocks in the hole he takes you down. Everything else (the Blade, your hand and sword, the blood, the HUD) is the same as in the other comic version.
- **F11 goes from one version to the other in the middle of the fight** (the bare stone hall / the pixel arena), F10 still takes the look off. Under a tenth of a second (36 to 87 ms).
- Claude's choices: black hollow eyes in the face on the floor; strokes run down from them; the steel is teal, the guards are gold.
- Nothing in it looks like "only dodge": every spot keeps its own paint, and only red light turns it red. The dried blood is much darker than the dodge red.

The picture, pixel arena beside comic: shared notes folder, `art-styles/comic_pixel_arena.png`.

A whole fight (compare only inside this table; the computer was busier than for the tables above):

| | without it | comic, the pixel arena |
|---|---|---|
| graphics card, a frame | 3.7 ms | 3.9 ms |
| a frame, on average | 5.5 ms (182 fps) | 5.8 ms (172 fps) |
| frames slower than 60 fps | 2 of 2908 | 0 of 2749 |
| the slowest frame | 23 ms | 12 ms |

Looked at: all three phases and the fall, his red and his white glint, the weapons, running round him, dying and starting over, F10 and F11 in the middle of the fight. While running more goes by on the screen than in the bare stone hall (change from frame to frame 15 against 9); the shapes hold still, nothing flickers.

**What Claude finds weak:** the bodies hanging from the roof are still thin pale outlines and look poor beside the drawn ones on the wall. The pistol's shot and his bare flesh in phase 3, as before.

**User (2026-12-24, said to the "Talk about graphics" session, passed on by it):** "both in. but to be honest i also like the comic look just so you know"

**Claude asked:** which of the two comic halls the user likes better.

**User (2026-12-24):** "i will choose later"

Both stay. Don't ask it again.

## The pistol, its shot, and the rest of the fight, drawn
**User (2026-12-24):** "so what will you do?"

**Claude:** I'd draw the pistol and its shot next. Should I draw the pistol and its shot?

**User (2026-12-24):** "eh yes of course. and not only these. more stuff"

**What Claude took "more stuff" to be:** everything else in this fight that still wasn't drawn.

**What was made (trial only, in both comic halls):**
- **The pistol and the hook:** ink drawn on every piece, as on the hands. The pistol's screen is flat, with nothing over it, so its line stays easy to read. The hook's chain has flat links, a light one and a dark one in turn.
- **The pistol's shot:** a gold and white star with a black edge at the barrel, and a solid streak. They don't fade away see-through any more, they get smaller. The charged shot the same, bigger.
- **The bodies hanging from the roof, and the ones sunk in the wall:** drawn like him, but greyer and duller, so he still stands out. The stain round a sunk body is a dark blot with drips.
- **His bare flesh in phase 3:** dark wine-red muscle with black strokes, the seams and the bone pale. In the dark he is a black shape with a white edge.
- **The strips of hide that come off him, the streams of light he drinks, the cuts of light in the wall, the hole he comes in through:** hard flat shapes with ink round them.
- **The line his flying cut burns in the floor:** red with a white middle, jagged black edges.
- **The light that creeps along his sword before a blow you can parry:** a flat white line with ink round it. When it shows and how it grows is the same.

**Claude's choices:** the light in the pistol and the hook is orange, never red. The flesh is much darker than the dodge red. When he burns red his whole body does, and his black lines stay. Something solid right in front of your face would hide half the screen, so there only the bright edge of his slash stays, and the star of a hit is smaller.

The picture, before beside now: shared notes folder, `art-styles/comic_rest_drawn.png`.

Looked at, on a hidden desktop: every piece from near, all three phases, dying and starting over, F10 and F11 in the middle of the fight.

**Not measured:** the speed with all this in it. The user was playing something else, and that would have made the numbers wrong. Before it, a whole fight ran at 172 fps on average.

**What Claude finds weak:** the stain round a sunk body is big and plain. A red cut that flies right past your face still fills half the screen. The other weapons and the other enemies are not drawn. (All of it done or tried since: next part.)

## The AR, two other enemies, the Pit and VERTIGO
**User (2026-12-24, after hearing what was made and what was still weak):** "GO ON"

**User (2026-12-24, while Claude was working):** "after that you may go on as much as needed, because i will be playing another game, and i will be "occupied""

**What was made (trial only):**
- **The two weak things of before:** the stain round a body in the wall is a splash with drips now, smaller, never over the body. The red cut that flies past your face is torn off short when it's near, so you see past it.
- **The AR:** drawn like the pistol, every piece. Its number is easy to read, the lights in it are orange. The user doesn't carry it now: `with=rifle` at the end of the command puts it in their hands for the trial only.
- **Sparks:** pointed gold shards with ink round them. They were plain yellow and white blocks.
- **When you hit him:** his paint goes white and his lines stay. Before, a grey sheet lay over all of him.
- **The Headsman and the Rawhide:** drawn, every piece: black in the hollows, long strokes the way the muscles run, a line round every bone. They burn red and go white the same way as the Blade.
- **What you cut in two:** the drawing stays on both halves. The cut shows wine flesh with black in it, a pale ring under the skin, bone in the middle. Its edge is gold for a moment, then it cools.
- **When a body is opened up or bursts:** the lumps of flesh wear the enemy's own drawing. Blood is a deeper red than before, further from the red that means "only dodge".
- **The pieces of health that come out of an enemy:** orange like your health bar, pointed, ink round them. They were plain blocks in the red that means "only dodge".
- **The Pit:** only the filter, not drawn. A shadow there is a flat dark blue with black lines in it now. Before, it was solid black and most of the room was gone. The thousands of small black scratches on the rock are gone too: a few long cracks instead, thick and thin like a pen's. The Blade's hall is as dark as it was, on purpose.
- **VERTIGO** (since 2026-12-25 it's drawn, see below)**:** only the filter, no dots. Signs, windows and beams are flat bright colours, black lines round everything.

**Claude's choices, not asked for:** which two enemies, and their paints; the orange of the pieces of health. The Headsman: dead pale brown, bone. The Rawhide's flesh is wine, not red, and coloured light hardly dyes either of them: a torch turned the Rawhide into nearly the red that says "only dodge". In the shade they keep their colour; the Blade doesn't (his phase 3 is dark on purpose).

**Not drawn, on purpose:** the shotgun, the sniper and the rail gun are plain boxes in the game itself, so ink on them would say nothing.

**Any other enemy of flesh can be drawn the same way:** about a minute of the computer's time each, then its paints are chosen and it is looked at.

The pictures, shared notes folder: `art-styles/comic_ar_enemies.png` (before beside now), `art-styles/comic_deaths.png`, `art-styles/comic_vertigo.png`.

Looked at, on a hidden desktop: both enemies from near and far, burning red, hit, cut in two, opened, burst; the AR held, firing and hot; all three phases of the Blade, dying and starting over, F10 and F11 in the middle of the fight.

**Not measured:** the speed. The user was playing something else.

**What Claude finds weak:** the Pit and VERTIGO have no drawings of their own, only the filter: beside an enemy that is drawn it shows (both are drawn since). Seen only on pictures, not in a long fight. The first start in VERTIGO can take up to a minute, after that about 5 seconds.

## The other enemies drawn too (2026-12-24)
The user, after "Should I draw the other enemies the same way as these two?": "go on"

**Drawn in ink (Claude's choices, trial only):** the Family Reunion, the Undertaker, the Deepmouth and what crawls out of it, the Hide, the Witness, the Knock, the Choir, the Bride and the Groom. Each material has its own way of drawing: stone, eel, skin, brass, wood, glass, wax, cloth. The Hasp and the Winch are plain boxes in the game itself, so they stay as they are.
- Only dodge: the whole body goes red, also what bends, glass and cloth.
- No small dots: closed cloth instead of a net of holes, a few pointed stars behind the Knock's door instead of a sky of dots.
- The Witness's gaze and what it burns on the floor are orange, in flat bands.

**Looked at in the game:** each one near, red, hit and killed by the sword. After it the Blade's phases 2 and 3 and F10 still work.

The Bride on her own as well: red and hit are right.

**Not looked at:** any of them in a real, long fight.

**User, about the wedding fight (the Vow):** "to be honest i dont really care about the vow fight. i ll probably delete it later"
So no more work on it here. Its wax guests are drawn too, seen only from the floor.

**What Claude finds weak:** the Pit has only the filter, no drawings of its own, and most of these enemies stand in it. (Drawn since: the next part.)

**Speed with everything drawn** (16 seconds in each look, by turns, 1920x1080 on their PC, hidden window; the second of two runs, which agree within a tenth on the graphics card's time):

| | graphics card, a frame: without it | in the comic | fps in the comic | frames slower than 60 fps |
|---|---|---|---|---|
| the Blade | 3.3 ms | 3.8 ms | 215 | 0 of 3442 |
| the Witness (the Pit) | 4.2 ms | 9.3 ms | 104 | 10 of 1662 |
| the Deepmouth (the Pit) | 4.2 ms | 7.6 ms | 122 | 7 of 1954 |

Other sessions' tests ran on the processor meanwhile, so the fps and the slow frames are probably a little better than this. In the Pit the comic takes about twice the graphics card's time; why: the next part.

## The Pit drawn, and you from behind (2026-12-24)
The user, after "Should I draw the Pit next, and find why it costs more there?": "Draw the Pit"
Then, while it was being drawn: "(when you are done, i think we also need to do the player next, because i am making 3rd person experiment too)"

**The Pit, drawn in ink (Claude's choices, trial only):** rock, pillars, floor, iron and the flesh of the throat, each a sheet of its own. Strokes gather where the rock goes into a corner; torches and lamps keep their colours. Far walls are simpler than near ones, so it moves less in your eye and an enemy stands out.
- Not red any more: the skin over the way up (it came out as bright as an attack you can only dodge); red lamps dye the stone less.

**Why the Pit cost more in the comic:** its cracks were worked out anew for every pixel in every frame. Now they are drawn once, on a sheet. (Read in the code; the speed below fits it. The main game was brought in between the two measurements too.)

**Third person is in the trial now** (the main game was brought into this branch): F5 as in the game, `view=behind` starts there. The pixel look goes off while the comic is on; F10 goes from one to the other.

**You from behind, drawn in ink (Claude's choices, trial only):** plates, suit, boots with their laces, the coat with folds and its torn ends (without the small holes it has in the game). The inside of the coat is dark wine and the small lights are orange, dull from far: bright red stays for "only dodge".
- A cut's arc is a drawn blade shape, orange with a pale edge. What a dash leaves behind is dark ink shapes; in the game they are red.
- The floor has fewer strokes than the walls: from behind you it fills half the screen, and it looked like a zebra.

**Looked at in the game:** the Pit with the Headsman, Rawhide and the Deepmouth. You from behind against the Headsman and the Blade: standing, running, dash, slide, slam, jump, cut, guard, hook; dying and starting over; F10 and F5 by turns.

**Not looked at:** a real, long fight from behind; wall run, climbing and the other weapons from behind; the other enemies in the drawn Pit; your friends online (the same body, always in these colours, not their own).

**What Claude finds weak:** when you run, the drawn Pit changes about twice as much from one picture to the next as the game does (8.1 against 4.2; the filter alone 5.2). The same drawing comes again every 8 to 16 metres. Pools of blood and lamps in the Pit are still only the filter. In the Blade's dark hall you are almost a black shape with a pale line round it.

**Speed** (16 seconds in each look, by turns, 1920x1080 on their PC, hidden window):

| | graphics card, a frame: without it | in the comic | fps in the comic | frames slower than 60 fps |
|---|---|---|---|---|
| the Witness (the Pit) | 5.4 ms | 6.5 ms | 132 | 16 of 2120 |
| the Deepmouth (the Pit) | 5.1 ms | 6.0 ms | 124 | 4 of 1983 |
| the Blade | 5.7 ms | 6.4 ms | 101 | 9 of 1617 |
| the Witness, from behind | 6.8 ms | 7.1 ms | 93 | 36 of 1486 |
| the Blade, from behind | 5.6 ms | 6.0 ms | 112 | 2 of 1799 |

Before it was drawn, the comic cost 5.1 ms more than the game with the Witness and 3.4 ms more with the Deepmouth; now 1.1 and 0.9. Other sessions' games and tests ran all the time, on the graphics card too: compare the two looks of one line, not these numbers with the table above. The slow frames are not measured in quiet.

## VERTIGO drawn (2026-12-25)
The user, after "Should I draw VERTIGO next?": "Draw VERTIGO"

**What was wrong with only the filter:** lit windows went dark, the paint went grey, the street was nearly black, and what is painted on a wall had no black line round it.

**How it's drawn (Claude's choices, trial only):**
- **Every building keeps its own picture**, its jokes and its signs. The paint is a few flat steps, in richer colours; windows, signs and neon are always lit.
- **A black line goes round everything that's painted on a wall** too, not only round the building.
- **Pen strokes lie on it,** a sheet for each kind: wall, stone, iron, wood, flesh, cloth, leaves, grass. More of them at the foot of a wall, along its corners and on the side away from the moon; hardly any on a face or a sign; none far away.
- **The street:** each stone has its own dark side, and what the puddles mirror is flat shapes.
- **The sky:** big flat clouds of ink with an edge, dark red; the moon and the light round it in steps. Light beams, air columns and steam are flat shapes too.
- Red paint (the dentist's house) is wine now: bright red stays for "only dodge". The mint edges and the purple of what you can hook are as bright as before: ink never lies on what shines, only beside it.
- **In the shade a thing keeps its own colour.** The sky's green light turned yellow into green and a red tie into black.
- **The park** is drawn too: grass, leaves, wood, stone, and the pond as flat blue water with pale rings.

**Looked at, all on a hidden desktop (the user was playing something else):** the start, the southwest corner, up high, the terraces, the lava spa, the offices, the dig, the tall towers, the spire, the sewer, the dentist, the Soul Club, the park with its pond, the Consultant. You from behind there: standing, running, dash, slide, jump, cut, hook, slam. F10 and F5 by turns.

**Not looked at:** the moon itself (it stands somewhere else on every visit) and the steam from close by; the inside of most offices, of the arcade and of the spire; being under water in the pond; wall runs and climbing from behind.

**What Claude finds weak:**
- When you run, the picture changes about twice as much from one frame to the next as in the game (12.8 to 16.6 against 6.3 to 8.8), like in the drawn Pit.
- Small people far away (the leprechauns) are more line than face.
- The front of the Soul Club and its mirror in the puddles are a strong pinkish red. No enemies are there now; it has to be looked at again when there are.
- The first start takes one to two minutes: every surface is prepared once. After that 5 to 7 seconds. F10 there: about half a second.

The pictures, shared notes folder: `art-styles/vertigo_drawn.png` (the game left, the comic right), `art-styles/vertigo_from_behind.png`.

**Speed (2026-12-25, 1920x1080, their PC, nothing else running, the park's three examples in it, before the grass):** running through the park, down the street and up high: 199, 175 and 166 frames a second in the comic look, 206, 193 and 180 in the game's own. No frame of the comic's took longer than 12 ms.

### The park and its people (2026-12-25)
The user, after seeing it: "DUDE, first of all the park needs to be remade. it looks really "childish" made" and "and the npcs"

**Seen (Claude):** it's the shapes, in the game as well as in the comic. Trees are balls on a stick, benches are boxes, a leprechaun is put together from balls and tubes, the Consultant from boxes. The rest of the city has drawn or modelled things.

**Claude's proposal, nothing agreed:** the same park, with everything where it is (paths, what you can stand on and hook, names, lines, jokes, the bright green and the rainbow), but made like a real old park: crooked trees with bark, roots and holes in the crown, benches and lamps of cast iron, worn stone. The leprechauns as real, ugly old men, knee-high: wrinkles, bad teeth, hairy ears, worn coats. The Consultant as a real salesman in a cheap suit. First three examples in the trial (one tree with a bench, one leprechaun, the Consultant), then the rest.

The user: "Make them"

While they were being made, the user: "is it possible that we made the leprechauns, a bit more like "jungle" people? or something like that? i had them in mind to be just a bit more primitive" and "(not only old, some could be young too)"

And about the Consultant: "(when you have time, recheck the consultant, because his hands seem to have more limbs than normal or something)", "(i meant his arms, not hands)"

**Made (2026-12-25), in the trial only, the game's files untouched. Not judged by the user yet:**
- An old tree and a cast iron bench, where Tree10 and Bench12 stand. What's solid stays the game's: you stand on it and hook it as before.
- Two leprechauns: Lorcan, old and bald, with a pelt, a wreath and a stick; Dermot, a grown man in his twenties, with wild hair, a crown of sticks and a cape of leaves. Both do all that the game's do: walk, sit, lie, dance, fish, hold on to your legs. They stand by the bench now, not at their own spots.
- The Consultant, a real man in a cheap striped suit, with one sleeve per arm that bends at one elbow, and all his acts. In the game his push-ups sink him through the floor, which you see from behind; here he really does them, and his head still comes up over the desk. His booth (desk, posts, sign) was plain boxes beside him, so it's remade too, in the same sizes.
- All of it in the comic look and in the normal one (F10).

**Checked:** both looks, both views (F5), starting over, all their movements. Running past the new tree flickers about as much as past the old one (comic 15 to 23 against 15 to 23, normal 6 to 10 against 6 to 9).

The user, after seeing the three: "dude also wtf are these "cones" the green sides of the park. remove them. we should have something like grass in the park? foliage? i dont know"

**Made (2026-12-25), in the trial only:** the cones were the game's grass (2200 small green cones, the `Grass` in `park.tscn`). They're out of the whole park, and real grass is there: bent blades in clumps all over the lawn and the hill, longer along the paths, the pond and the hedges, clover in patches, ferns by the trees and the hedges. It moves a little in the wind. It's below a leprechaun's hips, so it hides nobody, and you can't bump into it. It gets shorter with the distance and ends at 38 m, where the lawn has the same colour. In the comic look it's flat greens without ink (with a black line round each blade it was only a tangle), and the black tufts that were drawn on the ground there are gone.

**Checked:** both looks, starting over, the hill, the pond, the paths' edges. Running through it changes the picture no more than with the cones (comic 15 to 20 against 15 to 22, normal 8 to 10 against 9 to 11).

**Speed:** running through the park, 157 frames a second in the comic look and 174 in the game's own, with the grass and the three examples. Without them, right after: 166 and 178.

The user, asked if this is the grass they want: "yeah its ok for now"

**Not done:** there is only one new tree; a park full of them costs more. Everything else in the park is as it was. The city takes about a second longer to load, because the grass is planted then; in the game it would be saved ready-made.

Asked about the ball trees, the box benches, the lollipop flowers and the other leprechauns, the user: "go on touch them. i wanna mention that i would like the foliage, to be affected by weather effects (like wind for example)". While it was being made: "i hope you are optimally building these and smartly ;)"

**Made (2026-12-25), in the trial only, the game's files untouched:**
- **All of the park is new now**, and everything stands where it stood. What's solid is still the game's: you stand on it, hook it and bump into it as before. Names, lines and jokes are the same.
- **Growing:** 40 trees (five models, each turned, stretched and toned a little), the hedges, and poppies, daisies and foxgloves instead of the lollipops.
- **Built:** the benches, the lamps, the fences (now and then a board leans or is gone), the statue, the fountain (drops instead of balls), the gazebo, the pond's stones and lily pads, the swings, the picnics, the sign; the ducks and the pigeons too.
- **All 18 leprechauns are wild men**, old and young, each at his own spot again. Eight heads and four bodies, mixed, with their own hair, skin and height. What each wears comes mostly from what the game gave him: a crown (of bones now), flowers, somebody's crushed top hat, a bald head (now painted blue, or moss with mushrooms), a stick. New and Claude's: a fur cap with antlers, the blue paint, the moss, a fishing rod long enough to reach the water.
- **Wind:** one wind moves everything that grows: grass, flowers, leaves, hedges; gusts roll across the lawn. The game itself has no wind and no rain. The trial's wind follows the sky: a breeze that comes and goes, stronger in an aurora storm, a storm in a lightning storm. F9 changes it by hand.

**Built so it stays fast:** from 23 m a tree has a third of its leaves, but bigger ones, from 42 m an eighth. All fence boards of one kind are drawn in one go, and so are the pond's stones.

**Speed:** running through it, at least 123 frames a second in the comic look and 135 in the normal one, measured twice while other sessions' games and tests were running. Not measured alone, and not in a storm (other sessions were always running something). Before all this, alone: 157 and 174.

**Checked:** both looks, starting over, F9, all the movements of two of the new leprechauns, the wind with time running and in a lightning storm. Running through the park changes the comic picture as much as before (19 to 23), the normal one more than the game's own park does (11 to 16 against 6 to 10).

**Dots, found and gone (comic):** along the edges of all shadows in VERTIGO (the sun's blur is grain: in the comic it's off), between the gazebo's boards, in a row on the path round the statue. The picnic blanket's red was too near to "dodge", it's a dark wine now.

The user: "do you feel like the leprechauns dont feel too cartoony?", then "i mean comicy?". Claude began to give them flatter colours and bolder lines in the comic look; the user: "its ok for now you can leave them as they were". So they are as they were.

**Weak (Claude):** in the comic look the leprechauns are shaded finer than what's around them. In the shade (the gazebo) they are very dark in the normal look. The statue is nearly black there from afar.

The pictures, shared notes folder: `art-styles/park_comic.png`, `art-styles/park_normal.png`, `art-styles/leprechauns.png`.

## The drawn comic is the look for now (2026-12-25)
**User (2026-12-25, said to the "Godot project architecture review" session, passed on by it):** "we will be using the drawn comic/cartoony art style from now on? we are still experimenting, but for the time being we are going with that style"

**User (2026-12-25):** "put it in the game"

**So it's in the game (how: Claude):**
- The comic with everything drawn in the trial, the new park, its people and the Consultant.
- It's on from the start. Off: Lab (F1) > World > Comic look > **Comic Look**. The game is then as it was, the pixel look too.
- Both comic halls are in, the user hasn't picked one yet: **Drawn Arena**, right under it.
- The park's own switch: Lab > World > The park > **New Park**, for both looks. Under it **Park Wind**.
- New on the way in: chains are drawn; who burns away burns in his own drawing; a dash's shapes are see-through again behind you; the hook's rings keep their purple light in fights too; your swing isn't cut off by a wall you stand at.
- **What the pixel look has and the comic doesn't (yet):** the Blade's strips of hide.
- Black ink and Sin City stayed out.

Talk lines, speech bubbles, answers and the E prompt are made in the comic look by the session "Improve talking and interacting". The bodies and the park stay here.

## Blood that stays, and punches (2026-12-25)
Claude asked if the lasting blood and wounds should be drawn for the comic too. **User:** "Draw them"

**User:** "and punches eh? ;)", "the puches should feel more powerful and splattery", "and the animation too", and when they saw it: "see? now they feel more satisfying! that's how hit's should feel HEHE :D"

**What's in (how: Claude):**
- Wounds where you hit: cuts, holes, a fist's dent; blood runs out of them. On you, your hand and your sword too. How to: [comic_look.md](../comic_look.md#blood-that-stays).
- A punch: a drawn splash bursts out round your fist, many thick drops fly all round. The game stands still for 0.1 s (was 0.07), the view shakes more, their body is thrown further back and shakes while it's frozen.
- Its swing: the fist goes on through them, across your view, and comes back low. From behind: he is all the way in while the game stands still (before, he only started after it), and turns on through it.
- As before: its damage, how far it shoves, when it hits and parries.

**User (2026-12-25), asked whether sword cuts should get a burst of blood of their own too:** "Yes, sword too"
- In: every cut that lands throws one long drawn spray along the way the blade went, longer for a harder cut and a kill. Damage and timing as before.

**User:** "i 'll have you know also, that possibly there could be enemies that would have different colored "blood". because some may not even have blood. they could be blobs, or robots, or whatever. i dont know if i m describing it correctly" "i m telling you because i dont know what the optimal way of doing these would be"
- In (how: Claude): one colour for each enemy, in the file that says how it bleeds; everything takes it from there, alive and dead, or it has none. Today's all bleed the red they had.

**User (2026-12-25), asked whether Big Mouth should bleed purple:** "Yes, purple"
- In: all its blood is purple, alive and dead (before, only the big drops of a dead one were).

## Dark places (2026-12-25)
**User:** "(also i have to mention that some places like the pit, the boss arena, and maybe some other, with the comic style have become more "bright". maybe its the colors. they need to darken? i dont know. maybe i am not describing it correctly)"

Measured: they were right. The shadows had been filled with a pale blue (the Pit nearly twice as bright as without the comic, VERTIGO's black streets grey). Shown the Pit and the arena three ways. **User:** "Yes, darker"
- In: the Pit (all its fights), the Blade's two halls, the Throat and VERTIGO's streets are as dark as without the comic. What shines, the hook rings and the mint edges are as bright as before, red and blood too. Where the numbers are: [comic_look.md](../comic_look.md#draw-something-again).
- THE NEW ONES' hall and the endless hall weren't brighter: as they were.
- Small checks where the pen's strokes crossed on the Pit's round pillars are gone.

**User (2026-12-25), when Claude started on the old practice box's colours:** "come on dude, in these practice, stuff, that are old, you dont need to spend time i think..."


## How thick the black line is (2026-12-25)
**User:** "is there a setting of how much "edge" ink i want? (i dont know if i m saying it correctly)". Shown the picture with a thin, a normal and a double line, asked whether to add a setting for it. **User:** "yes that's what i meant. but they should be specific and should be categorized. i dont want for example the same "ink" setting that i have for the houses, to be the same as my character, or i dont want the projectiles to have the same ink outline as the enemies. these we re just examples, i hope you understand what i mean" "does that make sense? or it sounds completely illogical?" "we should work smart and "group" some stuff ;)"
- In: four sliders, Lab > World > Comic look: you and your weapons, enemies, what flies, places. All at 1 = as it was. Who is in which: [comic_look.md](../comic_look.md#how-thick-the-black-line-is).

## Not known yet
- Whether ink is comfortable to look at for a long fight: only playing it tells.
- Sin City hasn't been looked at while moving, and only with the sword.
- Which of the two comic halls the user likes better (they choose later).
- How it feels to play for a long time.

## How the trial worked
In the branch `claude/art-styles-2fdce3`, at the end of its own version of this page: how to play the other styles, take the pictures, measure. For the game: [comic_look.md](../comic_look.md).
