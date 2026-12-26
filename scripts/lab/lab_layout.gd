class_name LabLayout
## Where every setting sits in the Lab (F1): tab > category > group. The one place that decides it.
## Display only: saved values and presets go by the section and the setting's own name, so moving or
## renaming anything here loses nothing.
##
## A category lists what it shows, in order: "Section" (all of it that isn't listed elsewhere) or
## "Section/Group" (one @export_group of it). Each is listed once: a setting has one home.
## A section that isn't listed still shows up: a category of its own, in the tab it names (LabKnobs).

const TABS := [
	["Movement", [
		["Running", ["Player/Run", "Player/Sprint"]],
		["Jumping", ["Player/Jump", "Double jump", "Double jump ring", "Air jump"]],
		["Steering and floating in the air", ["Player/Air", "Player/Attacking in the air"]],
		["Dash", ["Dash"]],
		["Slide and crouch", ["Slide"]],
		["Climbing ledges", ["Mantle"]],
		["Wall-run", ["Wall-run"]],
		["Grapple hook", ["Grapple", "Hook sparks", "Hook pieces", "Hook blood sparks", "FX/Rope"]],
		["Slam", ["Slam", "Slam floor", "Slam pieces", "Slam ring", "Slam hit sparks"]],
		["Swimming", ["Swimming"]],
		["Speed lines", ["HUD/Speed lines"]],
		["Screen shake and view kick from moves", ["Movement feel"]],
		["Your height", ["Player"]],
	]],
	["Weapons", [
		["Which weapons exist", ["Sword/Exists", "Pistol/Loadout", "Assault rifle/Loadout", "Shotgun/Loadout", "Sniper/Loadout", "Rail/Loadout", "Fire bow/Loadout",
			"Bomb launcher/Loadout", "Hammer/Loadout", "Plasma whip/Loadout", "Chainsaw/Loadout", "Boomerang/Loadout"]],
		["Pistol", ["Pistol shots", "Pistol", "Pistol tossed bullet", "Pistol burning bullet", "Pistol burning bullet hit sparks", "Pistol hit sparks"]],
		["Assault rifle", ["Assault rifle shots", "Assault rifle", "Assault rifle grenade",
			"Assault rifle grenade explosion", "Assault rifle grenade explosion sparks", "Assault rifle grenade air explosion", "Assault rifle grenade air explosion sparks",
			"Assault rifle grenade hit sparks", "Assault rifle grenade air hit sparks", "Assault rifle hit sparks"]],
		["Shotgun", ["Shotgun shots", "Shotgun", "Shotgun hit sparks"]],
		["Rail", ["Rail shots", "Rail", "Rail hit sparks"]],
		["Sniper", ["Sniper shots", "Sniper", "Sniper hit sparks"]],
		["Sword", ["Sword", "FX/Sword arc", "Sword hit sparks", "Sword plunge ring"]],
		["Punch and parry", ["Melee", "Punch hit sparks", "Parried shot hit sparks"]],
		["Fire bow", ["Fire bow shots", "Fire bow", "Fire bow explosion", "Fire bow explosion sparks", "Fire bow hit sparks"]],
		["Bomb launcher", ["Bomb launcher shots", "Bomb launcher", "Bomb launcher explosion", "Bomb launcher explosion sparks", "Bomb launcher hit sparks"]],
		["Boomerang", ["Boomerang shots", "Boomerang", "Boomerang hit sparks"]],
		["Hammer", ["Hammer", "Hammer hit sparks"]],
		["Plasma whip", ["Plasma whip", "Plasma whip hit sparks"]],
		["Chainsaw", ["Chainsaw", "Chainsaw hit sparks"]],
		["All weapons: more damage when you move fast", ["Speed damage"]],
		["All guns: bullets, shells and holes", ["FX/Soft bullets", "FX/Bullet streaks", "FX/Bullet holes", "FX/Shell casings"]],
		["All guns: recoil and shot feel", ["Loadout", "Camera/Recoil"]],
		["All guns: ammo", ["Ammo"]],
		["All weapons: switching and carrying", ["Switching", "Loadout/Loadout", "Carrying"]],
		["Two weapons: the cut bullet", ["Cut bullet"]],
		["All weapons: how they look in your hands", ["FX/Held weapon", "Gun motion"]],
		["Landing ring (bow and bombs)", ["Landing marker"]],
	]],
	["Hits & kills", [
		["Damage numbers", ["FX/Damage numbers", "FX/Hit numbers and words together"]],
		["Words over enemies", ["FX/Words over enemies"]],
		["When you hit", ["Fight feel/Your hits", "FX/Flash where it lands"]],
		["When you kill", ["Fight feel/Your kills", "FX/Flying bits", "FX/Dead bodies and blood"]],
		["When you parry", ["Parry glass", "Fight feel/Your parries", "Parry sparks", "Parry ring", "HUD/Parry ring"]],
		["When you get hit", ["Fight feel/Getting hit", "Player/Knockback", "HUD/Red flash"]],
		["Soft or sharp flashes", ["FX/Soft glow"]],
		["All effects at once", ["Fight feel", "FX/Feel", "FX/Transparency"]],
	]],
	["Enemies", [
		["All enemies", ["Lab/All enemies"]],
		["Health bars", ["Fight UI/Small bars", "Fight UI/Boss bar", "Fight UI/Both bars"]],
		["Attack warnings", ["Attack colors", "Threat ring"]],
		["Reading your attacks", ["Reading you"]],
		["Endless mode", ["Endless mode"]],
		["Practice targets", ["Targets"]],
		["Gunner Dummy", ["Gunner rock explosion", "Gunner rock explosion sparks", "Gunner falling star explosion", "Gunner falling star explosion sparks",
			"Gunner oil glob explosion", "Gunner oil glob explosion sparks", "Gunner mine explosion", "Gunner mine explosion sparks",
			"Gunner sticking orb explosion", "Gunner sticking orb explosion sparks"]],
		["Heartthrob", ["Heartthrob explosion", "Heartthrob explosion sparks"]],
	]],
	["Status effects", [
		["All status effects", ["Conditions"]],
		["Names and rings over enemies", ["FX/Conditions on enemies"]],
		["Colour at the screen's edges", ["HUD/Status edge"]],
	]],
	["Health & style", [
		["Your health", ["Player/Health", "HUD/Low on health"]],
		["Healing by fighting", ["Healing"]],
		["Heal flask", ["Heal flask", "Heal flask burst", "Heal flask burst sparks"]],
		["Rip it out (health from enemies)", ["Rip it out"]],
		["Style meter: points and ranks", ["Style meter"]],
		["XXX: she malfunctions", ["Malfunction"]],
		["Style meter: on screen", ["Style meter UI"]],
		["Souls rules (experiment)", ["Player/Souls rules", "Dash/Souls rules"]],
	]],
	["HUD & screen", [
		["Crosshair", ["HUD/Indicators", "HUD/Crosshair look", "HUD/Dot", "HUD/Small cross", "HUD/Cross and circle"]],
		["Hit marker", ["HUD/Hit marker"]],
		["Rings round the crosshair", ["HUD/Health ring", "HUD/Rings round the crosshair", "HUD/Heat arc", "Sword/Curves"]],
		["Words under the crosshair", ["HUD/Words under the crosshair"]],
		["Health and ammo panel", ["HUD/Panel"]],
		["Kills and coins", ["HUD/Corner counters"]],
		["Low health and lava warnings", ["HUD/Low health edge", "HUD/Lava warning"]],
		["Perfect dodge", ["HUD/Perfect dodge"]],
		["3-2-1 countdown", ["Run", "Countdown"]],
		["Wave number (endless mode)", ["HUD/Wave number"]],
		["Whole HUD and its colors", ["HUD/Whole HUD", "HUD colors"]],
		["Fps and speed numbers", ["Lab/Numbers on screen", "HUD/Speed number"]],
		["Death and win screen", ["Fight UI"]],
		["Fading between levels", ["Transition"]],
		["Graphics and window", ["Engine"]],
	]],
	["World", [
		["Sky", ["Sky", "Sky zones"]],
		["Comic look", ["Comic look"]],
		["Pixel look", ["Pixel look"]],
		["The park", ["Look/The park"]],
		["Outlines, fog and lava", ["Look"]],
		["Shadows", ["Engine/Contact shadows"]],
		["Doors", ["Lab/All doors", "Doors"]],
		["Surfaces", ["Lab/Surfaces"]],
		["Barrel explosion", ["Barrel explosion", "Barrel explosion sparks"]],
		["Mine explosion", ["Mine explosion", "Mine explosion sparks"]],
		["Falling rock ring", ["Falling rock ring"]],
		["Lava burning you", ["Lava burn burst", "Lava burn burst sparks"]],
		["Cover breaking", ["Breaking cover burst", "Breaking cover burst sparks"]],
		["Jump pads", ["Jump pads", "Jump pad ring"]],
		["Checkpoints", ["Checkpoints", "Checkpoint ring"]],
		["Leprechaun gold", ["Leprechaun gold sparks"]],
		["People talking", ["Talking", "NPCs"]],
		["Arcade", ["Arcade", "Arcade Grandma", "Arcade Ritual God"]],
	]],
	["Sound", [
		["Volume", ["Sound"]],
		["Music", ["Music"]],
		["Wind", ["Movement feel/Wind"]],
		["Gun sounds", ["Sound/Gun sounds"]],
		["Your sounds", ["Sound/Player sounds"]],
		["Enemy sounds", ["Sound/Enemy and boss sounds"]],
		["Menu sounds", ["Sound/UI + run sounds"]],
	]],
	["Camera & controls", [
		["Field of view", ["Camera/FOV"]],
		["Screen shake", ["Camera/Shake"]],
		["Leaning and landing dips", ["Camera"]],
		["Your body", ["Your body"]],
		["Third person", ["Third person"]],
		["Mouse", ["Player/Mouse"]],
		["Controller", ["Controller"]],
		["Using things (E)", ["Using things"]],
	]],
	["Testing", [
		["Where you start", ["Lab"]],
		["Game speed and slow motion key", ["FX/Game speed"]],
		["This Lab panel", ["Lab/Lab panel"]],
		["Recording mark (F9)", ["Recording mark ring"]],
		["Show hitboxes and other debug lines", ["Debug"]],
		["Fire any shot file", ["Test launcher", "Test launcher hit sparks"]],
		["Limits for standing still, fast and falling", ["Your state"]],
		["Run recordings", ["Telemetry"]],
		["Online", ["Online", "Player/Down", "Grapple/Friends"]],
	]],
]

