# Online play

Playing with friends over the internet. What was decided about it: docs/design/online_talk.md. What you make for the game doesn't
need to know about it, apart from the few places under "Where the game touches it".

One person hosts, the others press Join. The host's game runs the world (its enemies, its NPCs, its sky); every game moves its
own player and works out the hits it takes itself. Only two games of the very same build play together (`Net.version()`).

## How a message goes

`Net` (scripts/autoload/net.gd) is the session. Every message is an Array that starts with a `Net.Msg` number; that list says
what is in each. Friends talk only to the host, and the host passes it on.

1. Your player: 30 times a second `NetFrame.of(player)` packs where you are and what you do into 33 bytes.
2. Your moves: an ability, item or weapon emits `net_event(kind, args)`; `NetMoves` hears it and sends it with `Net.send_event()`.
3. On the other side `Net._on_received()` hands each message to the part it is for. Frames go to `NetTracks`, which draws a friend
   a moment behind so a bumpy line looks smooth; moves go to `NetMoves.show()`, which calls the same ability, item or weapon's
   `show_remote()`.

What arrives is never trusted: every part checks the kind and size of what it reads, and the `junk` test feeds them thousands of
broken messages.

## The files

| File | What it does |
|---|---|
| net.gd (scripts/autoload) | who hosts and who is in, every message in and out, whose game runs a place, hits between players |
| net_link.gd | the wire: ENet, reliable and unreliable messages, a fake bad connection for testing |
| net_frame.gd | a player as bytes, and back |
| net_tracks.gd | draws what comes in frames smoothly |
| net_moves.gd | what players do: yours told to the others, theirs played here |
| net_foes.gd | what a place's enemies do to friends: copies of their shots, their effects, their hits |
| net_npcs.gd | the consultant and the leprechaun park: the host's, copied to the others |
| net_fights.gd | boss doors: who gets asked, who goes in, who leads |
| net_watch.gd | a boss only the one who opened his door fights, while the friends who came in with them watch |
| watched_fighter.gd | that boss as the ones who watch have him: a copy that does what he does there, and nothing by itself |
| net_party.gd | parties: invites, partners on screen, no friendly fire inside one |
| net_ask.gd | the yes / no question on screen those two ask with |
| net_death.gd | dying where players fight each other: a few seconds down, then back somewhere safe |
| net_down.gd | dying in a fight together: you crawl, a friend brings you back |
| net_rope.gd | your hook on a friend, theirs on you |
| net_score.gd | kills, deaths, assists and the kill feed (the host counts) |
| net_tuning.gd | the host's damage and health numbers count for everyone |
| remote_player.gd | a friend as you see them: body, weapon, moves |
| remote_hitbox.gd, friend_rope_body.gd | what your bullets and your hook find on them |
| friend_target.gd | what the enemies see of a friend, in the game that runs the place |

The screens are scenes in scenes/ui/net. A friend's body is the hunter you are in third person, `scenes/third_person/third_person_figure.tscn`:
the same moves (`ThirdPersonFigure`), the same way of facing (`ThirdPersonFacing`), arcs and dash shapes, set in the same place (the Lab, Third
person). `RemotePlayer` tells him what they do. Each friend has their own colour (`RemotePlayer.COLOURS`).

Where they are is drawn a moment late (`Net.smoothing`), what they do (events) is told at once. So an event can be here before its picture:
a cut before the guard it came out of is drawn down, a jump before he has left the wall. `RemotePlayer` waits or looks away where that shows
(`_flips_soon`, `_old_guard`); a new move needs the same thought. The `friendmoves` test does it with the pictures late.

## A boss one fights and the rest watch

