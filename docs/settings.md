# Player settings (pause menu > Settings)

How the player's own settings work and how to add one. Every setting is one file in resources/settings/ (a
SettingDef), listed in order in scripts/settings/setting_defs.gd. The pause menu builds its
rows from them: headings, labels, sliders, switches, choices, the value text and the help line.

**A setting works on Lab knobs** (the Lab: [lab.md](lab.md)). Its file names the knobs (`targets`, "Section/knob") and how
it works on them (`how`). Whenever the Lab sets one of those knobs on the game, it puts the
setting on top of its own value:

| how | what the game gets | example |
|---|---|---|
| SCALE | Lab value x setting | mouse sensitivity, stick sensitivity, music, volume (Sound > master_volume) |
| ADD | Lab value + (setting - neutral) | field of view (neutral 95) |
| FLIP | the Lab's on/off, turned over when the setting is on | invert up / down, fullscreen |
| BOTH | on only when the Lab's and the setting are both on | crosshair ring, attack warnings |
| EITHER | on when either is on | always show the HUD |
| PICK | the Lab's, until the player picks; then theirs, until it's changed in the Lab: the last one counts (the Lab's Undo brings the pick back) | sky detail, controller layout, sound, third person |

So:
- The game reads its knobs as always; no code anywhere asks Settings.
- The Lab keeps and saves its own number. A setting never counts as a tuning change, so it
  never blocks a best time. Online, the host's numbers come first and your settings still go
  on top.
- Every setting has its Lab twin: the knob it's built on.
- The always-there parts (controller, sky, sound, music, window...) are bound before any
  level, so settings work in the main menu too.

**A new setting:** a SettingDef file, plus its line in SettingDefs.LIST. No code: if no Lab knob
does what it should do, make the knob first. The smoke test checks every
setting on its own: its row, its help text, its twins, its value on the knobs, and Defaults.

Saved per player in user://settings.cfg, under each setting's id. Only what they picked is
saved; the rest follows the game's defaults.

More in a SettingDef:
- **choice_values**: a choice's own number for its knob, one per choice (frame limit: 30, 60,
  ... 0 = no limit). A choice the Lab decides shows the Lab's number as its choice.
- **on_in_builds**: a switch that's on in exported builds and off in the editor (fullscreen).
- **reset_keeps**: Defaults leaves this one alone (sound on/off is yours).
- The controller layout row also shows the controller picture under it (settings_page.gd).

## The menus' look

The menus are scenes in scenes/ui/ (the pause menu, the main menu, the Lab panel): pages, buttons, texts, sizes. Move and restyle things there. The parts the code uses have a unique
name (%Resume, %Slots), so moving them is fine. The code in scripts/ui/ wires the buttons and fills in what comes from data. How they look comes from the theme files
in resources/ui/. A button nobody wired fails a test.
