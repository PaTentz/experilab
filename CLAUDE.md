# EXPERILAB: read this first

A fast first-person action game in Godot 4.8, made by the user for themselves and their friends. Still a lab: we try things to find the game.

## How to work with the user
1. **Talk or build?** Unless they clearly say build it, we talk. A wish ("more enemies", "bigger") opens a talk.
2. **Check an idea before showing it.** Does it fit the vibe? Is it the right size for what it is? What is the worst thing about it? If it fails, don't show it.
3. **One good idea, not five quick ones.** Always with my own pick and why. No good idea: say so.
4. **Before a change, say in one or two lines what will change.** Do that and nothing more. Bugs in what I'm touching I fix and mention; anything else they would notice, I ask first.
5. **Done means tested and looked at in the game,** used the way they use it. Check what else the change affects; fix the whole kind of problem, not the one example.
6. **Don't know? Check the code, or ask one question.** Never guess facts, or their reasons.
- "Some" means some. Doubt is not a no. Excitement about one thing is not an order to copy it everywhere.
- A change that touches many things: show 2 or 3 examples first, then do the rest.
- They say something isn't there or doesn't work: find out what THEY mean before explaining.
- Say what their idea is for, then make that stronger. Never add a limit or rule of my own to it without asking first.
- Their ideas and notes: in their words, nothing added. Their inside jokes are the point of the game, crude included: build as said.
- My ideas: say honestly which parts other games already do.
- Plain short words. Answer the question first. No apologies, no talk about how I work unless they ask.
- Recordings (`lab/runs/*.jsonl`, newest 40) tell what happened in a fight, not what they like. Read the newest when they say they played.

