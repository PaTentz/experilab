# The Lab (F1)

The tuning menu. **[docs/lab.md](../../docs/lab.md)** explains it: which number wins, where the files are, how to add or rename a setting, and which script here does what.

The Lab itself is `scripts/autoload/lab.gd`. Its window is `lab_panel.gd` with `scenes/ui/lab_panel.tscn`.

How a setting gets into it:

1. A node joins the group `LabKnobs.GROUP` and says its `lab_section`.
2. The Lab makes a `LabSection` of it. Its settings are the script's `@export`s, explained by their `##` lines (`lab_docs.gd`).
3. The saved numbers go on: `tuning_files.gd` reads them, `tuning_migrations.gd` turns old names into today's.
4. `lab_layout.gd` says where the section shows, `lab_names.gd` what an unclear name is called.

Enemies and arenas need none of this: `lab_enemy_tabs.gd` makes their sections from their files.

The console (the `` ` `` key) is `console_commands.gd` and `fight_commands.gd`. Type `help` in it.