## Settings that sit apart from the rest of their script's group: section -> group -> its settings.
## (Every other setting stays in the @export_group it's written in.)
const SPLITS := {
	"FX": {
		"Game speed": ["world_time_scale", "slowmo_key", "slowmo_key_speed"],
		"Bullet streaks": ["tracers_enabled"],
		"Bullet holes": ["bullet_holes_enabled", "max_bullet_holes", "bullet_hole_time"],
		"Shell casings": ["casings_enabled", "max_casings", "casing_time"],
		"Flash where it lands": ["impacts_enabled", "hit_flash_opacity", "hit_flash_fade_out"],
		"Held weapon": ["weapon_opacity", "weapon_in_front"],
		"Sword arc": ["slash_opacity"],
		"Rope": ["rope_opacity", "rope_fade_in", "rope_fade_out"],
		"Flying bits": ["max_body_pieces"],
	},
	"Player": {
		"Jump": ["jump_height", "jump_rise_time", "fall_gravity", "max_fall_speed", "hang_gravity", "hang_speed", "jump_boost", "landing_speed_loss", "coyote_time", "jump_buffer_time", "variable_jump", "jump_cut"],
		"Knockback": ["hurt_knockback"],
		"Health": ["kill_plane_y"],
	},
	"Dash": {"Perfect Dodge": ["dash_iframes"]},
	"Grapple": {"Slingshot": ["slingshot", "slingshot_boost", "slingshot_up"]},
	"Lab": {"Numbers on screen": ["show_stats"]},
	"Fight UI": {"Both bars": ["chip_delay", "chip_speed"]},
	"HUD": {
		"Low on health": ["low_health_at"],
		"Dot": ["crosshair_dot_size", "crosshair_dot_width", "crosshair_dot_height"],
		"Small cross": ["small_cross_size", "small_cross_thickness", "small_cross_gap"],
		"Cross and circle": ["crosshair_size"],
	},
	"Sword": {
		"Exists": ["enabled"],
		"Slowing down in bodies": ["blade_drag", "drag_speed", "hit_kick"],
		"Freezes": ["clear_freezes", "cut_freeze", "kill_freeze", "cut_shake", "kill_shake", "hitstop", "finisher_hitstop"],
		"Swing": ["steer_cuts", "steer_flick", "quick_cut"],
		"Moves": ["dash_cuts_each"],
		"Look": ["reach_glint", "speed_trail"],
		"Curves": ["curves", "curves_distance", "curves_spread", "curves_length", "curves_thickness", "curves_thicker", "curves_turn", "curves_opacity",
			"curves_always", "curves_fade_after", "curves_fade_in", "curves_fade_out", "curves_edge", "curves_yellow", "curves_fill", "curves_empty_color"],   # (the guns have them too)
	},
}

