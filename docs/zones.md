# Zones: jump pads, checkpoints, the fall line, music and sky zones

Things you place in a level that change what happens where you are. Event zones (they set off
movers and hazards) are in docs/hazards.md; they're zones like these.

## Box zones (LevelZone, scripts/levels/zones/level_zone.gd)

Checkpoints, music zones, sky zones and event zones are boxes: `size` in the Inspector, origin
at the middle of the bottom (like level pieces), turned with the node's rotation. In the editor
each is a see-through box in its own colour (checkpoint green, music purple, sky orange, event
blue); in the game they're invisible. A new kind of zone extends LevelZone and fills in
_on_enter / _on_leave.

## Jump pad (JumpPad, scenes/level_kit/zones/jump_pad.tscn, jump_pad_forward.tscn)

Its look is a scene: `look_scene` (empty = the plain ring; scenes/level_kit/looks/iron_pad.tscn = iron plates with something under them,
IronLid: how far they open, how hard it beats on them). The meshes: tools/bodies/iron_pad.js.

Land on it or walk over it and it throws you:

- `power` up (m/s): about 16 = 5 m up, 24 = 12 m up.
- `push` along its -Z, the arrow on the pad (0 = straight up). Straight up, you keep the
  speed you came in with.
- Tilt the pad to tilt the throw.
- It gives your air jumps back, so you can steer at the top.

In the editor it draws the path you'll fly, from the movement numbers in use (with the Lab's
saved changes), so you can aim it at a ledge. The test checks the real flight matches the
drawing.

## Checkpoint (Checkpoint, scenes/level_kit/zones/checkpoint.tscn)

Walk in and this is where you come back from now on: after falling off the level, or dying.
You face the way it faces (its -Z, the blue arrow in the editor). A ring on the floor shows it:
dim until you take it, bright while it's yours. Taking another one moves your comeback there.

## Fall line (FallLine, scenes/level_kit/zones/fall_line.tscn)

How far down you can fall in this level. Below its height you're out:

