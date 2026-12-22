# The style meter

Everything cool you do in a fight gets a name and points. Points make a rank, D up to X. Your rank multiplies the health your good play gives back, so style keeps you alive.
How and why it was made, with everything that was decided: [history/style_meter_history.md](history/style_meter_history.md).

## Points

- Damage gives points, by how much it was. So a fast gun and a slow one earn the same.
- **Moves** give a set number on top: a headshot, a perfect dodge, a hook punch, a shatter. The first time ever you do one it says NEW! and pays more.
- **Modifiers** multiply them and put their word in front: AIRBORNE, ON THE WALL, AT SPEED, POINT BLANK. Several can stack.
- Only in a fight. Getting hit takes points away, by how much health it really cost you. A blocked hit costs less, a perfect dodge nothing.

## Freshness

Each weapon action and each verb (punch, slam, hook, parry, guard) wears out as you use it: fresh, used, stale, dead. Worn ones earn less, dead ones nothing. Using something else, and time, rests it.

## Ranks

D, C, B, A, S, SS, SSS, X. Each has a word that starts with its letter, a colour, the points it takes, how fast it drains, and `heal_mult`. Doing nothing cool for a few seconds drains it faster. Higher
ranks drain faster. The lowest rank heals the normal amount; a rank only ever adds. Which heals it multiplies: `boosted` on the meter.

## Change it

- **Moves, modifiers, ranks, words, points**: `resources/style/style_book.tres`.
- **A new move**: a new entry in its `moves`, on one of the events in `StyleMoveDef.EVENTS`. No code. Give it a `hint`: the codex shows that until you have done it.
- **A new event** (something the game doesn't tell the meter yet): emit it with `player.did`, or call `StyleMeter.event`, and add its name to `EVENTS`.
- **A new modifier**: an entry in `mods`. When it counts is a `StateCheck` ([your_state.md](your_state.md)), or a distance.
- **How fast it all goes**: Lab > Health & style > Style meter: points and ranks. **How it looks**: Style meter: on screen.

## Code

`StyleMeter` (scripts/style/style_meter.gd, `player.style`) listens to your hits and moves and keeps the points. `StyleMeterHud` (scripts/ui/style_meter_hud.gd) draws the letter, the word and the feed. `StyleFound` keeps
what you have ever done, for the codex. The best rank and score of each fight are in `FightRecords`. Recordings have every line and every change of rank. Test: `--only=style`. Offline only.