## All about an enemy's death folds under this one title of it: these sections of it (KillLook), and this group of its feel (FighterFeel).
const DEATH := "How it dies"
const DEATH_SECTIONS := ["dead body", "after death", "kill", "kill bits", "kill sparks", "kill chunks", "kill embers", "sword kill", "punch kill", "explosion kill"]
const DEATH_GROUP := ["feel", "Entrance and death"]

## A group's shown name where its own says too little: "Section/Group"; "gun/Group" for every gun;
## "/Group" for every section. "Section/" names the settings that are in no group. "A > B" puts it
## inside A with the others named so, under a small title B.
const GROUP_NAMES := {
	"/Entrance and death": "Color, pieces and shake",
	"gun/Loadout": "On or off",
	"gun/Damage": "Damage and range > Damage",
	"gun/Pellets": "Damage and range > Pellets and range",
	"gun/Point Blank": "Damage and range > Up close",
	"gun/Bullet Drop": "Damage and range > Bullet drop",
	"gun/Accuracy": "Accuracy and spread > While shooting",
	"gun/Stance Spread": "Accuracy and spread > While moving, still or crouched",
	"gun/Recoil": "Recoil and weight > Recoil",
	"gun/How heavy a shot feels": "Recoil and weight > Shot weight",
	"gun/Handling": "Recoil and weight > Gun weight",
	"gun/Aim (ADS)": "Aiming > Aiming down sights",
	"gun/Controller": "Aiming > Controller aim help",
	"gun/Magazine": "Ammo and reloading > Magazine",
	"gun/Active Reload": "Ammo and reloading > Perfect reload",
	"gun/Charge": "Charging and bolt > Charging a shot",
	"gun/Bolt Action": "Charging and bolt > Bolt",
	"gun/Second shot (right mouse)": "Right mouse ability > Damage and rest",
	"gun/Kickback": "Right mouse ability > Throwing yourself (Kickback)",
	"gun/Clear Shots": "Popping enemy shots",
	"gun/Air Kick": "Pushed by your own shots > In the air",
	"gun/Blast Jump": "Pushed by your own shots > Blast jump",
	"gun/Charged shot (right mouse)": "Right mouse ability > Charged shot",
	"gun/Heat": "Heat > Overheating",
	"gun/Burn Out (right mouse)": "Right mouse ability > Burn Out",
	"Pistol/Second shot (right mouse)": "Right mouse ability > Which one, and the tossed bullet's rest",
	"Pistol/Charged shot (right mouse)": "Charged shot (right mouse) > Charge, damage and rest",
	"Assault rifle/Burn Out (right mouse)": "Burn Out (right mouse) > How it pours out",
	"Assault rifle/Heat": "Heat > Overheating",
	"Pistol tossed bullet/Look": "Tossed bullet (right mouse) > Look",
	"Pistol tossed bullet/Trail": "Tossed bullet (right mouse) > Trail",
	"Pistol tossed bullet/Flight": "Tossed bullet (right mouse) > Speed and arc",
	"Pistol tossed bullet/Shot in the air": "Tossed bullet (right mouse) > Hitting it in the air",
	"Pistol tossed bullet/Chain": "Tossed bullet (right mouse) > Bouncing from bullet to bullet",
	"Pistol burning bullet/": "Burning bullet (once you hit it) > Damage",
	"Pistol burning bullet/Look": "Burning bullet (once you hit it) > Look",
	"Pistol burning bullet/Trail": "Burning bullet (once you hit it) > Trail",
	"Pistol burning bullet/Flight": "Burning bullet (once you hit it) > Speed",
	"Assault rifle/Second shot (right mouse)": "Right mouse ability > Which one, and the grenade's rest and damage",
	"Assault rifle/Kickback": "Grenade (right mouse) > Throwing yourself as you fire it",
	"Assault rifle grenade/": "Grenade (right mouse) > Hitting something directly",
	"Assault rifle grenade/Look": "Grenade (right mouse) > Look",
	"Assault rifle grenade/Trail": "Grenade (right mouse) > Trail",
	"Assault rifle grenade/Flight": "Grenade (right mouse) > Speed and arc",
	"Assault rifle grenade/When it ends": "Grenade explosion when it touches something > Reach and damage",
	"Assault rifle grenade/Shot in the air": "Grenade explosion when you shoot it in the air > Reach and damage",
	"/Loadout": "On or off",
	"Sword/Exists": "On or off",
	"/Handling": "Weight",
	"/When it ends": "When it lands or explodes",
	"/Lasting": "Duration and stacking",
	"/While it's on": "What it does",
	"/Where it lands": "Flash where it lands",
	"Loadout/Loadout": "Firing and reloading while you switch",
	"Loadout/Shot feel": "Kick, shake and zoom of a shot",
	"Loadout/On the move": "Shooting while you move",
	"Camera/Recoil": "View climbing and coming back",
	"Switching/Swap time": "Switch time",
	"Carrying/Switching": "Keys, scroll and weapon wheel",
	"Carrying/Changing it": "Where you change what you carry",
	"Ammo/How it works": "Magazines and spare ammo",
	"Ammo/Refills": "Getting ammo back",
	"FX/Soft bullets": "Soft or sharp bullets",
	"FX/Bullet streaks": "Streaks on and off",
	"FX/Held weapon": "See-through weapon",
	"Gun motion/Placement": "Guns: where they sit",
	"Gun motion/Motion": "Guns: sway",
	"FX/Sword arc": "See-through glowing arc",
	"FX/Rope": "Rope look and feel",
	"Sword/Sword": "Only the sword",
	"Sword/Slowing down in bodies": "Blade slows as it cuts through",
	"Sword/Freezes": "Freezes when you cut and kill",
	"Sword/Lunge": "Pull toward enemies",
	"Sword/Curves": "Curves that show your speed's damage (every weapon)",
	"Sword/Slash step": "Step forward on every slash",
	"Sword/Look": "Colors, trail and sparks",
	"Sword/Moves": "Special cuts (dash, plunge, slide, hook)",
	"Sword/Cuts": "Angles and width of the cuts",
	"Sword/Motion": "Camera and carry pose",
	"Sword/Feel": "Swing animation",
	"Player/Sprint": "Sprint and walk",
	"Player/Air": "Steering",
	"Player/Attacking in the air": "Floating while you attack",
	"Player/Down": "Crawling when down",
	"Player/Body": "Size and eye height",
	"Player/Souls rules": "On and off",
	"Dash/Souls rules": "Its dash",
	"Mantle/Mantle": "Reach and time",
	"Wall-run/Wall": "Getting onto and staying on the wall",
	"Grapple/Hook": "Range and cooldown",
	"Grapple/Reel": "Pulling you in",
	"Grapple/Arrival": "When you arrive",
	"Grapple/Look": "Launcher, chain and claw",
	"Grapple/Feel": "Rope look and feel",
	"Grapple/Flow": "Mixing it with other moves",
	"Grapple/Friends": "Hooking friends",
	"Movement feel/": "All of it at once",
	"FX/Hit numbers and words together": "Numbers and words together",
	"FX/Damage numbers": "The numbers",
	"Fight feel/Your hits": "Freeze, shake and lean",
	"Fight feel/Your kills": "Freeze, shake and last kill",
	"Fight feel/Your parries": "Freeze, flash and burst",
	"Fight feel/Getting hit": "Freeze, shake and jolt",
	"Fight feel/": "Freezes, shakes and kicks",
	"FX/Feel": "All hit freezes",
	"FX/Flash where it lands": "Flash where a hit lands (all weapons)",
	"Parry glass/": "The air cracks like glass > On and off",
	"Parry glass/The crack": "The air cracks like glass > The crack",
	"Parry glass/How it looks": "The air cracks like glass > How it looks",
	"Parry glass/How it falls": "The air cracks like glass > How it falls",
	"HUD/Parry ring": "Ring round the crosshair",
	"HUD/Red flash": "Red flash over the screen",
	"FX/Flying bits": "Pieces of the body",
	"FX/Transparency": "Opacity of all effects",
	"HUD/Indicators": "On and off",
	"HUD/Crosshair look": "Look > Every crosshair",
	"HUD/Dot": "Look > Weapons with the dot",
	"HUD/Small cross": "Look > Weapons with the small cross",
	"HUD/Cross and circle": "Look > Weapons with the cross or the circle",
	"Engine/Frame rate": "Frame rate limit and vsync",
	"HUD/Health ring": "Health and dashes",
	"HUD/Rings round the crosshair": "Reload, charge and ammo",
	"HUD/Heat arc": "Heat of a gun that overheats",
	"HUD/Low on health": "When you count as low on health",
	"HUD/Low health edge": "Dark edge on low health",
	"HUD/Lava warning": "Lava under you",
	"HUD/Whole HUD": "Opacity of the whole HUD",
	"HUD colors/What colours mean": "Colors",
	"HUD colors/Text": "Edge round text",
	"Lab/Numbers on screen": "Fps and speed (top right)",
	"HUD/Speed number": "Speed under the crosshair",
	"Run/": "Duration",
	"Countdown/": "Look",
	"Fight UI/Small bars": "Normal enemies",
	"Fight UI/Boss bar": "Bosses",
	"Fight UI/Both bars": "Normal enemies and bosses",
	"Attack colors": "What the colors mean",
	"Threat ring": "The ring round the crosshair",
	"Style meter/": "Points and ranks",
	"Style meter/Heals": "More healing at high ranks",
	"Style meter/Different things": "Different things pay more",
	"Style meter/Freshness": "Same attack again gives less",
	"Conditions/": "On and off",
	"Conditions/Enemy tiers": "Enemy and boss resistance",
	"Conditions/Looks": "Build-up rings",
	"Conditions/Test": "Try one on enemies",
	"Sky/": "The sky itself",
	"Sky/Fights": "During fights",
	"Sky zones/": "Different skies in different places",
	"Talking/": "Walking away",
	"Arcade/": "The machines",
	"Arcade Grandma/": "Grandma",
	"Arcade Ritual God/": "Ritual God",
	"Controller/Look": "Turning the view",
	"Camera/Tilt": "Leaning",
	"Camera/Landing": "Landing dips",
	"Debug/Debug Draw": "Yours and the level's",
	"Debug/Boss Attacks": "Enemy attack zones",
	"Online/": "Connection",
}

