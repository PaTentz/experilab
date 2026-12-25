# An endless mode, like ULTRAKILL's Cyber Grind: the talk

Only a talk. Nothing here is agreed unless it says **Decided**, and nothing is built. The user's words are exact; what is Claude's is marked as Claude's. Newest at the end.

## 2026-12-23: opening

**User:** "can you make a new session and talk about how we could have a kind of "cybergrind" option like in ultrakill?"
**User (while Claude was reading):** "i also have ultrakill in my downloads folder, if thathelps you any"

### What Cyber Grind is (looked up)
Sources: `ultrakill/levels.md` part 3, `ultrakill/enemies.md` part 8, the ULTRAKILL wiki's page (wiki.gg), and four sample layouts lying in the user's copy as text (only read; the
game's own 38 are packed in its data and weren't opened).
- One floor of 16 x 16 blocks over a void. Kill the wave, the blocks move to another layout, the next wave comes. It ends when you die. The score is the wave you reached.
- Each new wave gives you all your health and stamina back and makes every weapon ready.
- Each enemy has a price. A wave has points to spend (10 at first, 55 at wave 10, 245 at wave 30), and dearer kinds only come from a certain wave on.
- You can start later: at wave 5, 10, 15... once you've reached twice that.
- A layout is two tables of 16 x 16: how high each block is, and who may appear on it. In the sample "LowCover" the shooters' spots go all round the edge and the close fighters' are in the middle.
  In "Cliffs" and "Pit" the bottom of every hole is jump pads: falling costs you time, it doesn't kill you.
- How long the blocks take to move: not found.

