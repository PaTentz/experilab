class_name CodexData
extends RefCounted
## Everything the Codex (Tab) says. One entry = category, title, BBCode body,
## plus "boss" for boss pages (the Codex opens on the boss you're fighting).
## Keep this in step with the game: tests check every boss has a page.

const TELL := "[color=#ffd84d]"
const DO := "[color=#7dffb0]"
const BAD := "[color=#ff6b6b]"
const END := "[/color]"


static func entries() -> Array[Dictionary]:
	var e: Array[Dictionary] = []
	# ------------------------------------------------------------ bosses
	e.append(_boss("BONK", "Boss 1 — tutorial",
		"A big cartoon blob with one huge eye. Every attack teaches one of your moves.",
		"The [b]eye[/b] (x2.5). When it's stunned the eye turns yellow and pulses: x4.",
		[["Volley", "eye glows, fans of slow pink balls", "PARRY them back (F), or strafe"],
		["Shockwave", "crouches, jumps, slams", "JUMP the ring, or stand on cover"],
		["Charge", "red line on the floor, body turns red", "DASH aside. Make it hit a wall: it's STUNNED"]],
		"Faster, more shots, a second ring, and it follows charges with a shockwave."))
	e.append(_boss("SPINDL", "Boss 2 — the parry boss",
		"A spinning top in an ARMORED shell. Bullets barely scratch it (x0.1).",
		"Only [b]parried shots[/b] crack the shell (gold shots crack twice). Enough cracks and the shell bursts: the glowing [b]core[/b] is open and takes x3 until the shell grows back. The pips above the bar count the cracks.",
		[["Spiral", "spin-up whine, rotating arms of shots", "weave through, parry the close ones"],
		["Ring", "circles of shots with a gap", "go through the gap, or parry"],
		["Gold", "chime, slow golden shot", "PARRY IT: 2 cracks"],
		["Ricochet", "spins up, pinballs off the walls", "DASH out of its way"]],
		"More arms, faster spin, more rings, two gold shots, ricochets get common."))
	e.append(_boss("MOLTO", "Boss 3 — floor is lava",
		"A squat volcano that never moves. It heats the floor in waves: tiles glow orange, then turn to lava.",
		"Its crust shrugs off bullets (x0.25). Step on a [b]steam vent[/b], fly over the crater and [b]SLAM[/b] into it: it's stunned, the lava cools, everything does full damage and the crater takes x2.5. Landing on top without a slam = it burps you off.",
		[["Rings", "rumble, alternating bands glow", "step from band to band"],
		["Sweep", "rumble, a wall of orange rolls across", "cross the orange before it turns red, or get high"],
		["Flood", "rumble, the whole floor glows", "blue safe tile, high ground, or a vent"],
		["Spit", "fireball volleys (more if you're up high)", "strafe, parry"]],
		"Faster, two sweeps, more spit, and it spits during floods. Ramps, towers, pillars and covers never burn."))
	e.append(_boss("GLOOP", "Boss 4 — the splitter",
		"A big jelly that splits when hurt: 1 → 2 → 4 → 8 small fast blobs, and the smallest pop. One health bar for the whole swarm.",
		"Hits on a blob's [b]top[/b] (around the eyes) are crits (x1.5). Slams hit every blob near you. Small blobs that live too long glow white, pair up and [b]merge[/b] back into a bigger one, which gives the bar health back: pop them first.",
		[["Spray", "the biggest blobs swell", "strafe, parry the goo"],
		["Stomp", "the biggest blob leaps high at you", "move off, JUMP the shock ring"],
		["Rally", "every blob hops at once, red circles = landings", "get out of the circles"]],
		"Faster hops and wind-ups. Blobs landing on you hurt and knock you back."))
	e.append(_boss("PIQUE", "Boss 5 — the Duelist (HARD)",
		"A fencer not much taller than you. Fast, almost always on guard, and it reads you: drink a heal in front of it and it attacks at once. Souls rules are on for this fight.",
		"Guarding: body shots glance off (x0.3), the [b]visor[/b] (head) is the weak spot (x1.2). After each attack it is " + TELL + "OPEN" + END + " for a moment: full body damage, head x2.5. Head hits, counters and parried daggers fill its [b]posture[/b] bar (under the health bar); stop pressuring and it drains. Full posture = it kneels: " + DO + "PUNCH it for a finisher" + END + " (head x4 meanwhile).",
		[["Lunge", "draws back, random hold, then a GLINT", "DASH through it (i-frames), or PUNCH right at impact to COUNTER"],
		["Combo", "steps in, 3 slashes, uneven timing", "dash away or through, punish after"],
		["Daggers", "raises its off hand, fast knives", "PARRY them back: posture damage"],
		["Leap", "you camp high, far or behind cover: it jumps, red disc = landing", "leave the disc, JUMP the ring"],
		["Sidestep", "between attacks, sometimes: you hold your scope on it, hold your aim on its visor, or dash at it", "it needs a few seconds before it can again: bait one, then shoot"],
		["Grab", "glows RED, \"!!\"", BAD + "can't be parried or countered" + END + ": DASH. A missed grab = longest opening"],
		["Blade spin", "spinning wall of steel", "bullets bounce back! Hook in and PUNCH to break it (a HOOK PUNCH also slams its posture)"]],
		"Faster, double lunges, longer combos, two dagger volleys, more grabs. Low cover stops its lunges."))
	e.append(_boss("DROMO", "Boss 6 — the momentum beast",
		"A long, low runner that laps its velodrome and only gets faster. The faster it runs, the wider it has to turn: get inside its turn. Its speed and yours show under the health bar.",
		"While it runs, guns barely scratch it (x0.35). Meet it with the sword: a cut while it runs is a " + TELL + "CLASH" + END + " and the faster one wins. Be at least 3 m/s faster: it is knocked down " + TELL + "OPEN" + END + " and the cut does double. Slower: you take a hit and get thrown. Close: both bounce, and it loses most of its speed. While it's OPEN (stunned, skidding, landed) everything does x1.5.\n" + DO + "Hook it while it runs" + END + ": it drags you, and the longer you hold on the bigger the slingshot when you let go (it shakes you off after a few seconds). That's speed stolen for the next clash.",
		[["Charge", "revs in place, then runs straight at where you'll be", "dodge sideways: it skids long and stays OPEN"],
		["Drift", "slides sideways, tail swinging", "jump it or get out of reach"],
		["Pounce", "crouches, leaps, red disc = landing", "leave the disc, JUMP the ring; it lands OPEN"],
		["Reads you", "you close in, dash or swing at it: faster than you it turns INTO the clash, slower it swerves away", "it can only turn so fast at speed: come from inside its turn"]],
		"Gold-hot and much faster, charges come in twos, and it leaves a burning wake behind it for a few seconds: don't run in its track."))
	e.append(_boss("MURMUR", "Boss 7 — the flock (HARDER)",
		"A flock of dark glass shards round a bright core, building itself into one shape after another. Each shape has its own answer, and it watches what you use. The shape and its answer show under the health bar. Souls rules are on for this fight, with the same heals as PIQUE.",
		"[b]SHELL[/b] (blue): armour plates shrug off almost everything. " + DO + "The SNIPER cracks a plate" + END + " (one shot breaks one), and a parried gold shard breaks one outright. Where a plate is gone, every weapon hits the core. All plates gone: " + TELL + "OPEN" + END + ".\n[b]SWARM[/b] (green): the core hides in the flock. Kill the shards: each one takes a chunk of its health, and " + DO + "shotgun pellets shred them" + END + ". Thin the flock enough and the core drops " + TELL + "OPEN" + END + ".\n[b]BLADE[/b] (red): guns glance off its front, not its back. Its strikes flash white just before they land: " + DO + "cut or punch it then to COUNTER" + END + " and it staggers " + TELL + "OPEN" + END + ". While OPEN everything does x1.5.\n" + BAD + "It adapts" + END + ": it picks its next shape away from your favourite weapon, and if one weapon does most of your damage, that weapon does half for a while. Switch.",
		[["Quake (shell)", "rises over a red disc, slams down", "leave the disc, JUMP the ring"],
		["Barrage (shell)", "a fan of shards; the gold ones glow", "PARRY a gold one back: it breaks a plate"],
		["Dive (swarm)", "a few shards glow hot", "dash sideways as they come; cut them as they pass"],
		["Engulf (swarm)", "the flock gathers, then closes round where you stand", "get out: dash, hook away, ride an updraft, or blast a hole"],
		["Cleave / Flurry (blade)", "raises a blade; it flashes white just before it lands", "COUNTER on the flash with a cut or punch"],
		["Rush (blade)", "crouches, blades back, then dashes at you", "COUNTER as it arrives, or sidestep and shoot its back"],
		["Camping", "you stay up on the lip", "shards come up after you"]],
		"Phase 2 (2/3 health): faster, shorter shapes, and the outer floor falls into the lava (lift wells carry you out). Phase 3 (1/3): faster again, half the middle ring falls, and shards guard it in every shape, diving at you between its attacks."))
	e.append(_boss("ARGOSY", "Boss 8 — the sky ray (HARDER)",
		"A ray as wide as a street, with old stone ruins on its back, circling floating rocks over a sea of clouds. You fight it from the rocks and from its back. Fall into the clouds and they burn you and throw you back up toward a rock. Souls rules are on for this fight, with the usual heals.",
		"From a rock, guns barely touch it. " + DO + "Shoot its fins" + END + " (the four glowing lanterns) to make it swoop low past your rock sooner: " + DO + "hook a gold ring or jump on" + END + " as it passes. It learns: every time you get on, the next swoop passes higher.\nOn its back, one of three vents opens at a time. " + DO + "SLAM an open vent" + END + " for the big hit (x10) and to seal it. Cuts and punches do x2, shots x0.5, anywhere else almost nothing. Seal all three in one ride and it " + TELL + "FALTERS" + END + ": everything on its back hits x1.5.\nA rope hooked to its rings holds you through a shake-off, but " + BAD + "hang on too long" + END + " and it plunges into the clouds.",
		[["Swoop", "a ribbon shows its line, it calls and dives low", "hook a ring or jump on as it passes"],
		["Strafe", "flies along a line past you, firing", "step off the line or put the rock between you"],
		["Gust", "you stayed on one rock: its wings rise", "hook something (a rope holds you) or get behind cover"],
		["Smash", "you stayed even longer: your rock pulses red, it tips nose down", "leave the rock: it dives through and breaks it"],
		["Bank (riding)", "it tilts, you slide down its back", "run uphill or hold a rope"],
		["Spines (riding)", "red strips glow across its back", "step off the strips before the spines come up"],
		["Shake-off (riding)", "one wing lifts, a whistle", "hook a ring and hold on, or get thrown off"],
		["Plunge (riding)", "you held a rope too long: it calls low and dives", "let go and jump off before the clouds"]],
		"Phase 2 (2/3 health): THE STORM. The clouds rise and darken, the lowest rocks sink, lightning strikes the rock you're on (it flickers blue first) and it drops small fliers that dart at you. Phase 3 (1/3): IT HUNTS. Faster, shorter rides, and it bursts up from the clouds beside your rock (a ring shows where): don't stand over the ring, jump on while it hangs there."))
	e.append(_boss("SHRIKE", "Boss 9 — the hunter (HARDER)",
		"A rival your size with your moves, your dash and your four guns, hunting you through a container port at night. It is a game of hide and seek with guns. Souls rules are on for this fight, with the usual heals.",
		"It has to " + TELL + "see you" + END + " to shoot you: in front of it, nothing in between. In the floodlights (and lamps, flares, your own muzzle flash) it sees you from far; in the dark only up close, less if you crouch. A " + TELL + "?" + END + " over its head fills while it notices you; " + TELL + "!" + END + " means it has you. It hears your shots, dashes, slams and hard landings.\nBreak its line of sight long enough and it loses you: a faint ghost of you shows where it thinks you are, and it goes there to look, then to the places you hide most. " + DO + "Hit it before it spots you" + END + ": UNSEEN, x2.\nIt plays by your rules: two dashes (pips over its head, it dodges long aims and scopes held on it with them), reloads, and three flasks. Hurt, it " + TELL + "runs off to drink" + END + ": " + DO + "find it and hit it" + END + " and the flask is wasted. Reloading, drinking, a missed cut and a drop leave it open (x1.5). Head shots x2.",
		[["Rifle burst", "its orange rifle glints", "break line of sight or strafe"],
		["Shotgun blast", "the pink shotgun, a pump; it dashes in", "keep your distance or get it first"],
		["Rail shot", "a red laser follows you, then holds still and turns white", "move the moment it turns white"],
		["Sword cut", "the pale blade raised; sometimes it stops short (a feint)", "punch or slash the real cut: it staggers"],
		["Flare", "it throws a sputtering red light where it thinks you are", "move: it bursts, then lights the spot up"],
		["Drop", "it crouches up high, a red disc under you", "leave the disc"],
		["Heal", "it runs out of sight", "follow it and hit it while it drinks"]],
		"Phase 2 (60% health): LIGHTS OUT. The floodlights die, only red alarm lights and the lamps in the tunnels and the cabin stay on: it sees less, so do you. The crane stacks one container on another (a red mark first: don't stand there). Phase 3 (30%): ECHOES. Echoes of you run the routes you ran earlier and shoot at you (one hit breaks one), and the crane moves another container."))
	# ------------------------------------------------------------ your moves
	e.append(_page("Your moves", "Controls",
		"[table=2]" + _row("WASD", "move") + _row("Space", "jump (hold = higher, if Lab > Player > variable jump)")
		+ _row("Shift", "dash (V in sprint mode)") + _row("Ctrl / C", "crouch (slow), slide (running), SLAM (in the air)")
		+ _row("Left mouse", "shoot") + _row("Right mouse", "aim down sights") + _row("R", "reload (press again in the sweet spot)")
		+ _row("F", "punch / parry") + _row("Q", "grappling hook (hold; W reels in)") + _row("E", "use: doors") + _row("X", "use the selected consumable (the heal flask, Souls rules)") + _row("Z", "cycle consumables") + _row("G", "throw an explosive (goes off on touch; blast-jump off it)") + _row("T", "cycle throwables")
		+ _row("Tab", "the scoreboard (online)") + _row("H", "hide / show the key hints") + _row("Esc", "pause (Q / E flip its tabs: game, loadout, settings)") + _row("Backspace", "restart the run")
		+ _row("F1", "the Lab: every setting (type to search)") + _row("F2", "A/B compare: flip between two tunings") + _weapon_keys_row() + _row("LMB / RMB (sword)", "slash combo / guard") + (_row("hold LMB (rail)", "charge, let go to fire: a full charge goes through targets") if _carried_id(&"rail") else "") + _row("aim down + fire", "shotgun blast jump (twice in the air)") + _row("F3", "slow-mo (turn it on in the Lab first)") + _row("F9", "something felt off? mark it and write one line about it") + _row("`", "console") + "[/table]"))
	e.append(_page("Your moves", "Controller", _controller_page()))
	e.append(_page("Your moves", "Running & jumping",
		"Quake-style: you keep your speed in the air and can steer with A/D + mouse. Jumping right as you land (a short grace window) keeps your momentum: chain jumps to stay fast.
Left the ground [b]without jumping[/b] (walked off a ledge, launched, let go of the hook, knocked back)? Your jump is saved: press jump once in the air.
[b]Double jump[/b]: after any jump you get one more in the air, and it turns you toward the keys you hold. Landing or touching a wall gives it back."))
	e.append(_page("Your moves", "Dash",
		"A burst in the direction you move (or look), on the ground or in the air. It has charges that refill (pips on the HUD).\nUnder " + TELL + "Souls rules" + END + ": one slower charge, but the start of the dash has " + DO + "i-frames" + END + " - attacks pass through you. That's how you dodge PIQUE's lunges and grabs.\n" + DO + "Perfect dodge" + END + " (every fight): dash INTO a hit at the very last moment and it misses you, time slows for a breath and you get the dash back. Too early and it just hits you."))
	e.append(_page("Your moves", "Crouch, slide & slam",
		"One key, three moves (Ctrl/C):\n[b]Crouch[/b] (standing or moving slowly, hold): low and slow. Stuck under something low, you stay crouched until there's room to stand.\n[b]Slide[/b] (running or faster): low and fast, builds speed downhill. Keep holding as it slows down and you end up crouched.\n[b]Slam[/b] (Ctrl/C in the air): you drop like a rock and hit everything near where you land. It's the only way to crack MOLTO's crater, and it hits every GLOOP blob around you."))
	e.append(_page("Your moves", "Wall-run & mantle",
		"Run along a wall fast enough and you stick to it for a moment; jump to kick off it. Move into a ledge you can almost reach and you climb up it (mantle)."))
	e.append(_page("Your moves", "Shooting & reload",
		"Hitscan. The recoil follows a learnable pattern. Weak spots take extra damage (crits: bigger numbers, a different sound).\n[b]Active reload[/b]: press R again while the bar is in the sweet spot for an instant reload and " + DO + "x1.3 damage for 4 s" + END + ". Miss it and you jam: the rest of the reload is slower."))
	e.append(_page("Your moves", "Punch & parry",
		"F punches what's right in front of you. For a split second it also " + DO + "PARRIES" + END + " enemy shots in reach: they fly back at whatever is near your crosshair, faster and much stronger, and you heal a little.\nThe Duelist cares about punches: punch its lunge at impact to COUNTER, punch its blade spin to break it, punch it while it kneels for a FINISHER."))
	e.append(_page("Your moves", "Explosives",
		"G (or Circle / B) throws an explosive where you look. It " + DO + "goes off on the first thing it touches" + END + " - a wall, the floor, an enemy, a boss - and hurts everything near it. Touch nothing for 2 s and it goes off anyway.\nYou carry " + DO + "2" + END + "; each comes back on its own (the orange pips beside the dash pips).\n[b]Blast-jump[/b]: your own blast doesn't hurt you, it " + DO + "throws you" + END + ". Throw it at your feet, or at a wall beside you, and you launch.\n[b]Combos[/b]: " + DO + "shoot it" + END + " in the air - it goes off there, bigger. " + DO + "Punch or slash it" + END + " - it flies where you look, faster and harder. The blast also wipes enemy shots inside it."))
	for slot in Weapons.ordered():   # a weapon with a page of its own (the sword), from its WeaponDef
		var bd := Weapons.def(slot)
		if bd.codex_own_page and bd.codex != "":
			e.append(_page("Your moves", weapon_name(bd).capitalize(), weapon_text(bd, slot)))
	e.append(_page("Your moves", "Grappling hook",
		"Hold Q: the hook flies to what's under the crosshair (walls, towers, ramps - and bosses). It catches with a yank toward the hook, then the rope holds its length and you " + DO + "SWING" + END + ". Hold W to keep reeling in.
[b]Aim help[/b]: just off a ledge, it still catches the ledge's top (a faint dot shows where it will catch). Pressed a moment early - nothing in reach yet, or still cooling down - it waits and throws as soon as it can. A hook that only just misses catches an edge it brushes on the way.
[b]Let go[/b] = keep all your speed. Jump = let go with a kick up. Coming off the rope gives back your air jump, double jump and one dash, and a fresh wall-run.
[b]Slingshot[/b]: let go at the bottom of a swing (or just before you arrive on a zip) for a burst of speed. The rope hums tighter as you near the spot.
[b]On the rope[/b]: dash = a burst along the swing toward where you look (the rope stays on). Slam = drop off keeping half your swing, and hit harder.
[b]Out of a slide[/b]: hooking keeps your slide speed (x1.2) in the swing. A kill makes the hook ready again.
Reach a hook point up a wall and you pop up over the ledge. Hook an enemy and you ride in close: " + DO + "PUNCH right away for a HOOK PUNCH" + END + " (x3 damage; online, another player is staggered for a moment too; a regular enemy is staggered: whatever it was winding up is called off and it reels for a moment, stars round its head. Bosses keep their own rules: on PIQUE it is a big posture hit).
[b]Floaters[/b] hold still when hooked: swing from them like a hook point in the sky (hold W to reel in and punch). They shake you off after a few seconds.
[b]Friends[/b] (online): the hook catches them too. What it does depends on what they're doing. In the air: you " + DO + "CATCH" + END + " them (they fly to you). Standing while you stand: you " + DO + "YANK" + END + " them off their feet to you. Down in a fight: you drag them to you. Standing while you're in the air: they're your anchor (swing or zip to them). Running fast: they " + DO + "TOW" + END + " you. Dash while one hangs on your rope to " + DO + "FLING" + END + " them where you look. On a friend's rope, jump or dash to break free."))
	var guns := ""   # every gun you carry, its WeaponDef's line
	for slot in Weapons.ordered():
		var gd := Weapons.def(slot)
		if not gd.codex_own_page and gd.codex != "" and carried(gd):
			guns += weapon_text(gd, slot) + "\n"
	e.append(_page("Your moves", "Guns", guns + "[b]Hot swap[/b]: switch away from an empty or reloading gun and it reloads in the background. Come back early and the reload carries on in your hands."))
	e.append(_page("Your moves", "Heals",
		"Only with " + TELL + "Souls rules" + END + " (X): a few heals per fight, they take a moment to drink and slow you down. Getting hit while drinking wastes it. Without Souls rules your health comes back by itself after a short time out of danger."))
	# ------------------------------------------------------------ rules
	e.append(_page("Rules", "Weak spots & crits",
		"Every boss has a spot that takes extra damage (eye, core, crater, blob tops, visor). Players and enemies take extra on the [b]head[/b]: how much depends on the gun (assault rifle and shotgun x1.5, sniper x3; the sword, punches, slams and explosives none). Crits show as big orange numbers with a \"!\", an orange hitmarker and a sharper chime."))
	e.append(_page("Rules", "Armor",
		"Armored hits (small grey hitmarker, a dull tink) barely hurt. The boss is telling you to do something else: parry (SPINDL), slam (MOLTO), wait for an opening (PIQUE)."))
	e.append(_page("Rules", "Stun & openings",
		"A stunned boss shows stars and a yellow timer under its bar: free damage on its weak spot. Openings are shorter: right after an attack. Learn the tells, then punish."))
	e.append(_page("Rules", "Phase 2",
		"The white tick on the boss bar is phase 2 (half health). The boss flashes red and gets faster and meaner."))
	e.append(_page("Rules", "Shock rings",
		"Rings that roll out along the floor from slams and landings. Your feet need to be off the ground as they pass: jump, or stand on something."))
	e.append(_page("Rules", "Souls rules",
		"An experiment (Lab > Player > Souls rules, always on against PIQUE): no health regen, a few heals (X), one slower dash with i-frames."))
	for m in Modes.LIST:   # Fight Kit bosses: their page comes from their own files (FighterDef + MoveDefs)
		if m.is_kit() and m.fighter != null:
			e.append(kit_boss(m.boss, m.fighter))
	e.append(_page("Rules", "Conditions", conditions_text()))
	e.append(_page("Rules", "Enemies that read you",
		"Some enemies see an attack coming and try to get out of the way: " + TELL + "hunters" + END + " hop aside while they circle (a long aim, a scope held on them, a dash or a slam at them), " + TELL + "floaters" + END + " swerve from a scope held on them or a dash, PIQUE sidesteps between attacks. They don't always react, they need a moment to, and after one dodge they can't dodge again for a few seconds: " + DO + "bait the dodge, then hit them" + END + ". Mid-attack they're committed and never dodge. Lab > Enemies > Reading you: the switch and what counts; each enemy has its own reaction time, chance and cooldown."))
	e.append(_page("Rules", "Hubs & doors",
		"VERTIGO is the hub: a big level to roam, with a door to each boss. A faint beam of light in the door's colour rises above each one, so you can spot them from afar (Lab: door_beacons, door_beacon_strength). Each door is a window into the world behind it: you see that place's sky through it, and once you've beaten its boss that sky is calm (Lab: door_windows). In VERTIGO the four tutorial doors stand in the corners of the central plaza, which stays calm. Walk up to a door and press E (Square) to fight that boss; a door in the arena takes you back out of the same door, and so does dying. Every boss door is open from the start. Dark, sealed doors are kept for bosses still to come. In VERTIGO, glowing columns of air (updrafts) carry you up and give your air jumps back: one is never far away if you fall. Each part of VERTIGO fights its own way: a long straight alley for the assault rifle, office rooms joined by doors and vents (slide through a vent), a dig 6 m down with a ramp and an updraft out, and a foundry where the floor is lava (stand on the steel and the islands, or wall-run across). Its own enemies wait at their spots in each part and come back after dying (Lab: set_pieces); the foundry has turrets, whose shots you can parry. Low walls give cover on the streets, and the water tower is only reached with a shotgun blast jump."))
	e.append(_page("Rules", "The Lab & recordings",
		"F1 opens the Lab: every number in the game, live (type in the search box to find one). PLAY picks the boss. F2 compares two tunings: A is what you had, B a copy you change; F2 flips between them, even mid-fight. To learn one attack, pick it under Boss → practice attack: the boss then does only that (on the newer bosses, the console command \"arena phase N\" starts every try at phase N instead). To see an attack clearly: Visuals → slow-mo key (then F3), and Tech → show attack zones (where it can hit you) and attack timeline (wind-up, can hit, open). Each run is recorded (lab/runs); press F9 to mark a moment and write what happened (it goes into the recording). Esc → Settings has the mouse, movement, controller, screen, HUD, graphics and sound settings."))
	return e


static func _boss(id: String, sub: String, about: String, hurt: String, attacks: Array, phase2: String) -> Dictionary:
	var t := "[font_size=15][color=#bbbbcc]%s[/color][/font_size]\n%s\n\n[b]How to hurt it[/b]\n%s\n\n[b]Attacks[/b]\n[table=3]" % [sub, about, hurt]
	t += "[cell][color=#9999aa]attack[/color]  [/cell][cell][color=#9999aa]tell[/color]  [/cell][cell][color=#9999aa]answer[/color][/cell]"
	for a: Array in attacks:
		t += "[cell][b]%s[/b]  [/cell][cell]%s%s%s  [/cell][cell]%s%s%s[/cell]" % [a[0], TELL, a[1], END, DO, a[2], END]
	t += "[/table]\n\n[b]Phase 2[/b]\n%s" % phase2
	return {"cat": "Bosses", "title": id, "body": t, "boss": id}


## A Fight Kit boss's page, from its FighterDef (subtitle, about, hurt, phase_text) and its
## moves that have a codex_tell (label, tell, answer).
static func kit_boss(id: String, d: FighterDef) -> Dictionary:
	var attacks: Array = []
	for mv in d.moves:
		if mv != null and mv.codex_tell != "":
			attacks.append([mv.label if mv.label != "" else String(mv.id), mv.codex_tell, mv.codex_answer])
	return _boss(id, d.subtitle, d.about, d.hurt, attacks, d.phase_text)


## A weapon's codex text (its WeaponDef), its number key and the codex colours filled in; then
## its parts in one line (category, tags, buttons: WeaponDef.parts_line); then its effects
## (WeaponDef.effects), each in its own plain words ("x2 damage - while in the air").
static func weapon_text(d: WeaponDef, slot: int) -> String:
	var t := d.codex.format({"key": str(_key_of(slot)), "do": DO, "tell": TELL, "bad": BAD, "end": END})
	t += "\n  [color=#9999aa]" + d.parts_line() + "[/color]"   # (its parts, from its file: category, tags, what each button does)
	for e: WeaponEffect in d.effects:
		if e != null:
			t += "\n  " + DO + (e.title.capitalize() + ": " if e.title != "" else "") + e.describe() + END
	return t


static func weapon_name(d: WeaponDef) -> String:
	return d.full_name if d.full_name != "" else d.title


## Whether you carry it as the game starts (its file: a gun's in_loadout; others always).
static func carried(d: WeaponDef) -> bool:
	return d.starts_carried()


static func _carried_id(id: StringName) -> bool:
	var s := Weapons.slot_of(id)
	return s >= 0 and carried(Weapons.def(s))


## The number key a weapon is on for you now (your loadout's slots, if you carry one).
static func _key_of(slot: int) -> int:
	var p := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") if Engine.get_main_loop() is SceneTree else null
	if p != null and p.get("gun") != null and p.get("loadout") != null:
		return p.arsenal.key_of(slot)
	return Weapons.key_of(slot)


## "1 / 2 / 3 / 4  sword / assault rifle / ...": the number keys of what you carry.
static func _weapon_keys_row() -> String:
	var keys: Array[String] = []
	var names: Array[String] = []
	var p := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") if Engine.get_main_loop() is SceneTree else null
	var owned: Array = p.arsenal.loadout() if p != null and p.get("gun") != null and p.get("loadout") != null else []
	var shown: Array[int] = []
	for slot in Weapons.ordered():
		if (owned.has(slot) if p != null and p.get("loadout") != null and p.loadout.carry == 1 else carried(Weapons.def(slot))) and _key_of(slot) > 0:
			shown.append(slot)
	shown.sort_custom(func(a: int, b: int) -> bool: return _key_of(a) < _key_of(b))   # (by key: a loadout's slots aren't in the fixed order)
	for slot in shown:
		keys.append(str(_key_of(slot)))
		names.append(weapon_name(Weapons.def(slot)))
	return _row(" / ".join(keys), " / ".join(names) + " (or the mouse wheel)")


static func _page(cat: String, title: String, body: String) -> Dictionary:
	return {"cat": cat, "title": title, "body": body}


static func _row(k: String, v: String) -> String:
	return "[cell][b]%s[/b]    [/cell][cell]%s[/cell]" % [k, v]


## The Controller page, read from the layout you play with (pause menu > Settings > layout).
static func _controller_page() -> String:
	var b := func(a: String) -> String: return Pad.button_for(a, -1, 1)
	var x := func(a: String) -> String: return Pad.button_for(a, -1, 0)
	var both := func(a: String) -> String: return "%s (%s)" % [b.call(a), x.call(a)]
	var pages: String = "L2 / R2" if Pad.layout == 2 else "L1 / R1"
	return ("PlayStation names (Xbox in brackets). Layout: " + TELL + Pad.LAYOUTS[Pad.layout] + END
		+ " (pause menu > Settings > layout: standard, shooter classic, wheel on L1).\n[table=2]"
		+ _row("L stick / R stick", "move / look") + _row(both.call("fire"), "shoot") + _row(both.call("aim"), "aim down sights / sword guard")
		+ _row(both.call("jump"), "jump") + _row(both.call("dash"), "dash") + _row(both.call("slide"), "crouch, slide, slam")
		+ _row(both.call("melee"), "punch / parry") + _row(both.call("grapple"), "grappling hook (hold)")
		+ _row(both.call("throw"), "throw an explosive (goes off on touch; blast-jump off it)")
		+ _row(both.call("pad_use"), "reload, or use a door / talk · hold: use the selected consumable (the heal flask, Souls rules)")
		+ _row(both.call("pad_swap"), "tap: last weapon · hold: the weapon wheel (8 a page, right stick picks, %s flip pages)" % pages)
		+ _row("D-pad left / right", "cycle throwables") + _row("D-pad up / down", "cycle consumables")
		+ _row("Options (Menu)", "pause: L1 / R1 flip its tabs (game, loadout, settings)") + _row("Create (View)", "mark a moment in the recording") + _row("Touchpad (PS only)", "the Lab")
		+ _row("Back paddles", "jump / slide") + "[/table]\nSprint mode: push the left stick all the way forward to sprint.\nAim assist (assault rifle and sniper) slows your aim near an enemy: Settings > aim assist.")


## The Conditions page (docs/conditions.md), from the book: each condition, then each reaction.
static func conditions_text() -> String:
	var book := ConditionBook.main()
	var t := "Hits, shots, water, lava and fire build up hidden meters; a full meter starts a [b]condition[/b] (its name shows over the body, yours above your health). Bigger enemies take more to fill and shake conditions off sooner. Two conditions on one body (or a condition and the right kind of hit) set off a [b]reaction[/b].\n\n[table=2]"
	for c in book.conditions:
		if c != null:
			t += _row("[color=#%s]%s[/color]" % [c.color.lightened(0.2).to_html(false), c.label()], c.about)
	t += "[/table]\n\n[b]Reactions[/b]\n[table=2]"
	for r in book.reactions:
		if r != null:
			t += _row("[color=#%s]%s[/color]" % [r.color.lightened(0.2).to_html(false), r.label()], r.about)
	return t + "[/table]"
