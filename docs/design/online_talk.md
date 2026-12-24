# The talk about playing online with friends

Their words exactly, oldest first; a later entry overrules an earlier one. What is Claude's is marked as Claude's.

**User (2026-12-23):** "please create a new session in which we will carefully try to fix/improve/adjust/adapt the online. i wanna play with my friends"

**User (2026-12-23), while the first look was going on:** "if we need playit.gg open, you can open it. (also whatever you run please, dont run it on my monitor because i will be playing another game)"

## Where it stands (looked at on 2026-12-23, nothing in the game changed)

Two real games on this PC, with their own tuning, over a pretend internet (40 ms each way), and once through the real playit address. All 10 two-game tests and all 70 online checks pass; they
don't cover fighting a boss together.

**Works, tried in VERTIGO:**
- One hosts, the other presses Join. They see each other run, smoothly.
- Sword cuts and gunshots land on each other and show damage numbers. Dying: "NAME took you out", back after 3.5 seconds somewhere else.
- Party invite, the hook on a friend, the consultant and the leprechauns (the same ones for both).
- Another version of the game is refused, and it says why.
- From outside: joining through the playit address in the build works. There and back took about 190 ms from this PC. A friend's own number: not measured.

**Broken** (the pink ball is fixed since, and for the Blade all of the rest but the leaving: "The Blade together" below):
- **A boss through a door:** the party is asked and gets in, but each player has a boss of their own. The host had cut theirs to 1778 of 1800; the friend's still had 1800 and stood somewhere else.
  Neither can hurt or be hurt by the other's. (scripts/net/README.md says the friend sees nothing of the fight: not so any more.)
- Dying in there is as when alone: each gets their own death screen and tries again alone. The other one is told "stand next to them to bring them back", which can't work.
- When the one who opened the door leaves, the other is thrown out of the fight too.
- The host's enemies' shots also fly on the friend's screen, as plain balls that hurt nobody, from a boss that isn't there.
- The host's own boomerang and bombs show twice on a friend's screen: the real one and a big pink ball.
- Somebody's game crashes: the host sees them standing still for about 32 seconds before they go. When the host's crashes, the friend is back on the menu after about 15.

**What a friend doesn't see, or what is off online:**
- Your sword guard: your figure just stands there.
- Off while online (read in the code): the style meter, the health you rip out of enemies, a boss's own way in, and the scenes between a boss's phases.
- Pausing or the Lab: the game goes on for everyone. You stand still and can be killed (the paused host went from 100 to 48 health).

**Good to know:**
- Everyone needs the very same build, the host too. Hosting from the project doesn't fit a friend's exe unless both are the same commit.
- Only this PC can host: its playit address is built in.
- The host's damage and health numbers count for everyone. The newer healing settings (Every Hit Heals) aren't among them.
- playit was already running (it starts with Windows). Claude didn't start or stop it.

**Not tried:** a real friend on another PC, more than two players, joining again after a crash.

**Claude's proposal for the first step (nothing agreed):** VERTIGO together, because it nearly works already. Fix the pink ball and show the guard, then one new exe for everyone and an evening with one real friend.
That also shows how the real delay feels before the big piece.

**Claude's idea for bosses together, the big piece (nothing agreed):** one boss, run by the game of whoever opened the door. The friend's game shows the same boss doing the same moves, and
each game decides by itself what hits its own player, so parrying and dashing feel as they do alone. Hits from both count on the one health bar.

**Asked:** what first: VERTIGO together (roaming and fighting each other), or the bosses together?
**User:** "i think WE FIRST NEED TO MAKE the how the player looks, based on the new "character" we 've made"

## How a friend looks (2026-12-23)

**Looked up:**
- Today a friend is a plain suit with a helmet, in a colour of their own (`friend_body`, a scene of its own then, moved by `scripts/net/remote_player.gd`; nothing else uses it).
- The new character (`docs/design/player_body.md`) is whole only outside the game, stiff, about 247,000 triangles; today's friend has 8,500. As pieces the game already has his chest, arms, hands,
  legs, boots and coat (made for your own view). Missing as pieces: his head, the high collar, the long strips off his back. He also needs lighter versions.
