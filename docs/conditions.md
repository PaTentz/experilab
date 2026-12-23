# Conditions and reactions

Burning, wet, shocked, frozen, and what happens when they meet: how they work and how to add one. Everything is files; the code never names a
condition. The plan they came from, with ideas for more: [history/weapons_plan.md](history/weapons_plan.md).

## The idea

- **Build-up.** Hits, shots, liquids, hazards and clouds add to a hidden **meter** per condition.
  A full meter starts the condition. Small enemies have small meters (it starts almost on the
  first hit), bosses big ones (you earn it).
- **A condition** lasts a while and does what its file says: hurts over time, slows, makes the
  body take more damage, stops it acting, throws it up...
- **A reaction** goes off when two meet on one body (wet + shocked), or when a condition meets a
  kind of hit (frozen + a slam). Whichever arrives second sets it off.
- **Both ways.** The same files work on kit enemies and on you (weaker on you: Lab > Status effects >
  on_you). Your own reactions hurt you less (own_reactions).
- **Who has them:** enemies (`Fighter`) and you. A hit with build-up on anything else does nothing.

## The files

| What | Where | Class |
|---|---|---|
| A condition | `resources/conditions/<id>.tres` | `ConditionDef` |
| A reaction | `resources/conditions/reactions/<id>.tres` | `ReactionDef` |
| The list of all of them | `resources/conditions/book.tres` | `ConditionBook` |
| Something left on the ground | `scenes/conditions/*.tscn` | `ConditionCloud` |

**A new condition or reaction = its file + a line in the book.** The Lab, the codex, online and
the tests read the book.

### ConditionDef

| Group | Fields |
|---|---|
| Who it is | `id` (stable, never reused), `title`, `word` (rarely used: the name shows over the body anyway), `about` (codex) |
| Build-up | `meter` (how much fills it on a normal target), `drain` (per second, all the time) |
| Lasting | `duration`, `stacking` (Refresh / Add / Keep), `max_stacks`, `becomes` (filled again while on: turns into this; chilled -> frozen), `control` (frozen, shocked, launched: wears off, see Rules), `priority` (which icons first) |
| While it's on | `damage_per_s`, `speed_mult`, `damage_taken_mult`, `posture_taken_mult`, `stops_acting`, `holds_posture`, `cuts_windup` (+ `waits_for_windup`: nothing winding up, it cuts the next wind-up while on, once), `blocks_heal`, `launch`, `ends_on_landing` |
| Ending early | `dash_clears` (a dash shakes it off: you) |
| Look | `color`, `drift` (a particles scene in scenes/conditions/drift/: flames, drips, sparks, frost, motes; tinted its colour, sized to the body; a new one = a new scene), `coat` (a see-through coat over the body), `badge` (its name over the head), `screen_tint` (on you: the screen edges), `start_sound`, `net_slot` (0..5: friends online see it on you) |

### ReactionDef

| Group | Fields |
|---|---|
| When | `has` + `meets` (two conditions), or `has` + `hit_tags` (a hit with any of these tags) |
| What happens | `removes_has`, `removes_meets`, `adds`, `damage`, `hit_mult` (the hit that set it off does more), `posture`, `crit`, `radius` + `reaches_with` + `reaches_give` + `reach_damage` (it jumps to others around), `leave` (a cloud scene) |
| Look | `word` (pops up: "SHATTER"), `color`, `sound`, `burst` (a ring) |

### ConditionCloud

A scene left on the ground: `radius`, `height`, `life`, `gives` + `gives_per_s` (builds a
condition on everything inside), `blocks_sight` (enemies can't see through it: their moves that
need sight wait); its look is the scene's own `Look` child (particles; the soft dot material is assets/materials/conditions/soft_dot.tres). In group `condition_clouds`; the end
of a fight clears them (Volley.clear_all).

## What's in the book

| Condition | Does | Comes from now |
|---|---|---|
| Burning | 8 damage a second, 5 s; a dash shakes it off | lava, fire hazards, burning ground, the fire bow, the Witness's beam, the gunner's fire bolts |
| Wet | nothing alone; conducts shock, freezes at once, puts out fire | water (wading or swimming), the gunner's water orbs |
| Shocked | 1.2 s: cuts a wind-up, a little damage, slower | the gunner's shock orbs, chain shock, the plasma whip |
| Chilled | 30% slower; filled again it freezes | the gunner's frost shards |
| Frozen | can't act, posture holds, 3 s | chilled twice, wet + chilled |
| Oiled | 10% slower, 12 s; fire makes it flare | the gunner's oil globs |
| Marked | the next precise hit is a critical | nothing now |
| Exposed, shown as "Vulnerable" | everything does double damage to it for 3 s, the same on bosses; it glows gold, fading | nothing now |
| Slowed | 40% slower | nothing now |
| Launched | thrown up, helpless until it lands, more posture damage | the hammer's uppercut |
| Rattled | 3 s: cuts the wind-up it's in, or the next one it starts (once); a control condition | the assault rifle's hits, the chainsaw |

