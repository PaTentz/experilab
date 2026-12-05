class_name HitResult
extends RefCounted
## What happened when a shot landed on something damageable.

var damage := 0.0
var crit := false
var killed := false
var armored := false   ## bounced off armor (SPINDL shell): weak hit, different marker + sound
