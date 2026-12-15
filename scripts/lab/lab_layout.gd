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
		["Jumping and air", ["Player/Air", "Player/Attacking in the air", "Double jump", "Air jump"]],
		["Dash", ["Dash"]],
		["Slide and crouch", ["Slide"]],
		["Climbing ledges (mantle)", ["Mantle"]],
		["Wall-run", ["Wall-run"]],
		["Grapple hook", ["Grapple"]],
		["Slam", ["Slam"]],
		["Swimming", ["Swimming"]],
		["Speed lines", ["HUD/Speed lines"]],
		["Shake and view kick", ["Movement feel"]],
		["Your body", ["Player"]],
	]],
	["Weapons", [
		["All weapons", ["Switching", "Carrying", "Loadout", "Ammo"]],
		["How guns sit and sway", ["Gun motion"]],
		["Pistol", ["Pistol shots", "Pistol"]],
		["Assault rifle", ["Assault rifle shots", "Assault rifle"]],
		["Shotgun", ["Shotgun shots", "Shotgun"]],
		["Rail", ["Rail shots", "Rail"]],
		["Sniper", ["Sniper shots", "Sniper"]],
		["Sword", ["Sword"]],
		["Punch and parry", ["Melee"]],
		["Fire bow", ["Fire bow shots", "Fire bow"]],
		["Bomb launcher", ["Bomb launcher shots", "Bomb launcher"]],
		["Boomerang", ["Boomerang shots", "Boomerang"]],
		["Hammer", ["Hammer"]],
		["Plasma whip", ["Plasma whip"]],
		["Chainsaw", ["Chainsaw"]],
		["Landing marker", ["Landing marker"]],
	]],
	["Hits & kills", [
		["Damage numbers", ["FX/Damage numbers", "FX/Hit numbers and words together"]],
		["Words over enemies", ["FX/Words over enemies"]],
		["Freeze and slow motion", ["FX/Feel"]],
		["When you hit", ["Fight feel/Your hits"]],
		["When you kill", ["Fight feel/Your kills", "Kill moment"]],
		["When you parry", ["Fight feel/Your parries"]],
		["When you get hit", ["Fight feel/Getting hit"]],
		["Soft or hard flashes", ["FX/Soft glow"]],
		["How see-through effects are", ["FX/Transparency"]],
		["Effects on and off", ["FX"]],
		["All of it at once", ["Fight feel"]],
	]],
	["Enemies", [
		["All enemies", ["Lab/All enemies"]],
		["Health bars", ["Fight UI/Small bars", "Fight UI/Boss bar"]],
		["Attack warnings", ["Fight UI/Attack warnings", "HUD/Edge arrows and warnings"]],
		["How they read you", ["Reading you"]],
		["Practice targets", ["Targets"]],
	]],
	["Status effects", [
		["All status effects", ["Conditions"]],
		["Names and rings over enemies", ["FX/Conditions on enemies"]],
	]],
	["Health & style", [
		["Your health", ["Player/Health"]],
		["Healing", ["Healing"]],
		["Heal flask", ["Heal flask"]],
		["Rip it out", ["Rip it out"]],
		["Style meter", ["Style meter"]],
		["Style meter on screen", ["Style meter UI"]],
	]],
	["Screen", [
		["Crosshair", ["HUD/Indicators", "HUD/Crosshair color", "HUD/Hit marker", "HUD/Rings round the crosshair"]],
		["Words under the crosshair", ["HUD/Words under the crosshair"]],
		["Health and ammo panel", ["HUD/Panel"]],
		["Kills and coins", ["HUD/Corner counters"]],
		["3-2-1 countdown", ["Countdown", "Run"]],
		["Screen flashes", ["HUD/Flashes over the screen"]],
		["Where you got hit from", ["HUD/Where you got hit from"]],
		["Whole HUD", ["HUD/Whole HUD"]],
		["HUD colors", ["HUD colors"]],
		["Death screen", ["Fight UI"]],
		["Between levels", ["Transition"]],
	]],
	["World", [
		["Sky", ["Sky", "Sky zones"]],
		["Outlines, fog and lava", ["Look"]],
		["Shadows", ["Engine/Contact shadows"]],
		["Doors", ["Lab/All doors", "Doors"]],
		["Surfaces", ["Lab/Surfaces"]],
		["People talking", ["Talking", "NPCs"]],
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
		["Camera movement", ["Camera"]],
		["Mouse", ["Player/Mouse"]],
		["Controller", ["Controller"]],
		["Using things", ["Using things"]],
	]],
	["Testing", [
		["Where you start", ["Lab"]],
		["Frame rate display and Lab panel", ["Lab/Lab panel"]],
		["Graphics and window", ["Engine"]],
		["Debug drawing", ["Debug"]],
		["Test launcher", ["Test launcher"]],
		["Your state", ["Your state"]],
		["Run recordings", ["Telemetry"]],
		["Online", ["Online"]],
	]],
]

## A group's shown name where its own says too little ("Section/Group", or "/Group" for every section).
const GROUP_NAMES := {
	"/Loadout": "Carry it or not",
	"Loadout/Loadout": "Firing and reloading while you switch",
	"/Pop": "Throwing enemies up (pop)",
	"/Clear Shots": "Popping enemy shots",
	"/Stance Spread": "Spread when moving",
	"/Aim (ADS)": "Aiming down sights",
	"/Where it lands": "Flash where it lands",
	"/Second shot (right mouse)": "Right mouse",
	"/Handling": "Weight",
	"FX/Hit numbers and words together": "Numbers and words together",
	"Player/Air": "Jumping",
	"HUD/Crosshair color": "Color",
	"HUD/Indicators": "What shows in the middle",
	"FX/Damage numbers": "The numbers",
	"Style meter/General": "Ranks",
	"Fight UI/Small bars": "Normal enemies",
	"Fight UI/Boss bar": "Bosses",
	"Fight UI/Attack warnings": "From enemies",
	"HUD/Edge arrows and warnings": "From bosses' shots and off-screen",
}

## The sections that come as many of a kind: [their prefix, their tab, one category for all ("" = one
## each, named after the prefix)].
const KINDS := [
	["Condition: ", "Status effects", ""],
	["Reaction: ", "Status effects", "When two meet (reactions)"],
]


static func tab_names() -> Array[String]:
	var out: Array[String] = []
	for t: Array in TABS:
		out.append(t[0])
	return out


## Every place it names: "Section" or "Section/Group" -> [tab, category].
static func places() -> Dictionary:
	var out := {}
	for t: Array in TABS:
		for c: Array in t[1]:
			for e: String in c[1]:
				out[e] = [t[0], c[0]]
	return out


## Where a section that isn't listed goes: [tab, category]. `tab`: the one it names itself; `kit`: a
## fight's own (an enemy's "Hasp: move leap" sits with the rest of the Hasp).
static func place_unlisted(section: String, tab: String, kit: bool) -> Array:
	for k: Array in KINDS:
		if section.begins_with(k[0]):
			return [k[1], k[2] if k[2] != "" else section.trim_prefix(k[0])]
	if kit:
		return ["Enemies", section.get_slice(": ", 0)]
	return [tab if tab != "" else section, section]


## A section's name inside its category ("Hasp: move leap" -> "Move leap").
static func short_name(section: String) -> String:
	var s := section.get_slice(": ", 1) if section.contains(": ") else section
	return s.left(1).to_upper() + s.substr(1)


static func group_name(section: String, group: String) -> String:
	return String(GROUP_NAMES.get("%s/%s" % [section, group], GROUP_NAMES.get("/" + group, group)))
