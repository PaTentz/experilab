class_name Strike
extends RefCounted
## One hit being dealt: what is hitting and how (the weapon, its tags, what it builds up, how it
## shoves...). Build one and hand it to Combat.strike / strike_bare; while it lands, whatever is hit
## can read it as Combat.now (an empty Strike between hits). Nothing to reset afterwards.
##   Combat.strike(t, &"hit", 12.0, at, Strike.of(def, &"fire").head(stats.head_mult))

var kind := &""                  ## how it lands, a HitKind id (Combat.strike says so while it does); "" between hits
var weapon: WeaponDef            ## the weapon dealing it (credit, its effects); null = not a weapon's own hit
var action := &""                ## which of that weapon's actions (&"fire", &"kickback"): the style meter and rip it out tell its hits apart by it
var source := &""                ## what is hitting when it isn't what you hold (a punch: &"punch"), "" otherwise
var head_mult := 1.0             ## its head bonus (WeaponStats.head_mult)
var tags := PackedStringArray()  ## what it IS (its WeaponDef.hit_tags + any added)
var posture_mult := 1.0          ## how hard it pushes posture
var builds := {}                 ## conditions it builds up (ConditionDef -> amount; docs/conditions.md)
var push := 0.0                  ## how hard it shoves what it hurts (m/s)
var lift := 0.0                  ## how hard it throws it up
var pull := 0.0                  ## how hard it drags it toward you
var travel := Vector3.ZERO       ## the way it travels (a projectile's flight); zero = from you to where it lands
var moves := -1                  ## your state when it left you (a grenade: when thrown; PlayerState flags), -1 = read it now
var back_then: RefCounted        ## all of you when it left you (PlayerState.Frozen), null = read it now
var crit := false                ## a weapon effect made it a critical
var cut: BladeCut                ## the cut it makes, for a blade: a body it kills comes apart along it; null = no blade
var throws := Vector3.ZERO       ## a fist: a body it kills flies off whole this way (its length: how much harder than normal); zero = it doesn't
var hit_sparks: HitSparkLook    ## the sparks that fly off an enemy it hits; null = its weapon's
var bare := false                ## a punch, slam or parried shot: lent the held weapon's effects (strike_bare)
var no_freeze := false           ## nothing freezes the game while it lands (a cut that flies through what it hits)
var own_freeze := false          ## whoever deals it freezes the game itself: the freezes for any big hit or kill stay out of it

static var _vars: Array[StringName] = []   ## the names of the variables above (copy)


## A weapon's hit: its tags, posture push and what it builds up.
static func of(def: WeaponDef, action_ := &"") -> Strike:
	var s := Strike.new()
	s.action = action_
	if def != null:
		s.weapon = def
		s.tags = def.hit_tags.duplicate()
		s.posture_mult = def.posture_mult
		s.builds = def.builds.duplicate()
	return s


## (chained) Its head bonus.
func head(mult: float) -> Strike:
	head_mult = mult
	return self


## (chained) A tag more.
func tag(word: String) -> Strike:
	if not tags.has(word):
		tags.append(word)
	return self


## A copy to change (an effect's version of this hit): every variable above, lists too.
func copy() -> Strike:
	if _vars.is_empty():
		for p: Dictionary in (get_script() as Script).get_script_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_vars.append(p["name"])
	var s := Strike.new()
	for v in _vars:
		s.set(v, _own(get(v)))
	return s


## A value the copy can change without touching the original's.
static func _own(v: Variant) -> Variant:
	if v is Dictionary:
		return (v as Dictionary).duplicate()
	return (v as PackedStringArray).duplicate() if v is PackedStringArray else v
