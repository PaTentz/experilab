class_name FightFeel
extends PlayerPart
## How fighting FEELS, whatever weapon you hold (it never changes damage): your hits by their size,
## your kills, the last kill of a fight, and getting hit. Enemies on the kit tell it about every hit
## of yours (Fighter._land_hit), Player about every hit on you.
## (A weapon's own kick and freezes are in its section; an enemy's flash and death in its own.)

@export_range(0.0, 2.0, 0.05) var fight_feel := 1.0   ## how strong all of these are at once: the freezes, shakes and kicks of the view when you hit, punch, parry, kill or get hit, the white flash of a parry, how much further a big hit tilts an enemy. 1 = each as it's set, 2 = double, 0 = none of them (nor the slow motion of the last kill). Not the sparks, not a parry's glass, ring and burst, not the sword's own freezes

@export_group("Your hits")
@export_range(0.0, 0.3, 0.005) var big_hit_freeze := 0.1   ## a really big hit (big_hit_at or more) freezes the game this many seconds. Smaller ones less, down to none at 20 damage. More = heavier, too much = it stutters. Not for sword cuts while Clear Freezes is on: those have their own (Weapons > Sword > Freezes when you cut and kill)
@export_range(25.0, 250.0, 2.5) var big_hit_at := 100.0   ## how much damage counts as a really big hit (10 = a pistol shot). Not for sword cuts while Clear Freezes is on: those have their own (Weapons > Sword > Freezes when you cut and kill)
@export_range(0.0, 0.2, 0.005) var punch_freeze := 0.10   ## a punch that lands freezes the game this many seconds. 0 = none
@export_range(0.0, 3.0, 0.05) var punch_jolt := 1.0   ## how hard your view is thrown forward with a punch that lands, like your whole body is behind it. 0 = not at all
@export_range(0.0, 1.0, 0.01) var punch_shake := 0.4   ## how much a punch that lands shakes the view
@export_range(0.0, 6.0, 0.1) var punch_lean := 3.0   ## how much further your punch throws an enemy's body back than a cut that hurts as much. 1 = the same. One with Hit Tilt 0 doesn't tilt at all
@export_range(0.0, 0.5, 0.01) var punch_rattle := 0.07   ## how many metres the enemy you punched shakes to each side while the game is frozen on it. 0 = it stands still
@export_range(0.0, 1.0, 0.01) var punch_swing_shake := 0.08   ## how much the view shakes when you throw a punch, landed or not. 0 = none
@export_range(0.0, 2.0, 0.05) var punch_swing_jolt := 0.6   ## how hard your view turns with your shoulder when you throw a punch, landed or not. 0 = not at all
@export_range(0.0, 0.3, 0.005) var hook_punch_freeze := 0.12   ## a hook punch (hook an enemy, punch as you arrive) freezes the game this many seconds. 0 = only the normal punch's freeze
@export_range(0.0, 1.0, 0.01) var hook_punch_shake := 0.6   ## how much a hook punch shakes the view, on top of a normal punch's shake
@export_range(0.0, 2.0, 0.05) var enemy_lean := 1.0   ## how much further an enemy's body tilts from a big hit than from a small one. 0 = every hit tilts it the same. One with Hit Tilt 0 doesn't tilt at all

@export_group("Your parries")
@export_range(0.0, 0.4, 0.005) var parry_freeze := 0.16   ## a parry (fist or sword) freezes the game this many seconds: the moment you won. More = bigger, too much = it interrupts you
@export_range(0.0, 1.0, 0.01) var parry_flash := 0.3   ## how white the screen flashes on a parry. 0 = no flash
@export_range(0.05, 2.0, 0.01) var parry_flash_time := 0.33   ## how long that flash takes to fade out, in seconds (a full one; a weaker one is gone sooner)
@export var parry_flash_color := Color(1.0, 1.0, 1.0)   ## the colour of that flash
@export var parry_color := Color(0.5, 0.95, 1.0)   ## the colour of a parry's sparks and rings
@export_range(0.0, 20.0, 0.5) var parry_kick := 9.0   ## how many degrees the view punches in on a parry. 0 = none
@export_range(0.0, 1.0, 0.01) var parry_shake := 0.4   ## how much a parry shakes the view
@export_range(0.0, 20.0, 0.05) var parry_burst := 1.0   ## how big the burst of sparks and the ring are where you met it. 0 = none