- How his legs run, jump, dash and slide, and how his coat blows, is already made (`body_legs.gd`, for your own view, switched off).

**Claude's proposal (nothing agreed):** friends see him, whole, moving with what they do; the guard gets its pose with it. Playing alone stays as it is.

**Claude's idea (nothing agreed):** each friend has their own colour where he has red: his eyes, his small lights, the inside of his coat and collar. Two reasons: you see who is who, and red on an
enemy means "only dodge". The sword stays red. Tried in a picture outside the game: him as he is, then blue, green, amber. The worst of it: far away he is thin and black, so the colour is
hard to see from there.

**Asked:** each friend their own colour, or all of them red as he is?
**User:** "yes their own color, but dude please, check how he holds stuff how they are rotateted and stuff... it should make sense..."
**User (while it was being made):** "also remove the 3 bone decor at the back of the sword (in general) and the bones from the top of the hand cannon please, while you do the rest"

**Decided:** friends see the hunter, each in their own colour, and every weapon is held properly.

**Built (2026-12-23):**
- Friends see all of him, in place of the suit with the helmet: he runs any way, crouches, slides, jumps, runs on walls, dashes, climbs, hangs on the rope, punches, drinks, lies down and crawls.
  How it's made: `docs/design/player_body.md`, "How your friends see him".
- Every weapon has places for both hands. Checked for each one in 18 poses: the hands are on it, the wrists bend no further than wrists do,
  no arm goes through his chest, a gun points where he looks. Down on the floor he keeps it in his hand (before, it was gone).
