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
		["Jumping", ["Player/Jump", "Double jump", "Air jump"]],
		["Steering and floating in the air", ["Player/Air", "Player/Attacking in the air"]],
		["Dash", ["Dash"]],
		["Slide and crouch", ["Slide"]],
		["Climbing ledges", ["Mantle"]],
		["Wall-run", ["Wall-run"]],
		["Grapple hook", ["Grapple", "FX/Rope"]],
		["Slam", ["Slam"]],
		["Swimming", ["Swimming"]],
		["Speed lines", ["HUD/Speed lines"]],
		["Screen shake and view kick from moves", ["Movement feel"]],
		["Your height", ["Player"]],
	]],
	["Weapons", [
		["Pistol", ["Pistol shots", "Pistol"]],
		["Assault rifle", ["Assault rifle shots", "Assault rifle", "Assault rifle grenade"]],
		["Shotgun", ["Shotgun shots", "Shotgun"]],
		["Rail", ["Rail shots", "Rail"]],
		["Sniper", ["Sniper shots", "Sniper"]],
		["Sword", ["Sword", "FX/Sword arc"]],
		["Punch and parry", ["Melee"]],
		["Fire bow", ["Fire bow shots", "Fire bow"]],
		["Bomb launcher", ["Bomb launcher shots", "Bomb launcher"]],
		["Boomerang", ["Boomerang shots", "Boomerang"]],
		["Hammer", ["Hammer"]],
		["Plasma whip", ["Plasma whip"]],
		["Chainsaw", ["Chainsaw"]],
		["All guns: bullets, shells and holes", ["FX/Soft bullets", "FX/Bullet streaks", "FX/Bullet holes", "FX/Shell casings"]],
		["All guns: recoil and shot feel", ["Loadout", "Camera/Recoil"]],
		["All guns: ammo", ["Ammo"]],
		["All weapons: switching and carrying", ["Switching", "Loadout/Loadout", "Carrying"]],
		["All weapons: how they look in your hands", ["FX/Held weapon", "Gun motion"]],
		["Landing ring (bow and bombs)", ["Landing marker"]],
	]],
	["Hits & kills", [
		["Damage numbers", ["FX/Damage numbers", "FX/Hit numbers and words together"]],
		["Words over enemies", ["FX/Words over enemies"]],
		["When you hit", ["Fight feel/Your hits", "FX/Flash where it lands", "FX/Flying bits"]],
		["When you kill", ["Fight feel/Your kills", "FX/Kill burst"]],
		["When you kill a boss", ["FX/Boss kill", "Kill moment"]],
		["When you parry", ["Fight feel/Your parries", "HUD/Parry ring"]],
		["When you get hit", ["Fight feel/Getting hit", "Player/Knockback", "HUD/Red flash", "HUD/Where you got hit from"]],
		["Explosions and ground rings", ["FX/Explosions", "FX/Ground rings"]],
		["Soft or sharp flashes", ["FX/Soft glow"]],
		["All effects at once", ["Fight feel", "FX/Feel", "FX/Transparency"]],
	]],
	["Enemies", [
		["All enemies", ["Lab/All enemies"]],
		["Health bars", ["Fight UI/Small bars", "Fight UI/Boss bar"]],
		["Attack warnings", ["Fight UI/Attack warnings", "HUD/Edge arrows and warnings"]],
		["How they react to what you do", ["Reading you"]],
		["Practice targets", ["Targets"]],
	]],
	["Status effects", [
		["All status effects", ["Conditions"]],
		["Names and rings over enemies", ["FX/Conditions on enemies"]],
		["Colour at the screen's edges", ["HUD/Status edge"]],
	]],
	["Health & style", [
		["Your health", ["Player/Health"]],
		["Healing by fighting", ["Healing"]],
		["Heal flask", ["Heal flask"]],
		["Rip it out (health from enemies)", ["Rip it out"]],
		["Style meter: points and ranks", ["Style meter"]],
		["Style meter: on screen", ["Style meter UI"]],
		["Souls rules (experiment)", ["Player/Souls rules", "Dash/Souls rules"]],
	]],
	["HUD & screen", [
		["Crosshair", ["HUD/Indicators", "HUD/Crosshair color"]],
		["Hit marker", ["HUD/Hit marker"]],
		["Rings round the crosshair", ["HUD/Health ring", "HUD/Rings round the crosshair"]],
		["Words under the crosshair", ["HUD/Words under the crosshair"]],
		["Health and ammo panel", ["HUD/Panel"]],
		["Kills and coins", ["HUD/Corner counters"]],
		["Low health and lava warnings", ["HUD/Low health edge", "HUD/Lava warning"]],
		["Perfect dodge", ["HUD/Perfect dodge"]],
		["3-2-1 countdown", ["Run", "Countdown"]],
		["Whole HUD and its colors", ["HUD/Whole HUD", "HUD colors"]],
		["Fps and speed numbers", ["Lab/Numbers on screen", "HUD/Speed number"]],
		["Death screen", ["Fight UI"]],
		["Fading between levels", ["Transition"]],
		["Graphics and window", ["Engine"]],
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
		["Leaning and landing dips", ["Camera"]],
		["Mouse", ["Player/Mouse"]],
		["Controller", ["Controller"]],
		["Using things (E)", ["Using things"]],
	]],
	["Testing", [
		["Where you start", ["Lab"]],
		["Game speed and slow motion key", ["FX/Game speed"]],
		["This Lab panel", ["Lab/Lab panel"]],
		["Show hitboxes and other debug lines", ["Debug"]],
		["Fire any shot file", ["Test launcher"]],
		["Limits for fast, falling and low health", ["Your state"]],
		["Run recordings", ["Telemetry"]],
		["Online", ["Online", "Player/Down", "Grapple/Friends"]],
	]],
]

