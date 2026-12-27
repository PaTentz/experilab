class_name CodexData
extends RefCounted
## Everything the Codex (in the pause menu) says. One entry = category, title, BBCode body,
## plus "boss" for boss pages (the Codex opens on the boss you're fighting).
## Keep this in step with the game: tests check every boss has a page (a Fight Kit boss's page comes from its own files).

const TELL := "[color=#ffd84d]"
const DO := "[color=#7dffb0]"
const BAD := "[color=#ff6b6b]"
const END := "[/color]"


static func entries() -> Array[Dictionary]:
	var e: Array[Dictionary] = []
	# ------------------------------------------------------------ your moves
	e.append(_page("Your moves", "Controls",
		"[table=2]" + _row(Keys.move_keys(), "move") + _row(_k("jump"), "jump (hold = higher, if the Lab's Variable Jump is on)")
		+ _row(_k("sprint"), "dash (%s in sprint mode)" % _k("dash")) + _row(_k("slide", true), "crouch (slow), slide (running), SLAM (in the air)")
		+ _row(_k("fire"), "shoot") + _row(_k("aim"), "the weapon's second use: scope, guard, kickback...") + ("" if Ammo.none() else _row(_k("reload"), "reload (press again in the sweet spot)"))
		+ _row(_k("melee"), "punch / parry") + _row(_k("grapple"), "grappling hook (hold; %s swings)" % _k("move_back")) + _row(_k("interact"), "use: doors") + _row(_k("heal"), "use the selected consumable (the heal flask, Souls rules)") + _row(_k("item_next"), "cycle consumables")
		+ _row(_k("scoreboard"), "the scoreboard (online)") + _row(_k("hints_toggle"), "hide / show the key hints") + _row(_k("ui_cancel"), "pause (Q / E flip its tabs: game, loadout, settings)") + _row(_k("restart"), "restart the run")
		+ _row(_k("lab_toggle"), "the Lab: every setting (type to search)") + _row(_k("ab_flip"), "A/B compare: flip between two tunings") + _weapon_keys_row() + (_row("%s / %s (sword)" % [_k("fire"), _k("aim")], "slash combo / guard") if _carried_id(&"sword") else "") + (_row("hold %s (rail)" % _k("fire"), "charge, let go to fire: a full charge goes through targets") if _carried_id(&"rail") else "") + (_row("%s (shotgun)" % _k("aim"), "Kickback: throws you away from where you aim") if _carried_id(&"shotgun") else "") + _row(_k("slowmo"), "slow-mo (turn it on in the Lab first)") + _row(_k("run_mark"), "something felt off? mark it and write one line about it") + _row(_k("limbo_console_toggle"), "console") + "[/table]"))
	if _two_at_once():
		e.append(_page("Your moves", "Two weapons", _two_weapons_page()))
	e.append(_page("Your moves", "Controller", _controller_page()))
	e.append(_page("Your moves", "Running & jumping",
		"Quake-style: you keep your speed in the air and can steer with A/D + mouse. Jumping right as you land (a short grace window) keeps your momentum: chain jumps to stay fast.
Left the ground [b]without jumping[/b] (walked off a ledge, launched, let go of the hook, knocked back)? Your jump is saved: press jump once in the air.
[b]Double jump[/b]: after any jump you get one more in the air, and it turns you toward the keys you hold. Landing or touching a wall gives it back."))
	e.append(_page("Your moves", "Dash",
		"A burst in the direction you move (or look), on the ground or in the air. It has charges that refill (pips on the HUD), and a short wait after each one (the pips are dim until you can dash again).\nUnder " + TELL + "Souls rules" + END + ": one slower charge, but the start of the dash has " + DO + "i-frames" + END + " - attacks pass through you. That's how you dodge a lunge or a grab.\n" + DO + "Perfect dodge" + END + " (every fight): dash INTO a hit at the very last moment and it misses you, time slows for a breath and you get the dash back. Too early and it just hits you."))
	e.append(_page("Your moves", "Crouch, slide & slam",
		"One key, three moves (" + _k("slide", true) + "):\n[b]Crouch[/b] (standing or moving slowly, hold): low and slow. Stuck under something low, you stay crouched until there's room to stand.\n[b]Slide[/b] (running or faster): low and fast, builds speed downhill. Keep holding as it slows down and you end up crouched.\n[b]Slam[/b] (" + _k("slide", true) + " in the air, hold): you drop like a rock and hit everything near where you land. Let go before you land and you just fall."))
	e.append(_page("Your moves", "Wall-run & mantle",
		"Run along a wall fast enough and you stick to it for a moment; jump to kick off it. Move into a ledge you can almost reach and you climb up it (mantle)."))
	e.append(_page("Your moves", "Shooting" if Ammo.none() else "Shooting & reload",
		"Hitscan. The recoil follows a learnable pattern. Weak spots take extra damage (crits: bigger numbers, a different sound)." + ("" if Ammo.none() else "\n[b]Active reload[/b]: press " + _k("reload") + " again while the bar is in the sweet spot for an instant reload and " + DO + "x1.3 damage for 4 s" + END + ". Miss it and you jam: the rest of the reload is slower.")))
	e.append(_page("Your moves", "Punch & parry",
		_k("melee") + " punches what's right in front of you. For a split second it also " + DO + "PARRIES" + END + " what's coming at you. Shots fly back at whatever is near your crosshair, faster and much stronger. An enemy's own blow (a leap, a kick) does nothing to you: it's thrown back and lies open. Either way you heal a little."))
	for slot in Weapons.ordered():   # a weapon with a page of its own (the sword), from its WeaponDef
		var bd := Weapons.def(slot)
		if bd.codex_own_page and bd.codex != "" and carried(bd):
			e.append(_page("Your moves", weapon_name(bd).capitalize(), weapon_text(bd, slot)))
	e.append(_page("Your moves", "Grappling hook",
		"Hold " + _k("grapple") + ": the hook flies to what's under the crosshair (walls, towers, ramps - and bosses). It catches with a yank and pulls you all the way there, up and over a ledge's rim too. Hold " + _k("move_back") + " on the rope and it stops shortening: you " + DO + "SWING" + END + ". Let go of " + _k("move_back") + " and it pulls again.
[b]Aim help[/b]: just off a ledge, it still catches the ledge's top (a faint dot shows where it will catch). Pressed a moment early - nothing in reach yet, or the last hook not back yet - it waits and throws as soon as it can. A hook that only just misses catches an edge it brushes on the way.
[b]Let go[/b] = keep all your speed. Jump = let go with a kick up. Coming off the rope gives back your air jump, double jump and one dash, and a fresh wall-run.
[b]Slingshot[/b]: let go at the bottom of a swing (or just before you arrive on a zip) for a burst of speed. The rope hums tighter as you near the spot.
[b]On the rope[/b]: dash = a burst along the swing toward where you look (the rope stays on). Slam = drop off keeping half your swing, and hit harder.
[b]Out of a slide[/b]: hooking keeps your slide speed (x1.2) in the swing. A kill makes the hook ready again.
Get there and you keep your speed, with a little hop over the edge. Hook an enemy and you ride in close: " + DO + "PUNCH right away for a HOOK PUNCH" + END + " (x3 damage; online, another player is staggered for a moment too; a regular enemy is staggered: whatever it was winding up is called off and it reels for a moment, stars round its head. Bosses keep their own rules).
[b]Friends[/b] (online): the hook catches them too. What it does depends on what they're doing. In the air: you " + DO + "CATCH" + END + " them (they fly to you). Standing while you stand: you " + DO + "YANK" + END + " them off their feet to you. Down in a fight: you drag them to you. Standing while you're in the air: they're your anchor (swing or zip to them). Running fast: they " + DO + "TOW" + END + " you. Dash while one hangs on your rope to " + DO + "FLING" + END + " them where you look. On a friend's rope, jump or dash to break free."))
	var guns := ""   # every gun you carry, its WeaponDef's line
	for slot in Weapons.ordered():
		var gd := Weapons.def(slot)
		if not gd.codex_own_page and gd.codex != "" and carried(gd):
			guns += weapon_text(gd, slot) + "\n"
	e.append(_page("Your moves", "Guns", guns + ("" if Ammo.none() else "[b]Hot swap[/b]: switch away from an empty or reloading gun and it reloads in the background. Come back early and the reload carries on in your hands.")))
	e.append(_page("Your moves", "Heals",
		"Your health does [b]not[/b] come back on its own: you heal by fighting well.\n[b]Rally[/b]: what a hit just took stays on your bar as a lighter part for a moment. Hit back right away to win it back.\n[b]Every hit heals[/b]: later than that, a hit that really hurts still gives health, only less. The harder it hits, the more you get. Scratches give nothing.\n[b]Parries[/b]: a punch parry or a perfect sword guard gives a little back.\n" + rip_text() + "\nYour " + DO + "style rank" + END + " multiplies these (see Style). Health is full again after a death, a retry or a door.\nWith " + TELL + "Souls rules" + END + " (X): a few heal flasks per fight; drinking takes a moment and slows you, and a hit while drinking wastes it."))
	e.append(_page("Style", "Style meter", style_meter_text()))
	e.append(_page("Style", "Style book", style_book_text()))
	# ------------------------------------------------------------ rules
	e.append(_page("Rules", "Weak spots & crits",
		"Many enemies have a weak spot that takes extra damage. Players and enemies take extra on the [b]head[/b]: how much depends on the gun (assault rifle and shotgun x1.5, sniper x3; the sword, punches, slams and blasts none). Crits show as big orange numbers with a \"!\", an orange hitmarker and a sharper chime."))
	e.append(_page("Rules", "Armor",
		"Armored hits (small grey hitmarker, a dull tink) barely hurt. The enemy is telling you to do something else: find its weak spot, break its guard, or wait for an opening."))
	e.append(_page("Rules", "Posture & openings",
		"Your hits fill an enemy's posture bar (under the boss bar; some weapons fill it faster than others). Full, it breaks: it glows gold and a melee hit is a finisher. Openings are shorter: right after an attack. Learn the tells, then punish."))
	e.append(_page("Rules", "Phases",
		"The marks on the boss bar are its phases. At each one the fight changes: new moves, a faster pace, sometimes the arena itself."))
	e.append(_page("Rules", "Shock rings",
		"Rings that roll out along the floor from slams and landings. Your feet need to be off the ground as they pass: jump, or stand on something."))
	e.append(_page("Rules", "Souls rules",
		"An experiment (search the Lab for \"souls\"): no health regen, a few heals (" + _k("heal") + "), one slower dash with i-frames."))
	for m in Modes.LIST:   # Fight Kit bosses: their page comes from their own files (FighterDef + MoveDefs)
		if m.is_fight():
			e.append(kit_boss(m.boss, m.fighter, m.fighter_2))
	e.append(_page("Rules", "Conditions", conditions_text()))
	e.append(_page("Rules", "Enemies that read you",
		"Some enemies see an attack coming and answer it: a long aim, a scope held on them, a dash or a slam at them. They don't always react, they need a moment to, and after one answer they can't do it again for a while: " + DO + "bait the answer, then hit them" + END + ". Mid-attack they're committed. Each enemy has its own reaction time, chance and cooldown (its reflexes, in its own Lab tab)."))
	e.append(_page("Rules", "Hubs & doors",
		"VERTIGO is the hub: a big level to roam. Three doors are open for now, on the plaza round the tall spire: THE BLADE, THE PIT, and ENDLESS (waves of enemies till you die). Win in the Pit and its ceiling tears open: the draught takes you up into THE THROAT, and the way goes on through the cathedral and the Well to the Crown. The dark ones are sealed: the fights behind them are still to come. A faint beam of light rises above an open door, so you can spot it from afar (Lab: door_beacons, door_beacon_strength). Glowing columns of air (updrafts) carry you up and give your air jumps back: one is never far away if you fall. Each part of VERTIGO moves its own way: a long straight alley, office rooms joined by doors and vents (slide through a vent), a dig 6 m down with a ramp and an updraft out, and a foundry where the floor is lava (stand on the steel and the islands, or wall-run across). Low walls give cover on the streets, and the water tower is only reached with a shotgun blast jump."))
	e.append(_page("Rules", "The Lab & recordings",
		_k("lab_toggle") + " opens the Lab: every number in the game, live (type in the search box to find one). PLAY picks what to play. " + _k("ab_flip") + " compares two tunings: A is what you had, B a copy you change; " + _k("ab_flip") + " flips between them, even mid-fight. To practise a phase, the console command \"arena phase N\" starts every try at phase N. To see an attack clearly: Visuals → slow-mo key (then " + _k("slowmo") + "), and Tech → show attack zones (where it can hit you). Each run is recorded (lab/runs); press " + _k("run_mark") + " to mark a moment and write what happened (it goes into the recording). " + _k("ui_cancel") + " → Settings has the mouse, movement, controller, screen, HUD, graphics and sound settings."))
	return e


static func _boss(id: String, sub: String, about: String, hurt: String, attacks: Array, phase2: String) -> Dictionary:
	var t := "[font_size=15][color=#bbbbcc]%s[/color][/font_size]\n%s\n\n[b]How to hurt it[/b]\n%s\n\n[b]Attacks[/b]\n[table=3]" % [sub, about, hurt]
	t += "[cell][color=#9999aa]attack[/color]  [/cell][cell][color=#9999aa]tell[/color]  [/cell][cell][color=#9999aa]answer[/color][/cell]"
	for a: Array in attacks:
		t += "[cell][b]%s[/b]  [/cell][cell]%s%s%s  [/cell][cell]%s%s%s[/cell]" % [a[0], TELL, a[1], END, DO, a[2], END]
	t += "[/table]" + ("\n\n[b]Phase 2[/b]\n%s" % phase2 if phase2 != "" else "")
	return {"cat": "Bosses", "title": id, "body": t, "boss": id}


## A Fight Kit boss's page, from its FighterDef (subtitle, about, hurt, phase_text) and its
## moves that have a codex_tell (label, tell, answer). Two that are one boss: `also` is the other one.
static func kit_boss(id: String, d: FighterDef, also: FighterDef = null) -> Dictionary:
	var attacks: Array = []
	var tells := {}   # (one they do together is there once)
	for one: FighterDef in [d, also]:
		for mv in one.moves if one != null else []:
			if mv != null and mv.codex_tell != "" and not tells.has(mv.codex_tell):
				tells[mv.codex_tell] = true
				attacks.append([mv.label if mv.label != "" else String(mv.id), mv.codex_tell, mv.codex_answer])
	if also == null:
		return _boss(id, d.subtitle, d.about, d.hurt, attacks, d.phase_text)
	var both := "[b]%s[/b]: %s\n[b]%s[/b]: %s" % [d.title, d.about, also.title, also.about]
	return _boss(id, "%s. %s" % [d.subtitle, also.subtitle], both, d.hurt, attacks, d.phase_text)


## A weapon's codex text (its WeaponDef), its number key and the codex colours filled in; then
## its parts in one line (category, tags, buttons: WeaponDef.parts_line); then its effects
## (WeaponDef.effects), each in its own plain words ("x2 damage - while in the air").
static func weapon_text(d: WeaponDef, slot: int) -> String:
	var k := _key_of(slot)
	var t := d.codex.format({"key": str(k) if k > 0 else "weapon wheel", "do": DO, "tell": TELL, "bad": BAD, "end": END})
	t += "\n  [color=#9999aa]" + d.parts_line() + "[/color]"   # (its parts, from its file: category, tags, what each button does)
	for e: WeaponEffect in d.effects:
		if e != null:
			t += "\n  " + DO + (e.title.capitalize() + ": " if e.title != "" else "") + e.describe() + END
	return t


static func weapon_name(d: WeaponDef) -> String:
	return d.full_name if d.full_name != "" else d.title


## Whether it exists: for you now (Lab > Weapons > Which weapons exist), or with no game on as the game starts.
static func carried(d: WeaponDef) -> bool:
	var p := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as Player if Engine.get_main_loop() is SceneTree else null
	if p != null and p.arsenal != null and not p.handlers.is_empty():
		return p.arsenal.weapons_on().has(Weapons.LIST.find(d))
	return d.starts_carried()


static func _carried_id(id: StringName) -> bool:
	var s := Weapons.slot_of(id)
	return s >= 0 and carried(Weapons.def(s))


static func _two_at_once() -> bool:
	var p := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as Player if Engine.get_main_loop() is SceneTree else null
	return p != null and p.arsenal.two_weapons


static func _two_weapons_page() -> String:
	var at_all := "You hold a blade and a gun at once, one in each hand. Any other weapon you take out fills both hands, and plays with the keys on the Controls page.\n\n" \
		+ "[table=2]" + _row(_k("fire"), "the weapon in your left hand") + _row(_k("aim"), "the weapon in your right hand") + _row(_k("guard", true), "guard and parry, whichever hand the blade is in") \
		+ _row(_k("second_ability"), "the gun's second use") + _row(_k("swap_hands"), "swap them between your hands") + _row("hold " + _k("weapon_radial_two"), "the weapon wheel") + "[/table]\n\n"
	return at_all + "[b]The cut bullet[/b]: shoot, and " + DO + "cut right after" + END + ", while the shot's line still hangs in the air. Your blade splits the bullet and both halves fly where you look. A half that kills cuts him apart, the way your blade went.\n\nYou don't punch while both hands are full."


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
	return _row(" / ".join(keys), " / ".join(names) + " (or the mouse wheel)") if not keys.is_empty() else ""


## Rip it out, for the Heals page (from the rip book: its moves, amounts, what each enemy holds).
static func rip_text() -> String:
	var book := BackgroundReader.here(Rip.BOOK) as RipBook
	if book == null:
		return ""
	var straight: PackedStringArray = []
	var spilled: PackedStringArray = []
	for r: RipDef in book.rows:
		if r == null:
			continue
		var s := "%s %s" % [r.title if r.title != "" else String(r.id), String.num(r.health)]
		if r.spill:
			spilled.append(s)
		else:
			straight.append(s)
	var t := "[b]Rip it out[/b]: close moves tear health out of enemies and it flies to you (" + DO + ", ".join(straight) + END + ")."
	if not spilled.is_empty():
		t += " Smashes spill it on the floor around them (" + DO + ", ".join(spilled) + END + "): come close and it comes to you."
	t += " On an enemy in the air it's " + DO + "doubled" + END + ". Each enemy only holds so much (more the tougher it is, at most %d); when it dies, what's left spills at the body. Bosses hold none. Guns rip nothing." % roundi(book.supply_cap)
	return t


## The Style meter page: how it works, its ranks and what each does to your heals (from the book).
static func style_meter_text() -> String:
	var book := BackgroundReader.here(StyleMeter.BOOK) as StyleBook
	var t := "Everything cool you do in a fight earns [b]style[/b]: damage you deal, and named moves on top (they show at the top right). Enough style makes a rank. Doing it while airborne, on a wall, sliding, up close... " + DO + "multiplies" + END + " it.\n"
	t += "It drains on its own, faster at higher ranks and faster still once you stop. " + BAD + "Getting hit" + END + " drops it by as much as the hit took from you (a quarter of your health = one rank); a perfect dodge costs nothing.\n"
	var player := Players.local()
	var meter := player.style if player != null else null
	if meter != null and not meter.different_on:
		t += "[b]Freshness[/b]: the same weapon or move over and over pays less (" + TELL + "STALE" + END + ", then " + BAD + "DEAD" + END + "). Switch it up and it comes back.\n"
	else:
		t += "[b]The number beside the letter[/b]: how many different things you do. Land something other than the last ones and it goes up; everything you earn is " + DO + "multiplied" + END + " by it. The same thing over and over lets it sink back to x1.\n"
		if StyleFound.is_found(Malfunction.KNOWN):
			t += "[b]XXX[/b]: at X, keep going until the letter stutters. Then %s lets her malfunction: hold your attack and she throws herself from one enemy to the next. Getting hit costs no rank meanwhile.\n" % Keys.name_of(Malfunction.KEY)
		t += "[b]At the end of a fight[/b] you see where your points came from, their sum, and one letter for the whole fight.\n"
	t += "[b]Why it matters[/b]: your rank multiplies the health that your hits, parries and finishers give back.\n\n[table=3]"
	if book != null:
		for r: StyleRankDef in book.ranks:
			t += "[cell][color=#%s][b]%s[/b][/color]   [/cell][cell]%s   [/cell][cell]heals x%s[/cell]" % [r.color.to_html(false), r.letter, " / ".join(r.words), String.num(r.heal_mult, 2)]
	return t + "[/table]"


## The Style book page: every move, found ones by name and points, the rest hidden (with how
## to do them), "N / M found"; then the modifiers.
static func style_book_text() -> String:
	var book := BackgroundReader.here(StyleMeter.BOOK) as StyleBook
	if book == null:
		return ""
	var n := 0
	var all := 0
	for m: StyleMoveDef in book.moves:
		if m == null or (m.event == "perfect_reload" and Ammo.none()):   # (nothing to reload)
			continue
		all += 1
		n += 1 if StyleFound.is_found(m.id) else 0
	var t := "Every move the style meter knows. Do one for the first time ever and it says " + TELL + "NEW!" + END + " and pays a bonus.\n[b]%d / %d found[/b]\n\n[table=3]" % [n, all]
	for m: StyleMoveDef in book.moves:
		if m == null or (m.event == "perfect_reload" and Ammo.none()):   # (nothing to reload)
			continue
		var name := " / ".join(m.words) if StyleFound.is_found(m.id) else "???"
		var pts := "%d" % roundi(m.points) if StyleFound.is_found(m.id) else ""
		t += "[cell][b]%s[/b]   [/cell][cell]%s   [/cell][cell][color=#9999aa]%s[/color][/cell]" % [name, pts, m.hint]
	t += "[/table]\n\n[b]Modifiers[/b] (multiply what you did)\n[table=3]"
	for d: StyleModDef in book.mods:
		if d != null:
			t += "[cell][b]%s[/b]   [/cell][cell]x%s   [/cell][cell][color=#9999aa]%s[/color][/cell]" % [d.word, String.num(d.mult, 2), d.hint]
	return t + "[/table]"


static func _page(cat: String, title: String, body: String) -> Dictionary:
	return {"cat": cat, "title": title, "body": body}


## The keyboard key for an action, from the input map (Keys): a rebound key shows its new name.
static func _k(action: String, all := false) -> String:
	return Keys.name_of(action, all, false)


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
		+ _row("L stick / R stick", "move / look") + _row(both.call("fire"), "shoot") + _row(both.call("aim"), "the weapon's second use: scope, guard, kickback...")
		+ _row(both.call("jump"), "jump") + _row(both.call("dash"), "dash") + _row(both.call("slide"), "crouch, slide, slam")
		+ _row(both.call("melee"), "punch / parry") + _row(both.call("grapple"), "grappling hook (hold)")
		+ _row(both.call("pad_use"), ("use a door" if Ammo.none() else "reload, or use a door") + " / talk · hold: use the selected consumable (the heal flask, Souls rules)")
		+ _row(both.call("pad_swap"), "tap: last weapon · hold: the weapon wheel (8 a page, right stick picks, %s flip pages)" % pages)
		+ _row("D-pad up / down", "cycle consumables")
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
