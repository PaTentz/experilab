# Making fighting and killing feel dope: the talk

Only a talk. Nothing is agreed unless it says **Decided**, and nothing gets built until the user says so.

## Where it stands (2026-12-27)
- Looked up how other games do it and what people like about them (below), and what a hit and a kill do in this game today.
- **Kept (the user: "lets keep that idea"), not to be built yet:** THE BODY GOES WITH THE CUT. The enemies hardly feel your cuts today.
- They want to discuss more first. The before and after clip of it wasn't asked for: it waits.
- **What they want to talk about now (2026-12-27):** "the while fight not only the sword", the guns too. Later on: "many guns and weapons and variations".
- No answer yet: THE NEXT ONE GETS HIM IN THE FACE (the half you cut off flies into the next one).

## The talk
**User (2026-12-26):** "i need a new session to discuss, the best optimal ways to make fighting and KILLING feel DOPE, satisftying, AND addictive!! HEHE. how do other games do it and what do people like about them (examples: devil may cry, nier automata, ultrakill, bayonetta, i dont know what else)"

**Older words of theirs that belong here:**
- Punches, 2026-12-25: "the puches should feel more powerful and splattery", and when they saw it: "see? now they feel more satisfying! that's how hit's should feel HEHE :D" ([art_styles_talk.md](art_styles_talk.md)). What was changed there: a longer freeze, their body shakes in it and is thrown much further back, a splash, the fist goes on through them.
- 2026-12-15: "it didnt feel satisfying when i shot them?" Found then: it hardly moved, and leaned the wrong way ([enemies_and_bosses_talk.md](enemies_and_bosses_talk.md)).
- 2026-12-18: "i want the freezes to be for a player like a means of "timing" you know?" ([weapon_looks.md](weapon_looks.md)).
- 2026-12-25: "all abilties and weapons and utilities and whetever, should feel AWESOME when used. the kills should feel powerful! ESPECIALLY when used on an enemy HEHE" ([upgrades_talk.md](upgrades_talk.md)).
- "dont over-exaggerate everything now" ([enemies_and_bosses_talk.md](enemies_and_bosses_talk.md)).

So three times the same thing: what they liked, or missed, is what the hit does to the body.

**Claude's proposal (nothing agreed): THE BODY GOES WITH THE CUT.**
- The body is thrown the way your blade went: head, chest and arms whip along the line of the cut, and swing back. From the left it goes right, from above it folds down. Each in its own way: meat whips, a sack sways, slices slide apart.
- The third cut of the combo does more: it breaks off what the enemy was doing and knocks it back a step.
- The kill stays the biggest thing: today's longer freeze and the body falling apart along your line.
- It never brakes you: no longer freeze, everything happens on the body.
- **Why this one:** the sword is the main weapon, about two of three cuts that land don't kill, and those are the ones where nearly nothing happens.
- **Worst:** if cuts break attacks off, one enemy alone can be kept helpless with the sword, and fights get easier. That's why only the third would do it.
- **Known from:** nearly every good action game does it. The rule "small hits don't stop them, the big one always does" is Bayonetta's. Nearer to our own: the body goes along the very line you cut, and that same line cuts it in two when it dies. Two of ours have half of it already: Cold Cuts and Potluck.
- **For building:** the bodies are stiff pieces turned by code, so it's a short extra turn on top of the pose, for the ones you just hit: expected cheap with 30, not measured. Cold Cuts (`cold_cuts_rig.gd`, `_on_hit`) and Potluck (`potluck_rig.gd`, `_hurt`) show how. Nearly every enemy has a `flinch` animation that your cuts never set off.
- **Open:** whether the third cut really breaks attacks off or it's only looks; whether bosses do any of it (the Blade has his own rules); guns.

**User (2026-12-26), to THE BODY GOES WITH THE CUT and the offer of a clip:** "lets keep that idea, but lets discuss more :D"
**So: kept.** Not a yes to building it, and none to the third cut breaking attacks off (not talked about yet).