## Settings that sit apart from the rest of their script's group: section -> group -> its settings.
## (Every other setting stays in the @export_group it's written in.)
const SPLITS := {
	"FX": {
		"Boss kill": ["finisher_enabled", "finisher_slowmo", "finisher_time"],
		"Game speed": ["world_time_scale", "slowmo_key", "slowmo_key_speed"],
		"Bullet streaks": ["tracers_enabled"],
		"Bullet holes": ["bullet_holes_enabled", "max_bullet_holes"],
		"Shell casings": ["casings_enabled", "max_casings"],
		"Flash where it lands": ["impacts_enabled", "hit_flash_opacity", "hit_flash_fade_out"],
		"Kill burst": ["kill_bursts_enabled", "kill_opacity", "kill_fade_out"],
		"Held weapon": ["weapon_opacity"],
		"Sword arc": ["slash_opacity"],
		"Rope": ["rope_opacity", "rope_fade_in", "rope_fade_out"],
		"Explosions": ["explosion_opacity", "explosion_fade_out"],
		"Ground rings": ["wave_opacity", "wave_fade_out"],
		"Flying bits": ["bits_opacity"],
	},
	"HUD": {
		"Speed number": ["show_speed"],
		"Lava warning": ["lava_warning", "lava_opacity"],
		"Health ring": ["crosshair_ring", "ring_opacity", "ring_radius", "dash_dot_gap", "ring_fade_after"],
		"Rings round the crosshair": ["reload_style", "reload_ring_radius", "low_ammo_at"],
		"Low health edge": ["low_health_edge", "low_health_at", "low_health_strength"],
		"Panel": ["panel_opacity"],
		"Red flash": ["hurt_flash", "hurt_flash_color", "hurt_flash_fade_in", "hurt_flash_time"],
		"Parry ring": ["parry_ring", "parry_ring_fade_in", "parry_ring_time"],
		"Perfect dodge": ["dodge_fade_in", "dodge_time", "dodge_frame"],
		"Status edge": ["condition_edge"],
	},
	"Player": {
		"Jump": ["jump_velocity", "gravity", "coyote_time", "jump_buffer_time", "variable_jump", "jump_cut"],
		"Knockback": ["hurt_knockback"],
		"Health": ["kill_plane_y"],
	},
	"Dash": {"Perfect Dodge": ["dash_iframes"]},
	"Grapple": {"Slingshot": ["slingshot", "slingshot_boost", "slingshot_up"]},
	"Lab": {"Numbers on screen": ["show_stats"]},
	"Sword": {
		"Slowing down in bodies": ["blade_drag", "drag_speed", "hit_kick", "hitstop", "finisher_hitstop"],
		"Killing in one cut": ["one_cut_kills", "one_cut_health", "one_cut_power"],
		"Swing": ["steer_cuts", "steer_flick", "quick_cut"],
		"Moves": ["dash_cuts_each"],
		"Look": ["reach_glint", "speed_trail"],
	},
}