`ModeInfo.friends_watch` (a boss's file in resources/modes/) says so; the Blade's three have it. The arena of a friend who watches has
`FightArena.watched`: `WatchedFighter` is put on its boss in place of `Fighter`, nothing hurts the player, and it can't be lost or won.
The game that runs the boss sends two things (`NetWatch`):

- how he is, 30 times a second (`Msg.BOSS`): his place, health, phase, animation and how far into it. Drawn a moment behind, like a friend.
- what happens, once (`Msg.BOSS_DID`): a cut leaves his blade, blades come out of the floor, steel on steel, his death. Each has the time
  it happened and waits until he's drawn at that moment.

A new move needs nothing, as long as what it throws and raises is in the move's own lists (volleys, stabs). A boss whose body does
something no animation shows needs that sent.

## Waves you fight together

`ModeInfo.waves` (the endless mode) says so. Nobody runs all of it (`NetWaves`):

- whoever opened the door keeps the waves, the changing place and who comes where.
- each enemy is run by the game of the player it's after. So everyone dodges and parries without any delay. In the other games it's the same
  `Fighter` with `strings` on (`FighterStrings`): it stands, moves and swings as it does there, reaches nobody, and can be hit.
- your hit on somebody else's enemy counts on your screen at once, and their game does the same with it. If it changed hands meanwhile, your
  game says it again to the new one. Dead for you is dead for all: you tell everyone yourself.
- it changes hands between two attacks when somebody else is a lot nearer, and at once when the one it's after is down or gone.

- the parts of the place that move by themselves go by one time (`ArenaLayouts.run`): everyone keeps to the leader's. A friend on a lift is seen as
  they were a moment ago, so they're put on it where it is now (`on_what_moves()`).

Over the line: `Msg.WAVES`, how they are, 30 times a second, 17 bytes for each (and once, how long the place's parts have moved); `Msg.WAVE`, what happens, once. Whoever comes in, or starts
again by themselves, asks how things stand ("look") and goes on from there.

A new enemy needs nothing, as long as what you see of it comes from its moves, or from where it is and whom it's after: those are right in every
game (`target` is the friend it goes for). So a trail behind its head or a look at its target needs nothing either.

A part that decides something by itself (the Winch's cord, the Knock's place in the wall) needs two functions. Any node in the enemy can have
them, however deep, a mover or a rig too:

```gdscript
## What a friend's game has to know of it. (Asked every tick where the enemy runs; sent when it isn't what was said last.)
func tells() -> Array:
	return [side, pieces_left]

## (A friend's game runs it) So it is there.
func shows(what: Array) -> void:
	if NetLink.fits(what, [TYPE_INT, TYPE_INT]):
		side = what[0]
		pieces_left = what[1]
```

- Tell what it decided (a place, a side, how many are left, the number its dice start from), never where each piece is: that can be worked out
  again from it. And always all of it, not what changed.
- A change goes out at once; one that never stops, ten times a second at most (`PARTS_EVERY`). How it ends always arrives.
- `shows()` can come again with the same, and right as it comes in: a friend came halfway, or somebody else runs it now. That one goes on from
  what `shows()` left, so `tells()` has to say the same after it.
- While a friend's game runs it (`strings != null`) the part decides nothing by itself: no dice, no timers that change what it tells.
- Another enemy can be in the array as it is (not in an array inside it).
- A node made by a script needs a `name`: it's found by its path, which has to be the same in every game. And it has to be there when the enemy
  comes in (made in `_ready()`): one made later isn't found, so let a part that's there tell of it.

What happens to it once, and is over: a signal `shown` and `show_it()` (the Choir's burst). And what it does to a player on its own must ask
`strings == null` first. The `endlessfriends` test does all this with every kind in the waves.

## Where the game touches it

- An ability, item or weapon: `net_event` and `show_remote()`; an ability's `net_flags()`, a condition's `net_slot`; a weapon's
  `friend_scale` and `carry` (how it's held, `resources/player/carry/`), and in its scene where the hands go (`FriendHand`,
  `FriendHandLeft`). New ones need nothing else.
- `Shot.fire_yours()` tells the others, `Shot.show_theirs()` flies theirs.
- `Net.mirror_fx()`: Fx, Sfx and Skies pass on what an enemy made (`Fx.mirror`). `Skies.sync_state()` and `apply_sync()`: one sky for all.
- `Players.add_stand_in()` and `is_down()`: enemies find friends as they find you.
- `Lab.hold()`, `release_held()`, `player_values()`: the host's numbers for the time of the session, never saved.
- `Player.crawling` and `Player.stagger()`: only online uses them.
- `Screens.set_waiting()`: a menu pauses the game; online only your player waits (`Net.hold_player()`).

## What is missing

- Every other boss, and enemies out in a level, are not sent. Friends can still be invited through such a boss's door: they stand in
  the same arena, but each has their own boss, and doesn't see the other's. In it, dying is as when alone, so going down and being
  brought back can't happen yet.
- A boss's way in and the scenes between his phases (`WayIn`, `LastAct`, `Shed`) are off online, in every boss fight.
- Their hits can't touch a friend: `FriendTarget` has no `receive_hit()`, so a Fighter leaves it out.

## The way in from outside

The host needs a tunnel, because a home connection lets nobody in: playit.gg's program runs on the host's PC and passes what comes
to its public address on to 127.0.0.1, port `Net.PORT`. That address is `Net.host_address`, written into the build: another tunnel
means a new address there and a new build for everyone.

## Testing

- `bash tests/run_smoke.sh --only=net,party,ask,players,junk,score,death,down,fightnet,npcnet,friendrope,pvpdamage,watchboss`: every part by itself.
- `bash tests/run_net.sh`: two real games on this PC over a bad connection (300 ms there and back, 15% of the frames lost). Who plays
  them: tests/net/net_bots.gd and waves_bots.gd. `bash tests/run_net.sh rope` runs one of them.
- By hand: two games with `-- --host` and `-- --join=127.0.0.1` (all the options: scripts/game/launch_options.gd).
- Lab > Testing > Online has a fake bad connection (lag, jitter, loss) for a game with friends.
