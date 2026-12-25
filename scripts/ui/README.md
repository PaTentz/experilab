# The HUD and the menus

What they look like is in `scenes/ui/` (layout) and `resources/ui/` (themes, colours, text sizes). The scripts here fill it in and wire the buttons.

- **On the screen while you play**: open `scenes/ui/hud.tscn`. Every piece is a node with a name (health, crosshair, speed lines, key hints...); point at it and
  it says what it is and where its settings are. Each has its own small script in `hud/`; `hud.gd` keeps what they share. How to add one: the top of
  `hud/hud_widget.gd`. What a weapon shows, its own code draws.
- **In a fight**: `scenes/ui/fight_ui.tscn` with `fight_ui.gd`: the boss bars, the small bars (`small_bars.gd`) and the screen it ends with (`fight_end.gd`). The ring
  round the crosshair that shows what you can't see is `hud/threat_ring.gd`, the same for every enemy.
- **Talking, and the E**: the comic look of the bubbles, your answers and the E is in `speech/`, one file for all of it: `resources/ui/bubble_look.tres`. Where it all goes:
  [scripts/npc/README.md](../npc/README.md).
- **What covers what**: `ui_layers.gd`, one list for every screen.
- **Menus**: `main_menu.gd`, and the pages of the pause menu. The pause menu itself is the autoload `Pause`.
- **Who has the mouse, and is the game paused**: `screens.gd`, and only that. Every full-screen menu calls `Screens.settle()` as it opens and closes.
- **The look of it all**: `hud_look.gd` for the HUD's colours (`resources/ui/hud_look.tres`), `ui_style.gd` for the menus.
- **Names of keys** come from `keys.gd`, so a changed key shows everywhere.
- **The codex's words** are `codex_data.gd`. A new enemy's page comes from its `FighterDef`.
