# Talking to people, and the E

What was said, what was wrong, how it works now. The code: [scripts/npc/README.md](../../scripts/npc/README.md).

## The user's words

- 2026-12-10, about the bubbles: "the "text bubbles" should last a bit longer, a human doesn't have time to read it. and they should be a lot more compact in size (smaller font?). they should only be visible when you are 5m or closer"
- 2026-12-10: "remember: our hud and ui/ux should always be good looking, smart, intuitive, in smart places, smartly created, self explanatory if possible."
- 2026-12-25: "can you please create a new session that will check and IMPROVE the dialogue and interaction system, because i think they are kinda outdated. and after that, they feel outdated compared to our new comic style"
- 2026-12-25: "it seems like it needs to be reworked"
- 2026-12-25: "i turned on ultracode. you may choose the optimal choices and go with them 😉 i trust you (you dont have to tell me and i pick )"

Decided by the user: check it, rework it, then the comic style. **Everything below is Claude's choice, not theirs.** They haven't tried it yet.

## What was wrong (played at their speed, 2026-12-25)

- Leprechauns' lines were printed over each other: three at once could not be read.
- Looking away from him in a talk put his line on top of your answers.
- The Consultant's line ran into his own shop sign and into his name.
- Running back for a third of a second ended the talk: at 15 m/s his 6 m are gone at once.
- Pressing E fast to get through his lines also picked answers you hadn't read. To a leprechaun that means "no", and it sulks for 40 seconds.
- "e  talk" didn't say who, in a crowd of eighteen. Running past someone, E was there for 0.03 s, and pressed a moment early it did nothing.
- Using things through walls: looked for, not found.

## How it works now

- **What they say is above, what you can do is below.** In a talk his line is always above your answers, wherever you look. With him off the screen it hangs over the crosshair, and its tail points to his side.
- **Every line is in a bubble whose tail points at who says it.** Bubbles never lie on each other, on the talk, on your answers, on the E, on a face or on your health. One with no room goes up or to the side; who spoke first keeps their place.
- **You can run about while you talk.** It ends when you've been further than 6 m for 1.5 s, or by Esc or a shot, as before. Lab (F1) > World > People talking > Walk Away Range, Walk Away Time.
  Something else you can use in reach before that: E is for that at once.
- **The E is on the thing itself** and says who: "talk to Finn". Under the crosshair only while the thing is off the screen.
- **An E pressed up to a quarter of a second early counts** as you get there, in a dash too, and only for what you were looking at. Lab > Camera & controls > Using things (E) > Early Press.
- **E doesn't pick an answer in the first 0.35 s** they're up, so going fast through his lines stops there, and an E too many after his goodbye doesn't start it all again. The number keys
  always work at once. Lab > World > People talking > Your answers > Answer Delay.

Honestly: bubbles with tails, and a key that counts a moment early, are in many games.

## The comic look

- **What they say is paper with black ink; what you can do is black ink with pale letters** (your answers, the E). You tell them apart at a glance. The answer E says
  lights up gold.
- **The letters are drawn for this game**, small letters as small capitals, so every word keeps the capitals it was written with.
- **Words written in CAPITALS come out heavy**, and a line that is mostly in capitals gets a bubble with spikes: a yell. Nothing in the words had to change for it.
- **Each person has their own paper**: the Consultant pale gold, the leprechauns pale green. In a talk the name is on a strip stuck on the bubble (the Consultant's as you pass, too).
- **A new line jumps out of whoever says it.** Lab > World > People talking > Line Pop Time; 0 = off.
- Never red (red is an attack), no printed dots (`docs/comic_enemies.md`).
- Where the picture has big pixels the E stays plain, in those pixels.

Not done here: his booth, his sign and the bodies. Those are the comic trial's own (the branch `claude/art-styles-2fdce3`).