## A group's shown name where its own says too little: "Section/Group"; "gun/Group" for every gun;
## "/Group" for every section. "Section/" names the settings that are in no group. "A > B" puts it
## inside A with the others named so, under a small title B.
const GROUP_NAMES := {
	"gun/Loadout": "Carry it or not",
	"gun/Damage": "Damage and range > Damage",
	"gun/Pellets": "Damage and range > Pellets and range",
	"gun/Point Blank": "Damage and range > Up close",
	"gun/Bullet Drop": "Damage and range > Bullet drop",
	"gun/Accuracy": "Accuracy and spread > While shooting",
	"gun/Stance Spread": "Accuracy and spread > While moving, still or crouched",
	"gun/Recoil": "Recoil and weight > Recoil",
	"gun/How heavy a shot feels": "Recoil and weight > How heavy a shot feels",
	"gun/Handling": "Recoil and weight > How heavy it is in your hands",
	"gun/Aim (ADS)": "Aiming > Aiming down sights",
	"gun/Controller": "Aiming > Controller aim help",
	"gun/Magazine": "Ammo and reloading > Magazine",
	"gun/Active Reload": "Ammo and reloading > Perfect reload",
	"gun/Charge": "Charging and bolt > Charging a shot",
	"gun/Bolt Action": "Charging and bolt > Bolt",
	"gun/Second shot (right mouse)": "Right mouse ability > Damage and rest",
	"gun/Kickback": "Right mouse ability > Throwing yourself (Kickback)",
	"gun/Pop": "Right mouse ability > Throwing enemies up (Pop)",
	"gun/Clear Shots": "Popping enemy shots",
	"gun/Air Kick": "Pushed by your own shots > In the air",
	"gun/Blast Jump": "Pushed by your own shots > Blast jump",
	"Assault rifle/Second shot (right mouse)": "Grenade (right mouse) > Rest and damage",
	"Assault rifle/Kickback": "Grenade (right mouse) > Throwing yourself as you fire it",
	"Assault rifle grenade/": "Grenade (right mouse) > Hitting something directly",
	"Assault rifle grenade/Look": "Grenade (right mouse) > Look",
	"Assault rifle grenade/Trail": "Grenade (right mouse) > Trail",
	"Assault rifle grenade/Flight": "Grenade (right mouse) > Speed and arc",
	"Assault rifle grenade/When it ends": "Grenade (right mouse) > Explosion when it touches something",
	"Assault rifle grenade/Shot in the air": "Grenade (right mouse) > Explosion when you shoot it in the air",
	"/Loadout": "Carry it or not",
	"/Handling": "Weight",
	"/When it ends": "When it lands or explodes",
	"/Lasting": "How long it lasts",
	"/While it's on": "What it does",
	"/Where it lands": "Flash where it lands",
	"Loadout/Loadout": "Firing and reloading while you switch",
	"Loadout/Shot feel": "Kick, shake and zoom of a shot",
	"Loadout/On the move": "Shooting while you move",
	"Camera/Recoil": "View climbing and coming back",
	"Switching/Swap time": "How long a switch takes",
	"Carrying/Switching": "Keys, scroll and weapon wheel",
	"Carrying/Changing it": "Where you change what you carry",
	"Ammo/How it works": "Magazines and spare ammo",
	"Ammo/Refills": "Getting ammo back",
	"FX/Soft bullets": "Soft or sharp bullets",
	"FX/Bullet streaks": "Streaks on and off",
	"FX/Held weapon": "See-through weapon",
	"Gun motion/Placement": "Where it sits",
	"Gun motion/Motion": "How it sways",
	"FX/Sword arc": "See-through glowing arc",
	"FX/Rope": "Rope look and feel",
	"Sword/Sword": "Carry it or not",
	"Sword/Momentum": "More damage when you move fast",
	"Sword/Slowing down in bodies": "Blade slows as it cuts through",
	"Sword/Lunge": "Pull toward enemies",
	"Sword/Look": "Colors, trail and sparks",
	"Sword/Moves": "Special cuts (dash, plunge, slide, hook)",
	"Sword/Cuts": "Angles and width of the cuts",
	"Sword/Motion": "Camera and carry pose",
	"Sword/Feel": "How the swing moves",
	"Sword/Sway": "How it sways in your hands",
	"Player/Sprint": "Sprint and walk",
	"Player/Jump": "Jump",
	"Player/Air": "Steering",
	"Player/Attacking in the air": "Floating while you attack",
	"Player/Down": "Crawling when down",
	"Player/Body": "Size and eye height",
	"Player/Health": "Health",
	"Player/Knockback": "How far it pushes you",
	"Player/Souls rules": "On and off",
	"Dash/Souls rules": "Its dash",
	"Mantle/Mantle": "Reach and time",
	"Wall-run/Wall": "Getting onto and staying on the wall",
	"Grapple/Hook": "Range and cooldown",
	"Grapple/Reel": "Pulling you in",
	"Grapple/Arrival": "When you arrive",
	"Grapple/Feel": "Rope look and feel",
	"Grapple/Flow": "Mixing it with other moves",
	"Grapple/Friends": "Hooking friends",
	"Movement feel/": "All of it at once",
	"FX/Hit numbers and words together": "Numbers and words together",
	"FX/Damage numbers": "The numbers",
	"Fight feel/Your hits": "Freeze, shake and lean",
	"Fight feel/Your kills": "Freeze, shake and last kill",
	"Fight feel/Your parries": "Freeze, flash and burst",
	"Fight feel/Getting hit": "Shake and jolt",
	"Fight feel/": "Freezes, shakes and kicks",
	"FX/Feel": "All hit freezes",
	"FX/Flash where it lands": "Flash where a hit lands (all weapons)",
	"FX/Boss kill": "Slow motion",
	"Kill moment/": "Your view turns to it",
	"HUD/Parry ring": "Ring round the crosshair",
	"HUD/Red flash": "Red flash over the screen",
	"HUD/Where you got hit from": "Red arc that shows from where",
	"FX/Ground rings": "Rings along the ground",
	"FX/Transparency": "How solid all effects are",
	"HUD/Indicators": "On and off",
	"HUD/Crosshair color": "Color",
	"Engine/Frame rate": "Frame rate limit and vsync",
	"HUD/Health ring": "Health and dashes",
	"HUD/Rings round the crosshair": "Reload, charge and ammo",
	"HUD/Low health edge": "Dark edge on low health",
	"HUD/Lava warning": "Lava under you",
	"HUD/Whole HUD": "How solid everything is",
	"HUD colors/What colours mean": "Colors",
	"HUD colors/Text": "Edge round text",
	"Lab/Numbers on screen": "Fps and speed (top right)",
	"HUD/Speed number": "Speed under the crosshair",
	"Run/": "How long it counts",
	"Countdown/": "Look",
	"Fight UI/Small bars": "Normal enemies",
	"Fight UI/Boss bar": "Bosses",
	"Fight UI/Attack warnings": "From enemies",
	"HUD/Edge arrows and warnings": "Arrows at the screen's edge",
	"Style meter/": "Points and ranks",
	"Style meter/Heals": "More healing at high ranks",
	"Style meter/Freshness": "Same attack again gives less",
	"Conditions/": "On and off",
	"Conditions/Enemy tiers": "How well strong enemies and bosses resist",
	"Conditions/Looks": "Build-up rings",
	"Conditions/Test": "Try one on yourself or enemies",
	"Sky/": "The sky itself",
	"Sky/Fights": "During fights",
	"Sky zones/": "Different skies in different places",
	"Talking/": "Walking away",
	"Controller/Look": "Turning the view",
	"Camera/Tilt": "Leaning",
	"Camera/Landing": "Landing dips",
	"Debug/Debug Draw": "Yours and the level's",
	"Debug/Boss Attacks": "Enemy attack zones",
	"Online/": "Connection",
}