## The sections that come as many of a kind: [their prefix, their tab, one category for all ("" = one
## each, named after the prefix)].
const KINDS := [
	["Condition: ", "Status effects", ""],
	["Reaction: ", "Status effects", "When two combine (reactions)"],
]

## Everything that explodes: its section -> the title its settings sit under ("" = alone in its category).
const EXPLOSIONS := {
	"Assault rifle grenade explosion": "Grenade explosion when it touches something",
	"Assault rifle grenade air explosion": "Grenade explosion when you shoot it in the air",
	"Fire bow explosion": "Arrow explosion",
	"Bomb launcher explosion": "Bomb explosion",
	"Barrel explosion": "",
	"Mine explosion": "",
	"Gunner rock explosion": "Rock explosion",
	"Gunner falling star explosion": "Falling star explosion",
	"Gunner oil glob explosion": "Oil glob explosion",
	"Gunner mine explosion": "Mine explosion",
	"Gunner sticking orb explosion": "Sticking orb explosion",
	"Heartthrob explosion": "Heart explosion",
}

## Sparks that sit with what makes them: their section -> the title they fold under (after ">": the small heading).
const SPARKS_OF := {
	"Pistol hit sparks": "Hit sparks",
	"Assault rifle hit sparks": "Hit sparks",
	"Shotgun hit sparks": "Hit sparks",
	"Rail hit sparks": "Hit sparks",
	"Sniper hit sparks": "Hit sparks",
	"Sword hit sparks": "Hit sparks",
	"Fire bow hit sparks": "Hit sparks",
	"Bomb launcher hit sparks": "Hit sparks",
	"Boomerang hit sparks": "Hit sparks",
	"Hammer hit sparks": "Hit sparks",
	"Plasma whip hit sparks": "Hit sparks",
	"Chainsaw hit sparks": "Hit sparks",
	"Test launcher hit sparks": "Hit sparks",
	"Pistol burning bullet hit sparks": "Burning bullet (once you hit it) > Sparks off enemies",
	"Assault rifle grenade hit sparks": "Grenade explosion when it touches something > Sparks off enemies",
	"Assault rifle grenade air hit sparks": "Grenade explosion when you shoot it in the air > Sparks off enemies",
	"Punch hit sparks": "Punch hit sparks",
	"Parried shot hit sparks": "Parried shot hit sparks",
	"Slam hit sparks": "Hit sparks",
	"Slam pieces": "Pieces of the floor",
	"Hook sparks": "Sparks when the claw bites a wall",
	"Hook pieces": "Pieces of the wall it bites",
	"Hook blood sparks": "Blood when it bites an enemy",
	"Heal flask burst sparks": "Burst sparks",
	"Lava burn burst sparks": "Burst sparks",
	"Breaking cover burst sparks": "Burst sparks",
}