- back at your last checkpoint (or the level's start), unhurt;
- or, with `kills` on, a death.

Without one, a level uses the player's own line (30 m below zero). Put one per level, just
under the lowest place you can land. Enemies that fall below it die. In the editor it's a faint
red sheet (`size` is only how big it's drawn: the line goes on forever). When the level is gone,
your own line is back.

## Music zone (MusicZone, scenes/level_kit/zones/music_zone.tscn, quiet_zone.tscn)

Its own music while you're in it:

- `track`: another track (empty: the place's keeps playing);
- `loudness`: 1 normal, 0.3 a murmur, 0 silent. A quiet zone is no track and loudness 0.

Walk out and the place's music comes back. In zones inside zones, the one you walked into last
plays. A fight's own music still plays over it (the zone's comes back after the fight). Only
your own game's music changes.

## Sky zone (SkyZone, scenes/level_kit/zones/sky_zone.tscn)

Its own sky while you're in it: `sky` is a sky look file (resources/skies/). It fades in over
`fade` seconds as you walk in and back out when you leave. A cave can be pitch dark, a shrine
can glow. In zones inside zones, the one you walked into last shows, and going from one to the
next blends. Only your own sky changes.

**Indoors** (scenes/level_kit/zones/indoor_zone.tscn): a sky zone with `light_only` on and the ready
indoor light (resources/skies/indoor.tres). Only the light changes as you walk in: the light
everything gets, the moonlight, the haze and the glow. The sky you see through windows and doors
stays the place's. Make the box the room's size; put lamps (scenes/level_kit/props/lamp.tscn) inside.
For a room with its own mood, copy indoor.tres and change its Light group.
Walls hold indoors: blasts, slams, sword cuts, punches and a kit boss's hits don't go through
the level (Combat.reaches); kit enemies only notice you when they see you (or hear you close);
they don't read your dash, sword rush or heal through a wall; the hook lets go when a corner comes
between you and it. Test level: tests/levels/indoor_test.tscn.

Test level: tests/levels/zone_test.tscn (tested: tests/smoke/zones.gd, section "zones").

## Updraft (Updraft, scenes/level_kit/zones/updraft.tscn)

A column of air that carries you up (height, radius in the Inspector; the column shows in the
editor). Its air gives your air jump and double jump back. Search the Lab for "updraft": lift speed, how
sharp, the ease at the top.

It can start or stop on a level event (`starts_with`, `stops_with`), breathe (`out_for`, `in_for` seconds) and
wear another look (`look`). **Breath** (scripts/levels/zones/breath.gd) is a much harder one with numbers of its own
(Lab > World > The Throat's breath): what comes up out of the Well.

## Brink (Brink, scripts/levels/zones/brink.gd)

The edge of a place up in the sky: fall into its box and you're back where you last stood on firm floor, as you
were. No death, no checkpoint, the fight goes on. `clear`: nothing within this many metres of its middle.

## A way through to another place (WayThrough, scripts/levels/zones/way_through.gd)

Touch its box and you're in another place, thrown out of a WayThrough there. `to`: the mode ("throat"); empty = the
fight you came from (none: RAWHIDE). `out_of`: the node's name over there. `throws`: how fast you come out of this
one. `skin`: a TornSkin it's shut by. Used by the Pit's ceiling, the hole in the bone hall and the one in the Crown.
Going through one keeps the trip from a hub's door: VERTIGO's `PitDoor` (RAWHIDE's fight in the Pit, 2026-12-19, the user: "another door in vertigo to
take me to the pit (all of the connection the pit up to the crown)") > the Pit > THE THROAT up to the Crown > its hole, back into the Pit; "leave" there
takes you out of that door.

## Torn skin (TornSkin, scripts/levels/props/torn_skin.gd)

A skin grown over a hole. Solid until it tears (`tears_with`: a level event, "fight_won" in the Pit, "crown_won" in the
Crown), then it hangs in strips and its light comes through. Come back through it and it grows shut behind you.
Lab > World > Torn skin: the blood, how long it takes.

## Falling ash (AshFall, scripts/levels/props/ash_fall.gd)

Ash coming down round you while you're in its box. Lab > World > Falling ash: on or off, how much.

## In the Lab (World tab)

- **Jump pads**: on or off, throw strength times, give air jumps back or not.
- **Checkpoints**: on or off (off: you always come back at the level's start).
- **Music zones**: on or off.
- **Sky zones**: on or off.

Each zone's own numbers are in "Placed" (the Inspector), not the Lab.

## Looks (scenes/level_kit/looks/)

Pads, checkpoints, doors and liquids wear scenes, like hazards (docs/hazards.md): each piece
carries LookPart (scripts/levels/look_part.gd), made for a thing 1 m big with a 1 m radius,
and says how it fits the real one (stretch with its size or radius, metres added after that,
place with its size, editor-only or game-only, copies in a ring or grid, emitters per m²).
LookPart.make(scene, size, radius) gives the fitted look; LookPart.add_to puts its pieces
straight onto the thing; LookPart.own_material gives one thing its own copy of a shared
material (a pad that flashes, a door in its colour). Materials in assets/materials/looks/.

| Scene | Fitted as | Pieces the thing uses |
|-------|-----------|-----------------------|
| jump_pad.tscn | size (radius, 1, radius) | Ring (glows, flashes), Arrow (only when it throws along) |
| checkpoint.tscn | as made | Ring + Lamp (dim; bright while it's yours), Arrow (editor only: which way you face) |
| door.tscn | size (width, height, 1) | PostLeft, PostRight, Top (frame, the door's colour), Pane, Light, Sign, Pip (one per gate fight), Beam (hub doors) |
| liquid_area.tscn | size (x, 1, z), one per rectangle | Surface (the kind's material), Embers (a kind that sparks) |

## Throws and lifts don't depend on the jump (2026-12-19)
The user, after a heavier jump (5 m in 0.4 s) no longer got them out of the Pit's hole: "Yes, fix it". Pads, holes (WayThrough), the hop out of lava and air
columns take the player as high and as far as they were built to, whatever the jump is. Build them for gravity 24, one even arc
(`MovementRuler.BUILT_GRAVITY`; the path a pad draws in the editor). Anything new in a level that throws the player: `p.launch(p.thrown(v))`.