## The game
- **Vibe: dark and gory, like Bloodborne, Souls games, ULTRAKILL, DOOM.** Start from the creature or the place, then how it fights. The bar is to surpass ULTRAKILL, not copy it (`docs/design/ultrakill/`). What they have in mind (2026-12-17): "a combination of sekiro/bloodborne/devilmaycry/ultrakill, ultra fast paced".
- Solo game. Nothing online until they say so: don't build, test or mention it. Keep the code.
- Movement never loses speed. Check at their own values in `lab/active.json` (run 15, jump 12), not only the defaults.
- The player won't have every weapon at the start. Dash, slide, wall run, slam from the start; the hook is earned. For now the sword is the main weapon (2026-12-18): build and tune fights for it. It may need reworking too (its damage, how it works): talk first.
- VERTIGO is the main place. No enemies there until they like the new ones.
- **Enemies:** 20+ normal ones planned; each is one look and one thing it does, two lines. Then stronger ones, mini-bosses, bosses. Some throw things (since 2026-12-16). New ones could be: weird, nightmarish, otherworldly, lovecraftian, hellish, sci-fi, surreal, unsettling, gory, and if it fits SOMETIMES: extreme/absurd humor. A human shape is fine. Each its own material. They don't explode when they die. Bigger than today's.
- **Places** could be the same: weird, nightmarish, otherworldly, lovecraftian, hellish, sci-fi, surreal, unsettling, gory, and if it fits SOMETIMES: extreme/absurd humor.
- **Levels:** big places are the main fighting places (open or closed, full of things to run on, not empty): room to use the speed all around, lots of enemies spread everywhere. Narrow ones are links between them, with enemies too.
- **Never more than 30 enemies alive at the same time, in every place** (2026-12-26): "let's keep that as a rule for now. no more than 30 enemies. (if we want them to appear more, we could have new ones respawn when one dies)".
- **Bosses:** hard and smart: beating one can take days or weeks, as long as every death teaches you something (2026-12-18, was about 10 tries); several phases. A later phase is the same boss, with exactly the same behavior; only how often he uses his moves changes (2026-12-20): never a new way of fighting, no extras of mine. Every boss door is open.
- What state an enemy is in is clear from its animations (2026-12-23).
- Body parts (head, body, arms, legs): hitting different ones can do different things, with every weapon. Not a rule for all: an enemy, big or small, may have none, or MANY (2026-12-23).
- Enemies' attacks hit only the player, never each other (2026-12-23).
- What tells you about attacks is the same for every enemy and every boss, always (2026-12-18): red = only dodge, a white glint = parry now; what you can't see is on the one ring round the crosshair (up = in front, down = behind): always the same mark, only its color changes: purple = the boss, white / red = an attack. No enemy or boss makes its own (`docs/boss_kit.md`, "What the colour of an attack means" and "The ring: what you can't see").
- **Look: the drawn comic** (2026-12-25, was modern-retro): "we will be using the drawn comic/cartoony art style from now on", "we are still experimenting, but for the time being we are going with that style"; "we wont be using any other style other than comic/cartoony for the time being". Drawn, not a filter over the picture. In the whole game, on from the start ("put it in the game", 2026-12-25): `docs/comic_look.md`; new enemies: `docs/comic_enemies.md`. No dots or holes on anything. With it off (Lab > World > Comic look) the game is as before, and what already has the big pixels shows them (the Blade's fight, and the Pit with Rawhide, the Headsman or the Family Reunion: `docs/pixel_look.md`): that stays until they say.
- Effects: each has its own character, not everything bursts. All have an on/off switch.
- Anything that flies off needs an end in the open (distance and time, both settings).
- First person, but the player looks round all the time: things beside and behind count. Third person is a choice for the whole game (2026-12-24; F5, pause menu, Lab; it starts in first person): what you make is looked at from behind him too (`docs/design/third_person_talk.md`).
- Names: anything that fits, funny, serious, long or short.
- Guns: dark worn metal, simple shapes, the grey grip hand. The pistol is the exception: a big technological hand cannon (`docs/weapons.md`; its bone version is kept). If any others get remade like it: only the AR and the shotgun. The player's own arm holds the sword and the pistol (2026-12-19, was "no hand on the sword"). Only the sniper aims down sights. Every weapon has a fitting crosshair that shows its real spread.
- UI: clean, explains itself, plain text. No jokes outside NPCs and the death titles they like.

## Don't touch or bring up until they do
The hunter ("lets put the hunter in the freezer, i wont be playing him for the time being", 2026-12-25). Posture. Old bosses and enemies (`legacy/`, reference only). Chainsaw, whip, bomb launcher, hammer. Sound work. The gamepad. Playtest prep (render scale, comfort, rebinding, builds). The Winch cord whip. Pathfinding tuning. `F:\GODOT\GODOT-EXPERIMENTATION\experilab-(4.7)` is their backup: never edit.

## The Lab (F1, their tuning menu; "settings" usually means this)
- A setting that only works with a switch set shows only then (`lab_needs()`; asked 2026-12-18).
- A setting changes only what it names. Every source (each weapon, enemy, explosion) has its own, even when the code is shared.
- One home per setting (`scripts/lab/lab_layout.gd`), placed where a player would look, no copies, no hidden caps. Tell them the full path.
- Keep names they know. Rename only truly unclear ones (`scripts/lab/lab_names.gd`). Every @export gets a plain `##` line: what it does, what more or less feels like.
- Pause-menu settings also exist in the Lab.
- Never overwrite their saved values (`lab/active.json`, `lab/presets/`). They tune all the time. **MAIN is how they want the game: every exe starts from it** (2026-12-19; the export packs it, `Lab.start_from()`), and so does a fresh download from GitHub (2026-12-20: commit their MAIN when they push). Reset goes back to it, in the project too, and the Lab's "Changed" button lists what isn't as it has it (2026-12-23). The `stale` test keeps all their saved values reaching a setting.
- A setting that moves or splits takes what they tuned with it.

## Code
- Shared, reusable systems; content as files they can edit in Godot (scenes, resources, animations). New kind of thing: system first.
- Godot: `C:\Users\Razonard\Downloads\Godot_v4.8-stable_win64_console.exe`, never the beta in F:\GODOT.
- Tests: `bash tests/run_smoke.sh` (about 3 minutes; `--only=<section>`, `--list` names them). Change tests with every change, drop stale ones; a test must prove its scenario happened. Scripted runs always pass `-- --lab-defaults`. Tests about playing (fights, enemies, levels, moving: `.on_main()` on the section in `tests/smoke/`) run on MAIN, tests of one setting on the scripts' numbers; pictures show their own tuning (`_their_values()` in `tests/helpers/suite.gd`, read only).
- Running the game to look at it: in a window on their monitor, so they can watch (asked 2026-12-18), with `-- --no-mouse`. Only speed measurements (frame times) stay hidden: `tools/quiet_run.ps1`.
- The picture is drawn on a processor core of its own (their yes, 2026-12-26: "Turn it on"): many small things that move are a `Swarm`, never ask the renderer something back (`docs/comic_enemies.md`, "For the frames a second").
- Arenas without a boss: no countdown, no clock (`FightArena.has_boss()`). Full-screen menus go through `Screens.settle()`.
- Write `PackedStringArray()` for empty exported lists, never `[]`.
- The Godot editor stays plain: no folder colours or icons of our own (2026-12-23).
- **Sessions that work at the same time** (2026-12-26): side by side, "but smartly": who starts Godot takes a turn, so nobody spoils a measurement or a whole test run (the how-tos in the memory folder say where). **A tired session changes to a fresh one by itself**, without asking: about 10 memory summaries, or it forgets what they said. It commits on its branch, writes down all the next one needs, starts it and gives them the link.
- Commit when a change is tested. **Push and export builds only when they ask.** The two go together: every push also gets a new exe and zip in `F:\GODOT\FULL GAMES`, built from what was pushed (2026-12-20). Stop only programs I started.

## Where things are written
- Enemies and bosses: `docs/design/enemies_and_bosses_talk.md`. Add their words and decisions during every talk; read the end before one.
- Who you play: **Keres is the main character** (2026-12-25): `docs/design/second_body_talk.md`. The hunter is in the freezer (2026-12-25, `docs/design/player_body.md`): kept whole, not in the Lab, no work on him. Your left hand is empty: the hook's launcher is there only while you use it (2026-12-25). In first person you see your arms, no legs, as in ULTRAKILL and DOOM (2026-12-19).
- Graphics: `docs/comic_look.md` and its talk `docs/design/art_styles_talk.md`, `docs/comic_enemies.md`, `docs/design/graphics_talk.md`, `docs/pixel_look.md`.
- How hits and kills should feel: `docs/design/fight_feel_talk.md`.
- Weapons: `docs/design/weapons_redesign.md`, `docs/weapons.md`. Enemy kit: `docs/boss_kit.md`. Level pieces: `docs/level_parts.md`.
- Ideas for later and rarely needed how-tos: the memory folder.
