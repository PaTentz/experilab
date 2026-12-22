# Player settings (pause menu > Settings)

Systems plan #2 (2026-12-11). Every setting is one file in resources/settings/ (a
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
| PICK | the Lab's, until the player picks; then theirs | sky detail, controller layout, sound |
| NONE | no knob: a hook in Settings.HOOKS does it | (none use it now) |

So:
- The game reads its knobs as always; no code anywhere asks Settings.
- The Lab keeps and saves its own number. A setting never counts as a tuning change, so it
  never blocks a best time. Online, the host's numbers come first and your settings still go
  on top.
- Every setting has its Lab twin: the knob it's built on.
- The always-there parts (controller, sky, sound, music, window...) are bound before any
  level, so settings work in the main menu too.

**A new setting:** a SettingDef file, plus its line in SettingDefs.LIST. Code is needed only
if no Lab knob does what it does (then a line in Settings.HOOKS). The smoke test checks every
setting on its own: its row, its help text, its twins, its value on the knobs, and Defaults.

Saved per player in user://settings.cfg, under each setting's id. Only what they picked is
saved; the rest follows the game's defaults.

More in a SettingDef:
- **choice_values**: a choice's own number for its knob, one per choice (frame limit: 30, 60,
  ... 0 = no limit). A choice the Lab decides shows the Lab's number as its choice.
- **on_in_builds**: a switch that's on in exported builds and off in the editor (fullscreen).
- **reset_keeps**: Defaults leaves this one alone (sound on/off is yours).
- The controller layout row also shows the controller picture under it (pause_menu.gd).

## The menus' look

- The pause menu's layout is a scene, **scenes/ui/pause_menu.tscn**: pages, buttons, texts,
  sizes, the loadout slots and the wheel's buttons. Edit it in the editor. Each part the code
  uses has a unique name (%Resume, %Slots, %List...), so moving a part in the scene is fine.
  The code (scripts/autoload/pause_menu.gd) only wires the buttons and builds what comes from
  data: the settings rows (from SettingDefs) and the online PLAYERS page.
- The Lab panel works the same way: **scenes/ui/lab_panel.tscn** (its width is the Panel's
  left offset, 480). The tabs and knob rows come from the knobs.
- Both wear the theme files in **resources/ui/**: theme.tres (menus), compact_theme.tres (the
  Lab: the same look, smaller), backdrop_blur.gdshader (the frosted glass behind a menu).
- A button added to either scene must be wired in the code: the smoke test fails on a button
  that does nothing.