static var _places := {}   # places(), worked out once
static var _apart := {}   # section -> its groups that are listed apart from it, worked out once


static func tab_names() -> Array[String]:
	var out: Array[String] = []
	for t: Array in TABS:
		out.append(t[0])
	return out


## Every place it names, in order: "Section" or "Section/Group" -> [tab, category].
static func places() -> Dictionary:
	if _places.is_empty():
		for t: Array in TABS:
			for c: Array in t[1]:
				for entry: String in c[1]:
					_places[entry] = [t[0], c[0]]
	return _places


## A group listed apart from the rest of its section ("Player/Air"), not a whole section.
static func is_group(entry: String) -> bool:
	return entry.contains("/") and places().has(entry)


## The section an entry belongs to.
static func section_of(entry: String) -> String:
	return entry.get_slice("/", 0) if is_group(entry) else entry


## The groups of a section that are listed apart from it.
static func groups_apart(section: String) -> PackedStringArray:
	if _apart.is_empty():
		for entry: String in places():
			if is_group(entry):
				(_apart.get_or_add(entry.get_slice("/", 0), []) as Array).append(entry.get_slice("/", 1))
	return PackedStringArray(_apart.get(section, []))


## Where an entry is shown: [tab, category]. For a section that isn't listed, `tab` is the one it asks for itself, and `of_fight`
## says it's an enemy's or its arena's (an enemy's "Hasp: move leap" sits with the rest of the Hasp).
static func place_of(entry: String, tab: String, of_fight: bool) -> Array:
	if places().has(entry):
		return places()[entry]
	for k: Array in KINDS:
		if entry.begins_with(k[0]):
			return [k[1], k[2] if k[2] != "" else entry.trim_prefix(k[0])]
	if of_fight or (tab in ["", "Enemies"] and entry.contains(": ")):   # ("" = it isn't in this place)
		return ["Enemies", entry.get_slice(": ", 0)]
	return [tab if tab != "" else entry, entry]


