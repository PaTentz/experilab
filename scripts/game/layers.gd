class_name Layers
## What each collision and render layer means, by name (the same names show in the Inspector: project.godot, Layer Names).
## Two different things: "layer 3" is the third box in the Inspector, its value here is 4 (each box is twice the one before).

# Collision: what can be hit by what.
const SOLID := 1          ## layer 1: everything you can't walk through. The level, and the bodies of enemies and NPCs too
const DEBRIS := 2         ## layer 2: shells, gore, broken pieces. Nothing walks into them
const PLAYER := 4         ## layer 3: you (and online a friend's stand-in, so enemies see them)
const FRIEND := 16        ## layer 5: a friend's body, for your shots (online)
const FRIEND_ROPE := 32   ## layer 6: a friend's body, for your hook (online)
const PARTS := 64         ## layer 7: what a shot can hit that nothing walks into: enemies' body parts (say PartBox.asked() before a ray that looks for them), hazards you can shoot
const DEAD := 128         ## layer 8: dead bodies you can go on hitting (DeadBody). Only DeadBodies looks for them
const SHOT_HITS := SOLID | FRIEND | PARTS   ## all a shot of yours can hit

# Drawing: what a light or a camera sees.
const WORLD := 1             ## layer 1: the world
const HANDS := 2             ## layer 2: what's in your hands (drawn over the world, with its own light)
const BOSS_LIGHT := 1 << 12  ## layer 13: the light that falls on the boss alone
const SEEN_THROUGH := 1 << 17  ## layer 18: an enemy you see through in third person, in a picture of its own (SeeThroughPicture). Every light is on it too, or it wouldn't fall on them

const NO_SHADOW := &"no_shadow"   ## (metadata) of something solid that nobody sees, with a light behind it: the light goes through (SeeThroughLights)
