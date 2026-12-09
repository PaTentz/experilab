# THREE LEMONS sound files

From **Casino Audio 1.1** by Kenney (kenney.nl), **CC0 1.0** (public domain; credit appreciated, not required).
Downloaded 2026-12-07 from the OpenGameArt mirror: https://opengameart.org/content/54-casino-sound-effects-cards-dice-chips
(`kenney_casino-audio.zip`, 876,839 bytes, SHA-256 f36250766ac5bc378c13708ddf12a23a8e54a3251f8d482c7536e51b5dbafa18).
Only the files the game uses are copied here; licence text: `KENNEY_LICENSE.txt`.

| Sound name in `tl_sfx.gd` | Files | Used for |
|---|---|---|
| `coin` | chips-collide-1..4 | the bet going in, the credits rolling up |
| `chip` | chip-lay-1..3 | changing the bet |
| `stack` | chips-stack-1..3 | Grandma's loan, big payouts landing |
| `cups` | dice-shake-1..2 | DOUBLE OR POO: the cups shuffle |
| `thunk` | dice-throw-1 | DOUBLE OR POO: a cup is lifted |

From three more Kenney packs, all **CC0 1.0**, already on disk (`F:/GODOT/tools-cache/dl/`):
**Impact Sounds** (`kenney-impact-sounds-for-godot.zip`, SHA-256 0019dfc4b32d63c1392aa264aed2253c1e0c2fb09216f8e2cc269bbfb8bb49b5, licence `KENNEY_IMPACT_LICENSE.txt`),
**Interface Sounds** (`kenney-interface-sounds.zip`, SHA-256 455fef659eac83c1acc90ec186a04f36fa3235066c8d15745f797801b34b94cc, licence `KENNEY_INTERFACE_LICENSE.txt`),
**UI Audio** (`kenney-ui-audio.zip`, SHA-256 2f7e2036e35e983fd9459a805d25f96bb95d169edf07368d70253810abf13207, licence `KENNEY_UI_AUDIO_LICENSE.txt`).

| Sound name | Files | Pack | Used for |
|---|---|---|---|
| `clunk_rec` (layered under `clunk`) | impact_metal_heavy_000, _001, impact_metal_medium_001 | Impact | a reel stops |
| `lever` (layered under `ratchet`) | impact_metal_light_000 | Impact | the lever |
| `bigbell` | impact_bell_heavy_000, _001 | Impact | each big-win rung |
| `press` | switch2, switch7, switch9 (.wav) | UI Audio | a deck button pressed |
| `peg` | tick_004 (.wav) | Interface | the wheel's pegs |

**Composed here** by `make_sounds.py` (MIDI written with `mido`, rendered by FluidSynth 2.6.3 with the **GeneralUser GS v1.471** soundfont: free to use in music and software, private or commercial; its author notes he cannot vouch for every sample's origin, which only matters for a commercial release): `fanfare.ogg` (x15+), `bigfanfare.ogg` (x40+), `distant_1..4.ogg` (other machines in the room, muffled), and `room.ogg` (mains hum and air, numpy, a seamless 8 s loop).
Re-make them: `uv run --with mido --with numpy --with soundfile python -I make_sounds.py <fluidsynth.exe> <GeneralUser.sf2>`.

Every other sound is still synthesised in code (placeholders).
