# You

`player.gd` is running, jumping, getting hit, dying. Everything else you can do is a node of `scenes/player/player.tscn` with a script of its own.
**[docs/player.md](../../docs/player.md)** has them all on one sheet, the order things happen in, and how to add something.

| File | Its job |
|---|---|
| `player.gd` | your body: speed on the ground and in the air, jumps, hits on you, dying |
| `player_part.gd` | what a part of you is: the Player calls `setup()` on each |
| `players.gd` | who is playing: `Players.local()`, `Players.nearest(at)`. Ask here |
| `player_state.gd` | what you are doing right now, for whoever asks: [docs/your_state.md](../../docs/your_state.md) |
| `state_check.gd` | "while sliding", "just after a perfect dodge": such a question as a file |
| `healing.gd` | every way health comes back |
| `player_head.gd`, `camera_rig.gd` | how high your eyes are; the camera, its shakes and leaning |
| `move_feel.gd`, `fight_feel.gd` | how moving and fighting feel. They never change how you move or what you hit for |
| `jump_arc.gd` | the arithmetic of a jump |
| `interactor.gd` | the use key (E) |
| `body/` | your arms (and legs, off) as you see them |

Your moves are in [scripts/abilities](../abilities/README.md), your weapons in [scripts/weapons](../weapons/README.md).