**Next, what a kill leads to. Looked up:**
- The half you cut off slides away at about 2 m/s and drops at your feet. A dead one you punch flies at 20 m/s, but through everybody: the dead touch only walls and floors.
- What a kill gives you: health, the hook ready again, points. Nothing that has to do with the next enemy.
- They aim their cuts already: 72 of the 258 cuts that landed went where they flicked the mouse.

**Claude's proposal (nothing agreed): THE NEXT ONE GETS HIM IN THE FACE.** The half you cut off flies the way your blade went, into the next one.
- Cut to the right, and the top half of the Sidekick flies right, into the Headsman. It hurts him and knocks him out of what he was doing. A small one goes down with it.
- What's left stays at your feet, to go on hitting.
- It bends a little toward whoever stands that way, or nobody would ever hit anything with it at her speed.
- **Why:** it makes a kill the start of the next one, and gives you something to try for ("can I get him with that?"), which is what keeps people playing. It's the same rule as THE BODY GOES WITH THE CUT: everything goes where your blade goes, alive or dead.
- **Worst:** waves are often 2 to 6 in a hall 72 m wide, so many times there is nobody to hit. And in a crowd it could kill for you, so a body thrown by a body shouldn't go on for ever.
- **Near:** God Hand knocks the dead into others (from the weapons talk). The dead flying the way you cut them: not found in a quick look then.
- It came up in the weapons talk as upgrades (WRONG WAY DOWN and PASS IT ON, [upgrades_talk.md](upgrades_talk.md)), no verdict there. Here it would be how the sword always kills.

**User (2026-12-27), to THE NEXT ONE GETS HIM IN THE FACE:** "nothing about shooting weapons or anything?"
**And then, instead:** "lets keep that as an idea, but lets discuss more and more in general about the while fight not only the sword :D"
**So:** THE BODY GOES WITH THE CUT is kept. THE NEXT ONE GETS HIM IN THE FACE got no yes and no no. The talk is about the whole fight now, guns too.

**User (2026-12-27), while Claude was looking things up:** "i am going to build many guns and weapons and variations later on"
**User (2026-12-27), about their recordings:** "(it doesnt matter which ones i used in my recordings, because i was mostly testing stuff and experimenting...)"
**So:** which weapon or move they used in a recording says nothing about what they like or what is missing. What the game itself does in them (breaks, how a wave builds up, what an enemy does) still counts.

**User (2026-12-27):** "im sorry if i was misunderstood. what i  meant about the weapons, was that i wont have only sword. i have fists, guns, gattling guns, explosives, rocket launchers, huge maces, WHATEVER WE CAN IMAGINE (if is implementable ; p haha)"
**So:** whatever makes a fight great has to work with all of these, not with one weapon.

