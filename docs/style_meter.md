# The style meter

Everything cool you do in a fight gets a name and points. Points make a rank, D up to X. Your rank multiplies the health your good play gives back, so style keeps you alive.
How and why it was made, with everything that was decided: [history/style_meter_history.md](history/style_meter_history.md).

## Points

- Damage gives points, by how much it was. So a fast gun and a slow one earn the same.
- **Moves** give a set number on top: a headshot, a perfect dodge, a hook punch, a shatter. The first time ever you do one it says NEW! and pays more.
- **Modifiers** multiply them and put their word in front: AIRBORNE, ON THE WALL, AT SPEED, POINT BLANK. Several can stack.
- Only in a fight. Getting hit takes points away, by how much health it really cost you. A blocked hit costs less, a perfect dodge nothing.

## Different things pay more

The number beside the letter (x1 to x3): how many different things are among the last 6 that landed. Each one more adds a half. Everything you earn is multiplied by it. A thing is a weapon's action
("sword/slash"), a slam, a punch, a hook, a dodge, a guard (with whatever it sends back). One swing is one thing, however many it hits. A guard never pushes the others out: enemies decide when you guard. Nothing landing for 3
seconds takes the number away.

With it: a kill pays by how big it was (150, a small one 50), damage pays no more than the health there was, a plain hit pays for how you moved (`on_hits` on a modifier), and stopping drains the meter 6 times as fast.

Lab > Health & style > Style meter: points and ranks > Different Things Pay More. Off = the older meter exactly, with Freshness instead and the older end line.

## The word

The letter and the word are one: the rank's word with its first letter big, and that letter is the rank. A rank of two or three letters has a word for each, on each other: SKULL / SPLITTER reads SS downwards. (A word that doesn't begin
with its letter gets it in front.) While she malfunctions she repeats herself: X-TERMINATE, three times.

It fills with blood from below, as far as you are to the next rank; full = the next one, which starts empty. Stop, and it runs dry. While she malfunctions it's how much of that is left. The same dark red in every rank, darker than any
red that means "only dodge". A hit breaks its big letters into bloody pieces. `BloodLetter` (scripts/ui/blood_letter.gd) draws the letters' faces with `assets/shaders/ui/blood_letter.gdshader`.
Off: Lab > Health & style > Style meter: on screen > Blood Fills the Word (then the word is in the rank's colour, with a thin bar under it). Made for the comic look; the pixel look isn't tuned for it.

## XXX: she malfunctions

A secret above X (decided in [design/the_game.md](design/the_game.md)). Keep earning at X until it's full: the letter and her arms stutter. The throw key (G) lets it out, or don't: it takes nothing from you. For 8 seconds it
says XXX; hold the blade's attack (or the punch) and she throws herself at the living enemy nearest your crosshair and strikes, one after another. Let go and she's yours again. Blows hurt as always and cost no rank.
After it you're at X with the number at x1. The key is shown beside the letter until you did it once. Lab > Health & style > XXX: she malfunctions.

## The end of a fight

KILLS, DAMAGE, MOVES, DIFFERENT THINGS (what the number added), TIME (only a boss you beat), HITS YOU TOOK (taken off, 2 points for each health lost). Then the sum and one letter for the whole fight. After a win they count up one
by one, after a lost try they're there at once. Your best sum of each fight is kept (`best_sum`). A boss's phases are one fight, however long the pause.

What a letter takes in each fight: `resources/style/fight_grades.tres` (the sum for an S, a good time). The other letters are shares of that.

## Freshness (the older rule: only with Different Things Pay More off)

Each weapon action and each verb (punch, slam, hook, parry, guard) wears out as you use it: fresh, used, stale, dead. Worn ones earn less, dead ones nothing. Using something else, and time, rests it.

## Ranks

D, C, B, A, S, SS, SSS, X. Each has a word that starts with its letter, a colour, the points it takes, how fast it drains, and `heal_mult`. Doing nothing cool for a few seconds drains it faster. Higher
ranks drain faster. The lowest rank heals the normal amount; a rank only ever adds. Which heals it multiplies: `boosted` on the meter.

## Change it

- **Moves, modifiers, ranks, words, points**: `resources/style/style_book.tres`.
- **A new move**: a new entry in its `moves`, on one of the events in `StyleMoveDef.EVENTS`. No code. Give it a `hint`: the codex shows that until you have done it.
- **A new event** (something the game doesn't tell the meter yet): emit it with `player.did`, or call `StyleMeter.event`, and add its name to `EVENTS`.
- **Something two weapons do together**, paid when it hits: event `hit`, `detail` = the hit's action; add that action to `StyleMoveDef.ACTIONS` (`half`: a bullet you cut in two).
- **A new modifier**: an entry in `mods`. When it counts is a `StateCheck` ([your_state.md](your_state.md)), or a distance.
- **How fast it all goes**: Lab > Health & style > Style meter: points and ranks. **How it looks**: Style meter: on screen.

## Code

`StyleMeter` (scripts/style/style_meter.gd, `player.style`) listens to your hits and moves and keeps the points. `StyleMeterHud` (scripts/ui/style_meter_hud.gd) draws the letter, the word and the feed. `Malfunction` (scripts/style/malfunction.gd, `player.malfunction`) is XXX. `FightScore` makes the end of a
fight's lines, `FightEnd` shows them. `StyleFound` keeps
what you have ever done, for the codex. The best rank and score of each fight are in `FightRecords`. Recordings have every line and every change of rank. Test: `--only=style,stylenumber`. Offline only.
