# Third person

The game from behind him, as a choice: the game starts in first person, and one switch changes it, everywhere. It began as a trial in a small place of its own (2026-12-24).
Since 2026-12-25 you play Keres (`second_body_talk.md`); the hunter is in the freezer. "He" in here is the hunter, whom this was made with; the camera, the crosshair and the rules are the same for her.

## The user's words

- 2026-12-24: "i would also like one more session to try and create in a separate place in the project (the will not affect other stuff), how would playing 3rd person would look like"
- 2026-12-24: "when you are done, please revise and improve the animations so that it looks and feels really cool 😉 take as much time needed"
- 2026-12-24: "i turned on ultracode so you may start again if you think its needed"
- 2026-12-24: "so even switched off movemnts are implemented? like wall run?. also, when he run i think he goes too much up and down.. check and fix please"
- 2026-12-24: "can we put this option in general ? to play either 3rd person or first person? or is it too much?" (my answer: not too much, as a choice, first person stays the start)
- 2026-12-24: "Yes, build it"
- 2026-12-24: "when you are done, revise, and improve anything you can so that the animations feel smooth and awesome (i dont know if i m describing it correctly)"
- 2026-12-24: "Put it in" (into the main game; in since fb8bb020)

## Where it is

- **F5, any time.** The same switch: pause menu > SCREEN > view, and Lab (F1) > Camera & controls > Third person > Third Person. The last one you changed counts, and it's remembered. The hint line of keys (H) has F5 in it.
- Its other settings are in the same section of the Lab, shown while third person is on.
- Its own small place to run around in is still there: Lab > PLAY > "Third person", or `-- --autoplay=third`. It always starts from behind him, whatever you picked.
- What is switched off in the user's numbers is off here too. Switched on in the Lab, he shows it: see "Moves that are switched off".

## What fights needed (2026-12-24)

- **Enemies are no walls for the camera.** One that gets between it and him goes see-through till it's away (Enemy See Through: all its layers together. Rawhide's hide, ribs and guts used to add up to a wall). In the comic it keeps its drawn look meanwhile (asked 2026-12-26, their answer: "Keep it drawn"): `docs/comic_look.md`, "Enemies you see through".
- **The ring also marks an attack you see but your guard doesn't cover** (beside and behind him). In first person nothing changed.
- **He shows what happens to him:** a hit throws him the way it went, harder the more it took (Flinch); a block, a perfect guard, a broken guard, a cut that's caught or bounces off a wall go into his blade and his body. Killed in the air he falls.
- **Guns:** a gun in both hands points at the crosshair whichever way he runs; Keres carries one for one hand (the hand cannon) down by her side and has it up as she shoots or charges (2026-12-26, `second_body_talk.md`); the flash, the streaks and the shells are his gun's; the pistol's charge shows on it; he lowers one weapon and takes up the next.
- **Doors, words, keys:** a door between the camera and him isn't drawn; what people say can be read from there; what looks at you in VERTIGO (the keys on the office roof, the committee) looks at him, not at the camera.
- **Walls:** held in close by one, the camera also stands less to the side and above, so he stays in the picture. Playing 12 s in five places he was off it for 1 picture in 64 (before: 1 in 30), mostly in the Throat's narrow parts.

## How it works (mine)

- **Your own camera stays at his eyes, and everything goes on hitting from there.** A second camera behind him draws the picture. Each frame his eyes are turned to the spot under the
  crosshair of that picture. So cuts, shots, the hook and parries are the game's own, untouched, and the crosshair tells the truth.
- With a gun in his hand, and something between him and that spot: a small cross on that thing says it gets hit instead. A cut goes through, so a sword has no such cross.
- **The camera** (`third_person_camera.gd`): over his right shoulder, 3.4 m back, up to 0.8 m more when he is very fast. It looks exactly where you look, at once; only where it stands is eased.
  In at once before a wall, out again slowly. It lets a thin pillar go by, goes lower to look under a low gap, and changes shoulder when there's no room. Half of the game's shaking, a fifth of its leaning.
- **Him** (`third_person_figure.gd`): the same body friends see online, moved by poses of his own (`resources/third_person/poses/`, one file per move, open one in Godot and change it).
  Each part of him goes to a pose on a spring of its own: hips first, then chest, then arms and sword, so nothing stops all at once. Friends online are this same figure with the same moves (since 2026-12-24, `docs/design/online_talk.md`), so what is made better here is better there too.

## All of him in every move (2026-12-24, second round: "smooth and awesome")

