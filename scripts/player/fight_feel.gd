class_name FightFeel
extends Node
## How fighting FEELS, whatever weapon you hold (it never changes damage): your hits by their size,
## your kills, the last kill of a fight, and getting hit. Enemies on the kit tell it about every hit
## of yours (Fighter._land_hit), Player about every hit on you.
## (A weapon's own kick and freezes are in its section; an enemy's flash and death in its own.)

@export_range(0.0, 2.0, 0.05) var fight_feel := 1.0   ## how strong everything in this section is at once: 0 = none of it, 1 = as set below, 2 = double

@export_group("Your hits")
@export_range(0.0, 0.3, 0.005) var big_hit_freeze := 0.1   ## a really big hit (big_hit_at or more) freezes the game this many seconds. Smaller ones less, down to none at 40 damage. More = heavier, too much = it stutters
@export_range(50.0, 500.0, 5.0) var big_hit_at := 200.0   ## how much damage counts as a really big hit
@export_range(0.0, 0.2, 0.005) var punch_freeze := 0.04   ## a punch that lands freezes the game this many seconds. 0 = none
@export_range(0.0, 2.0, 0.05) var enemy_lean := 1.0   ## how much more an enemy is thrown back by a big hit than by a small one. 0 = every hit moves it the same
@export_range(0.0, 3.0, 0.05) var hit_bits := 1.0   ## how many bits fly off an enemy when you hit it, the way your hit went; more for bigger hits. 0 = none
@export_range(1.0, 30.0, 0.5) var hit_bits_speed := 9.0   ## how fast those bits fly (m/s). More = a violent burst, less = they drop off

@export_group("Your kills")
@export_range(0.0, 0.3, 0.005) var kill_freeze := 0.08   ## killing an enemy freezes the game this many seconds, so you feel it go. 0 = none
@export_range(0.0, 0.3, 0.005) var dash_kill_freeze := 0.02   ## the same for a kill in the middle of a dash: short, so you fly on through them. More = each body stops you for a moment
@export_range(0.0, 20.0, 0.5) var kill_kick := 4.0   ## how many degrees the view punches in on a kill. 0 = none
@export_range(0.0, 1.0, 0.01) var kill_shake := 0.2   ## how much a kill shakes the view, however far away it was
@export_range(0.05, 1.0, 0.05) var last_kill_slow := 0.3   ## the last kill of a fight slows the game to this speed for a moment (0.3 = 30%). 1 = no slow motion. Bosses have their own
@export_range(0.1, 3.0, 0.05) var last_kill_time := 0.9   ## how long that slow motion lasts, in real seconds

@export_group("Getting hit")
@export_range(0.0, 1.0, 0.01) var hurt_shake := 0.35   ## how much a normal hit on you (25 damage) shakes the view. Bigger hits more, small ones less
@export_range(0.0, 20.0, 0.5) var hurt_jolt := 4.0   ## how many degrees your view is knocked the way the hit went (25 damage), so you feel where it came from. It comes straight back; 0 = none

const SMALL := 40.0    ## damage where the freeze starts growing
const USUAL := 25.0    ## an ordinary hit: the reactions are set for this much damage
var player: Player


## You, on this computer (null: nobody, a menu).
static func now() -> FightFeel:
	var p := Players.local()
	return p.fight_feel if p != null else null


## How much an enemy leans from a hit this big, compared with its own twitch.
func lean(damage: float) -> float:
	return lerpf(1.0, clampf(damage / USUAL, 0.5, 2.5), minf(enemy_lean * fight_feel, 2.0)) if enemy_lean * fight_feel > 0.0 else 1.0


## Seconds a hit this big freezes the game.
func freeze_for(damage: float) -> float:
	return big_hit_freeze * fight_feel * clampf((damage - SMALL) / maxf(big_hit_at - SMALL, 1.0), 0.0, 1.0)


## A hit of yours landed on `f` (its result known, its death done).
func landed(f: Fighter, hit: HitInfo, r: HitResult) -> void:
	if fight_feel <= 0.0 or r.damage <= 0.0:
		return
	if not player.is_dashing():   # (through them, not into them)
		Fx.hitstop(freeze_for(f.feel.blast if f.feel != null else r.damage))
	if hit_bits > 0.0:
		var colors: Array = f.feel.death_bits if f.feel != null else []
		Fx.hit_bits(hit.at, hit.from_dir, roundi(clampf(r.damage / 8.0, 2.0, 14.0) * hit_bits * fight_feel), hit_bits_speed, colors)
	if r.killed:
		_killed(f)


func _killed(f: Fighter) -> void:
	if f.feel != null and f.feel.kill_moment and f.def.tier >= FighterDef.Tier.MINI_BOSS:   # (a boss: its own moment)
		return
	Fx.hitstop((dash_kill_freeze if player.is_dashing() else kill_freeze) * fight_feel)
	player.camera.punch_fov(-kill_kick * fight_feel)
	player.camera.add_trauma(kill_shake * fight_feel)
	if f.arena != null and f.arena.won and last_kill_slow < 1.0:
		Fx.slowmo(last_kill_slow, last_kill_time)


## Your punch landed.
func punched() -> void:
	Fx.hitstop(punch_freeze * fight_feel)


## Something hit you for `amount`, travelling along `way`.
func hurt(amount: float, way: Vector3) -> void:
	var k := clampf(amount / USUAL, 0.3, 2.0) * fight_feel
	player.camera.add_trauma(hurt_shake * k)
	var to := player.global_basis.inverse() * way
	if Vector2(to.x, to.z).length() > 0.01:
		player.camera.jolt(Vector3(to.z, -to.x * 0.4, -to.x) * hurt_jolt * k)   # (from the front your head snaps back, from the side it rolls over)


func _init() -> void:
	add_to_group(LabKnobs.GROUP)


var lab_section := "Fight feel"   ## its section in the Lab (F1)
var lab_tab := "Feel"
