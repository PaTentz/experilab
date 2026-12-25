class_name UiLayers
## What covers what on the screen: the layer number of everything that has one of its own, from the bottom up. A scene can't read these:
## the ones below that name a scene have the same number in it, change both.

const UNDER_LIQUID := -1   ## the colour over your view with your head under a liquid (Swim)
const DARK := 0            ## a boss's ending going dark: over the world, under the HUD (LastAct)
const WORDS := 0           ## what people say over their heads: the same (PassingLines)
# 1   the HUD, the 3-2-1, the fight's bars and end screen, the style meter (scenes/main.tscn, UI)
# 4   the friends' health and the kill feed (scenes/ui/net/party_hud.tscn, kill_feed.tscn)
const HIT_NUMBERS := 5     ## damage numbers; the online death screen too (scenes/ui/net/death_screen.tscn)
# 50  the state box, for debugging (scenes/ui/state_box.tscn)
# 79  short notices online (scenes/ui/net/notice.tscn)
# 80  a friend asks you something (scenes/ui/net/ask_box.tscn), the leprechauns got you (scenes/npc/park_catch_screen.tscn)
const ARCADE := 85         ## an arcade cabinet you're playing
const MENU := 90           ## the pause menu, a talk; the online scores too (scenes/ui/net/score_screen.tscn)
const OVER_MENU := 95      ## the Codex, opened from the pause menu; the F9 note too (scenes/ui/mark_note.tscn)
const LAB := 100           ## the Lab (F1)
const TRANSITION := 120    ## the black between two scenes: over everything
