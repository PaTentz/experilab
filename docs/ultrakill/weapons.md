# ULTRAKILL weapons: mechanics and numbers

Source: the ULTRAKILL wiki (ultrakill.wiki.gg, read 2026-12-15: the weapon, Arms, Explosions, Weapons pages; a few rules from Style, Health, Movement, Enemies, Options, Parrying, Status Effects).
"Not stated" = the wiki text gives no number. "(calc)" = arithmetic done here from stated numbers, not a wiki claim. [C#] = the wiki disagrees with itself, see section 11.

## 1. Units and scale

- **Enemy damage**: 1 damage = one plain revolver body shot = one Feedbacker punch. Enemy health uses the same unit, so "HP 5" = 5 body shots.
- **Player damage**: a separate scale. Player health is 100 (200 max in special cases). The same explosion is listed as 3.5 to enemies and 35 to the player, so self-damage is mostly enemy damage x 10.
- **Distance**: u = one Unity unit; speed in u/s.
- **Location multipliers** (stock revolver shots and punched coins only): head x2, limb x1.5. Piercer charge: head x2.5, limb x1.75. They multiply with an enemy's own weak spot (e.g. Hideous Mass belly x3 and limb x1.5 = x4.5). No other weapon gets head/limb damage.
- **Airborne bonus**: Filth, Stray, Schism, Soldier take x1.5 from everything except burn while off the ground.
- **Burning bonus**: naturally flammable enemies take x1.5 while on fire, except from explosions and the burn itself.

Health for scale (common versions):

| Enemy | HP | Weight | | Enemy | HP | Weight |
|---|---|---|---|---|---|---|
| Filth | 0.5 | Light | | Sentry | 12 | Medium |
| Stray | 1.5 | Light | | Malicious Face | 15 | Superheavy |
| Drone | 2 | Light | | Providence | 16 | Medium |
| Soldier | 2.5 | Light | | Guttertank | 23 | Heavy |
| Stalker | 3.5 | Medium | | Gutterman | 25 | Superheavy |
| Streetcleaner | 4.5 | Light | | Mindflayer, Swordsmachine | 30 | Heavy |
| Schism | 5 | Light | | Hideous Mass | 60 | Superheavy |
| Mannequin | 6 | Medium | | Minos Prime (boss) | 130 | Heavy |
| Virtue | 10 | Medium | | Sisyphus Prime (boss) | 200 | Heavy |

Player speeds for comparing with projectiles and the hammer: walk 16.5, slide 24, dash 49.5, Whiplash pull 60, rocket ride 65, slam 100 u/s.

**Player punch values**: Feedbacker 1; Knuckleblaster 2.5 + 1 for the shockwave; Whiplash hook 0.2.

**Healing is by weapon hit, at close range** (blood): hitscan shot 10 / limb 20 / head 30; shotgun pellet 3; chainsaw hit 10 (loose chainsaw 100); hammer 30; nail 1; saw 10 (overheat saw 30); drill tick 10; JumpStart shock 100 if the target survives, 20 if it dies; punch 10/20/30; Knuckleblaster or slam gib 120; parry 999 (full).

## 2. The whole arsenal at a glance

5 guns x 3 variants (blue/green/red) = 15, plus "alternate" bodies for 3 guns, plus 3 arms. Within a gun the **primary is (nearly) shared and the secondary is the variant's identity**; the Railcannon is the exception (the primary differs, the secondary is a zoom).

| Gun | Primary | Dmg | Interval | Blue alt | Green alt | Red alt |
|---|---|---|---|---|---|---|
| Revolver | hitscan | 1 | 0.5 s | Piercer: 3-hit charge beam | Marksman: coins | Sharpshooter: bouncing beam |
| Alt Revolver ("Slab") | 2 hitscans | 1.25 x2 | ~1.2 s [C1] | 6-hit beam | coins | bouncing beam |
| Shotgun | pellets | 0.25 x12 (green x10) | 1.25 s (green 0.9) | Core Eject: grenade | Pump Charge: pump | Sawed-On: chainsaw |
| Alt Shotgun (hammer) | melee, by speed | 3/6/10 | 0.9 s / 7 s overheated [C2] | core | pump blast | chainsaw |
| Nailgun | nails | 0.205 / 0.185 | 0.04-0.125 s | Attractor: magnets | Overheat: heatsink burst | JumpStart: shock cable |
| Alt Nailgun (saws) | bouncing saws | 0.75 / 0.6 | 0.23-0.66 s | magnets | fire saw | shock cable |
| Railcannon | per variant | 8 / 10.25 / 8.25 | 16 s, shared by all three | Electric: piercing beam | Screwdriver: healing drill | Malicious: explosive beam |
| Rocket Launcher | rocket | 3.5 (7 airshot) | 1 s, shared by all three | Freezeframe: freeze rockets | S.R.S.: cannonball | Firestarter: gasoline |

Shop prices (points): Marksman 7,500; Pump 12,500; Sharpshooter, Sawed-On, Overheat 25,000; JumpStart 35,000; S.R.S. and Firestarter 75,000 each; green and red Railcannons 100,000 each. Blue variants, all arms and all alternates are found in levels (alternates behind secrets).

## 3. Revolver (slot 1)

**Primary**: hitscan, hold to repeat, 0.5 s, any range, 1 / 1.5 limb / 2 head. 2 DPS body, 4 DPS head (calc). Can shoot an enemy's charging orb in its hand ("interruption"): it explodes on the enemy, usually killing it. No ammo, no falloff mentioned.

| Variant | Secondary | Numbers |
|---|---|---|
| **Piercer** | Hold, release a beam that hits 3 times; hits left over when an enemy dies pass on to the next. Letting go early cancels without firing | Charge 0.5 s. 1 x3 = 3 body, 5.25 limb, 7.5 head (calc) [C3]. Cooldown 2.5 s; the primary works meanwhile. Breaks glass |
| **Marksman** | Throw a coin; any single hitscan that hits it is redirected to the best target | 4 coins, one returns every 4 s. Throw follows player momentum. Lives 5 s in the air, dead on landing |
| **Sharpshooter** | Hold to spin, release a beam that bounces and pierces without limit | 1 dmg hitscan, +1 hitscan per bounce. 1 bounce at 0.3 s of spin, 3 bounces at 2.5 s [C4]. 3 charges, 6.67 s each, one at a time. Bounces aim themselves at weak spots within a few degrees. Detonates enemy orbs in flight (explosion 7, radius 12) |

### 3.1 Coins (the hub of the arsenal)

- **Target priority**: (1) another coin, (2) a core, unridden rocket or cannonball within 100 u, (3) an enemy projectile that can be interrupted, (4) an enemy weak point, (5) any part of an enemy, (6) glass. Ties go to the nearest; nothing in view = random direction. The sight line is the **coin's**, so it shoots round corners.
- Enemy hitscans count too: an enemy beam that meets a coin is sent back ("chargeback").
- Dead for the first 0.1 s after the throw.
- **Split-shot windows**: at the peak of the arc (a small yellow flash, about 1/3 s after the throw), or any time after 2 s in the air (it rings). Standard revolver: the shot splits in two, each with its own target (never both on the same one). Alt revolver: +1 hitscan and **every equipped Alt Revolver's cooldown resets at once**.
- **Coin punch** (Feedbacker, from the peak of the arc on): the coin itself flies to the nearest target, deals 2 (4 on a head), bounces up above it and is live again. Each connecting punch adds damage with **no limit**, and the stored bonus passes into the next shot. With no target it goes to the surface you face and still gains damage. A punched coin costs no charge.

Coin damage bonuses:

| Attack | Base | 1st coin adds | Each later coin adds | Split |
|---|---|---|---|---|
| Revolver shot | 1 x1 | +1 | +1 | +1 target |
| Piercer charge | 1 x3 | +0.25 per hit | +0.125 per hit | +1 target |
| Sharpshooter | 1 x1 | +1 hitscan | nothing (max 3 hitscans) | none |
| Alt revolver shot | 1.25 x2 | +0.5 per hit | +0.25 per hit, +1 hit (2 to 6) | +1 hit, cooldown reset |
| Alt Piercer charge | 1.25 x6 | +0.5 per hit | +0.25 per hit, +1 hit | +1 hit, 4-hit cap lifted |
| Electric rail | 2 x4 | +0.5 per hit | +0.25 per hit | none |
| Malicious rail | 2 + 6.25 | +0.5 and +1.25 blast | +0.25 and +0.625 | none |
| Hammered core / rocket | 2 + 5 | +0.5 and +1 | +0.25 and +0.5 | none |
| Hammered frozen rocket | 2 + 7 | +0.5 and +2 | +0.25 and +1 | none |
| Malicious Face beam sent back | 2 + 5 | +0.5 and +1 | +0.25 and +0.5 | none |

Worked examples given: one split coin with the Alt revolver = 5.25; with the Alt Piercer charge = 12.25. The electric beam gets its coin bonus only after the last coin; enemies it passes between coins take the base 8.

### 3.2 Alternate Revolver ("Slab")

- 1.25 x2 = 2.5 per shot, **no head/limb damage** (heads still give style and more blood). Breaks cracked walls.
- The hammer must be pulled back after each shot. **Each variant has its own cooldown**, so three equipped variants = three shots back to back (7.5, calc). About three weapon swaps take as long as the cooldown. Swap away mid-animation and back within a few seconds: a longer reload plays.
- Piercer: 1.25 x6 = 7.5, but only 4 hits (5 dmg) on one enemy, the other 2 pass through. Recharge 5 s.
- Marksman: same coins as the standard.
- Sharpshooter: 1.25 x2, +1 hitscan per bounce; near-instant spin to the full 3 bounces; 1 charge, ~8.57 s.

## 4. Shotgun (slot 2)

**Primary**: "semi-fast" pellet projectiles (speed not stated), 0.25 each. Full hit: 3.0 (12 pellets) or 2.5 (10). Spread angle not stated. Spare pellets pass through an enemy that dies. Explosions blow pellets away.

| Variant | Secondary | Numbers |
|---|---|---|
| **Core Eject** | Lob an explosive core; hold for distance | 3.5 to enemies, 35 to self, radius 6. Cooldown 2 s. Core speed not stated |
| **Pump Charge** | Each press pumps the next shot | 0 / 1 / 2 pumps = 10 / 16 / 24 pellets (2.5 / 4 / 6) with growing spread. 3 pumps = no pellets but an explosion on yourself: 10 to enemies, 50 to self. 0.4 s per pump, no cooldown; resets after the shot |
| **Sawed-On** | Hold = melee chainsaw; release = launch on a tether | Melee 0.25 every 0.05 s (5 DPS, calc), 10 health per tick, withers after 3 s and breaks 1 s later. Launched: 3 hits x 1.5 per contact, unlimited pierce, back in 0.6-1 s by rev time. Recharge 4 s, twice as long while another is out |

**Chainsaw as a juggled object**: as it returns, a red flash marks the moment to hit it.
- Feedbacker (or hammer): sends it out again, back after ~1.15 s, as often as you like; several can be out at once. Refunds arm exhaustion.
- Knuckleblaster: cuts the tether. It becomes a free bouncing blade, 4 hits per contact, pierces 6, breaks after many surfaces, and each hit heals fully (up to hard damage). Punching it again doubles damage for up to 3 s or until it has hit two different enemies.
- It stays out when you change weapon.

**Pellet punch ("projectile boost")**: punch your own pellets right after firing. Spread shrinks, they speed up, and an extra perfectly accurate pellet explodes for 3.5 (35 to self).

**Shotgun parry**: a point-blank shot at the torso of an enemy in a parriable melee attack parries it. Full health and stamina like a normal parry, with x1.5 to x2 damage on most enemies, x2.25 Swordsmachine, x6.5 Minos's corpse. Feedbacker and shotgun can both parry the same attack.

### 4.1 Alternate Shotgun (Impact Hammer)

Melee only, slightly more reach and aim forgiveness than the arms. Short wind-up (length not stated); can be held ready with no bonus. **Damage comes from your own speed at the hit**:

| Gauge | Player speed | Damage | Hitstop | After the hit |
|---|---|---|---|---|
| Green | 0-19 u/s | 3 | not stated | 0.9 s |
| Yellow | 20-39 u/s | 6 | 0.2 s | 0.9 s; three yellow hits within 3 s of each other overheat it for 7 s (count shared by all hammer variants) |
| Red | 40+ u/s | 10 | 0.5 s | overheats 7 s |

- Level is kept for 0.5 s after you slow down (the gauge flashes).
- A dash counts as green (~16 u/s) unless you already had a higher level; a Whiplash pull counts as yellow (30 u/s) and never red.
- **Launch**: throws you the way you look, added to the speed you had, whatever its direction. Bigger if the enemy survives. You can turn during the hitstop to pick the direction.
- Hitting terrain launches you too: weaker, no hitstop, never overheats; repeated air hits fade until you land or step on an enemy.
- Breaks shields and idols. Parries melee attacks. x1.5 on Malicious Face, x2 on Providence.
- **Turns cores and rockets into hitscan beams** (2 hit + 5 blast), with 0.2 s hitstop per object to aim each one.

Variants: core (3.5, 2 s, thrown by your own momentum rather than a charge); pump (1 pump = 3.5 blast radius 4, 2 pumps = 3.5 radius 8, 3 pumps = 7 red blast radius 12, 35 to self; can be pumped while overheated or during hitstop); chainsaw (as above).

## 5. Nailgun (slot 3)

**Primary**: streams of nails, slight spread, dropping off at long range (distance and speed not stated). One enemy per nail; nails **stay embedded** and become fuel for shocks and magnets. Barrel heat is shared between variants.

| Variant | Nail | Rate | DPS | Ammo |
|---|---|---|---|---|
| Attractor (silver) | 0.205 | 25/s | 5.125 | 100 nails, one back every 0.2 s |
| Overheat | 0.185 | 25/s cold, 12.5/s hot, 8/s with no heatsink | 4.625 / 2.31 / ~1.3-1.48 | none |
| JumpStart | 0.185 | 12.5/s; **25/s while its cable is on an enemy** | 2.31 / 4.625 | none |

Nail modifiers: Malicious Face x1.5, Virtue x1.25. Silver: Filth and Stray x2, Schism, Soldier and Stalker x1.5, on top of the nail modifier.

**Magnet (Attractor)**: no damage. 3 at a time, 0.35 s between shots, 12 s life. Sticks to walls or enemies. Breaks to any hitscan, a ground slam, 3 rocket hits (a frozen rocket or airshot counts 2) or overload; a broken magnet is back in the gun at once.
Capacity per magnet: 75 nails, 30 normal saws, 15 silver saws, 5 fire saws or 3 chainsaws, or a mix. Nails hover at it; saws orbit it; your rockets home to it only if it is on an enemy.

**Heatsink (Overheat)**: 2 charges, 8 s each, only recharging while not firing. A burst of burning nails, 62.5/s at 0.185 = 11.56 DPS for about 1 s, very wide. Needs heat first: a few seconds of firing, or **instantly full after firing another nailgun variant**.

**Cable (JumpStart)**: fire a plug into an enemy; after 5 s it shocks for **10**. Free to refire if it misses or breaks; 5 s cooldown only after a shock. Stay within 20 u with a clear line. Works while you use other guns. Each saw hit on the target: +0.5 damage and -0.5 s charge. Fires at once if the target dies.

**Conductor aftershock**: a shocked enemy carrying nails throws its charge to all nearby grounded enemies and conductive objects (magnets, coins, rockets, tethered chainsaws, drills), and is tossed in the air if Light or Medium. Written as 2 damage at 1-30 nails, +0.06 per nail, 6 at 90; three magnets add up to 3 more (9 total). **The wiki flags this scaling as broken in the current patch** [C5]. Underwater it always fires and costs you 50.

### 5.1 Alternate Nailgun (Sawblades)

One saw per shot. Pierces and ricochets; each enemy or wall hit spends durability.

| Variant | Saw | Rate | Durability | Ammo |
|---|---|---|---|---|
| Attractor (silver) | 0.75 | 4.34/s | 3 enemy hits, 15 wall bounces | 10, 2 s each; none come back while the trigger is held empty |
| Overheat | 0.6 | 4/s cold, 1.81/s hot, 1.5/s spent | 2 hits under 50% heat, 1 above; 11 bounces cold, 4 hot | none |
| JumpStart | 0.6 | 2/s, 4/s with cable out | 4 bounces | none |

- Silver saw on Husks: +50% after the 1st pierce, +125% after the 2nd.
- **Fire saw** (Overheat alt): 1 damage x up to 20 hits (23 with luck); 1, 2 or 3 hits per contact at low, >50%, >83% heat. Sets fire. Bounces at right angles, so it is predictable. 1 charge, 8 s.
- Punch a saw: new direction, **double damage** for 3 s, lost once it hits two different enemies.

## 6. Railcannon (slot 4)

One 16 s cooldown **shared by the three variants**: you choose which effect this charge buys. Fires the instant it is drawn. Secondary on all: zoom (about 1 s). A sound and a HUD bolt tell you it is ready.

| Variant | What | Damage | Notes |
|---|---|---|---|
| **Electric** | Hitscan, pierces every enemy | 2 x4 = 8 each | Hitstop per enemy hit. Reflects off coins, sets off cores, rockets, cannonballs and nail shocks. Underwater it hits everything and costs you 50 |
| **Screwdriver** | Fast drill, long arc | 3 impact + 0.0625 x116 = 7.25 over ~7.5 s | 10 health per tick, ~15 ticks/s, healing range ~x1.75. Stops Mindflayers teleporting, slows V2. Punch it out: the rest of the damage at once + 5 |
| **Malicious** | Hitscan that explodes | 2 + 6.25 = 8.25 | Radius 13.5, **no falloff**, 50 to self. Goes through Soldiers' block |

## 7. Rocket Launcher (slot 5)

**Primary**: 1 s global cooldown. Damage only on a **direct enemy hit**: 3.5 (radius 6). Hitting an airborne non-flying enemy ("airshot") = red blast, **7**, radius 12. Hitting a wall or floor = harmless shockwave (radius 8, 0 damage to anyone) that pushes you and tosses light enemies. Rocket speed: 65 u/s when ridden; unridden is faster, number not stated. x1.5 on Cerberus, x2 on Providence.

- **Free rocket jump**: no self-damage; each repeat before landing is weaker; gives 0.75 s of better air steering.
- **Rocket riding**: land on it, or hook it with the Whiplash while holding jump. 65 u/s, steered with movement keys. 3 rides at full power per airtime, half on the 4th, none from the 9th; landing resets. Climbing drains twice as fast.

| Variant | Secondary | Numbers |
|---|---|---|
| **Freezeframe** | Freeze every rocket in the air, enemy ones too; press again to release | 5 s, 10 s recharge. Persists across weapon changes. Larger blast (radius 9). Frozen for 1 s = "charged" (stripes turn blue, zap sound): red blast of 7, radius 18 |
| **S.R.S. Cannon** | Arcing cannonball, hold for speed | 2 uncharged, 5 from 25% charge. 8 s. **Bounces up off enemies** for a follow-up. Shoot it: 5 blast, radius 13.5. Punch it: full power; after a bounce 7 with unlimited pierce. Floor hit: no damage, throws enemies up |
| **Firestarter** | Spray gasoline on floors, walls, enemies | 3 s tank, 8 s recharge (usable again at 25%), 30 drops/s. Floor fire 1 per 0.5 s for 6 s (10 per tick to self). On an enemy 0.5 per 0.5 s, up to 5 fuel at 0.175 per tick (~14 s, calc). No friction for you on it. Removes the blast resistance of Malicious Face and Soldier |

Normal burning is 0.2 per 0.5 s tick, so gasoline is x2.5.

## 8. Arms (no slot: usable at any time with any gun)

| Arm | Damage | Animation | Exhaustion | Role |
|---|---|---|---|---|
| **Feedbacker** | 1 | ~0.35 s | 1 | Parry enemies' attacks and your own projectiles |
| **Knuckleblaster** | 2.5 + hold for a 1-damage shockwave, radius 12 | ~0.87 s, ~1.9 s with shockwave | 1.5 (may go negative) | Knockback, shields, glass, launching objects |
| **Whiplash** | 0.2 | 0.5 s cooldown | none | Pull light enemies, be pulled to heavy ones, hook objects |

- **Exhaustion meter**: max 2, needs at least 1 to punch, refills 1.25/s (so 0.8 s per Feedbacker punch, 1.2 s per Knuckleblaster punch). Two quick jabs, then a rhythm.
- A punch animation can be cut short by changing arm or using the Whiplash. Separate keys for the two fists are an option.

**Parry** (Feedbacker)
- Full health (up to hard damage) **and** full stamina, hitstop and a white flash.
- Damage: 5 on one page, "a little more than 6" on another, and varying by enemy on both [C6]. It can be an instant kill.
- Window length **not stated**. Stated leniency: 3 "mercy frames" between a projectile touching you and the damage. Cue: yellow flash = parriable, blue = not; 4 points = melee, 8 points = ranged; a sound too.
- A parried projectile goes where you look, faster, and explodes (3.5, radius 6).
- Punching your **own** projectiles gives no health or stamina.
- Own objects it works on: coin, pellets, chainsaw, saws, drill, cannonball.

**Knuckleblaster**: strong knockback; punching an enemy straight down splatters it; a kill on a small enemy bursts it for a big heal (120). The shockwave does not hurt you, turns away several projectiles at once (no parry reward) and throws cores at full charge. Breaks Gutterman shields.

**Whiplash**: pull speed 60 u/s. Light enemies come to you; Medium and Heavy ones pull you. Cancel with a punch or the hook key = keep momentum; with jump = lose it. Also hooks rockets and cannonballs (up to 5 each), cores and coins (keeps a coin in the air).
**Cost**: while reeling to enemies, empty health turns into hard damage at 60/s, up to 50 (Standard difficulty and above; not underwater, not on hookpoints).

**Hard damage** (the lid on healing): 35% of each hit taken becomes a temporary lower maximum. It starts to fade after 1 s + 1/20 s per damage point, at 15/s; faster at high style ranks (40, 50, 60/s), instantly at the top rank.

## 9. Explosions

Most blasts have an inner half at full damage and an outer half at about 2/3. An outer ring does no damage but pushes. "Self" is the player's damage. The table's "Speed" column is left out: the wiki does not define it.

| Explosion | Enemy (inner / outer) | Self (inner / outer) | Radius | Push ring |
|---|---|---|---|---|
| Core, direct rocket, pellet punch, parried projectile | 3.5 / 2.3 | 35 / 23 | 6 | 8 |
| Frozen rocket, or rocket shot by a plain hitscan | 3.5 / 2.3 | 35 / 23 | 9 | 12 |
| Core shot by a hitscan; airshot rocket; Sharpshooter vs orb; hammer 3 pumps | 7 / 4.6 | 35 / 23 | 12 | 16 |
| Shotgun 3 pumps | 5 / 3.3 twice = 10 | 50 / 33 | 9 and 12 | none |
| Hammered core or rocket; shot cannonball | 5 / 3.3 | 50 / 33 | 13.5 | 18 |
| Malicious rail | 6.25, no falloff | 50 | 13.5 | 18 |
| Charged frozen rocket | 7 / 4.6 | 35 / 23 | 18 | 24 |
| Rocket nuke | 3.5 / 2.3 | 35 or 50 | 18 | 24 |
| **Core nuke** | 7 / 4.6 (+ the beam's own blast) | 35 or 50 | **24** | 32 |
| Hammer 1 / 2 pumps | 3.5 | 0 | 4 / 8 | none |
| Rocket on terrain | 0 | 0 | 8 (frozen 12) | none |
| Knuckleblaster shockwave | 1 | 0 | 12 | none |

- **Yellow = blockable, red = not**: Soldiers on the ground cut normal blasts to 25% (0 on Brutal); red blasts, nukes of cores and the Malicious rail ignore it.
- **Ultrabooster** (nukes): launches you at twice the normal speed; self-damage exactly 35 within 3 m of the centre, 50 further out.
- **Ignite**: damaging blasts burn for floor(damage) x 4 + 1 ticks (3.5 gives 13 ticks = 6 s, 2.6 damage, calc).
- **Resistances**: Filth, Streetcleaner, Mannequin 50%; Malicious Face 0%; Swordsmachine "Tundra" 175%.
- Dash invulnerability avoids your own blast.

## 10. How the weapons combine

### 10.1 Shoot or hit your own object

| Name | What you do | What happens | Payoff |
|---|---|---|---|
| **Ricoshot** | Throw a coin, shoot it | Auto-aims at the nearest weak point, round cover | Revolver 1 -> 2 before the head bonus, +1 per further coin |
| **Split-shot** | Shoot the coin on its flash, or after 2 s | Two targets, or +1 hit for the Slab | 5.25 with the Slab, and its cooldown is gone |
| **Slab swapping** | Fire all 3 Slab variants in a row | Separate cooldowns | 7.5 in a burst; repeats as long as you hit split coins |
| **Slabcoining** | Throw 4 coins, charge Alt Piercer through all | Every split adds a hit, no per-enemy cap | Total not stated |
| **Projectile boost** | Shotgun, then punch the pellets | Explosive pellet, at any range | 3.5 blast; 90 style; costs 1 exhaustion |
| **Triple boost** | Boost with each shotgun variant in turn | 3 boosts before the arm tires | 3 blasts |
| **Core snipe** | Throw a core, shoot it (non-explosive hitscan) | Red explosion, double radius | 7 instead of 3.5; radius 6 -> 12 |
| **Core nuke** | Core, then Malicious rail (or a hammered core/rocket) | The largest blast in the game | 7 + 6.25 = 13.25 at the centre; radius 24 |
| **Rocket nuke** | Same with a rocket | Bigger circle, less damage | 3.5 + 6.25; radius 18 |
| **Core beam / Core jam** | Core, then hammer it (next to the enemy for a jam) | The core becomes a beam; in a jam the swing hits too | 2 + 5 = 7; jam 10 / 13 / 17 by speed |
| **Core + Electric rail** | Core, then Electric rail through it | Blast, and the beam goes on piercing behind it | 7 + 8 (calc) |
| **Cannonball dunk** | Cannonball hits and bounces, punch it back in | Unlimited pierce if it kills | 5 + 7 = 12: kills Sentry, Virtue, Cerberus |
| **Cannonball + Electric rail** | Cannonball hits, rail through ball and enemy | Impact + beam + blast | up to 18 |
| **Screwpunch** | Punch the enemy the drill is in | Rest of the drilling at once; drill flies on and can stick again | 15.25 per cycle; repeatable from enemy to enemy |

### 10.2 Coins with the big guns

| Name | What you do | Payoff |
|---|---|---|
| **Railcoin** | Coin behind the enemy, shoot the Electric rail through it into the coin; with coins in front too it crosses again | 2 or 3 passes of 8, the last one boosted ("tripled") |
| **Coinadds** | During the beam's hitstop, swap to Marksman and throw more coins; the beam picks them up | Extends and strengthens a shot already in flight. Works because a coin has no draw delay |
| **Railcoinpunch** | Punch the coin as the beam goes into it | The coin hits, resets and reflects the same beam again |
| **Deadcoin** | Chain into a coin less than 0.1 s old | The bonus is stored, not spent; stacks without limit in theory |
| **Sharpcoin** | Bounce the Sharpshooter beam between walls and coins | Coins don't use up bounces; 33 to 66 claimed for the full version |
| **Orbital strike** | Knuckleblaster shockwave launches a coin very high; shoot a second coin | The shot drops from above on the enemy nearest the high coin |
| **Chargeback** | Throw a coin into an enemy's beam | Kills a Malicious Face with its own beam; Sentry 12.5 x3. 400 style |

### 10.3 Nails, magnets, electricity, fire

| Name | What you do | Payoff |
|---|---|---|
| **Magnet on an enemy** | Magnet, then nails or rockets | All of the stream lands; rockets home in |
| **Saw trap** | Magnet on a wall or floor, fill it with saws | A grinder that does not hurt you; 12 s per magnet |
| **Chainsaw trap** | Loose chainsaw + magnet | As above, 4 hits per contact and full heals |
| **Nailbomb** | Break a full magnet | Each nail deals (nails held / 2) x nail damage, once per enemy. 75 silver nails = ~7.7 (calc) |
| **Magnet missile** | Break a full magnet and fire a new one at the same time | The new magnet carries the whole load to the target |
| **Catapult** | Nail an enemy, throw it in the air, magnet on the floor | Yanked to death by fall speed, whatever its health |
| **Conductor** | Nails in several enemies, then Electric rail or cable shock | Chain lightning through the group; magnets and coins extend it |
| **JumpStart + saw trap** | Cable on an enemy in a saw orbit | Each saw hit -0.5 s and +0.5 damage: a 10+ shock almost at once |
| **Overheat storage** | Swap away before the heatsink is empty, fire another nailgun, swap back | The heatsink is not spent and is full again |
| **Spontaneous combustion** | Gasoline on an enemy, then the Overheat heatsink | About twice the normal heatsink damage |

### 10.4 Rockets

| Name | What you do | Payoff |
|---|---|---|
| **Airshot** | Get a light enemy airborne (shockwave, slam, Whiplash, Knuckleblaster), rocket it | 7 instead of 3.5, x1.5 more on the four basic Husks in the air |
| **Frozen volley** | Freeze, fire up to ~5, release | One barrage; with a magnet all of it homes |
| **Rocket stack** | Hook rockets in a line with the Whiplash | Up to 5 in one impact |
| **FUP / PUF** | Freeze a rocket, pull it to you / push it into an enemy with the hook | Self-launch for 35 health / a big blast that always goes off |
| **Airstrike** | Ride a rocket, hit it with the hammer | It becomes a beam: 2 + 5 |
| **Double hammer boost** | Core + ridden rocket, one swing | Two beams, aimed separately in two hitstops, 14 total |
| **Deathstar** | Freeze, fill the air round you with rockets, one hammer swing | 9 per rocket, each aimed separately; one coin reflects all of them. Slow to set up, leaves you still |

### 10.5 Weapons as movement

| Move | Cost | Effect |
|---|---|---|
| Rocket jump | free | Push, weaker each time until landing |
| Core boost (slide, drop a core) | 35 | Fast forward push |
| Overpump boost | 50 (hammer 35) | Any direction, also in the air; free with a well-timed dash |
| Ultraboost (core nuke) | 35-50 | Twice the launch speed |
| Hammer on terrain | free | Launch without overheating; fades in the air |
| Slam + hammer | overheat | A slam is 100 u/s at once, and the hammer turns it where you look |
| Whiplash cancel + hammer | overheat | Pull, cancel with a punch, arrive at red speed |
| Conking (Knuckleblaster on a cannonball) | the ball | Vertical bounce, opposite to your aim |
| Gasoline | tank | No friction: keep speed without stamina; speeds up downhill |

## 11. Rules shared by the arsenal

- **No reload key, no pickups, almost no ammo.** Limits are cooldowns. Only the Attractor nail/saw guns hold a count (100 nails / 10 saws), and it refills by itself.
- **Cooldowns run while the gun is away.** Stated outright for the Slab; implied for the shotguns, the railcannons (HUD marker and ready sound) and the cable, all used mid-swap.
- **Quickswap is the fire rate.** Swapping cuts off the recovery animation, so variants with their own cooldowns chain (shotgun swap, hammer swap, revolver swap, Slab swap). Rocket Launcher and Railcannon use a **shared** cooldown to stop exactly that.
- **Switch time**: no general number stated. Railcannon fires at once; coins have no draw delay; rockets "high switch speed"; the hammer with core is slower to draw.
- **Persistent effects**: cable, magnets, frozen rockets, chainsaws, saws and drills keep working after you swap.
- **Variant selection**: gun key again = next variant (default; can be first, or same). Scroll cycles guns or variants. Optional direct variant keys and "remember last variation" (off by default). Holding Q opens a wheel that slows time; you can still move, shoot and punch.
- **Freshness** (style only, not damage): each variant has 0-10. Each attack: -0.7 to that variant, +0.5 to every variant on *other* slots. Not held: +0.1/s. Style x1.5 (7.5-10), x1 (5-7.5), x0.5 (1-5), x0 (below 1). Bosses drain it x1.5. With only 1, 2 or 3 variants equipped it cannot fall below x1.5, x1, x0.5. Arms are exempt; when you shoot your own rocket or core the **finisher** pays.
- **Style feeds survival**: high rank removes hard damage faster, so variety = more healing.
- **Movement multiplier** on style: up to x3 while sliding or in the air, gone in 0.2 s on the ground.
- **Cut weapons**: *Beamcutter* (continuous beam, 0.15 per tick, beam drone): cut because, with infinite ammo, each weapon needs its own niche, and the Nailgun had that one. *Black Hole Cannon* (slow orb through walls, 11 for 5 s, kill-meter): cut because a meter gets hoarded and fights cannot be balanced with and without it; the Railcannon's 16 s timer took its job, and Dual Wield became a placed pickup.

### Where the wiki contradicts itself

- **[C1]** Alt Revolver interval: ~1.2 s (own page) or 1 s (Weapons page).
- **[C2]** Hammer interval: 0.9 s or 1 s.
- **[C3]** Piercer charge head/limb: x2.5/x1.75 (Revolver and Enemies pages) or x2/x1.5 (Weapons page). Two detailed pages agree on the first.
- **[C4]** Sharpshooter: 2.5 s of spin for the full 3 bounces, or "up to 1 second" on the Alt page. First coin gives +1 hitscan (table) or +2 (text; the table note explains it as coin + ricochet at once). The 33-66 sharpcoin figure is not derived anywhere, and the stated cap is 3 hitscans per hit.
- **[C5]** Conductor: the scaling is marked as not working in the current patch, and 2 + 60 x 0.06 gives 5.6, not the stated 6.
- **[C6]** Melee parry: 5 (Weapons), "a little more than 6" (Arms), "based on the original attack" (Parrying).
- Core nuke "13.25" is the Malicious rail version (7 + 6.25). With a hammered core the same parts give 7 + 5 = 12 (calc), though one page quotes 13.25 for both.
- Electric rail per later coin: +0.25 on 2 (12.5%) in the table, "10%" in the text.
- Rocket shot by a hitscan: "ordinary explosion" (Rocket page), radius 9 instead of 6 (Explosions page).
- Broken magnet: saws fly outward (Nailgun page) or converge on the magnet (Alt Nailgun page).
- Chargeback target: the enemy nearest the coin (Revolver) or the one that fired (Alt Revolver).
- Cable out of range: 1 s of grace (Nailgun), or 2 s for range and 1 s for line of sight (Alt Nailgun).
- Sentry chargeback first-coin bonus "+12.5" next to "+0.625" for later coins: probably a typo for 1.25.
- Silver on Providence: x2 (Nailgun pages) or x1.25 (Weapons). Swordsmachine shotgun parry: x2.25, or x1.5. Overheat saw when spent: 0.66 s or 0.75 s, both called 1.5/s.
- Style points for the hammer: Full Impact 100 or 240, Heavy Hitter 100 or 120.
- Alt Marksman coin recharge: 4 s (text, Weapons) or 5 s (infobox).

## 12. Design patterns worth noticing

1. **The primary is plain, the combination is strong.** Core 3.5, shot 7, nuked 13.25 with four times the radius. The reward is for the second action, not the first.
2. **Own projectiles are targets.** Cores, coins, rockets, cannonballs, saws, drills and pellets all accept a further input: shoot, punch, hook, hammer, magnet. A few verbs applied to everything, instead of one-off combos.
3. **A tool per problem.** Coins solve aim, magnets solve spread and homing, freeze solves timing, the hook solves position. None of them does much damage alone.
4. **The same arm defends and attacks.** One punch key parries enemies, boosts shotgun shots and juggles objects; the exhaustion meter (about 1.25 punches a second) makes them compete.
5. **Cooldown ownership is the balance lever.** Separate per variant = swapping is rewarded (shotgun, Slab). Shared = one choice (railcannon, rocket).
6. **Swapping replaces reloading.** Animations can be cut, timers run while holstered, so rhythm comes from the loadout. Variety is pushed by style multipliers, never by damage penalties.
7. **Hitstop is a window for input.** Hammer 0.2-0.5 s, rail per enemy: you can turn, throw coins, pump, punch. Impact feel doubles as skill space.
8. **Speed is ammunition.** Hammer 3 / 6 / 10 by your speed, with 7 s of overheating on the top tier so it is not free.
9. **Self-damage is the price of strong movement, the weak version is free.** Rocket jump 0, core 35, overpump 50, and a precise dash cancels it.
10. **Risk and healing go together.** Blood heals only near the enemy, parry heals fully, the hook caps healing, style removes the cap.
11. **States are signalled.** Coin flash and ring, rocket stripes, magnet beeps, red flash on the returning chainsaw, overpump alarm, yellow or blue parry flash, yellow or red blast.
12. **Built-in brakes on infinite loops.** Fading rocket jumps and rides, terrain hammer hits that weaken, magnet weight limits, boosted saws that lose the bonus on the second enemy. Coin punches are the deliberate exception: unlimited, but hard.