- Your guard is seen now, and a friend sees the same cut you make.
- The colours (Claude's pick): green, sky, yellow, pink, blue, mint, and violet and orange when those are taken. No two friends the same, no red.
- Claude's addition: in VERTIGO's dark the colour hardly showed, so the inside of a friend's coat gives a little light and it shows at the torn ends too. Seen from 28 metres, and from behind.
- What it costs (this PC, VERTIGO, 1600x900): about 0.4 ms a frame for each friend close by, 5.1 ms alone and about 8.4 with eight. Alone: nothing.
- The bones are off the sword and the hand cannon.

**Next, nothing agreed:** what's left from the list above: the pink ball, then bosses together.

## The Blade together (2026-12-23)

**User:** "could i entere the blade portal with my friend?"
**Claude:** you both get in, but each has a Blade of their own. **Asked:** make him one shared boss for you both next?
**User:** "yes BUT if we go in as party, only the one who initiated it will be the boss's enemy. the other one could be there to watch"

**Built:** one Blade, the one of whoever opened the door.
- Your friend stands in the arena with you and sees that same fight: where he is, every swing, his cuts, the marks they leave on the floor and the wall, his health, his phases, his death. About a sixth
  of a second behind you (tried on one PC with a bit of delay put in).
- He never goes for your friend and nothing of his hurts them. Their shots, cuts and hook do nothing to him.
- You die: you try again, and they stay where they are and keep watching. You win or leave: back to VERTIGO, both of you. They can leave by themselves, and you fight on.
- It works the same when your friend opens the door and you watch. If you both go through the door, the first one fights.
- The question at the door says it: "NAME is going in to fight THE BLADE.  Go in and watch?"
- Alone, nothing of it is there.

**How Claude read "watch"** (say if it should be otherwise): in that arena there is no rope between you, you can't hurt each other, and nobody goes down to be brought back. Your friend sees where he is on the ring round the
crosshair, but no attack marks and no white glint: nothing he does is an attack on them.

**Not there yet, for both of you:** what was off online before still is: his way in through the wall, the floor breaking under you and the shedding. The places change at once instead.

**The other bosses:** still one for each player. `friends_watch` in a boss's file in `resources/modes/` makes it like the Blade's; only tried with the Blade.

**Fixed with it:** your own rockets, bombs and boomerang no longer show twice on a friend's screen (the pink ball).

**Not tried:** a real friend on another PC, more than one watching.

## Friends with the third-person moves (2026-12-24)

**User:** "in the "third person" session we are building 3rd person animations and stuff. when they are finished maybe you could use for online"

**Claude's answer:** yes, once those moves are finished and in the main game. A friend is always seen from outside, so it's the same job. Nothing is built yet.

**What Claude found in the code (2026-12-24, that session still working on it):**
- The third-person hunter (`ThirdPersonFigure`) is built on the body friends already have (`WholeBody`), and it's only told what he does, not who plays him. So a friend can be moved by it too, whether you play in first or third person.
- Friends' games don't hear everything it can show. Missing: that he's in a slam, that the hook pulls him along, a second jump, the ledge he climbs, a hit that throws him, which way he turns when he isn't
  looking where he runs. Some of it can be worked out on the friend's side, the rest needs a few more small messages.
- It has no lying down or crawling yet: friends have that, and it has to stay.
- To check then: every weapon in his hands, a friend far away, a bumpy line, and what several friends cost in speed.

**He's finished and in the main game (fb8bb020). What Claude tried (2026-12-24, in pictures, nothing built):** the new figure as a friend, next to how friends look now, in 21 poses, told nearly only what friends' games hear today.
- He works as a friend as he is: in their colour, with the sword, the pistol, the bow and the other guns tried. The biggest difference is in the cuts, the punch, the jump and the hook: friends now stand upright and only the arm moves.
- Already sent: cuts, punches, the dash, blocks, a broken guard, the second jump, where a slam lands. To send as well: that he's in a slam, and that the hook pulls him along (two free places in the message, so it gets no bigger). Hits that throw him: a small message of their own.
- Lying down and crawling have to be added to him.
- Cost: about 0.07 to 0.09 ms more a frame for each friend (runs: 0.13 now, 0.22 new; in cuts: 0.36 now, 0.43 new). Nothing when you play alone.
- Not tried: a real game with two players, far away, a bumpy line.

**Claude asked:** "Give your friends the third-person moves online?"
**User:** "yes of course! doesnt it make sense? we should be smart"
**User (while it was being made):** "(i also have to mention that i am building 3rd person, so i suppose i should be able to play co-op as third person right?)"
**Claude:** yes: third person only changes your own camera. Each of you picks first or third (F5), and your friend sees the same hunter either way.

**Built (2026-12-24):**
- A friend is now the same hunter as you in third person, with the same moves: one set of moves and one set of settings (Lab, Camera & controls > Third person), so what is made better there is better online too.
- New to see on a friend: he runs facing the way he goes and turns to what he aims at, the slam, the pull of the hook, the second jump and the flip off a wall, climbing a ledge, braking, a hit that throws him, a broken guard,
  the red arc of his cuts, the shapes a dash leaves (in his colour). Killed in the air, he falls.
- Added to the hunter: lying down and crawling. You see it on yourself too, in third person.
- A shot at a friend's head is a head hit wherever his head is: running, leaning, on a wall, from behind.
- Alone nothing changes.
- What a friend costs (this PC, each frame, before and after): stands 0.36 and 0.47 ms, runs 0.37 and 0.48, in cuts 0.70 and 0.61, in dashes 0.58 and 0.53, dead 0.31 and 0.5. Found on the way: after his first cut
  the hunter went on looking for the best place for his elbow in every picture. It stops as soon as it has it, with the same result, so your own hunter in third person is cheaper as well.

**Co-op in third person, tried with two games on this PC (both in third, and one of each):** walking beside each other, aiming, shots, cuts, the hook, the dash, going down and crawling all work. Fixed there:
- Going down you knelt as if dead; now you lie there and crawl.
- Your friend sees you look at what's under your crosshair, not where the camera behind you looks.
- The line under the crosshair ("Crawl to a friend...") ran off to the right; it's in the middle.
- Watching a friend's Blade in third person: you, your friend, every cut of his, his phases, his death.
- Not touched, to ask: a friend standing between the camera and you covers you. Enemies go see-through there.
- Not touched: coming into VERTIGO, or out of the same door, you both stand on the very same spot until one of you moves.
- The endless mode with a friend, both in third person: going down, up again with the next wave, both down, another try. Fixed: when it was lost, he got up on his knees to die once more; now he stays lying there. And the end screen
  no longer tells you to bring your friend back (in first person too).
- Not tried: a real friend on another PC.
