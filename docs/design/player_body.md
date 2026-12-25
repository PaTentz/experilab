# The player's body: the hunter

Since 2026-12-25 the main character is Keres (`second_body_talk.md`: her words, her looks, her arms). The hunter is in the freezer since the same day (the user: "also lets put the hunter in the freezer, i wont be playing him for the time being"): all of him is kept and the tests still run him, but there's no Who in the Lab. To have him back: `HUNTER_FROZEN := false` in `scripts/player/body/player_body.gd`. What's under "What you see of yourself" is true for both, but for the legs, which are only his.

**User:** "i would like the player to feel like the player has a body", with a picture: a thin dark hunter, a mask with red slit eyes, blades swept back off the head, a
high pointed collar, a huge torn black coat, red inside, thin mechanical arms and legs, a red sword low, a gun raised, the moon behind.
**User (2026-12-19), after seeing the model:** "its ok. alright he looks kinda good we can keep him (for the time being)".

How he got there, in the user's words:
- "he appears to be "fast" and relentless, not heavy" (a heavy armored knight was thrown away).
- Boots: "punk boots or something", then "boots with laces that are not tied". "the soles are too big, and the front is too rounded", then "Even squarer", and not "a crocodile
  head": a tall toe, not a long flat one.
- "we should change the details that make him look victorian (like golden stuff and such) and imagine something maybe more techy or cyber punk": no gold, gears or chains;
  dark cold metal, cables, clips, thin red lights.

- The weapon is in his right hand, the hook in his left, as in the game ("on the right hand the weapons, and on the left hand the grappler obvioiusly, as it is in the game").
- No blades on his knees: from above they covered his boots ("wtf are these on the boots?").

**Where he is:** the whole body is in `tools/bodies/player/` (Godot skips that folder, so it isn't in the game or in an exe). `looks_running.jpg` and `looks_front_side_back.jpg` there are
how he looked when the user said to keep him. `bash tools/bodies/player/look.sh <folder>` makes him and takes new pictures. The pose table at the top of `player.js` is how he stands.

**What he isn't yet:** he has no bones, each pose is built on its own (about 250,000 triangles, the coat is stiff). To move in the game he needs one rest pose, bones and lighter
versions. 

## How your friends see him (online, 2026-12-23)

**User:** "i think WE FIRST NEED TO MAKE the how the player looks, based on the new "character" we 've made", then "yes their own color, but dude please, check how he holds stuff how they are
rotateted and stuff... it should make sense..."

- Since 2026-12-24 a friend moves as you do in third person, the same figure and the same moves: `docs/design/third_person_talk.md`, "How it works"; what was built for it: `docs/design/online_talk.md`, at the end.
- All of him, with bones: `scenes/player/body/whole_body.tscn`; what he holds and his hands on it: `scripts/player/body/whole_body.gd`. Up close 156,000
  triangles, further away down to a few hundred. `bash tools/bodies/player/whole.sh <folder>` makes his mesh anew.
- Each friend's own colour is where he has red: eyes, small lights, the inside of the coat and collar. The sword stays red. Never red: red is "only dodge".
- In VERTIGO's dark he was a black shape and his lights burnt out to white, so the inside of a friend's coat gives a little light of its own and it shows at the torn ends, from behind too
  (`inside_glow`, `edge_glow`, `eye_glow`, `light_glow` in `whole_body.tscn`; your own coat has none of it). Look at it in the game's own light, not in a studio. More, and he looks neon.
- Holding: a weapon is put where that kind of weapon is carried (`resources/player/carry/`), both hands close on the marks in its own scene, and each elbow goes where the wrist stays
  within what a wrist does, hangs low when it can and never goes through his chest. A hand sits a little turned on a gun's grip, as hands do. The `friendbody` test tries every weapon in every pose;
  numbers don't show everything, so look at pictures from all four sides too (that's how the elbows through his chest were found).
- The sword trails behind him at rest, in the backhand grip; a cut follows the same path as yours; the guard comes up in front of his face, held as Guard Animation says.
- The hook's launcher is in his left hand while the hook is out, and gone when it's back (the user, 2026-12-25; before, he carried it all the time). Down on the floor he keeps his weapon in his right hand, flat on the ground.