## A setting's shown name and description where its own say too little: "Section/setting", or "/setting"
## for every section -> [name, description ("" = its own)].
const SETTING_NAMES := {
	"/second_rounds": ["Bullets used", "how many bullets one right mouse click uses. More: more damage, an emptier magazine (with fewer left, it uses those)"],
	"/second_damage": ["Damage (times normal)", "how hard each bullet of right mouse hits, next to a left mouse one: 1 = the same, 0.5 = half, 2 = double"],
	"/second_rest": ["Seconds between uses", "how long until right mouse works again. Less: you can use it more often; left mouse doesn't wait for it"],
	"Assault rifle/second_damage": ["All damage (times)", "multiplies all of the grenade's damage at once, the direct hit and both explosions: 1 = as set below, 2 = double"],
	"Assault rifle/second_rest": ["Seconds between grenades", "how long until you can fire the next grenade. Less: you can fire them more often"],
	"/kick_push": ["Throw speed", ""],
	"/kick_hop": ["Lift off the ground", ""],
	"/kick_hold": ["Seconds you can't brake", ""],
	"/pop_lift": ["Throws enemies up at", ""],
	"Assault rifle/kick_push": ["Throw speed", "firing a grenade throws you back this fast (m/s), away from where you aim. 0 = it doesn't throw you"],
	"Assault rifle grenade/damage": ["Direct hit damage", "damage to the enemy the grenade itself hits, on top of the explosion"],
	"Assault rifle grenade/radius": ["Size", ""],
	"Assault rifle grenade/glow": ["Lights things up", ""],
	"Assault rifle grenade/trail_time": ["Trail length (seconds)", ""],
	"Assault rifle grenade/speed": ["Speed", "how fast the grenade leaves the gun, in metres per second. More = it flies further and flatter, less = easier to shoot in the air"],
	"Assault rifle grenade/gravity": ["Fall (arc)", "how strongly it falls. More = a steeper arc that lands sooner, 0 = a straight line"],
	"Assault rifle grenade/bounces": ["Bounces off walls", "how many times it bounces off walls and floors before it explodes. 0 = it explodes on the first one"],
	"Assault rifle grenade/bounce_keep": ["Speed kept per bounce", ""],
	"Assault rifle grenade/life": ["Explodes by itself after", "seconds until it explodes by itself if it touches nothing"],
	"Assault rifle grenade/blast_radius": ["Explosion size", "how far the explosion reaches when the grenade touches something, in metres"],
	"Assault rifle grenade/blast_damage": ["Explosion damage", "damage in the middle of that explosion (less toward its edge)"],
	"Assault rifle grenade/self_push": ["Throws you this fast", "how hard either explosion throws you when you're inside it, in m/s (the closer, the harder). 0 = it doesn't move you"],
	"Assault rifle grenade/self_push_up": ["Throws you upward", "how much that throw points up: 0 = straight away from the explosion, 1 = straight up"],
	"Assault rifle grenade/self_damage": ["Damage to yourself", "damage your own explosion does to you in its middle. 0 = none"],
	"Assault rifle grenade/shoot_size": ["Easy to hit", "how close to the grenade your bullet has to pass to set it off, in metres. More = easier, 0 = it can't be shot"],
	"Assault rifle grenade/shoot_after": ["Can be shot after", "seconds after you fire it before you can shoot it, so holding left mouse doesn't set it off in your face. 0 = at once"],
	"Assault rifle grenade/air_blast_radius": ["Explosion size", "how far the explosion reaches when you shoot the grenade in the air, in metres"],
	"Assault rifle grenade/air_blast_damage": ["Explosion damage", "damage in the middle of that explosion (less toward its edge)"],
}