## A section's name inside its category ("Hasp: move leap" -> "Leap"). (One may have a name given: LabSection.shown_as.)
static func short_name(section: String) -> String:
	var s := section.get_slice(": ", 1) if section.contains(": ") else section
	if s.begins_with("move "):   # ("move leap hit 1" -> "Leap: hit 1")
		s = s.trim_prefix("move ").replace(" hit ", ": hit ")
	elif s.begins_with("part "):
		s = "Body part: " + s.trim_prefix("part ")
	elif s.begins_with("reflex "):
		s = "Reaction " + s.trim_prefix("reflex ")
	elif s == "kill bits":   # (the simple death's; the other three are only for the big one: KillLook.big_explosion)
		s = "kill sparks"
	elif s in ["kill sparks", "kill chunks", "kill embers"]:
		s = "big death explosion: " + s.trim_prefix("kill ")
	return s.left(1).to_upper() + s.substr(1)


## The title of its enemy that a section, or a group of it, folds under with others ("" = none: it has its own title there).
static func title_over(section: String, group: String) -> String:
	if not section.contains(": "):
		return ""
	var part := section.get_slice(": ", 1)
	return DEATH if part in DEATH_SECTIONS or [part, group] == DEATH_GROUP else ""


## The group a setting of a section that isn't in this place is under ("" = in none, or not known).
static func group_when_away(section: String, setting: String) -> String:
	var split: Dictionary = SPLITS.get(section, {})
	for group: String in split:
		if (split[group] as Array).has(setting):
			return group
	var groups := LabDocs.groups_of(setting)   # (of every script with one called that: the one that belongs here, else the only one)
	for group: String in groups:
		if is_group("%s/%s" % [section, group]) or title_over(section, group) != "":
			return group
	return groups[0] if groups.size() == 1 else ""