| Reaction | When | Result |
|---|---|---|
| Chain shock | wet + shocked | jumps to everything wet within 7 m (3 jumps at most) |
| Flare | oiled + burning | 45 damage, sets those within 3.5 m burning, leaves burning ground |
| Steam | burning + wet | puts it out; a steam cloud nobody can see through |
| Flash freeze | wet + chilled | frozen at once |
| Thaw | frozen + burning | melts: wet, steam |
| Shatter | frozen + a slam / explosive / heavy hit | that hit does 2.5 times, big posture blow, frozen ends |
| Critical | marked + a precise hit | that hit does 1.75 times, marked ends |
| Spike | launched + a slam / explosive / heavy hit | that hit does 1.5 times, big posture blow |

To try one on an enemy: Lab > Status effects > All status effects, the group "Try one on enemies": every hit of yours also builds the condition you pick there. To have them on you: the
gunner dummy (`fighter gunner_dummy` in the console) fires a shot for each element.

## Where build-up comes from (the fields)

- `HitDef.builds` (an enemy's swing) and `ShotDef.builds` (its shot; its blast gives half).
- `LiquidKind.gives` + `gives_per_s` (water: wet, lava: burning).
- `Hazard.gives` + `gives_amount` (fire hazards: burning).
- `ConditionCloud.gives`.
- Your weapons: `WeaponDef.builds`, carried by each hit's `Strike.builds` (a swing's HitDef and a
  shot's own builds add to it); the Lab's test adds to every hit.

## Rules (they keep it fair)

1. **Tiers.** The stronger the enemy, the bigger its meter and the weaker the condition on it (Lab > Status effects > All status effects, the group Enemy tiers). An enemy's file adds
   `condition_meter`, `condition_strength` and `condition_resist` (per condition: 0 immune, 0.5
   resistant, 2 weak).
2. **Control wears off.** Each control condition that lands makes the next one's meter 75%
   bigger (until 20 s without one); after 3 in a row none lands for a while (8 s after the last one ends).
3. **Limits.** Speed never goes under 25% (frozen still stops); "takes more" never adds up past
   2.5 times; a reaction jumps at most 3 times; one shock
   running through the wet ones hurts each once; the same reaction can't go off on the same body
   again within 1 s.
4. **Credit.** A condition remembers who started it; damage it does names it ("burning" on the
   death screen).
5. **Clean ends.** Death, a respawn and the end of a fight clear conditions and clouds.
6. **Soft damage.** A condition ticking on you doesn't shove you, shake the view, waste your
   drink, or play the hurt sound; it does stop your health coming back while it ticks.
7. **Cheap.** A body with nothing on sleeps. Damage ticks twice a second.

## What it does to a kit enemy (Fighter)

- `pace()` = its phase speed times its conditions' speed: walking, turning, its moves' animations,
  its rests.
- Stopped (frozen, launched): situation `held`, its move is cut (and its volleys: the `held`
  signal), it waits until it can act again.
- Shocked on a wind-up: a flinch (not on hyper-armour moves or once the strike is out).
- Rattled: the same cut; nothing winding up, it waits for the next wind-up (Fighter.tell asks
  `take_waiting_cut()`).
- **Build-up you can see:** while a meter fills (not yet started), a small ring right of the enemy's
  small health bar (the same size on screen near and far), in
  the condition's colour, fills round (its switch: Lab > Status effects > All status effects).
- Posture doesn't drain while frozen.
- Steam (any `blocks_sight` cloud) blocks its sight: `sees()` is false through it.

## What it does to you

- Your top ground speed times its speed (frozen: you can't move on the ground, or shoot).
- A small box each above your health (the strongest first, a line for the time left), and the
  screen edges in its colour (screen_tint).
- `blocks_heal`: no regen, no flask, no parry heal.

## Code

scripts/conditions/. `Conditions` is the part on a body: every enemy and you have one. It fills the meters, runs what's on, and ends it.

| Script | Its job |
|---|---|
| `ConditionDef`, `ReactionDef`, `ConditionBook` | the files |
| `ConditionReactions` | what happens when two meet |
| `ControlLimit` | freezing and the like wear off (rule 2) |
| `ConditionLook` | what you see on the body |
| `ConditionCloud` | what's left on the ground |
| `ConditionTuning` | the settings they share, in the Lab |

A `Fighter` asks its `pace` for how fast it still is. Your side: `Player.receive_hit`, `Healing.give`. Test: `--only=conditions`.