## The sections that come as many of a kind: [their prefix, their tab, one category for all ("" = one
## each, named after the prefix)].
const KINDS := [
	["Condition: ", "Status effects", ""],
	["Reaction: ", "Status effects", "When two combine (reactions)"],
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


## A section's name inside its category ("Hasp: move leap" -> "Leap").
static func short_name(section: String) -> String:
	var s := section.get_slice(": ", 1) if section.contains(": ") else section
	if s.begins_with("move "):   # ("move leap hit 1" -> "Leap: hit 1")
		s = s.trim_prefix("move ").replace(" hit ", ": hit ")
	elif s.begins_with("part "):
		s = "Body part: " + s.trim_prefix("part ")
	elif s.begins_with("reflex "):
		s = "Reaction " + s.trim_prefix("reflex ")
	return s.left(1).to_upper() + s.substr(1)


## A setting's name as it's shown.
static func setting_name(section: String, prop: String) -> String:
	return _setting(section, prop)[0] if not _setting(section, prop).is_empty() else prop.capitalize()


## Its description when it's given one here ("": its own, from its script).
static func setting_doc(section: String, prop: String) -> String:
	return _setting(section, prop)[1] if not _setting(section, prop).is_empty() else ""


static func _setting(section: String, prop: String) -> Array:
	return SETTING_NAMES.get("%s/%s" % [section, prop], SETTING_NAMES.get("/" + prop, []))


## A group as it's shown ("" when it has no name of its own and none was given).
static func group_name(section: String, group: String) -> String:
	var own := "%s/%s" % [section, group]
	if GROUP_NAMES.has(own):
		return GROUP_NAMES[own]
	if _is_gun(section) and GROUP_NAMES.has("gun/" + group):
		return GROUP_NAMES["gun/" + group]
	return String(GROUP_NAMES.get("/" + group, group)) if group != "" else ""


static func _is_gun(section: String) -> bool:
	for c: Array in TABS[1][1]:
		if (c[1] as Array).has(section + " shots"):
			return true
	return false


## A section's settings with the ones named in SPLITS put under the group they're shown in.
static func regroup(section: String, props: Array) -> Array:
	var split: Dictionary = SPLITS.get(section, {})
	if split.is_empty():
		return props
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
		if g != "":
			out.append({"name": g, "usage": PROPERTY_USAGE_GROUP, "hint_string": "", "type": TYPE_NIL})
		out.append_array(groups[g])
	return out
