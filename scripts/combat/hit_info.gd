class_name HitInfo
extends RefCounted
## One hit, in the shared language between your side and the fight kit (docs/boss_kit.md, "Hits").
## The same object travels both ways: an enemy's move hitting you (Player.receive_hit), and
## your weapons hitting an enemy built on the kit (Combat.strike hands it to receive_hit).
## What is hit answers what a hit IS (its tags and flags), never the name of what dealt it, so a new
## weapon, ability or enemy works with everything that already exists. Who gets the credit (`by`,
## `weapon`, `action`) is for what counts your hits: the style meter, rip it out, recordings.

## What a hit allows (on enemy moves; your side checks them). A hit is dodgeable, blockable
## and parryable unless it says otherwise.
enum {
	UNDODGEABLE = 1,   ## a dash's perfect dodge (or untouchable start) doesn't get you out of it
	UNBLOCKABLE = 2,   ## the sword's guard doesn't stop it (a grab, the floor)
	UNPARRYABLE = 4,   ## a perfect guard doesn't send it back
}

## Words a hit's source can contain that mean a body blow (a block sounds like a cut).
const MELEE_WORDS: Array[String] = ["sword", "punch", "hook", "slash", "claw", "lunge", "dagger", "combo", "grab"]

var amount := 0.0              ## health it takes, before anything stops some of it
var posture := 0.0             ## posture damage it does (enemies on the kit: their bar)
var tags := PackedStringArray()   ## what it is: "melee", "bullet", "precise", "explosive", "fire", "parry", "slam", "hook"...
var flags := 0                 ## what it allows (UNDODGEABLE, UNBLOCKABLE, UNPARRYABLE)
var from_dir := Vector3.ZERO   ## the way it travels (from the attacker toward what it hits); zero = from nowhere (the floor)
var at := Vector3.ZERO         ## where it lands (world)
var source := ""               ## who or what it is, in words: recordings, "what got you", the kill feed
var kind := &""                ## how it was delivered, a HitKind id: &"hit" (a shot), &"punch", &"hook", &"parry", &"slam"; also &"condition", &"hazard"
var head_mult := 1.0           ## the head bonus of what's hitting (a gun's WeaponStats.head_mult)
var by: Node                   ## who dealt it (credit: conditions it starts, reactions it sets off), or null
var weapon: WeaponDef          ## your weapon that dealt it (Strike.weapon); null = none did (a punch, a slam, a parried shot, a condition, an enemy)
var action := &""              ## which of that weapon's actions (&"fire", &"kickback", &"dash")
## Conditions it builds up on what it hits: ConditionDef -> how much (docs/conditions.md).
var build := {}
var soft := false              ## a condition ticking (burning...): no shove, no shake, nothing interrupted
var crit := false              ## show it as a critical (a reaction: a shatter)
var parried := false           ## a perfect guard sent it back (the guard says so; what dealt it reads it after)
var slash_damage := -1.0       ## what a shot sent back that way does to an enemy (a normal slash of yours); below 0: its own damage
var met := false               ## your fist met it (Fist.parries)
var moves := 0                 ## what you were doing when it left you (PlayerState flags: in the air, sliding...); 0 = not yours
var push := 0.0                ## shoves what it hurts away along from_dir, m/s (HitPayload.push; the body applies it, less if heavy)
var lift := 0.0                ## throws what it hurts up, m/s (HitPayload.lift)
var pull := 0.0                ## drags what it hurts back toward where it came from, m/s (HitPayload.pull)
var cut: BladeCut              ## the cut a blade makes (Strike.cut): a body it kills comes apart along it; null = no blade
var throws := Vector3.ZERO     ## a fist (Strike.throws): a body it kills flies off whole this way; zero = it doesn't
var hit_sparks: HitSparkLook   ## the sparks that fly off what it hits (Strike.hit_sparks, else the weapon's); null = the plain ones


static func make(amount_: float, from_dir_: Vector3, source_: String, flags_ := 0, tags_ := PackedStringArray()) -> HitInfo:
	var h := HitInfo.new()
	h.amount = amount_
	h.posture = amount_
	h.from_dir = from_dir_
	h.source = source_
	h.flags = flags_
	h.tags = tags_
	return h


## A hit from code that still speaks in names (Player.take_hit's amount + direction + source):
## the old name rules become flags and tags. The floor (lava) can't be dodged or blocked; a
## grab can't be blocked; a body blow is "melee".
static func from_source(amount_: float, from_dir_: Vector3, source_: String) -> HitInfo:
	var flags_ := 0
	var tags_ := PackedStringArray()
	var low := source_.to_lower()
	if low == "lava":
		flags_ |= UNDODGEABLE | UNBLOCKABLE
	if low.contains("grab"):
		flags_ |= UNBLOCKABLE
	for w: String in MELEE_WORDS:
		if low.contains(w):
			tags_.append("melee")
			break
	return make(amount_, from_dir_, source_, flags_, tags_)


func has(tag: String) -> bool:
	return tags.has(tag)


func can_dodge() -> bool:
	return flags & UNDODGEABLE == 0


func can_block() -> bool:
	return flags & UNBLOCKABLE == 0


func can_parry() -> bool:
	return flags & (UNBLOCKABLE | UNPARRYABLE) == 0
