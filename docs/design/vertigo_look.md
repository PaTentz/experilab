# How VERTIGO looks: the talk

Only the look. Built: the whole south side, from the corner past the spawn to the lava, the terraces in the northwest, the offices between them, the spire in the middle, the dig east of it, the tall towers in the northeast and the sewer under the street (2026-12-18): all of VERTIGO but the park. After the corner: "YES next part"; asked which part next: "The lava corner", then "The terraces", then "The offices", then "The spire", then "The dig", then "The tall towers"; asked whether the sewer is next: "go ;)".

## The user's words (2026-12-18)
- "for the time being, we have vertigo as the main "place". and i want (for the time being) to make it look cooler (only visually). It's just different colored squares. I think we should "cover" it with something if possible."
- "I am imagining vertigo as a "floating" (for now) place, as it is now. but i want it to look like a "city". something that will fit the rest (when you look at the dark sky, the blood moon, etc)."
- "The park we leave it as it is, and everything in the place it is now (for the time being)."
- "a futuristic, maybe kinda cyber-punk or steam-punk, with touches of souls games, maybe a bit just a tad "cartoonish". with extreme/absurd humor in occasions it fits."
- "i want the city to feel vibrant"
- "i am imagining it like a city that could be in a rick n morty episode"

## The direction (Claude's idea; the user after the corner: "YES next part")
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
- How to make the next part: copy `scenes/levels/vertigo/vertigo_southwest.tscn` and add it to `scenes/levels/vertigo/vertigo_city.tscn` (the CityLook: one for the whole city, or two parts can't share a block they both cut). A CityCover is an area: every block of one surface in it gets a material (`assets/materials/city/`), and stays as solid and as big. Signs are CitySign, what floats is Drifter. The odd shapes outside are made by `tools/city_shapes.gd`.
- Speed (1080p, hidden window): at most 1 ms more a frame than the squares, 3.7 ms at worst.

## Built: the rest of the southwest quarter, up to the spawn ("YES next part")
- Five buildings: a giant vending machine by the arcade (planets, brains, hands, eyes, grandmas in jars; "Costs an Arm", INSERT ARM), a house built upside down ("THE BUILDER WAS SURE"), a club for souls (you leave your body on a hanger in the cloakroom), an office that is one long queue up the stairs ("NOW SERVING: 4"), a house of teeth with a dentist in the cavities.
- Round them: the arcade's shell (little marching pixel creatures), the park's gate and the arches as old overgrown walls (an eye opens in the ivy now and then), the bridge, low walls, ledges, the street to x 24, the glass wall on the west up to z 17. The park's side of its gate keeps its old look.
- Speed (1080p, hidden window, three runs): usually about 1 ms more a frame than the squares, about 4 ms in all; closest to the office wall costs most.
- Found by looking: big smooth panes mirrored a light as a white spot, like a parry glint: keep glass rough (0.45 and up) and SPECULAR low. A light's color multiplied by itself turns orange into attack red.

## Built: the lava corner, "Lava Spa" ("The lava corner")
- A public bath house where the bath is the lava ("STAY AS LONG AS YOU LAST"). The scaffolds are tiled decks on legs that glow at the foot, with paper lanterns under them; NO RUNNING painted on four of them. The two loose walls are tile pictures, the two crane blocks bars of soap ("DO NOT DROP").
- In the lava, against walls, blocks and posts: skeletons with a towel on the head and a cocktail, three-eyed toads, divers with a snorkel, rubber ducks. None of it is solid.
- The south and east outer walls are iron and glass up to z 17. Outside: somebody the size of a hill in a floating tub, and a giant duck.
- The lava's own look and settings are untouched.
- Scene: `scenes/levels/vertigo/vertigo_lava_spa.tscn`. Fixed in the shared code: a block two covers touch could be drawn twice, squares behind the glass (a test checks it).
- Speed (1080p, hidden window, two runs): 0.3 to 1.3 ms more a frame than the squares, about 5 ms in all at worst (close to a tile picture).
- Loading VERTIGO: the spa adds 4 to 10 ms to the frame it is built in; asking each cover's area once and building the old squares only when the switch is turned off saved about 11.

## Built: the terraces, northwest ("The terraces")
- The street is asleep and breathes: each of the four air columns comes out of a mouth in the ground, and what people lost rides up in it (socks, hats, letters, teeth, a duck). Outside the north wall lies whose breath it is: a head as big as a hill in a nightcap, blowing. The columns themselves look and work as before; the lips and the lost things aren't solid, and things shrink away near your eyes.
- Nine buildings: "Under the Bed" (a hotel under a giant bed, the quilt is the roof), "Going Up" (elevators, no floors), "Skin Care" (skins in the wash), "Out of Breath" (a pipe organ with singing mouths), "Neighbourhood Watch" (eyes that follow you), "Rest Rooms" (flats in morgue drawers), "Family Trees" (a greenhouse that grows relatives), "All Weathers" (every window has its own, the rent includes fish), and one that is knitted and still on the needle, its windows eaten by moths.
- Doormats on the floating spiral: WELCOME, WELCOME, STILL WELCOME, GO HOME, OH. IT'S YOU. Outside the west wall a blown-up somebody is a hot air balloon ("Feeling Full?").
- The north wall is glass from the west corner to x -4, the west wall all the way.
- Scene: `scenes/levels/vertigo/vertigo_terraces.tscn`.
- Speed (1080p, hidden window): 0.5 to 1.3 ms more a frame than the squares, 4.5 ms in all at worst (on top of the spiral). Loading: 7 to 11 ms more to build, and more files to read. The end of that reading fell in the frame VERTIGO is built in (about 390 ms); the swap now comes a frame later (205 to 239 ms), a test checks it.

## Built: the offices ("The offices")
- "Afterlife Insurance", one low wide company for the dead. From outside: blinds, behind them the late shift typing (now and then a head falls on the keys, or somebody peeks through the slats). Signs: CLAIMS. PLEASE DIE FIRST. / OPEN 25 HOURS A DAY. The two blocks outside its walls are photocopiers that only ever copy one thing.
- Every room is a department with its own color, walls and floor: the archive (drawers with teeth, some with somebody in them), the break room (padded, faces push through the padding), I.T. (servers run by people in hamster wheels), accounting (an abacus of skulls that counts), the meeting (glass, and more tables behind it; year 4012), human resources ("we are running out": arms that stamp for ever). In some ceilings a tile is gone and somebody lives up there.
- The open middle: the employee of the month, every month; the eyes follow you. The air column is the pneumatic post (letters and lost things ride up in it, nothing solid). On the floor the firm's sign: a skull under an umbrella.
- The roof is a keyboard: light runs over it, keys go down by themselves and under your feet, the skylights are missing keys. Long keys: ESCAPE, PANIC, SIGH, REGRET, ANY KEY, SPACE (NONE LEFT).
- Every door, vent, skylight and roof edge has the mint line. The frames are painted by a list in `office_walls.gdshader` (GAP); a test checks each one is round a real opening. If the offices' rooms change, change that list and `room_of` in `office.gdshaderinc`.
- Its south wall was covered as old arches before (from the spawn's part): now it's the firm's.
- Scene: `scenes/levels/vertigo/vertigo_offices.tscn`, first in the city's scene, so its blocks go to it and not to the neighbours' covers.
- Speed (1080p, hidden window): 0.5 to 1.3 ms more a frame than the squares, 4.4 ms in all at worst (human resources). Loading: about 6 ms more to build.

## Built: the spire ("The spire")
- "The Welcome Committee": a stack of square heads in one suit. The twelve ledges are their tongues, and every ledge comes out of a painted mouth. All eyes follow you, they blink, some are half asleep; stand on a tongue and its owner stares at you, wide open, and shakes.
- The tower's foot is the shirt collar with a bow tie, the base is the jacket (lapels, a used handkerchief). Signs: HELLO, WE ARE THE WELCOME COMMITTEE. / PLEASE USE THE TONGUES. WIPE YOUR FEET FIRST.
- The room inside is the tourist information: racks of leaflets (some taken: somebody really went), the model city on the desk: YOU ARE HERE. SORRY. / THE CITY, LIFE SIZE. PLEASE DO NOT MOVE IN. / THINGS TO SEE: 1. THIS WALL. Both vents have the mint line.
- On top: a combed-over head with five last hairs (not solid). The island above is the lamp that lights them, with moths the size of a dog. Its two hook cubes are beams with purple, as everywhere.
- The tongues are pink, not red: red is only for attacks.
- The street now goes all round it, up to the dig; the fourth low wall and two sky steps got their look.
- The mouths are painted from the numbers at the top of `committee.gdshader` (FIRST, FOOT); a test checks a ledge is at each. If a ledge moves, change them.
- Also fixed: the offices' outer corners looked like doorways (mint line down the corner).
- Scene: `scenes/levels/vertigo/vertigo_spire.tscn`. The hairs: `tools/city_shapes.gd`.
- Speed (1080p, hidden window): 0.2 to 1.7 ms more a frame than the squares, 4.8 ms in all at worst (from the spawn). Loading: about 8 ms more to build.

## Built: the dig ("The dig")
- "The Museum of People Who Stood Still" (the game is about never stopping). They dug a hole in the street and found everybody who was too slow. The name hangs on both sides of the bridge over it.
- The two long walls are cut earth with somebody big in each side, dug out like fossils; the eyes follow you. 1. A CUSTOMER, still on hold, with the phone. 2. A QUEUE: THEY WERE NEXT. 3. PASSENGERS: a fish that caught the bus, and who's still in it. 4. SOMEBODY WITH 22 SHOES, COULD NOT FIND THE OTHER ONE (it lies lower down in the same wall).
- The hole's sides: the sawn street, pipes, last year's city squashed flat with its lights still on, and holes somebody lives in. The floor: a string grid with finds (skulls, televisions, forks, chalk round where somebody lay), kept calm so enemies show.
- The two pillars are stacks of crates with somebody inside (FRAGILE: GRANDPA). The block by the street is the diggers' toilet, OCCUPIED SINCE 1974. The ramp is planks.
- Outside the east glass: the archaeologist, with a brush and a magnifying glass. The glass goes on north as far as the dig does (z -22.5); the rest of that wall is the towers' part.
- The bright line round the hole comes from `hole` in `street_dig.tres` and `street_spire.tres`; what's painted on the long walls from MIDDLE, FOOT and TALL in `fossils.gdshader`. A test checks both against the real blocks.
- Scene: `scenes/levels/vertigo/vertigo_dig.tscn`. The giant: `tools/city_shapes.gd`.
- Speed (1080p, hidden window): 0.4 to 1.4 ms more a frame than the squares, 4.6 ms in all at worst (from the spawn). Loading: about 11 ms more to build.

## Built: the tall towers ("The tall towers")
- "The tallest building in town", all nine of them: everybody there lives to be taller than the neighbours, the steel frames on the roofs are their next floors, and each cheats its own way. Every tower says so on its sign.
- Wooden blocks (Tallest in Town; PLEASE DO NOT TAKE ANY MORE). A floor for every century, cave to some day (Tallest since the Beginning). Ice cream (Tallest until Summer). Clocks that all disagree (Tallest at Four o'Clock). Crayon on cardboard (THE TALEST). A rocket with the tenants strapped in, its count stuck on 2 (Tallest. Leaving soon.). The hands of everybody who climbed it (Taller every Day; HELP WANTED. BRING HANDS.). One on tiptoe on a pile of books, its tenants on chairs (Second Tallest. We are fine.).
- The hollow tower (The Tallest): a golden palace outside, a dancer in every window. You slide in by the SERVANTS' ENTRANCE: inside it's planks, and people on ladders who hold the lamps and the paper dancers. WE SAVED ON THE INSIDE.
- Between them: the water tower is a milk carton (DRINK MILK. GET TALL.) with its crate, the posts in the alley are measuring sticks (YOU MUST BE THIS TALL TO LIVE HERE), the corner block is a winners' stand with three first places and a carpet up to it.
- Outside: whoever decides who's tallest, with a neck that goes up out of sight and comes back down to look in, and a tape measure. In the corner a tower with no top and no bottom; its sign says Shed. With this the outer walls are glass all the way round.
- The palace is painted from `middle`, `tall` and `way_in` in `palace_front.gdshader`, the light on the street from `houses` in `street_towers.tres`. A test checks both against the real blocks.
- Scene: `scenes/levels/vertigo/vertigo_towers.tscn`. What they share: `towers.gdshaderinc`. The two outside: `tools/city_shapes.gd`.
- Speed (1080p, hidden window), the whole city against the squares: 0.7 to 1.2 ms more a frame at the towers (4.3 ms in all at worst), 2 ms more from the spawn (5.4 ms). Loading: about 7 ms more to build.

## Built: the sewer ("go ;)")
- "Arrivals": everything anybody ever flushed ends up there, so it's run like an airport.
- The north wall is the gates: 17 numbered pipes, each with its own light. Landing: goldfish with a hat and a suitcase, a crocodile in sunglasses, somebody who went in after their ring, and some that are only eyes so far. Behind the windows opposite, people wait with picture signs (a fish, a sock, a key, a tooth, a ring). The boards: KITCHEN SINK, LANDED IN PARTS / THE MOON, WRONG PIPE / GRANDMA, CIRCLING / YOU, LANDED.
- The west end: somebody very big whose sign says ANYONE. The east end: a goldfish that kept growing (YOU WERE SIX. IT REMEMBERS.). The eyes of both follow you.
- The side room: Passport Control, a booth on each side of the door (NOTHING TO DECLARE / TEETH TO DECLARE), and the belt on both sides: suitcases, a coffin, somebody asleep, a goldfish bowl (BAGGAGE CLAIM. SO FAR, NOBODY HAS.).
- The floor: a yellow line to follow, shallow water, small goldfish looking for the way out. The wall is dark up to 1.25 m, so enemies show.
- In the street: "Arrivals" written by the three ways down, which now have the bright line; the one up into the lava doesn't (the lava's look is untouched).
- The ceiling is the street's own underside (`ceiling` in `arrivals.gdshaderinc`, used by `street.gdshader`); under the lava a plane that's only a look. The walls are painted from LANE, FLOOR, END and ROOM in that file, the lines from `more_holes` in `street.tres`. A test checks both against the real blocks.
- Scene: `scenes/levels/vertigo/vertigo_arrivals.tscn`.
- Speed (1080p, hidden window): the whole city against the squares: 0.5 to 1.7 ms more a frame down there, 4.9 ms in all at worst (the whole tunnel, from the east end). Loading: 6 to 8 ms more to build.

## The way into the park
- "there is a gap where the park starts, can we fill this please?": under the arch in the south wall the ground was missing (20 x 1 m, a real hole). The street now goes on to the lawn (`City/Street/ToThePark` in `vertigo.tscn`). Scanned all the ground of VERTIGO and the park every 45 cm: no other holes. A test checks this one.
- "Fix the wall": from the park that wall was still the old squares. Now it is an old garden wall in the sun: ivy and flowers up it, and small round windows where somebody with a hat goes by. The happy side stays happy: nothing of the city on it. `garden_wall.gdshader`, the cover "Park gate from the park" in `vertigo_southwest.tscn`. The stones round the way through are painted from `gate` in the shader (a test checks it). Speed (1080p, hidden window), the whole city against the squares: about 2 ms more a frame, from the path (5.9 ms in all) and close to the wall (5.6 ms).
- The park itself still looks as it did. Asked whether to improve it: Claude's pick was this wall first, then, if wanted, the whole park as a picture from a children's book (leafy trees, thick grass, a proper statue, a pond with reeds). The user chose the wall.

## The low blocks on the street
- "there are some "small" blocks around the city that are BLACK too, (with some neon stripe at the top), these block become invisible in certain lighting. would the best idea be to change their "color"?" Shown in the game: lighter, glowing sides, tiny houses with lit windows (Claude's pick). The user: "Just lighter".
- The eleven low walls, the two blocks at the spire's foot and four posts in the alley: pale worn paint, the green edge stays. Their color: `iron` in `assets/materials/city/low_block.tres`. The ledges up high keep the dark iron; the floor stays dark.

## Moving spotlights ("Build all three")
- "i want us to put some moving spotlights in some places in vertigo where they fit. to make the city look more awesome and vibrant!" Shown first as rough ones in the game; the user: "Build all three".
- The Soul Club: three on its roof (pink, gold, green) that swing over the sky and cross. The Tallest: two golden ones that wander off and always come back to the palace, because it only loves itself. Neighbourhood Watch: one that comes after you at 9 m/s. Run and it can't keep up; stand still and it has you (its circle closes, its light lies on the ground round you). Nothing else happens.
- Only light, nothing solid. A beam is gone while you're inside it, so it never colors your whole view. No red, white or purple; never straight up, the air columns are. The light on the ground is a soft filled patch: a bright ring looked like an attack's mark.
- The piece: `CitySpotlight` (swings round a point, or goes from point to point) and `CityWatchLight` (comes after you), everything set in the Inspector; they stand under `Spotlights` in `vertigo_southwest.tscn`, `vertigo_towers.tscn` and `vertigo_terraces.tscn`. The beam: `light_beam.gdshader`. They go off with City look.
- Speed (1080p, hidden window), with them against without: at most 0.3 ms more a frame (about 4.5 in all).

## Still open
- Nothing of the squares is left but the park's things. The city hasn't been tried with enemies in it.
- What floats outside, behind the glass.
