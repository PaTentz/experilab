class_name HitResult
extends RefCounted
## What happened when a shot landed on something damageable.

var damage := 0.0
var crit := false
var killed := false
var armored := false   ## bounced off armour (an armour part): weak hit, different marker + sound
var player := false    ## (online) it was a player taken out: the kill marker and sound, but not the kill count
var extra := 0.0       ## how much of the damage came from what was on it ("takes more damage")
var scratch := false   ## it barely hurt it: it wasn't open (FighterDef.unearned_damage); no heal from it unless its def says so
var heals := 0.0       ## a deep cut into an opening you earned: at least this much health back (FighterDef.deep_cut_heals)
var warded := false    ## it caught your blow on its blade: nothing landed, and it's about to swing back
var prop := false      ## it hit a thing, not a foe (breakable cover): no heal from it
var moved := Vector3.ZERO   ## how it was moved (the speed a push, lift or pull gave it; zero = not moved)
var too_heavy := false  ## the hit pushed, lifted or pulled, but it was too heavy to move (a whip then pulls you instead)
var borne := false      ## another one took it (a Scapegoat: Fighter.bears): this one felt nothing, and what's here is what it did to that one
var weapon: WeaponDef   ## which weapon of yours landed it (null: a punch, a slam, an item, an enemy)
