class_name EffectBook
## Which effects have settings of their own in the Lab, and where they sit there (Fx.lab_sections). A new enemy's way to
## die, a new weapon's hit sparks or a new explosion gets its line here; a check (second_shot) finds one that was
## forgotten. A section's name is what saved settings are kept under: never change one.

## How each enemy dies: its name in the Lab, its look (FighterFeel.kill, Target.kill). One each, shared with nobody.
const KILLS := [
	["Hasp", preload("res://resources/fx/kills/hasp.tres")],
	["Winch", preload("res://resources/fx/kills/winch.tres")],
	["Rawhide", preload("res://resources/fx/kills/beast.tres")],
	["Hide", preload("res://resources/fx/kills/hide.tres")],
	["Choir", preload("res://resources/fx/kills/choir.tres")],
	["Witness", preload("res://resources/fx/kills/witness.tres")],
	["Deepmouth", preload("res://resources/fx/kills/deepmouth.tres")],
	["Knock", preload("res://resources/fx/kills/knock.tres")],
	["Hatchling", preload("res://resources/fx/kills/hatchling.tres")],
	["Undertaker", preload("res://resources/fx/kills/undertaker.tres")],
	["Family Reunion", preload("res://resources/fx/kills/reunion.tres")],
	["Headsman", preload("res://resources/fx/kills/headsman.tres")],
	["Sidekick", preload("res://resources/fx/kills/sidekick.tres")],
	["Tapeworm", preload("res://resources/fx/kills/tapeworm.tres")],
	["High Horse", preload("res://resources/fx/kills/high_horse.tres")],
	["Show of Hands", preload("res://resources/fx/kills/show_of_hands.tres")],
	["Cold Cuts", preload("res://resources/fx/kills/cold_cuts.tres")],
	["Crybaby", preload("res://resources/fx/kills/crybaby.tres")],
	["Milk Teeth", preload("res://resources/fx/kills/milk_teeth.tres")],
	["Backbreaker", preload("res://resources/fx/kills/backbreaker.tres")],
	["Windbag", preload("res://resources/fx/kills/windbag.tres")],
	["Scapegoat", preload("res://resources/fx/kills/scapegoat.tres")],
	["Headless Chicken", preload("res://resources/fx/kills/headless_chicken.tres")],
	["Jack", preload("res://resources/fx/kills/jack.tres")],
	["Big Mouth", preload("res://resources/fx/kills/big_mouth.tres")],
	["Tenpin", preload("res://resources/fx/kills/tenpin.tres")],
	["Potluck", preload("res://resources/fx/kills/potluck.tres")],
	["Heartthrob", preload("res://resources/fx/kills/heartthrob.tres")],
	["The Blade", preload("res://resources/fx/kills/blade.tres")],
	["The Groom", preload("res://resources/fx/kills/groom.tres")],
	["The Bride", preload("res://resources/fx/kills/bride.tres")],
	["Gunner Dummy", preload("res://resources/fx/kills/gunner_dummy.tres")],
	["Test Dummy", preload("res://resources/fx/kills/test_dummy.tres")],
	["Moving Dummy", preload("res://resources/fx/kills/moving_dummy.tres")],
	["Practice targets", preload("res://resources/fx/kills/target.tres")]]

## The sparks off an enemy you hit, for each thing you hit with: its section in the Lab, its look, its tab.
const HITS := [
	["Pistol hit sparks", preload("res://resources/fx/hits/pistol.tres"), "Weapons"],
	["Assault rifle hit sparks", preload("res://resources/fx/hits/rifle.tres"), "Weapons"],
	["Shotgun hit sparks", preload("res://resources/fx/hits/shotgun.tres"), "Weapons"],
	["Rail hit sparks", preload("res://resources/fx/hits/rail.tres"), "Weapons"],
	["Sniper hit sparks", preload("res://resources/fx/hits/sniper.tres"), "Weapons"],
	["Sword hit sparks", preload("res://resources/fx/hits/sword.tres"), "Weapons"],
	["Fire bow hit sparks", preload("res://resources/fx/hits/fire_bow.tres"), "Weapons"],
	["Bomb launcher hit sparks", preload("res://resources/fx/hits/bomb_launcher.tres"), "Weapons"],
	["Boomerang hit sparks", preload("res://resources/fx/hits/boomerang.tres"), "Weapons"],
	["Hammer hit sparks", preload("res://resources/fx/hits/hammer.tres"), "Weapons"],
	["Plasma whip hit sparks", preload("res://resources/fx/hits/plasma_whip.tres"), "Weapons"],
	["Chainsaw hit sparks", preload("res://resources/fx/hits/chainsaw.tres"), "Weapons"],
	["Test launcher hit sparks", preload("res://resources/fx/hits/test_launcher.tres"), "Testing"],
	["Pistol burning bullet hit sparks", preload("res://resources/fx/hits/burning_bullet.tres"), "Weapons"],
	["Assault rifle grenade hit sparks", preload("res://resources/fx/hits/grenade.tres"), "Weapons"],
	["Assault rifle grenade air hit sparks", preload("res://resources/fx/hits/grenade_air.tres"), "Weapons"],
	["Punch hit sparks", preload("res://resources/fx/hits/punch.tres"), "Weapons"],
	["Parried shot hit sparks", preload("res://resources/fx/hits/parried_shot.tres"), "Weapons"],
	["Slam hit sparks", preload("res://resources/fx/hits/slam.tres"), "Movement"]]

