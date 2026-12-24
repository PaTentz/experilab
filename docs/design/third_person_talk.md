# Third person: a trial

First person is the game. This is a try beside it, in its own small place, to see how the game would look from behind him. Nothing here is decided.

## The user's words

- 2026-12-24: "i would also like one more session to try and create in a separate place in the project (the will not affect other stuff), how would playing 3rd person would look like"
- 2026-12-24: "when you are done, please revise and improve the animations so that it looks and feels really cool 😉 take as much time needed"
- 2026-12-24: "i turned on ultracode so you may start again if you think its needed"
- 2026-12-24: "so even switched off movemnts are implemented? like wall run?. also, when he run i think he goes too much up and down.. check and fix please"
- 2026-12-24: "can we put this option in general ? to play either 3rd person or first person? or is it too much?" (my answer: not too much, see "Everywhere?". Not decided yet)

## What there is to play

- Lab (F1) > PLAY > "Third person (a trial in a small place)", or `-- --autoplay=third`. F5 goes to first person and back, any time.
- A small place: open floor with pillars and targets, a high wall to kick off, a narrow passage with a low gap, a low roof, a ramp, a tower, four blocks to hook (a lamp under each).
- His settings: Lab > Camera & controls > Third person (a trial).
- What is switched off in the user's numbers is off here too. Switched on in the Lab, he shows it: see "Moves that are switched off".
- Not there yet: the Blade's fight. It comes after running around feels good to them.

## How it works (mine)

- **Your own camera stays at his eyes, and everything goes on hitting from there.** A second camera behind him draws the picture. Each frame his eyes are turned to the spot under the
  crosshair of that picture. So cuts, shots, the hook and parries are the game's own, untouched, and the crosshair tells the truth.
- With a gun in his hand, and something between him and that spot: a small cross on that thing says it gets hit instead. A cut goes through, so a sword has no such cross.
- **The camera** (`third_person_camera.gd`): over his right shoulder, 3.4 m back, up to 0.8 m more when he is very fast. It looks exactly where you look, at once; only where it stands is eased.
  In at once before a wall, out again slowly. It lets a thin pillar go by, goes lower to look under a low gap, and changes shoulder when there's no room. Half of the game's shaking, a fifth of its leaning.
- **Him** (`third_person_figure.gd`): the same body friends see online, moved by poses of his own (`resources/third_person/poses/`, one file per move, open one in Godot and change it).
  Each part of him goes to a pose on a spring of its own: hips first, then chest, then arms and sword, so nothing stops all at once. The online body isn't changed.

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

- `player.gd`: `screen_camera()`, the camera you look through. The ring round the crosshair, the sword's brackets, the hook's dot and the small health bars use it to know what's on the screen. In first person it is your own camera, as before.
- `mantle.gd`: `edge`, where the ledge you climb is. Only read here; climbing itself is as it was.
- `mode_list.tres` and `lab_layout.gd`: its line in PLAY and its settings.
- Everything else is in `scripts/third_person/`, `scenes/third_person/`, `resources/third_person/`, `assets/shaders/third_person/`, `resources/modes/third_person.tres`. To throw it away: those, and the lines above. Tests: `thirdperson`, `thirdbody`.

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
| A cut seen from behind | its arc lies flat to the camera, a thin line. Here its edge stands up a little, so you see it |

## What third person gives, takes and costs (my view)

- **Gives:** you see him. His moves, his coat and the sword become part of the fun, and you see what's beside and behind you without turning.
- **Takes:** speed feels slower for the same numbers, because the floor isn't right under your eyes. Enemies close by are partly behind him. Narrow places push the camera into his back.
- **Costs:** see "Everywhere?".

## Everywhere? (2026-12-24, tried in VERTIGO, the Throat, against the Blade and Rawhide, with the pistol and the rifle, and the code read through)

**My pick: yes, as a choice, first person stays the start.** I said before that places would have to be made wider. That was wrong: measured in VERTIGO, the Throat, the Pit, the Blade's hall, the Vow's chapel and Endless, only 2 to 6% of the spots and directions
leave less than 2 m behind him.

- **Works as it is:** VERTIGO, the Throat, the Pit, the Blade's hall. The Blade's red and his white glint can be read. Cuts, shots, hook and parries go where the crosshair is. All places load one scene (`main.tscn`): it goes in there once.
- **Has to be fixed first:**
  1. An enemy behind you counts as a wall: he pushes the camera into your back. With many enemies it would go in and out all the time.
  2. You see an enemy beside or behind you, you guard, and he hits you anyway: your guard only covers your front, and the ring says nothing about what is on the screen. My pick: the ring also marks what your guard doesn't cover.
  3. Your choice is remembered, and it's in the pause menu and the Lab.
  4. He shows it when his guard takes a blow or breaks, at a perfect parry, and when he is hit. Now he stands there.
- **Then, small ones:** his gun points where he runs instead of at the crosshair, no flash at the barrel, bullets start beside the gun, the pistol's charge doesn't show on it; killed in a jump he lies in the air;
  the camera can see out through a gap in the Throat's wall; what the Consultant says is hidden from that far; coming back out of a door in VERTIGO you look at the back of its window.
- **Stays, always:** speed feels slower than in first person. Every new enemy, weapon and place needs a second look from behind him.

## Still open

- The Blade: red and the glint can be read in pictures. A real fight, played by the user, isn't tried yet.
- His feet don't know steps and ramps: they stand as if the floor were flat, so on a ramp one goes a little into it and the other floats.
- Sliding out from under something low, the camera jumps close to him for a moment (1.8 m) and goes back out.
- On the hook he gets small, and he hangs near the crosshair.
- The yellow sparks of a slide were made for first person: from behind they are square.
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
