# The bosses: The Blade and The Vow

What the two bosses have that no other enemy has. They are built from the same kit as everything else, so read [boss_kit.md](boss_kit.md) first.
Everything here is a shared piece: another boss can have it by giving its files the same resource.

What the owner decided about bosses, in their words: [design/enemies_and_bosses_talk.md](design/enemies_and_bosses_talk.md) and the Bosses line of
[CLAUDE.md](../CLAUDE.md). In short: hard, and every death teaches you something. A later phase is the same boss with the same behaviour. All the signs
(red, white, light blue, the ring) are the same for every boss.

## Where a boss's files are

| | The Blade | The Vow |
|---|---|---|
| Its scene | `scenes/enemies/blade.tscn` | `scenes/enemies/groom.tscn`, `scenes/enemies/bride.tscn` |
| Its body and rig | `scenes/enemies/bodies/blade_body.tscn`, `BladeRig` | `groom_body.tscn`, `bride_body.tscn`, `VowRig` (one rig for both) |
| Its numbers, moves, phases | `resources/enemies/blade/` | `resources/enemies/groom/`, `resources/enemies/bride/`, and what they do together in `resources/enemies/vow/vow.tres` |
| Its animations | `resources/enemies/anims/blade_body.tres` | `groom_body.tres`, `bride_body.tres` there |
| Its arena | `scenes/enemies/arenas/blade_arena.tscn` | `scenes/enemies/arenas/vow_arena.tscn` |
| Its rooms | `scenes/enemies/rooms/round_room.tscn`, then `blade_fall.tscn` | `scenes/enemies/rooms/chapel.tscn` |
| Its mode | `resources/modes/blade.tres` (`blade_fall.tres` and `blade_dark.tres` start in phase 2 and 3) | `resources/modes/vow.tres` |
| In the Lab | Lab > Enemies > The Blade | Lab > Enemies > The Vow, The Groom, The Bride |

The bosses' own scripts are in scripts/enemies/bosses/. Each comes in two: a file you tune (`...Def`) and the script that plays it.

| The file | Who plays it | Set on | What it is |
|---|---|---|---|
| `WayInDef` | `WayIn` | `FighterDef.way_in` | how it comes into its hall |
| `RallyDef` | `Rally` | `PhaseDef.rally` | your parry isn't enough: it answers |
| `LastActDef` | `LastAct` | `PhaseDef.last_act` | it cuts the floor out, and you both go down |
| `ShedDef` | `Shed` | `PhaseDef.sheds` | its hide comes off and the light goes out |
| `PairDef` | `Pair` | the `Pair` node in an arena | two fighters that are one boss |

While one of these plays between two phases, `FightArena.in_interlude` is true: nothing hurts either of you, your clock stands, and you can move all the time.
Each has a switch. Switched off, the phase simply begins.

## The Blade

A living blade that wears a body. It has 1800 health: phase 2 begins at two thirds, phase 3 at one third (`phase_2.tres` and `phase_3.tres`). No hit takes it under a
mark before its scene has played. It fights the same in all three. A phase only adds how it begins, and the rally.

### The way in and its hall

- **The way in** (`way_in.tres`): two cuts of light from behind the wall, the stone between them bursts in, it stands in the light, then it leaps to its place and the
  fight is on. It stands in for the 3-2-1. It is much shorter after a death. It uses the wall behind the SPAWN spot; with no wall there, you get the 3-2-1.
- **The wall that keeps its cuts** (`WallCuts` in the arena): every long flying cut that meets the wall stays in it, from try to try and from day to day. The cuts light
  the hall. The OmniLight3Ds under the node are the hall's lamps, and cuts close to one make it brighter.
- **The bodies** (`HangingBodies`): one at every Marker3D under it. They do nothing.

### The rally

From phase 2 on, one parry doesn't open it. It catches your parry and strikes back at once, faster each time. After `parries` of them in a row it lies open. Miss one, block it
or get out of its way, and it counts from the start. Up close it answers with `near_move`, from further off with `far_move`. File: `rally.tres`.
In code, every parry that would open it (a perfect guard, a punch, its own cut sent back) goes through `Fighter.parry_lands`, and the rally counts there. What opens it in
another way (it runs into a wall, a body part gives in) calls `knock_down` or `fall_open` and doesn't count.

### Breaking the floor

The way into phase 2 (`ending.tres`). It goes limp, leaps to the wall, cuts once round the hall, comes down in the middle, and the whole round floor drops with you both on
it. The arena needs two things: a `LooseFloor` node in the middle of its floor, and the next room in the first slot of `places`. `FightArena.turn_into` swaps the rooms while it's
dark. You keep your places on the floor, and the floor keeps its scars.

### The hole under the hall

Phases 2 and 3 are in `blade_fall.tscn`. A `PitRoom` makes it: the floor that fell, the shaft round it (`PitShaft`), the lit cuts in the wall, and the bodies sunk into it
(`SunkBody`). Nothing falls any more. Its flying cuts mark this wall too.

### The dark phase

The way into phase 3 (`shed.tres`). It goes limp, its hide falls off in strips, the light runs out of every cut in the wall into its blade, and the room goes dark. From then
on the dead body hangs off the blade (`hangs` on `BladeRig`): the blade is where it always was, and only the body under it moves differently. Its cuts in the wall bring some light back
until you win or die. Phase 3 has no room of its own, so it stays in the one of phase 2.

### Its colour

One pale violet for the nerves in its blade and the edge of its skin. Red on it means "dodge" and nothing else. All the light in its cuts is one colour too: `WallCuts.LIGHT`.

## Two that are one boss

The Vow is two ordinary fighters, the Groom and the Bride, with a node called `Pair` in their arena. The Pair decides, the two only carry it out (`PairDef.both` names them: the Lab leaves out of their own pages what the pair decides, and how they die while they can't). Only phase 1 is built: when it's
won, the fight ends there and doesn't count as beaten.

- **Between blows** one stands in front of you, the other behind you (`PairStands`).
- **Strings**: `vow.tres` lists them. A `PairString` is a list of `PairBeat`s: who strikes, with which move, how long after the blow before. `PairStrings` starts each move so that
  its blow falls when it should. Never two blows at the same moment, and at most `unseen_blows` in a string from where you can't see.
- **The line**: get past one of them, and for a moment they stand one behind the other. Parry then, and both lie open (`line_width`, `line_far`). Out of line, only the one you
  parried is thrown back.
- **They learn**: get past the same one `learns_after` times in a row and it holds its blow until the other is behind you.
- **The end**: after `ends_after` damage to the two together they meet at the altar and walk out along the Marker3Ds under `WayOut` in the arena (`PairWayOut`).
- **Dashing through them**: `FighterDef.dash_through`.
- **The guests** in the chapel (`Crowd`) are one mesh drawn many times. Their heads follow you.

Both health bars are shown, one above the other. Their codex page is one page: `fighter` and `fighter_2` in the mode's file.

Cloth that moves in its shader has to glow in its shader too: put its mesh in the group `own_glow`. A normal glow is drawn over the mesh and would stay behind.

## Practising a phase

- Lab > Testing > Where you start: "THE BLADE phase 2" and "phase 3" start there. They don't count as wins.
- In the console: `fighter phase 3` skips ahead now; `arena phase 3` starts every try there, until `arena phase 1`.
- F6 in the editor on `blade_fall.tscn` starts in phase 2.
- `bash tests/run_smoke.sh --only=blade,bladeending,bladerally,bladedark,vow,vowline,vowend`.
