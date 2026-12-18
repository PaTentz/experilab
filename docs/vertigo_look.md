# How VERTIGO looks: the talk

Only the look. Built: the southwest corner (2026-12-18). The user hasn't seen it yet.

## The user's words (2026-12-18)
- "for the time being, we have vertigo as the main "place". and i want (for the time being) to make it look cooler (only visually). It's just different colored squares. I think we should "cover" it with something if possible."
- "I am imagining vertigo as a "floating" (for now) place, as it is now. but i want it to look like a "city". something that will fit the rest (when you look at the dark sky, the blood moon, etc)."
- "The park we leave it as it is, and everything in the place it is now (for the time being)."
- "a futuristic, maybe kinda cyber-punk or steam-punk, with touches of souls games, maybe a bit just a tad "cartoonish". with extreme/absurd humor in occasions it fits."
- "i want the city to feel vibrant"
- "i am imagining it like a city that could be in a rick n morty episode"

## Claude's idea (the user hasn't said yes or no yet)
- A big alien city at night. Every building was made for a different kind of body, and everyone living there finds it normal. Our own aliens and jokes, nothing copied from the show.
- Examples: doors 40 cm high next to one door four floors tall; a building full of water with somebody swimming to the fridge; one made of meat that breathes, with curtains and a "FOR RENT" sign. Shops: a laundry for skins, a butcher where the meat serves the customers, "WE BUY USED HEADS".
- Color comes from light (mint, hot pink, amber, acid green), each part its own main color. Shadows in the windows, things that move.
- Outer walls (70 m high, they hide the sky): iron and glass, still solid.
- A tad cartoonish: the shapes and the humor, not a flat drawn look.
- Busy things up high and in the windows; street and eye level calmer, so enemies can be seen later.
- Out, replaced by the above: old Bloodborne stone houses, an empty city with nobody home.

## What has to hold
- The blocks stay where they are: same jumps, wall runs and hooks. Windows and pipes nearly flat, or they look like ledges you can't grab.
- No red or white flashing signs (attack colors). What you can hook keeps its purple glow, ledges a bright edge.

## Built: the southwest corner ("Build the corner")
- Four buildings round one crossing: tiny people, full of water, meat, and the one tenant with the big door (a fourth, so the crossing isn't left half squares). The street, the ledges, hook beams and steps above, the two glass walls, signs, shadows in the windows, skins on a line, steam, and outside: a hand with flats on it, a mushroom tower, a ball of houses, an upside-down street, a tram, a fish airship.
- The switch: Lab > World > Outlines, fog and lava > City look. Off = the squares.
- How to make the next part: copy `scenes/levels/vertigo_corner.tscn`. A CityCover is an area: every block of one surface in it gets a material (`assets/materials/city/`), and stays as solid and as big. Signs are CitySign, what floats is Drifter. The odd shapes outside are made by `tools/city_shapes.gd`.
- Speed (1080p, hidden window): at most 1 ms more a frame than the squares, 3.7 ms at worst.

## Still open
- What the other parts are: the lava corner, the offices, the terraces with the air columns, the tall towers, the spire. The first ideas for them (ironworks, steam grates, clock tower) came before "rick n morty".
- What floats outside, behind the glass.
