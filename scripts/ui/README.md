# The HUD and the menus

What they look like is in `scenes/ui/` (layout) and `resources/ui/` (themes, colours, text sizes). The scripts here fill it in and wire the buttons.

- **On the screen while you play**: `hud.gd` is the place to start. What a weapon shows, its own code draws. A fight's boss bar, death screen and win line are
  `fight_ui.gd` and what it calls. The ring round the crosshair that shows what you can't see is `threat_ring.gd`, the same for every enemy.
- **Menus**: `main_menu.gd`, and the pages of the pause menu. The pause menu itself is the autoload `Pause`.
- **Who has the mouse, and is the game paused**: `screens.gd`, and only that. Every full-screen menu calls `Screens.settle()` as it opens and closes.
- **The look of it all**: `hud_look.gd` for the HUD's colours (`resources/ui/hud_look.tres`), `ui_style.gd` for the menus.
- **Names of keys** come from `keys.gd`, so a changed key shows everywhere.
- **The codex's words** are `codex_data.gd`. A new enemy's page comes from its `FighterDef`.