## What you see of yourself (first person)

**User (2026-12-19):** "now the next thing i want you to do carefully. is put stuff from him that are needed in the FPS view. you may check what other games do (the hand that holds
the weapons, the left hand, maybe feet? i dont know.. )"

- The right arm holds the sword and the pistol. The left arm punches, tears the heart out and holds the hook's launcher while the hook is out; the rest of the time it's off the screen.
- The sword is held in a reverse grip: thumb at the end of the handle, the blade out by the little finger, trailing behind (the user, 2026-12-19, with a picture: "i also want a setting to
  change the hand grip for the sword. because the way i had imagined it is that you hold it that way"). Lab > Weapons > Sword > In your hands > Hand Grip: reverse / normal.
- **A try, not decided (2026-12-22): the spinning guard.** The user: "the hand now turns anticlowise (which makes no sense based on how he holds the sword)", "the hand turning clockwise , leaving the sword with its
  clowise momentum, and he grabs it again (normally now, not backhand", "the sword now is straight (kinda like how ghostrunner holds the sword". It stood upright at first: wrong. The user's drawing: across, just under the crosshair, tip on the left and a little higher; and the blade not twisted on its length ("you fucking rotated it also"). "i might not like it and just throw it away". Lab > Weapons > Sword > Guard > Guard Animation:
  turn (as before, how it starts) / spin. Letting go of the guard plays it backwards (2026-12-22: "it should be somehow, the way it came to the guard backwards. isnt that simpler?"). `scripts/weapons/sword/guard_spin.gd`, it ends where the other guard does, the open hand `hand_open_r.res`. To throw it away: those, and `guard_look` in `sword.gd` and `blade_stats.gd`.
- **No legs (the user, 2026-12-19, after hearing that ULTRAKILL and DOOM Eternal don't show them: "no i think we will not show either").** Legs and Legs In Slide start off, the
  switches stay in the Lab; what's below about his legs is how they look when they're on.
- Legs and boots: when you look down, and out in front of you in a slide. They run, jump, dash, slam and crouch with you.
- Never much of him (the user, 2026-12-19: "i can see TOO TOO MUCH of my body, when i look down. i havent seen this in any other game"): straight down you see his boots and shins at the bottom of your view,
  not his hips, belly or chest; looking down a little, nothing. His hips stand far behind your eyes for that (`behind`, `bowed`, `feet_back`, `slide_back` in `scenes/player/body/legs.tscn`).
- The wrist is a round joint on the hand, its cuff and red line are the forearm's. It never bends further than a wrist goes (24 degrees sideways, 50 forward); past that the elbow comes round (`body_arm.gd`).
- It has to look like him in `looks_front_side_back.jpg` (the user, 2026-12-19, about the first try: "what part exactly of what you've made, resembles that?"): smooth dark thighs with nothing
  added on them, the torn black coat open in front with its red inside showing on both sides of his legs, big boots with loose light laces. The boot bends at the ankle (two bones), so its shaft stays round the shin. The coat blows back as you go and lifts when you
  fall (`assets/shaders/player_coat.gdshader`, moved by `body_legs.gd`).
- Lab > Camera & controls > Your body: Hand Size, Arms (Who, and the hunter's Legs and Legs In Slide, come back with him). Arms off = as before (no hand on the sword, the block arm punches). Only a look: nothing is solid, nothing moves differently.
- The other weapons have no arm yet. To give one: a HandHold marker named "Hand" in its scene, where the grip is (pose, size; `scripts/player/body/hand_hold.gd`; copy the pistol's).

`scenes/player/body/` holds the arms (`arms_hunter.tscn`, `arms_keres.tscn`: three each), the legs and the whole (`player_body.tscn`, on the Player); shoulders, elbows and the poses' numbers are there. Scripts: `scripts/player/body/`.
The models are his own parts with finer hands: `bash tools/bodies/player/view.sh <folder>` makes them anew into `assets/models/player/`. Colours: `assets/materials/player/` (lighter than in
the pictures of the whole body: those have studio lights, in the game he'd be a black hole).