## A group that isn't with the rest of its section, but has a title of its own under that one.
static func stands_apart(section: String, group: String) -> bool:
	return title_over(section, group) != "" and not section.get_slice(": ", 1) in DEATH_SECTIONS


## An explosion's group as it's shown: "Grenade explosion when it touches something > Sparks: flight".
static func _explosion_group(section: String, group: String) -> String:
	var of := section.trim_suffix(" sparks")
	var title: String = EXPLOSIONS[of]
	if group == "What lies around":
		group = "Throwing what lies around"
	elif section != of and group != "Sparks":
		group = "Sparks: " + group.left(1).to_lower() + group.substr(1)
	return group if title == "" else title + " > " + group


## A group as it's shown ("" when it has no name of its own and none was given).
static func group_name(section: String, group: String) -> String:
	if group != "" and EXPLOSIONS.has(section.trim_suffix(" sparks")):
		return _explosion_group(section, group)
	if group != "" and SPARKS_OF.has(section):
		var title: String = SPARKS_OF[section]
		if not title.contains(" > "):
			return title + " > " + group
		return title if group == "Sparks" else "%s: %s" % [title, group.left(1).to_lower() + group.substr(1)]
	var own := "%s/%s" % [section, group]
	if GROUP_NAMES.has(own):
		return GROUP_NAMES[own]
	if is_gun(section) and GROUP_NAMES.has("gun/" + group):
		return GROUP_NAMES["gun/" + group]
	return String(GROUP_NAMES.get("/" + group, group)) if group != "" else ""