@export_group("Your kills")
@export_range(0.0, 0.3, 0.005) var kill_freeze := 0.08   ## killing an enemy freezes the game this many seconds, so you feel it go. 0 = none. Not for sword cuts while Clear Freezes is on: those have their own (Weapons > Sword > Freezes when you cut and kill)
@export_range(0.0, 0.3, 0.005) var dash_kill_freeze := 0.02   ## the same for a kill in the middle of a dash: short, so you fly on through them. More = each body stops you for a moment. Not for sword cuts while Clear Freezes is on: those have their own (Weapons > Sword > Freezes when you cut and kill)
@export_range(0.0, 20.0, 0.5) var kill_kick := 4.0   ## how many degrees the view punches in on a kill. 0 = none
@export_range(0.0, 1.0, 0.01) var kill_shake := 0.2   ## how much a kill shakes the view, however far away it was
@export_range(0.05, 1.0, 0.05) var last_kill_slow := 0.3   ## the last kill of a fight slows the game to this speed for a moment (0.3 = 30%). 1 = no slow motion. Bosses too
@export_range(0.1, 3.0, 0.05) var last_kill_time := 0.9   ## how long that slow motion lasts, in real seconds

@export_group("Getting hit")
@export var same_hurt_freeze := true   ## a heavy hit on you always freezes the game for the same short moment, and small ones never do (off: every hit freezes it, longer the harder it is)
@export_range(1.0, 60.0, 1.0) var hurt_freeze_at := 10.0   ## how much damage a hit on you must do to freeze the game. More = only the really bad ones
@export_range(0.0, 10.0, 0.1) var hurt_freeze_shake := 2.0   ## how many degrees your view shakes while the game is frozen on a heavy hit, so you know it's you who got hit. 0 = it stands still
@export_range(0.0, 1.0, 0.01) var hurt_shake := 0.35   ## how much a normal hit on you (25 damage) shakes the view. Bigger hits more, small ones less
@export_range(0.0, 20.0, 0.5) var hurt_jolt := 4.0   ## how many degrees your view is knocked the way the hit went (25 damage), so you feel where it came from. It comes straight back; 0 = none

const SMALL := 20.0     ## damage you deal where the freeze starts growing
const USUAL_DEALT := 12.5   ## an ordinary hit of yours on an enemy: its lean is set for this much damage
const USUAL := 25.0    ## an ordinary hit on you: the reactions are set for this much damage

var flash := 0.0   ## how white the screen is now (the HUD draws it)


## You, on this computer (null: nobody, a menu).
static func now() -> FightFeel:
	var p := Players.local()
	return p.fight_feel if p != null else null


## How much an enemy leans from a hit this big, compared with its own twitch.
func lean(damage: float) -> float:
	return lerpf(1.0, clampf(damage / USUAL_DEALT, 0.5, 2.5), minf(enemy_lean * fight_feel, 2.0)) if enemy_lean * fight_feel > 0.0 else 1.0


## ... and how much more when it was your fist.
func fist_lean() -> float:
	return lerpf(1.0, punch_lean, clampf(fight_feel, 0.0, 2.0))


## Seconds a hit this big freezes the game.
func freeze_for(damage: float) -> float:
	return big_hit_freeze * fight_feel * clampf((damage - SMALL) / maxf(big_hit_at - SMALL, 10.0), 0.0, 1.0)


## A hit of yours landed on `f` (its result known, its death done).
func landed(f: Fighter, hit: HitInfo, r: HitResult) -> void:
	if r.damage <= 0.0:
		return
	if not player.is_dashing() and not Combat.now.own_freeze:   # (through them, not into them)
		Fx.hitstop(freeze_for(f.feel.blast if f.feel != null else r.damage))
	var sparks := hit.hit_sparks if hit.hit_sparks != null else Fx.hit_sparks   # (each weapon its own)
	if sparks.hit_bits > 0.0:
		var colors: Array = f.feel.death_bits if f.feel != null else []
		Fx.hit_bits(hit.at, hit.from_dir, sparks.count_for(r.damage), sparks.hit_bits_speed, colors, sparks)
	if r.killed:
		_killed(f)