- **Cuts:** a wide step into each one, hips and shoulders in it; his feet step out of it one after the other. In the air his legs kick against the cut; in a slide he sits up into it.
- **Running:** sideways he leans and turns that way, his knees too. Setting off, and out of a slide, a dash or a slam, he stays low and drives on for a few steps.
- **Slide:** he's thrown back into it, leans into turns, and the floor knocks at his heel, then his hips, then his chest.
- **A hit:** his arms fly open and he goes down in his knees; the small hop of it no longer flicks him into the pose of a fall.
- **Perfect guard:** a pose of its own, there at once, so the moment the game holds still is a picture worth holding. A normal block goes down into his legs.
- **Broken guard:** it tears him open, he folds over with the blade hanging, and pulls himself up. **Killed:** torn open first, then knees, chest, head.
- **Punch:** hips and shoulders go in with the fist, also in a run. When it lands he is all the way in while the game stands still, then goes on through (2026-12-25).
- **Hook:** it whips him off his feet, he rolls along the chain, and his knees come up to land.
- **Slam:** a short wind-up, and he lands bent over the point of his blade.
- **His coat** beats in the wind at one pace. (It was thrown about at every change of speed; mended in the shared coat, in the main game too.)

Not done: the pistol's kick doesn't go through his whole body; he doesn't push himself up on the blade after a slam.

## Moves that are switched off (2026-12-24, each one tried and looked at)

| | on him |
|---|---|
| Wall run | was there: he runs along the wall, feet on it, leaning away from it. With the wall on his left his head was right under the crosshair: there the camera now steps further out |
| Climbing a ledge | had nothing. Now his left hand takes the edge and his legs swing over beside it |
| Double jump | had nothing. Now he turns over once, forward |
| Dash slash | was there |
| Slide sweep | was there |
| Hook strike | a cut on the chain. Tried on a practice target; the big one, on a hooked enemy, isn't tried: there are no enemies here |
| Sword plunge | showed an ordinary cut. Now he comes down blade first |
| Swimming | nothing of its own, and there is no water here |

Found on the way, not switched off:

- Crouched he slid along without moving his legs. Now he walks low.
- After most cuts the blade went back through his body (1 to 7 cm from his spine). Now it goes round in front of him (17 cm or more in three cuts running). At the start of the second cut it spun half round in one frame: now it turns there.
- Landing a slam while looking straight down spun the view round. A turn in the air went on into a slam or a climb. The glowing cracks in the floor were painted on his coat too. All fixed.
- In a cut to the left his left arm lay folded over his back, and his elbow jumped. Now it swings out behind him.
- Falling, his coat blew up over him and hid him. Now it blows back and you see him.
- The arc of a cut in a slide or crouched lay in the floor. Now it's where the blade is.
- Near the top of a wall the view swung aside for a moment. Now it stays over his shoulder.

## What it touches outside its own folders

- `main.tscn` holds it once. `resources/settings/third_person.tres` and `setting_defs.gd`: your pick (a new kind, PICK: it takes the place of the Lab's switch, till you change that one: the last one counts; `settings.gd`, `lab.gd`, `lab_undo.gd`: the Lab's Undo brings your pick back; `setting_row.gd`); `field_of_view.tres` moves its view angle too.
- `player.gd`: `screen_camera()`, the camera you look through. The ring, the sword's brackets, the hook's dot and the small health bars use it to know what's on the screen. `mantle.gd`: `edge`, where the ledge you climb is.
- `threat_ring.gd` (`_open_to`), `sword_guard.gd` (`covers`, `broken_left`), `sword_view.gd` (`action_pose`, `shine_on`), `gun_view.gd`, `gun_bullets.gd`, `fx.gd` and `shot_effects.gd` (where a streak starts), `condition_look.gd` (without names),
  `portal.gd`, `speech_bubble.gd`, `consultant.gd`, `skies.gd`, `key_hints.gd`, two shaders in `assets/shaders/city/`, the Choir's glass (it can go see-through) and one shader global (`camera_to_you`, nothing in first person).
- For the enemies you see through: `screen.gdshaderinc` (`#ifdef ALONE`), `comic_look.gd` (`last_pass`), `comic_world.gd` (every light is on one more drawing layer, and in its list `lights`), `layers.gd` (`SEEN_THROUGH`), `fighter_feel.gd` (`lies_over`).
- Everything else is in `scripts/third_person/`, `scenes/third_person/`, `resources/third_person/`, `assets/shaders/third_person/`, `resources/modes/third_person.tres`. Tests: `thirdchoice`, `thirdfight`, `thirdguns`, `thirdplaces`, `thirdperson`, `thirdbody`.

