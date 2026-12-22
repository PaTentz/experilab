class_name GameFlow
extends RefCounted
## What starts and changes the game: play(mode), restart(), to_menu(). Everything that takes you somewhere calls these
## (the main menu, doors, the pause menu, the console, the online fights). Each one loads scenes/main.tscn anew behind a
## black screen (Transition); its Run then reads the mode and builds the place.
## Which mode is picked is a setting of the Lab (its PLAY list, "Lab / play_mode"), so the game opens where you left it:
## picking another one there comes through Lab.play_mode's setter, which restarts the scene by itself.

const GAME := "res://scenes/main.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

static var mode := -1   ## the mode being played (a Modes id), -1 on the main menu. Run sets it as it starts


static func play(id: int) -> void:
	Fx.clear()
	PlayAlone.place = null
	var was := mode
	Lab.choose_mode(id)   # (another mode than the one being played: this alone restarts the scene into it)
	if was < 0:
		Transition.go(GAME)
	elif was == id:
		Transition.reload()


## This mode again, from its start.
static func restart() -> void:
	Fx.clear()
	Transition.reload()


static func to_menu() -> void:
	PlayAlone.place = null
	Transition.go(MENU)


## The Lab's PLAY list says this mode now. True: that is somewhere else, so the scene restarts into it. (Not on the main
## menu. And while a scene runs alone, the mode picked before isn't: the Lab sets that again whenever it fills itself in.)
static func picked(id: int) -> bool:
	if mode < 0 or id == mode or (PlayAlone.place != null and id == PlayAlone.picked):
		return false
	PlayAlone.place = null
	SceneLoader.warm_mode(id)   # (its place starts reading on a thread now, during the fade)
	return true