func _killed(f: Fighter) -> void:
	if f.feel != null and f.feel.kill_moment and f.def.tier >= FighterDef.Tier.MINI_BOSS:   # (a boss: its own moment)
		return
	if not Combat.now.own_freeze:
		Fx.hitstop((dash_kill_freeze if player.is_dashing() else kill_freeze) * fight_feel)
	player.camera.punch_fov(-kill_kick * fight_feel)
	player.camera.add_trauma(kill_shake * fight_feel)
	if f.arena != null and f.arena.won and last_kill_slow < 1.0 and fight_feel > 0.0:
		Fx.slowmo(last_kill_slow, last_kill_time)


## You threw a punch (it may still miss).
func threw_punch() -> void:
	player.camera.add_trauma(punch_swing_shake * fight_feel)
	player.camera.jolt(Vector3(-0.8, -2.6, -2.2) * punch_swing_jolt * fight_feel)


## Your punch landed at the end of the hook's pull.
func hook_punched() -> void:
	Fx.hitstop(hook_punch_freeze * fight_feel)
	Fx.shake(hook_punch_shake * fight_feel)


## Your punch landed on `who`.
func punched(who: Node = null) -> void:
	Fx.hitstop(punch_freeze * fight_feel)
	if who is Fighter and (who as Fighter).feel != null:
		(who as Fighter).feel.shake_frozen(punch_rattle * fight_feel)
	player.camera.add_trauma(punch_shake * fight_feel)
	player.camera.jolt(Vector3(-1.2, -1.8, -2.5) * punch_jolt * fight_feel)
	player.camera.punch_fov(-3.0 * punch_jolt * fight_feel)


## ...on a dead body: felt in your arm, but nothing freezes.
func punched_dead() -> void:
	player.camera.add_trauma(punch_shake * fight_feel * 0.6)
	player.camera.jolt(Vector3(-1.2, -1.8, -2.5) * punch_jolt * fight_feel * 0.6)


## The moment you got it right: the freeze, the flash, the kick and the shake of a parry (a perfect dodge has them too: Dash.dodge_like_parry).
func right_on_time() -> void:
	if fight_feel <= 0.0:
		return
	Fx.hitstop(parry_freeze * fight_feel)
	flash = minf(parry_flash * fight_feel, 1.0)
	player.camera.punch_fov(-parry_kick * fight_feel)
	player.camera.add_trauma(parry_shake * fight_feel)


## You parried something at `at`, sent off along `way` (fist or sword, a shot or a blow).
func parried(at: Vector3, way: Vector3) -> void:
	right_on_time()
	Fx.crack_air(at, parry_color)
	if parry_burst > 0.0:
		Fx.parry_flash(at, parry_color.lightened(0.6), 3.0 * parry_burst)
		Fx.shockwave(at, 2.5 * parry_burst, parry_color, Fx.parry_ring)
		Fx.spray(Fx.parry_sparks, at, way, [Color.WHITE, parry_color], 1.0, roundi(Fx.parry_sparks.count * parry_burst))


func _process(delta: float) -> void:
	flash = maxf(flash - delta / maxf(parry_flash_time, 0.01), 0.0)


## A heavy hit on you froze the game: your view shakes for as long as it's frozen.
func rattle() -> void:
	player.camera.rattle(hurt_freeze_shake * fight_feel, Fx.freeze_left())


## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {hurt_freeze_at = {same_hurt_freeze = [true]}, hurt_freeze_shake = {same_hurt_freeze = [true]}}


## Something hit you for `amount`, travelling along `way` (`by`: the enemy that did it, if one did).
func hurt(amount: float, way: Vector3, by: Node = null) -> void:
	if by is Fighter and (by as Fighter).feel != null:   # (its shots too, not only its body)
		(by as Fighter).feel.hit_you(amount)
	var k := clampf(amount / USUAL, 0.3, 2.0) * fight_feel
	player.camera.add_trauma(hurt_shake * k)
	var to := player.global_basis.inverse() * way
	if Vector2(to.x, to.z).length() > 0.01:
		player.camera.jolt(Vector3(to.z, -to.x * 0.4, -to.x) * hurt_jolt * k)   # (from the front your head snaps back, from the side it rolls over)


func _init() -> void:
	lab_section = "Fight feel"
	lab_tab = "Hits & kills"
