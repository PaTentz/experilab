# Rip it out: health torn out of enemies

Enemies hold health, and your close, violent moves tear it out. Guns don't rip: to heal you get in close. How and why it was made:
[history/rip_it_out_history.md](history/rip_it_out_history.md). Every other way to heal is `Healing` (scripts/player/healing.gd, Lab > Health & style > Healing by fighting).

## How it goes

- Each enemy holds a limited supply. It goes by its own health, up to a cap. An enemy's file can say otherwise (`FighterDef.rip_supply`; `rip_most` = the most one rip takes).
- A move that rips takes its share. It comes out as dark red shards, and each heals you **when it arrives**, not before.
- **Straight** ones fly to you from any distance (a punch, a hook punch). **Spilled** ones land on the floor (a slam), drift to you when you're near, and fade after a while.
- An enemy in the air gives more (`air_mult`).
- When it dies, what it still holds spills out of the body.
- Punch an enemy your parry has put down and everything it holds flies to you at once (`Rip.tear_all`).
- A boss's supply fills again at each new phase. After a death or a retry everybody's does.
- At full health a shard that flies to you is lost. One on the floor waits.
- Your style rank multiplies it ([style_meter.md](style_meter.md)). Some conditions block healing: shards still come, grey, and heal nothing.

## Change it

- **What rips, and how much**: `resources/rip/rip_book.tres`. Each row (`RipDef`) says which hit it is (a kind of hit, or a weapon and its action, or a tag), the health, the shards, straight or spilled.
  A row for a weapon wins over a row for a kind of hit. The codex lists the rows by itself.
- **How much enemies hold**: `supply_share` and `supply_cap` in the same file.
- **The switch, how far shards come to you, how long they lie there, their colour**: Lab > Health & style > Rip it out (health from enemies).

## Code

`Rip` (scripts/rip/rip.gd, `player.rip`) matches your hits with the book and keeps each enemy's supply. `RipShard` is one shard. The healing itself goes through `Healing.give`, reason "rip".
Recordings get a "rip" event for each, and how much was wasted. Test: `--only=rip`. Offline only.
