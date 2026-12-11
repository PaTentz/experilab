class_name HitResult
extends RefCounted
## What happened when a shot landed on something damageable.

var damage := 0.0
var crit := false
var killed := false
var armored := false   ## bounced off armor (SPINDL shell): weak hit, different marker + sound
var player := false    ## (online) it was a player taken out: the kill marker and sound, but not the kill count
var prop := false      ## it hit a thing, not a foe (breakable cover): no rally heal from it