**User (2026-12-27):** "yes but how do hack n slash shootem up games do it? : 😃 😃 😃 hehehe"
**Looked up, games with blades and guns:**
- **You shoot and slash at the same time.** Bayonetta: hold the attack button and her guns go on firing; in a dodge the combo keeps its place and goes on after it ([Screen Rant](https://screenrant.com/dodge-offset-bayonetta-nier-metal-gear-rising-platniumgames/)). NieR Automata: the pod shoots while you slash and while you dodge (seen in search results only, from reviews; the pages wouldn't open).
- **Every weapon has its own job.** Devil May Cry 5: Ebony and Ivory keep an enemy in the air, Dr. Faust pulls them in, Cavaliere does the big damage ([Game Rant](https://gamerant.com/devil-may-cry-5-dante-combat-tips/)). Guns in that series mostly keep a combo going and do less damage ([Automaton](https://automaton-media.com/en/news/does-devil-may-cry-still-need-guns-what-firearms-mean-to-the-series/), search results only).
- **The same weapon again and again pays less.** ULTRAKILL ([wiki](https://ultrakill.fandom.com/wiki/Style_Index), search results only).
- **What goes wrong:** Shadow Warrior 2, the sword felt great and the guns weak ([Game Informer](https://gameinformer.com/games/shadow_warrior_2/b/pc/archive/2016/11/07/stabbing-shooting-stumbling), search results only).

**Looked up, shoot 'em ups:**
- **There is always something to shoot.** Small ones that die in one hit fill the gaps between the waves and make you feel good. Radiant Silvergun and Ikaruga send extra enemies to whoever kills fast ([a game maker's blog](https://gamedeveloper.com/design/the-anatomy-of-a-shmup)).
- **Kills one after another make a chain,** and keeping it alive is what you play for. A big weapon wipes the bullets off the screen and turns them into points (DoDonPachi, [fan wiki](https://shmups.wiki/library/DoDonPachi)).
- **You learn it until your fingers do the thinking** (Ikaruga, [same blogger](https://gamedeveloper.com/design/ikaruga-practicing-faith)).
- Not found: how long a chain lasts before it breaks.

## What the game does today (looked up in the code, with their MAIN)

**Good already:**
- A kill is clearly more than a hit: the game freezes 0.1 s (a cut: 0.05), the body shakes twice as far, lit up, and falls apart along your cut as time comes back. One freeze for all that one cut kills, so a crowd doesn't stutter.
- Bodies stay, and you can go on cutting them. In the Endless rounds of 25 and 26 December 79 of 107 bodies were hit again after they were dead (some surely by accident, in the middle of a crowd).
- Wounds where you hit, blood along the cut, blood that stays.
- The perfect guard: its own freeze, flash and sound. Being faster hits harder. Hitting gives health back.
- The last kill of a fight won: slow motion (30% speed, 0.9 s). Not in Endless: there the last kill of a wave is like any other (`FightFeel._killed` needs `arena.won`).

**What a cut does to one that lives:** white for 0.09 s, a freeze of 0.05 s in which it shakes 6 cm, a wound, a spray. Its body leans 2 to 6 degrees for a quarter of a second (the Hasp and the Winch a bit more), or not at all. It isn't pushed (a cut has no push; a punch has, but that doesn't move the heavy ones either).
- 25 of the 28 normal enemies never flinch from an ordinary hit, whatever they're doing (`poise` 0 in their `Feel`). Only Big Mouth, Heartthrob and Tenpin do. (A strong hit on the right part at the right moment does drop some, and so does your perfect guard.)
- A few answer in their own way: Cold Cuts' slices are knocked along, Potluck sways and dents, the Show of Hands loses hands, the Tapeworm is cut through.

**Their Endless rounds of 25 and 26 December:**
- 258 cuts landed, 91 of them killed. So 65 of 100 did not.
- Cuts to kill by health, at running speed: 1 for Rawhide, 2 for Sidekick, Headsman and the Family Reunion, 4 for Cold Cuts and the Tapeworm, 5 for the Scapegoat, 8 for the Windbag and the Show of Hands, 14 for the High Horse, 17 for the Crybaby. Faster means fewer.
- Between two kills usually 3 to 8 s (the middle of each round; the two rounds with the most kills: about 3 s).
- About 630 slashes and 190 cuts that landed on somebody alive (rounds with a full count): at least 7 of 10 slashes hit nobody alive. Slashes at the dead are in that. Against the Blade nearly all land. Not looked into further.

**Switched off in their settings:** the sword's own cuts out of a dash, a slide, a dive and off the hook; the punch's parry; the cracked air of a parry. So a kill with the sword always comes out of the same three cuts.

**Being made by others:** the style meter, XXX and the end score ([the_game.md](the_game.md), "Who Keres is, and feeding"); two weapons at once ([upgrades_talk.md](upgrades_talk.md)).

## How other games do it

Read on 2026-12-26 through a tool that sums pages up, so all of it is in our words. "Snippet" = only seen in the search results. Reddit couldn't be read. Few players a point: what they name, not how many think so.

### What the good ones have in common

| What | Who does it best | What players say |
|---|---|---|
| The enemy shows the hit | Bayonetta, Dead Island 2 | love the clear rule that a Wicked Weave always breaks them; hated it when Bayonetta 2's stopped staggering, and Bayonetta 3's big ones felt nailed down |
| A small stop on the strong hits, not on all | Devil May Cry 5 | DOOM: The Dark Ages slowed down on every hit, people asked for a way to turn it off |
| The kill is bigger than any hit, and your own doing | Metal Gear Rising, Sekiro | "never gets old" to cut them where you want; the deathblow lets go of the whole fight at once |
| The kill sends you on to the next one | DOOM Eternal, ULTRAKILL | flow; but the finishers of DOOM 2016 and Eternal got repetitive |
| It shows how good you're doing | Devil May Cry 5 | the song's chorus comes at S rank: a thrill even for one who doesn't like the song |

### Makers and measurements
- **Devil May Cry 5:** a strong hit lasts only a few pictures, so hold a part of it, like bat on ball ([Itsuno](https://kotaku.com/devil-may-cry-5s-director-tells-us-how-they-made-combat-1833642299)). It pauses on heavy hits only ([a combat designer from Respawn](https://threadreaderapp.com/scrolly/1385104062157254660)). The music's chorus comes at S, an outro as the last one dies ([composer](https://www.feed4gamers.com/game-news/188309/interview-lead-composer-kota-suzuki-on-music-that-rocks-in-devil-may-cry-5.htm)).
- **Bayonetta:** a weak reaction to a strong combo kills the excitement ([Yamaguchi](https://www.platinumgames.com/official-blog/article/6647)). They were afraid of finishers you only watch, so you mash and crank ([blog](https://www.platinumgames.com/official-blog/article/2216)).
- **NieR: Automata:** a blow can land 0.16 s after the press, and a dodge gets you out of nearly everything ([Taura](https://gamedeveloper.com/design/how-platinum-designed-and-tuned-i-nier-automata-i-to-feel-good)).
- **Metal Gear Rising:** the first cut always follows the line you see; deaths worked out by code were too weak, they were animated by hand ([one](https://platinumgames.com/official-blog/article/4732), [two](https://www.platinumgames.com/official-blog/article/4708)).
- **DOOM:** a finisher had to fit in 30 to 60 pictures, longer felt like losing control ([2016](https://gamedeveloper.com/design/-i-doom-s-i-glory-kill-animations-nearly-cost-the-game-its-chainsaw)). The Dark Ages dropped the locked ones as tedious ([id](https://www.videogamer.com/news/doom-the-dark-ages-replaced-glory-kills-as-they-got-very-very-tedious)). Bodies coming apart is only looks, and a huge part of how strong the guns feel ([Eternal](https://www.pcgamer.com/hugo-martin-doom-eternals-destructible-demon-system-makes-such-an-impact-2016s-doom-is-now-hard-to-play/)).
- **ULTRAKILL:** style up to three times as fast in the air or sliding; more than three kills in half a second is a bonus ([wiki](https://ultrakill.wiki.gg/wiki/Style)). More: [ultrakill/README.md](ultrakill/README.md).
- **Sekiro:** the deathblow is the climax of the clash, a treat ([Miyazaki](https://gameinformer.com/2019/01/25/hidetaka-miyazaki-on-the-inspirations-behind-sekiro-avoiding-stagnation-and-the)). **Bloodborne:** hitting back wins back what you lost ([Sony](https://blog.playstation.com/?p=137340)).
- **Darktide:** the blow that kills has a sound of its own for each kind of enemy ([Fatshark](https://forums.fatsharkgames.com/t/darktide-101-the-sound-of-darktide-dev-blog/100413)).
- **Sakurai (Smash Bros.):** more damage = a longer stop, with a limit; shorter when many fight at once ([column](https://sourcegaming.info/2015/11/11/thoughts-on-hitstop-sakurais-famitsu-column-vol-490-1/)).
- **Measured, 1,699 players of a sword game:** big effects only on hits that land beat plain ones (fun 5.55 against 5.23 of 7); big effects on every swing were the worst (5.12), probably because the glow of the swing hid the hit and the death ([study](https://publikationen.bibliothek.kit.edu/1000171104/152952099)).
- **Measured, blood on or off in the same game:** no difference in fun. Feeling skilled and free was what counted ([study](https://selfdeterminationtheory.org/wp-content/uploads/2014/04/2009_PrzbylskiRyanRigby_PSPB-1.pdf)).

### Players
- **Bayonetta:** the last-moment dodge, brutal and funny kills ([Inverse](https://www.inverse.com/gaming/bayonetta-anniversary)); the staggering ([thread](https://www.resetera.com/threads/how-much-of-a-deal-breaker-are-enemies-that-dont-stagger-in-an-action-game.270723/)); the third game's hits like kicks at an ankle ([review](https://goombastomp.com/?p=375055)). Against: so much on the screen that you don't see what landed ([thread](https://www.resetera.com/threads/rttp-lttp-bayonetta-witch-may-cry.304151/)).
- **Devil May Cry 5:** the thrill when the song kicks in ([Kotaku](https://kotaku.com/devil-may-cry-5-the-kotaku-review-1833077591)). Against: most enemies often don't flinch ([one poster](https://www.resetera.com/threads/two-years-on-my-thoughts-on-devil-may-cry-5-open-spoilers-what-are-yours.466494/page-2)).
- **NieR: Automata:** how it handles and how cool it looks. Against: the same moves all the way ([thread](https://www.resetera.com/threads/lttp-nier-automata-does-the-combat-get-any-more-in-depth-later-on.148436/)), hits without weight ([one, another disagrees](https://www.resetera.com/threads/does-nier-automata-have-good-gameplay.1071033/page-3)).
- **Metal Gear Rising:** tearing the spine out as a skill that fills you up ([Kotaku](https://kotaku.com/metal-gear-rising-revengeance-the-kotaku-review-5985250)); several at once never gets old ([snippet](https://www.neogaf.com/threads/lttp-metal-gear-rising-revengeance.972374/)). Against: it breaks the pace ([thread](https://www.resetera.com/threads/metal-gear-rising-holy-fuck.912252/page-4)).
- **DOOM: The Dark Ages:** for: you keep the camera and go straight on. Against: finishers shrank to one punch or kick ([thread](https://steamcommunity.com/app/3017860/discussions/0/560246171171368002)); the slow motion ruins the pace ([thread](https://steamcommunity.com/app/3017860/discussions/0/560246171171299036)).
- **Sekiro:** the bright clang of a perfect deflect against the dull one ([thread](https://steamcommunity.com/app/814380/discussions/0/1652169858542412174)); the relief of the deathblow ([PC Gamer](https://www.pcgamer.com/sekiro-shadows-die-twice-review/)).
- **Dead Island 2:** crushed skulls, torn legs, big ones that stagger ([Steam](https://steamcommunity.com/app/934700/reviews/?browsefilter=toprated&filterLanguage=english)).

### The addictive part: one more go
- **Curiosity kept people playing, more than fun did:** "can I pull it off?" (the 1,699 players above).
- **Just missing it** is the most annoying and makes you want to go again the most ([Candy Crush study](https://pmc.ncbi.nlm.nih.gov/articles/PMC5445157/)).
- **Back in at once.** Hotline Miami's instant restart makes people play wilder ([PC Gamer](https://www.pcgamer.com/hotline-miami-1)); Devil Daggers: pressing R before the result even shows ([review](https://www.godisageek.com/reviews/devil-daggers-review)). Against: the same slow start every time.
- **Something kept from every try:** Hades, "every run counts" ([Kasavin](https://www.tomsguide.com/features/hades-exclusive-interview-supergiant)). One quit because each run paid too little ([blog](https://epiloguegaming.com/why-i-quit-playing-hades/)).
- **Rare praise is remembered, praise for everything gets cheap:** Halo's medals ([GamesRadar](https://www.gamesradar.com/why-i-love-halo-3-medals)).
- Vampire Survivors: its maker worked for a gambling company, on tools and code; what he took from there is the jingle of the chest ([interview](https://www.androidpolice.com/vampire-survivors-developer-interview/)). Some players feel used by it.
- **What that says about ours:** starting again at once and points you keep are there or agreed. The rare moments are XXX and the end score, which are being made. Praise for everything is the trap: the meter names a lot.

### Couldn't be confirmed
- How many pictures any of the four games stands still for. How long ULTRAKILL's parry freezes (0.25 s: snippet).
- What Hotline Miami's makers wanted with the instant restart. Any measurement of kill streaks.
- In every one of these games sound is a big part of it. Sound work is set aside until the user brings it up.
