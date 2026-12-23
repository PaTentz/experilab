class_name EnemyTuning
extends Node
## What goes for every enemy and boss at once: how hard they hit, how many attack together, how far a hit moves them (the Lab's
## Enemies > All enemies). Each enemy's own numbers are in its files (resources/enemies). The Lab makes one of these; each number
## goes straight to the script that works with it.

const SETTINGS := ["pathfinding", "enemy_damage", "shared_hits_on_enemies", "enemy_moved_by_hits", "enemy_shove_fade", "enemy_too_heavy", "enemy_attackers", "enemy_shooters",
	"enemy_hitstop_gap", "enemy_pack_range", "enemy_think_gap", "enemy_shot_speed", "enemy_shot_cap", "enemy_new_shots"]
## The ones that make a fight easier or harder: no best time with one of them off MAIN (Lab.tweaked).
const FIGHT := ["enemy_damage", "shared_hits_on_enemies", "enemy_shot_speed", "enemy_attackers", "enemy_shooters", "enemy_pack_range", "enemy_moved_by_hits", "enemy_shove_fade", "enemy_too_heavy", "enemy_think_gap"]

@export_group("All enemies")
@export var pathfinding := true:   ## enemies that walk (the Fight Kit's) and the leprechauns go around walls to reach their goal, on the level's walking map; off = straight at it. Attacks still fly straight
	set(v):
		pathfinding = v
		NavPath.enabled = v

@export_range(0.0, 3.0, 0.05) var enemy_damage := 1.0:   ## how hard the new enemies and bosses (the fight kit) hit you, all at once: 2 = twice as hard, 0.5 = half (each hit's own number stays in its file)
	set(v):
		enemy_damage = v
		Fighter.damage_scale = v

@export_range(0.1, 10.0, 0.1, "or_greater") var shared_hits_on_enemies := 2.0:   ## hazards, lava, burning and enemy shots you send back carry one number for you and for enemies, counted in your health (100). On an enemy it's divided by this: 2 = what would take 20 of your health does 10 to an enemy (one pistol shot). More = they hurt enemies less
	set(v):
		shared_hits_on_enemies = v
		Combat.your_health_per_damage = v

@export_range(0.0, 3.0, 0.05) var enemy_moved_by_hits := 1.0:   ## how far hits that push, lift or pull (each hit's own push/lift/pull) move the new enemies and bosses, all at once: 2 = about four times as far, 0.5 = about a quarter, 0 = they never move from hits
	set(v):
		enemy_moved_by_hits = v
		Fighter.moved_scale = v

@export_range(1.0, 60.0, 0.5) var enemy_shove_fade := 14.0:   ## how fast a shoved enemy stops sliding, in metres per second lost each second: more = a short skid, less = it slides a long way
	set(v):
		enemy_shove_fade = v
		Fighter.shove_fade = v

@export_range(0.5, 20.0, 0.1) var enemy_too_heavy := 3.0:   ## an enemy this heavy or heavier (its file's weight times its size) isn't moved by hits at all, and a pull doesn't bring it (a whip pulls you instead). Lower = more enemies stand firm
	set(v):
		enemy_too_heavy = v
		Fighter.too_heavy = v

@export_range(0, 20) var enemy_attackers := 3:   ## how much may attack you at once: each enemy counts as its own Attack Cost (most 2, a few 1 or 3; the bosses and Winch 0: they never wait), so 3 = one that counts 2 and one that counts 1, or three that count 1. The rest keep back and wait their turn. More = a crowd that swarms you; less = one at a time, easy to read. Some fights have their own number, and there the higher of the two counts: a lower one here changes nothing in them. The ones that only shoot are counted apart (enemy_shooters)
	set(v):
		enemy_attackers = v
		Fighters.attack_tickets = v

@export_range(0, 60) var enemy_shooters := 10:   ## how many may shoot at you at once, on top of the ones attacking up close: each counts as one (the bosses never wait and don't count). The rest wait their turn to shoot. More = the air fills with shots; less = a few to watch. One alone may always shoot
	set(v):
		enemy_shooters = v
		Fighters.shooters = v

@export_range(0.0, 2.0, 0.05) var enemy_hitstop_gap := 0.35:   ## after an enemy's hit freezes the game on you for a moment, no other enemy's hit does for this many seconds. More = a crowd hitting you doesn't keep stalling the game; 0 = every hit freezes it
	set(v):
		enemy_hitstop_gap = v
		FighterFeel.you_stop_gap = v

@export_range(0.0, 60.0, 0.5) var enemy_pack_range := 12.0:   ## when an enemy notices you, the idle ones within this many metres come too (its pack). More = whole groups wake at once; 0 = each one notices you on its own
	set(v):
		enemy_pack_range = v
		Fighters.pack_range = v

@export_range(0.0, 0.3, 0.01) var enemy_think_gap := 0.1:   ## how often an enemy works out where to walk between its attacks, in seconds (bosses always do): it still turns to you, answers what you do and attacks exactly as before. More = lighter with many enemies, but they follow your turns later; 0 = all the time, as it was
	set(v):
		enemy_think_gap = v
		Fighter.think_gap = v

@export_range(0.25, 3.0, 0.05) var enemy_shot_speed := 1.0:   ## how fast the new enemies' and bosses' projectiles fly, all at once: 2 = twice as fast (harder to react to), 0.5 = half (easy to read and slip past); each shot's own speed stays in its file
	set(v):
		enemy_shot_speed = v
		Shot.speed_scale = v

@export_range(20, 1000, 10) var enemy_shot_cap := 500:   ## the most enemy projectiles in the air at once (more are simply not fired): lower = lighter on slow PCs, but big patterns come out thinner
	set(v):
		enemy_shot_cap = v
		Shot.max_alive = v

@export var enemy_new_shots := false:   ## the new way for the enemies' plain projectiles (balls, bolts, rocks): they fly and are drawn all together, so hundreds of them cost little. On and off must look and play the same. Off = the old way. It goes for those fired from now on
	set(v):
		enemy_new_shots = v
		ShotField.on = v