## What was tried and seen (mine, from pictures and measurements at the user's numbers)

| | how it came out |
|---|---|
| His feet | stay on the floor up to 14 m/s (the user runs at 10); from there they slide |
| Up and down in his run | his head went 20 cm up and down at 60 frames a second, 47 at 144, 78 at 240: each frame added to the last one's. The user plays at 180. Now about 4 cm, the same at any frame rate; more or less of it: Bounce, in his settings |
| How far the camera is | standing 3.6 m, running 4.0, dash and hook about 5 |
| Narrow passage (2.5 m) | running along it fine; turning round in it he's 1.1 m away and see-through |
| Back against a wall, a corner | 0.6 to 1.1 m: you see over him, not him |
| His poses, first try | too stiff and upright. A second look with fresh eyes on every move: deep lunges in the cuts, legs that go against a cut in the air, a new rise and fall, one long line on the hook, a get-up out of the slide, and nothing stands frozen |
| Old moves of the online body | made to be seen from far: from close by he was stiff, sat in the air in a slam and landed like a statue. That's why he has new poses here |
| Smooth moves (the user asked, 2026-12-24) | measured: every part of him, 180 frames a second, how far it jumps in one frame. His elbows jumped 40 to 90 cm in most moves, his feet and knees up to 110 when he turned, slid or stood up. Now mostly 3 to 10, 16 in climbing a ledge. A hit, a block and the start of a cut stay hard |
| Alive moves | a cut held its last pose for a quarter of a second, a jump one pose for half of it. Now a blow carries him past its pose and he flows back out of it; up with one knee, gathered at the top, his legs changed over on the way down; he winds up before a slam; his coat flies out as his hips turn |
| A cut seen from behind | its arc lies flat to the camera, a thin line. Here its edge stands up a little, so you see it |

## What third person gives, takes and costs (my view)

- **Gives:** you see him. His moves, his coat and the sword become part of the fun, and you see what's beside and behind you without turning.
- **Takes:** speed feels slower for the same numbers, because the floor isn't right under your eyes. Enemies close by are partly behind him. Narrow places push the camera into his back.
- **Costs:** every new enemy, weapon and place needs a second look from behind him.

## Before it was built: what was looked at

Tried in VERTIGO, the Throat, against the Blade and Rawhide, with the pistol and the rifle. Measured in VERTIGO, the Throat, the Pit, the Blade's hall, the Vow's chapel and Endless: only 2 to 6% of the spots and directions leave less than 2 m behind him, so no place has to be made
wider. What stays, always: speed feels slower than in first person, and every new enemy, weapon and place needs a second look from behind him.

## Still open

- The Blade: red and the glint can be read in pictures. A real fight, played by the user, isn't tried yet.
- His feet don't know steps and ramps: they stand as if the floor were flat, so on a ramp one goes a little into it and the other floats.
- Sliding out from under something low, the camera jumps close to him for a moment (1.8 m) and goes back out.
- Rip it out (your fist's parry is off in the user's settings): he shows only a punch.
- His lights and the shapes a dash leaves are red, and red means "only dodge". In pictures they don't get mixed up; if they do in a fight, his colour is one setting (Glow).
- On the hook he gets small, and he hangs near the crosshair.
- The pale ring under a double jump (switched off in the user's settings) was made for first person too: from behind it is big and bright.

## Where it comes from

- A talk by John Nesky, who made Journey's camera, about camera mistakes: come in at once before a wall, let thin pillars go by, never lean the camera, don't follow every jump stiffly, the player's own turning always wins
  ([the talk](https://gdcvault.com/play/1020460/50-Camera), [written out](https://habr.com/en/articles/272825)).
- [An article on third-person cameras](https://www.gamedeveloper.com/design/third-person-camera-view-in-games-a-record-of-the-most-common-problems-in-modern-games-solutions-taken-from-new-and-retro-games):
  what's near the camera goes see-through (The Witcher 3); a camera that wobbles as you run makes people sick (Gears of War 4).
- Risk of Rain 2 shoots from the character to the point under the crosshair, and something in between can take the shot ([a modder's page](https://thunderstore.io/c/riskofrain2/p/Goorakh/AttackDirectionFix/)). The aiming here is the same idea.
- Devil May Cry 5: the camera came closer to show the characters more, as long as playing didn't suffer. No numbers were found for it, nor for Bayonetta or Warframe; Sekiro and Bloodborne: players complain about walls and tight places.
- So the distances here are my own, tried at the user's speeds.
- Shapes left behind in a dash, a leaning run and flips off a wall are common in action games. Nothing new there.