## What explodes besides your weapons (those bring theirs: Gun.lab_sections): its section in the Lab, its look, its tab.
const EXPLODERS := [
	["Barrel explosion", preload("res://resources/fx/explosions/barrel_explosion.tres"), "World"],
	["Mine explosion", preload("res://resources/fx/explosions/mine_explosion.tres"), "World"],
	["Gunner rock explosion", preload("res://resources/fx/explosions/gunner_rock_explosion.tres"), "Enemies"],
	["Gunner falling star explosion", preload("res://resources/fx/explosions/gunner_star_explosion.tres"), "Enemies"],
	["Gunner oil glob explosion", preload("res://resources/fx/explosions/gunner_oil_explosion.tres"), "Enemies"],
	["Gunner mine explosion", preload("res://resources/fx/explosions/gunner_mine_explosion.tres"), "Enemies"],
	["Gunner sticking orb explosion", preload("res://resources/fx/explosions/gunner_sticking_orb_explosion.tres"), "Enemies"],
	["Heartthrob explosion", preload("res://resources/fx/explosions/heartthrob_explosion.tres"), "Enemies"]]

const NOT_FOR_LUMPS := ["streak", "splinters", "cools"]   ## what only sparks do, not lumps of stone


## The ones of KILLS that can die, so have a page in the Lab. (Two that are one boss can't yet: phase 1 ends with them walking out.
## When they get a way to die, this goes.)
static func kills_shown() -> Array:
	return KILLS.filter(func(e: Array) -> bool: return LabEnemyTabs.pair_of(e[0]) == null)


## Every section, as the Lab wants them: [section, objects, tab, changes the fight, settings to leave out].
static func lab_sections() -> Array:
	Fx.slam_pieces.lumps = true
	Fx.hook_pieces.lumps = true
	Fx.slam_pieces.only_with = {"Slam floor/enabled": [true]}
	Fx.heal_flask_burst.only_with = {"Player/souls_rules": [true]}
	Fx.heal_flask_burst.sparks.only_with = {"Player/souls_rules": [true]}
	var out := [["Attack colors", [AttackColors.LOOK], "Enemies", false],
		["Parry sparks", [Fx.parry_sparks], "Hits & kills", false],
		["Parry glass", [Fx.parry_glass], "Hits & kills", false],
		["Slam floor", [Fx.slam_floor], "Movement", false],
		["Slam pieces", [Fx.slam_pieces], "Movement", false, NOT_FOR_LUMPS],
		["Hook sparks", [Fx.hook_sparks], "Movement", false],
		["Hook pieces", [Fx.hook_pieces], "Movement", false, NOT_FOR_LUMPS],
		["Hook blood sparks", [Fx.hook_blood], "Movement", false],
		["Slam ring", [Fx.slam_ring], "Movement", false],
		["Double jump ring", [Fx.double_jump_ring], "Movement", false],
		["Parry ring", [Fx.parry_ring], "Hits & kills", false],
		["Sword plunge ring", [Fx.sword_plunge_ring], "Weapons", false],
		["Jump pad ring", [Fx.jump_pad_ring], "World", false],
		["Checkpoint ring", [Fx.checkpoint_ring], "World", false],
		["Falling rock ring", [Fx.falling_rock_ring], "World", false],
		["Recording mark ring", [Fx.mark_ring], "Testing", false],
		["Winch: crash ring", [Fx.winch_crash_ring], "Enemies", false],
		["Heal flask burst", [Fx.heal_flask_burst], "Health & style", false],
		["Heal flask burst sparks", [Fx.heal_flask_burst.sparks], "Health & style", false],
		["Lava burn burst", [Fx.lava_burn_burst], "World", false],
		["Lava burn burst sparks", [Fx.lava_burn_burst.sparks], "World", false],
		["Breaking cover burst", [Fx.breaking_cover_burst], "World", false],
		["Breaking cover burst sparks", [Fx.breaking_cover_burst.sparks], "World", false],
		["Leprechaun gold sparks", [Fx.leprechaun_gold], "World", false]]
	for e: Array in kills_shown():
		out.append_array((e[1] as KillLook).lab_sections(e[0]))
	for e: Array in HITS:
		out.append([e[0], [e[1]], e[2], false, ["count", "speed"]])   # (how many and how fast: its Hit Spark Amount and Speed)
	for e: Array in EXPLODERS:
		var look: ExplosionLook = e[1]
		out.append([e[0], [look], e[2], false])
		out.append([e[0] + " sparks", [look.sparks], e[2], false])
	return out