**Why it works (Claude's view):** one rule everybody gets at once, everything you can do is needed at the same time, the place never lets you get used to it, and there's one number to beat.

### What we have, what's missing (checked in the code)
**Have:**
- Waves in a fight, and a breath between them (`FightArena`: `waves`, `wave_gap`), but as a fixed list that ends. In a level: groups that come before the last one is dead (`Encounter`).
- 11 normal enemies that all fight in the same room, the Pit (64 x 64 m, 35 m high). Nearly all die in one or two sword hits.
- About 30 of them at once at 60 fps, with hundreds of shots (`many_at_once_plan.md`).
- Healing by fighting, the style meter, tries and best times for each fight. A new thing to play is one file (`ModeInfo`).
- Since today: solid things that come out of the floor and lift you if you stand there: a pillar, a wall 14 m long, a ledge (`Solid`; plain grey blocks).

**Missing:** waves without an end, prices for enemies, a place that changes between waves, a saved best wave, a place bigger than the Pit.

### Claude's idea (nothing agreed): an empty graveyard, and you fill it
**The place:** a huge round field of black wet earth under a black sky, with high walls round it that you can always use. It's a graveyard without one grave. The ground is starving.
**Between waves:** when the last one is dead, the ground pulls all the bodies under and pushes each one up again as its own grave, as big as a house, right where you killed it. Stand there and it throws
you up. The graves of the wave before sink. Then the next wave climbs out.
- Each kind leaves its own grave. Three examples: Rawhide = its ribcage, you run through it. Headsman = a tower with his axe sticking out, you land on it. Choir = its bell on a pole, you hook it.
- So who you kill, and where, is the place you fight in next. First wave: open field. Later: a forest of bones, because more died.
- When you die you get a grave too. It stands there when you start again, with your best wave on it. That's the score.

**Why:** in Cyber Grind the game builds the place; here you do. Nobody has to make 38 layouts by hand and no two tries are the same. It gives you things to run, land and hook on, so you can stay in the air.
**Worst thing:** the place can come out bad. Kill them all in one corner and there's a heap there and nothing anywhere else. So the walls and the big shape of the place are made by hand and good without any
grave, and graves keep some room between them. Also: in a fast fight most people won't think about where they kill, so it has to be fun without thinking about it.
**What other games already do:** waves with prices and a floor that changes (ULTRAKILL), endless fights (many). Bodies that pile up and that you climb: Maze Slaughter, Battle Bruise, Starship Troopers:
Extermination. Not found in two quick searches: each kill becoming a piece of the next wave's place, with its own shape for each kind. "Not found" isn't "doesn't exist".

### The smallest version (Claude's proposal, nothing agreed)
- In the Pit as it is, with the 11 enemies of today. Waves without an end, bought with prices, at most about 30 at once.
- After each wave the grey pillar, wall and ledge come up where enemies died. No graveyard, no real graves yet.
- The wave you're in on the screen, your best one saved.
- It answers one question: is it fun to fight in a place your own kills made? If not, the waves are still good without it.
- To solve: enemies walk by a map made once as the place starts, so they'd walk into new blocks. It has to be made again between waves (in the recordings it took under a second in VERTIGO).

**As the place to try out new enemies and mixes (Claude's honest view):** a good reason to have it early, for mixes. How different enemies fight together is what the enemies talk says is still missing, and
here you'd see a new mix every minute. Not for the first try of a new enemy: alone in its own arena you see it better. Two warnings: today only the Choir and the Deepmouth throw things and the Witness has a
beam, so mixes are mostly close fighters; and enemies shouldn't be made to suit only this one place.

### What it would need from the other talks (theirs to decide)
- **Enemies:** a price for each; much later, the grave each one leaves.
- **Places:** one big place, wider than the Pit. Not before the hall they're about to start.
- **Online:** together with friends it needs enemies that are the same ones for everybody; today each player has their own. If it should ever be played together: the user's to decide.
- **Graphics:** nothing now.

**Open, for later:** all your health back at each wave as in ULTRAKILL, or only what you win by fighting; starting at a later wave; what it's called; where its door is.

**Asked by Claude:** should your kills build the place, or should it change by itself, as in ULTRAKILL? Claude's pick: your kills.

**User:** "i dont want to talk about how it will look. so its like a roguelike mode?"
**So: no looks in this talk.** The graveyard and what each grave looks like are put aside, not to be brought up until they do. What's left of the idea without them: what you kill becomes something to stand on,
run along or hook in the next wave. The question about it isn't answered.
**Claude's answer:** no. Cyber Grind isn't one, and neither is what Claude proposed: you start every try with the same things and never get stronger, only better. In a roguelike each try gives you different upgrades,
they add up, and you lose them when you die (Hades; Risk of Rain 2, which the user named for its lots of enemies). The one thing they share: no two tries are the same.
**It could become one:** after each wave you pick one of a few upgrades. **Checked:** there are no upgrades in the game yet, only ideas; the user wants to think them through first ("I gotta think them through and carefully", 2026-12-10).
**Claude's pick (nothing agreed):** first without upgrades: it can be tried with what's there, and picking one between waves can be added later without redoing it. Worst thing: without them, it only lasts as long as beating
your own best is fun. Worst thing with them: it takes a lot of upgrades to stay interesting, and a lucky try can win by itself.
**Asked by Claude:** in one try, do you want to get stronger as you go, or stay the same and only play better?

**User (get stronger as you go in one try?):** "No, just play better"
**Decided: no upgrades during a try. You start every try the same and only get further by playing better.**
**What Claude takes from it (nothing agreed):**
- The number to beat is the wave you reached, so a try has to be fair: when you die it was you, not bad luck. So which enemies come in a wave can vary, but how hard wave 10 is can't.
- It fits "your kills build the place": killing them in good spots is one more way to play better, and a bad place is your own doing.
- Worst thing: somebody who is losing gets a bad place on top of it. So what comes up may only ever help you move, never shut you in.
**Asked by Claude (again, now without any looks):** what changes the place between waves: where you killed them, or the game by itself? Claude's pick: where you killed them.

**User (before answering that):** "do we also need some kind of animation for "spawning" enemies?"
**Checked:** yes, it's missing everywhere, not only for this mode. Every normal enemy is there from one moment to the next, complete, and can start on you. That's how the later waves in today's fights and the groups in the
Throat come too. Only the Blade has a way in of its own. A place for it exists (`entrance_move` in `FighterFeel`: a move when it first sees you), but no enemy uses it and it comes after it's already there.
**Their older words (2026-12-16, `enemies_and_bosses_talk.md`):** on enemies putting themselves together out of floating pieces: "i liked all of these. 4, doesnt have to be the ONLY way enemies arrive." Never built. How it looks isn't
for this talk.
**Claude's proposal, only how it works (nothing agreed):**
- First the spot shows that something is coming, then it comes, and only when it's fully there can it hurt you. About a second (first guess, a setting).
- The same timing for every enemy, so you learn it once. How it looks can be different for each.
- Never right on top of you, and a few at a time instead of 30 in one moment. (Groups in levels can already keep away from you and bring in 3 at a time.)
- In this mode: first the place changes, then they come.
- One system for all, so the fights and levels of today get it too.
- Worst thing: a second of waiting for each enemy can slow the fight down; so the next ones start coming while you still fight the last few.
**Open:** can you already hit it while it's coming? **For the enemies talk:** this touches every enemy, so it should be known there.
**Still waiting for an answer:** what changes the place between waves.

**User (what changes the place between waves?):** "The game by itself"
**Decided: the game changes the place by itself between waves.**
**Out with it (Claude's from above):** your kills building the place, the graveyard, the graves, your own grave as the score. The score is the wave you reached.
**Claude's proposal (nothing agreed): layouts in full height.** In Cyber Grind a layout is one height for each block of the floor, so nothing ever hangs over you and there's nothing to go under or through.
Here pieces come out of the floor, the walls and the ceiling: things to go under, land on up high, hook, and run through.
- Why: you want to be in the air and moving as much as possible, and it's the one thing about its floor that ULTRAKILL can't do.
- Each layout is a scene made by hand in Godot, so the user can change them or make new ones. The game picks one, never the same twice in a row. They only change between waves, before the next enemies come.
- Later layouts can have lasers and saws in them (built already, they hurt enemies too).
- Worst thing: good layouts are hard to make and a few get old quickly (ULTRAKILL has 38). So first three, and more only if it's fun.
- **Checked:** pieces that move up and down carry you, the hook holds on to them. Running along a wall while it moves sideways doesn't work, so pieces come in straight and stand still during a wave.
  The map enemies walk by has to be made again after each change (not built; under a second in the recordings).
**The small version now (Claude's proposal, instead of the one above):** one plain big hall, three layouts of plain grey blocks, waves without an end bought with prices from today's 11 enemies, at most about 30 at once,
each coming in with a sign first, the wave on the screen, your best one saved. Nearly only new files; today's fights stay as they are.
**Asked by Claude:** build this small version now?

**User (build this small version now?):** "Build it"
**Built (2026-12-23), as said above:** the hall, three layouts of plain grey blocks, waves bought with prices from today's 11 enemies, at most 30 at once, a sign a second before each comes in, the wave on the screen, your
best one saved. How it works and how to make a layout: [endless_mode.md](../endless_mode.md).
**Claude's own first guesses, all settings or files, nothing agreed:** all your health and dashes back at each wave, as in ULTRAKILL (Lab > Enemies > Endless mode > Full Health Each Wave); the prices and from which wave each enemy
comes; how fast it gets harder; the size of the hall (72 by 72 by 32 metres); you can start at a later wave to try it, as practice that isn't saved.
**Still open:** full health each wave or not; can you hit an enemy while it's still coming (today: no, it isn't there yet); what it's called; where its door is.

**User (2026-12-24):** "we need a portal in vertigo that takes me there (it should work in online too obviously so i can go with my friends as party and kill everything)"
**Built (2026-12-24):**
- The yellow door ENDLESS on VERTIGO's plaza.
- With your party: everyone is asked at the door, and you all fight the same enemies. Each enemy is after one of you at a time, and that one can dodge and parry it without any delay. How it works: [endless_mode.md](../endless_mode.md), "With friends".
**Claude's own first guesses, nothing agreed:** you die = you're down until a friend gets you up or the next wave comes, as the online boss fights had it; all down = over for all; the best wave together is kept apart from your own;
an enemy turns to somebody else who is 8 metres nearer.
**Asked by Claude:** should more enemies come when more of you play? Today it's as many as alone. My pick: yes, or it gets easier with every friend.
**User (2026-12-25):** "Yes, more enemies"
**Built (2026-12-25):** each friend brings as many again as you get alone (two of you: twice as many). How many is Claude's guess: a setting (Lab > Enemies > Endless mode > More For Each Friend). At most 30 alive at once, as before.

## Bigger, and more that moves (2026-12-24)

**User:** "you can make the endless "arena" a bit bigger if needed. with more moving parts" and "maybe make it bigger vertically?"
**Looked up by Claude:** the hall is 72 by 72 metres and 32 high. In the user's nine waves (2026-12-23) they were on the floor or just over it half of the time, over 12 m high about a fifth of it, and once at 30 m,
nearly at the ceiling. The highest thing to stand on is at 20 m. Things only move between waves; during a wave everything stands still.
**Claude's proposal (nothing agreed):** as wide as it is, but 48 m high instead of 32. In each of the three layouts four big lifts keep going up and down during the wave, up to about 35 m: you can stand on them and jump off them.
- Only up and down: running along a wall that moves sideways doesn't work (checked before), going up and down it carries you.
- Worst thing: enemies that walk can't follow you up there, so high up is safe unless enough of them fly or shoot.
**User:** "yes and if more "changing" things are needed, put them"
**Built (2026-12-24):** 48 m high. Four lifts in each layout, up to 26 or 36 m. What Claude put on top of them, one more thing in each: hanging columns that go up and down (crossing), ledges high up that slide out of
the walls and back in (staircase), a big beam that turns under the ceiling (two walls). All that moves is rust-coloured.
**Looked up by Claude:** in wave 9, standing still for 50 seconds, you lose about half as much health on a lift as on the floor. How fast it all moves is Claude's guess: a setting.
**User:** "there should be a bit more white parts changing (maybe some more from the sides, and on the top)?"
**User:** "disable the moving ones for now" and "i dont really need MOVING parts of the arena now. i just need the white changing parts between  waves"
**Built (2026-12-24):** the moving parts are out: a setting brings them back (Lab > Enemies > Endless mode > Parts Move While You Fight). Eight or nine more white blocks in each layout, out of the side walls and down from the ceiling.
**Looked up by Claude:** in the same 50 seconds of wave 9 you lose 730 to 980 health standing on a white floor 22 or 32 m up, 1090 to 1220 on the ground: a little safer up there, no hiding place.

## How it looks (2026-12-25)

**User:** "can you check the "place" that the "talk about new enemies" session is checking the enemies. i want the endless arena to look like that (the bricks and that i mean)"
**Built (2026-12-25):** the hall has that same drawn stone: dark bricks on the walls, slabs on the floor. The parts that change between waves have it too, in a paler stone.
**Claude's own guess:** the paler stone, so you can still tell what changes from the hall itself. With the comic off the hall is as it was.