static func is_gun(section: String) -> bool:
	return places().get(section + " shots", [""])[0] == "Weapons"


## Its settings are sorted in a way of its own: regroup gives another order than for the rest of its kind.
static func has_own_order(section: String) -> bool:
	return SPLITS.has(section) or section.ends_with(" hit sparks")


## A section's settings with the ones named in SPLITS put under the group they're shown in.
static func regroup(section: String, props: Array) -> Array:
	var split: Dictionary = SPLITS.get(section, {})
	var to := {}   # setting -> its group
	for g: String in split:
		for p: String in split[g]:
			to[p] = g
	var groups := {"": []}   # group -> its settings, in order
	var group := ""
	for info: Dictionary in props:
		if info["usage"] & PROPERTY_USAGE_GROUP:
			group = String(info["name"])
			if not groups.has(group):
				groups[group] = []
			continue
		var g: String = to.get(String(info["name"]), group)
		if not groups.has(g):
			groups[g] = []
		(groups[g] as Array).append(info)
	var out: Array = []
	for g: String in groups:
		if (groups[g] as Array).is_empty():
			continue
		if split.has(g):   # (what the group had stays in its script's order, then the ones listed there, in that order)
			var order: Array = split[g]
			var own: Array = (groups[g] as Array).filter(func(info: Dictionary) -> bool: return not order.has(String(info["name"])))
			var listed: Array = (groups[g] as Array).filter(func(info: Dictionary) -> bool: return order.has(String(info["name"])))
			listed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return order.find(String(a["name"])) < order.find(String(b["name"])))
			groups[g] = own + listed
		groups[g] = _switch_first(groups[g])
		if section.ends_with(" hit sparks"):   # (how many and how fast first, as for any sparks)
			var first := func(i: Dictionary) -> bool: return String(i["name"]).begins_with("hit_bits")
			groups[g] = (groups[g] as Array).filter(first) + (groups[g] as Array).filter(func(i: Dictionary) -> bool: return not first.call(i))
		if g != "":
			out.append({"name": g, "usage": PROPERTY_USAGE_GROUP, "hint_string": "", "type": TYPE_NIL})
		out.append_array(groups[g])
	return out


## A group's on/off switch comes first ("speed_lines" before "speed_lines_color"), the rest as it was.
static func _switch_first(infos: Array) -> Array:
	for info: Dictionary in infos:
		var n := String(info["name"])
		var stem := n.trim_suffix("s")
		if int(info["type"]) == TYPE_BOOL and (n in ["enabled", "on", "shown"] or n.ends_with("_enabled") \
				or infos.any(func(o: Dictionary) -> bool: return String(o["name"]).begins_with(stem + "_") or String(o["name"]).begins_with(n + "_"))):
			var rest := infos.filter(func(o: Dictionary) -> bool: return o != info)
			return [info] + rest
	return infos
