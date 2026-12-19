# The player's body

**User:** "i would like the player to feel like the player has a body", with a picture: a thin dark hunter, a mask with red slit eyes, blades swept back off the head, a
high pointed collar, a huge torn black coat, red inside, thin mechanical arms and legs, a red sword low, a gun raised, the moon behind.
**User (2026-12-19), after seeing the model:** "its ok. alright he looks kinda good we can keep him (for the time being)".

How he got there, in the user's words:
- "he appears to be "fast" and relentless, not heavy" (a heavy armored knight was thrown away).
- Boots: "punk boots or something", then "boots with laces that are not tied". "the soles are too big, and the front is too rounded", then "Even squarer", and not "a crocodile
  head": a tall toe, not a long flat one.
- "we should change the details that make him look victorian (like golden stuff and such) and imagine something maybe more techy or cyber punk": no gold, gears or chains;
  dark cold metal, cables, clips, thin red lights.

**Where he is:** `tools/bodies/player/` (Godot skips that folder, so nothing of him is in the game or in an exe). `looks_running.jpg` and `looks_front_side_back.jpg` there are
how he looked when the user said to keep him. `bash tools/bodies/player/look.sh <folder>` makes him and takes new pictures. The pose table at the top of `player.js` is how he stands.

**What he isn't yet:** he has no bones, each pose is built on its own (about 250,000 triangles, the coat is stiff). To move in the game he needs one rest pose, bones and lighter
versions. Not decided: what you see of him in first person, and the rule "No hand on the sword" (he holds it in these pictures).
