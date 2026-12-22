# How rip it out was built (history)

The old docs/rip_it_out.md, as it was on 2026-12-22, word for word: how it was built, step by step, and why. Parts of it are out of date.
How it works today: [rip_it_out.md](../rip_it_out.md).

---


Health lives inside enemies, and our close, violent moves tear it out. Guns don't rip: to heal you
have to get in. It fills the gap regen left (off since 2026-12-14: health now comes back only from
rally, in the few seconds after a hit, and parries), and the style rank multiplies it
(docs/style_meter.md, step 2). The user asked for the optimal pick on every question ("pick the
optimal decisions and revise"); these are those picks, with why.

## 1. What rips (checked in the code: every move below exists today)

| move | how it comes out | health (you have 100) |
|---|---|---|
| whip pull (plasma whip RMB, action `pull`) | flies straight to you | 6 |
| hook punch (hit kind `hook`) | flies straight to you | 8 |
| chainsaw rip (chainsaw RMB, action `rip`) | flies straight to you | 8 |
| punch (hit kind `punch`) | flies straight to you | 2 |
| hammer uppercut (action `uppercut`) | flies straight to you | 3 |
| slam, hammer overhead (hit kind `slam`) | spills on the floor around it | 9 (3 shards) |
| any of these on an enemy **in the air** (launched, jumping) | as above | x2 |
| the enemy dies | what it still holds spills on the floor at the body | the rest |

The parry's rip (2026-12-17, docs/weapons.md): punch an enemy your parry knocked down and everything it still holds flies to you at once (recordings: rip id parry_rip).

For scale: a punch parry gives 10, rally wins back 10 for 20 dealt. Guns, kills by themselves,
reactions, burns and hazards rip nothing. These are all data rows (section 6), not code.

## 2. Decisions

1. **Collecting: shards that come to you, never a hunt.** Every heal is a crimson shard that flies
   from the wound to you and heals **when it arrives** (about a quarter second): you see the cause
   and the effect. Pulls and close hits send theirs straight at you from any distance (you already
   did the work). Smashes and a death spill theirs on the floor; within 4 m they drift to you, and
   they fade after 6 s.
   *Why:* hunting pickups stops the fight (the thing we're trying to prevent); ULTRAKILL heals by
   being close, DOOM Eternal's drops pull toward you. The floor shards still pull you forward, to
   the body and the crater, which is the point.
2. **A supply per enemy, and a death burst.** Each enemy holds a limited amount: a quarter of its
   own health, at most 40 (a fighter's file can set its own). Rips draw from it until it's dry;
   when it dies, what's left spills at the body. A boss refills at each new phase. The test dummy
   (never dies) refills when a new fight starts.
   *Why:* no farming one enemy, rewards finishing what you started and going to the body after a
   gun kill (DOOM's "push forward"), long boss fights keep feeding you. A cooldown was the other
   option: an invisible timer that feels arbitrary and doesn't care which enemy you're on.
3. **Freshness stays out of heals.** A stale move already pays less style, so your rank (and the
   heal multiplier) falls by itself; making the heal smaller too would punish twice and make heals
   hard to read. Rips also give no style lines of their own: the move already scores.
4. **Build it now, on the dummies, on by default** (a Lab switch to turn it off). Regen is already
   off, so the heal gap exists today; it's all data, so real enemies later are a data edit.

## 3. Rules it keeps (it goes through Healing.give, reason "rip")

- **Full health:** a shard flying at you is lost (no stockpiling: you heal by fighting now). Floor
  shards stay until they fade, so you can come back for them.
- **The style rank multiplies it** ("rip" joins the boosted heals: D x1 up to X x2.5).
- **Hard damage** (a switch) still closes off part of your bar; **poisoned**, shards still come but
  heal nothing (they show grey).
- Only fight-kit enemies (Fighters) hold a supply.

## 4. How it looks

Dark crimson shards with a short trail, a small flash where it was torn out, your health bar
pulses when one lands. The colour is one knob. No sound unless asked. Every look on screen is
plain shards: no text, the feed stays the style meter's.

## 5. Recordings (to tune it on real play)

Each rip logs its move and amount; run_end adds health by source (rip, rally, parry...) and how
much was lost at full health or faded on the floor. The questions to answer there: do players
heal enough to keep pushing, and which moves do they rip with.

## 6. How it's built

- `RipDef` rows in one book (`resources/rip/rip_book.tres`): what it matches (a hit kind, or a
  weapon id + action), health, straight or spilled, shards, the in-air multiplier.
- The supply on each Fighter (`FighterDef.rip_supply`: -1 = 40 of your health per 1 of its health, at most the
  book's cap), refilled at a new phase / a new fight for one that never dies.
- `RipShard` (flies to you, or lies on the floor and drifts in) and a Lab section "Rip it out"
  (switch, supply share and cap, magnet range, floor time, flight time, colour), with plain `##`
  comments on every knob.
- Codex: the Heals page gets it; recordings as in section 5.
- Tests: each move rips its amount from the supply; in the air x2; dry supply rips nothing; death
  spills the rest; floor shards drift in only within range and fade; full health loses a straight
  shard; the rank multiplies; poisoned heals nothing; a boss phase / a new fight refills.

**Steps:** (1) the book, the supply, straight shards (pull, hook punch, chainsaw rip, punch,
uppercut); (2) spills (slams), the death burst, floor drift and fading; (3) in-air x2, refills,
Codex, recordings. Numbers get tuned on play.

**Step 1 BUILT 2026-12-14:** `RipDef` / `RipBook` (resources/rip/rip_book.tres: whip pull 6, hook punch 8,
chainsaw rip 8, punch 2, uppercut 3), `FighterDef.rip_supply`, `Rip` (player.rip: each enemy's supply,
matching, Lab section "Rip it out" on the Health & style tab), `RipShard` (bursts out, curves to you, heals
on arrival as "rip"; grey while poisoned). "rip" joins the style meter's boosted heals. Offline only
for now, like the style meter. Weapon swings strike as kind "punch" with their weapon armed: a row
with a weapon matches those, a "punch" row only a bare fist (the style meter's freshness had the
same mix-up: a chainsaw cut wore "punch"; fixed). Tests: tests/smoke/rip.gd (section "rip", 3
checks, shown to fail). Not built yet: spills (slams), the death burst, floor drift (step 2);
in-air x2, refills, Codex, recordings (step 3).

**Step 2 BUILT 2026-12-14:** spills. A body slam (it lands as kind "hit" tagged "slam", so the row
matches the tag) and the hammer overhead (weapon hammer + tag "slam") spill 9 as 3 shards around
the enemy (`spill_radius` 1.5 m, on the floor below). They lie there; within `magnet` (4 m) they
drift to you, but only while you could use them (at full health they wait); they fade after
`floor_time` (6 s). A death spills what the enemy still held at the body (one shard per 4 health,
`death_burst` switch). Fixed along the way: the style meter waited for kind "slam", which never
arrives, so SLAM never showed and slams didn't wear; it reads the tag now (a bare slam only).
Step 3 followed the same day (below).

**Step 3 BUILT 2026-12-14:** an enemy in the air (`Fighter.in_air()`: launched, thrown, jumping)
gives each row's `air_mult` (2) times as much; a boss's new phase fills its supply again, and a
respawn (a death, a retry) fills every enemy's. Shards report health that healed nothing
(`Rip.lost`: "wasted" at full health, "faded" on the floor, "blocked" while poisoned). The Codex's
Heals page lists the rip book (every row's `title` and health, the cap). Recordings: a "rip" event
per rip; run_end stats count heal_<source> (rip, rally, parry...), rip_out and rip_wasted /
rip_faded / rip_blocked. All three steps built; numbers get tuned on play.
