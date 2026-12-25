class_name GunShot
extends RefCounted
## One shot of a gun as it leaves: which action fired it and what every bullet of it does. Gun.shoot
## makes it; its bullets (GunBullets), what it throws (GunThrows) and everything that listens to the
## Gun's signals read it (Gun.last_shot).

var action: WeaponAction     ## what fired it (null: the gun's file has no shot of its own)
var id := &"fire"            ## what its hits and events say: &"fire", or its second shot's own id
var second := false          ## right mouse fired it
var boosted := false         ## a perfect reload's damage boost was on (it glows orange)
var charge := 0.0            ## how far it was charged, 0..1
var damage := 0.0            ## what each bullet does up close
var scale := 1.0             ## its damage next to a plain shot's: a thrown shot's blast and push follow it
var pellets := 1
var spread := 0.0            ## how far off-centre each may go (tangent units)
var pierce := 0              ## how many enemies each goes through before it stops
var close_hits := 0          ## how many landed point blank (WeaponStats.close_range), counted as they land
var cut: BladeCut            ## a blade cut it in two and this is one half (CutBullet): what it kills falls apart along that cut; null = whole
var seen_from := Vector3.INF ## where its streak starts (INF: at the end of the barrel)
var look: StreakDef          ## how it looks on its way (null: its gun's)


## `second`: its second shot (right mouse), with `rounds` rounds at once; null: a normal one. Its damage
## takes the perfect reload's boost, the charge and your speed as they are now.
static func of(gun: Gun, second_: WeaponAction, rounds: int) -> GunShot:
	var stats := gun.stats
	var s := GunShot.new()
	s.second = second_ != null
	s.action = second_ if second_ != null else gun.shot_action()
	if second_ != null:
		s.id = second_.id
	s.boosted = gun.perfect_buff > 0.0
	s.charge = gun.charge
	var boost := stats.perfect_damage_mult if s.boosted else 1.0
	var fast := gun.speed_mult()
	s.damage = stats.damage * boost * gun.shot_power() * fast
	if s.charged():
		s.damage *= stats.charged_damage
		s.pierce = stats.charged_pierce
	elif s.burns():
		s.damage *= stats.burn_damage
	elif s.second:
		s.damage *= stats.second_damage
	elif gun.charges() and s.charge >= 1.0:
		s.pierce = stats.pierce
	s.scale = s.damage / stats.damage if stats.damage > 0.0 else 1.0
	s.pellets = maxi(stats.pellets, 1) * maxi(rounds, 1)
	if s.second and s.throws():   # (one, with its file's own damage)
		s.pellets = 1
		s.scale = stats.second_damage * boost * fast
		s.damage = s.action.shot.damage * s.scale
	return s


## Half of this shot, cut in two along `along` by a blade: `share` of its damage, everything else as it is.
func half(share: float, along: BladeCut) -> GunShot:
	var s := GunShot.new()
	s.action = action
	s.id = CutBullet.HALF
	s.second = second
	s.boosted = boosted
	s.charge = charge
	s.damage = damage * share
	s.scale = scale * share
	s.pellets = pellets
	s.spread = spread
	s.pierce = pierce
	s.cut = along
	return s


## It throws something instead of firing bullets.
func throws() -> bool:
	return action != null and action.throws()


## A charged shot from right mouse (the hand cannon's beam).
func charged() -> bool:
	return second and action.trigger == WeaponAction.Trigger.CHARGE


## One of a Burn Out's burning bullets.
func burns() -> bool:
	return second and action.pours_heat
