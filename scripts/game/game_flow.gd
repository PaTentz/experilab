class_name GameFlow
extends RefCounted
## What starts and changes the game: play(mode), pick(mode), restart(), to_menu(). Everything that takes you somewhere calls
## these (the main menu, doors, the Lab's PLAY list, the pause menu, the console, the online fights). Each one loads
## scenes/main.tscn anew behind a black screen (Transition); its Run then reads the mode and builds the place.
## Which mode is picked is saved with the Lab's settings (Lab.play_mode): Run reads it as main.tscn starts. When that setting
## changes in a game, its setter restarts the scene by itself (picked). The game itself always opens on the main menu.

const GAME := "res://scenes/main.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

static var mode := -1   ## the mode being played (a Modes id), -1 on the main menu. Run sets it as it starts


static func play(id: int) -> void:
	_close_menus()
	Fx.clear()
	PlayAlone.place = null
	var was := mode
	Lab.choose_mode(id)   # (another mode than the one being played: this alone restarts the scene into it)
	if was < 0:
		Transition.go(GAME)
	elif was == id:
		Transition.reload()


## Chosen by hand, in the Lab's PLAY list or the console: go there. Nothing happens when you are there already.
static func pick(id: int) -> void:
	if id == mode and PlayAlone.place == null:
		Lab.choose_mode(id)
		return
	if Lab.is_open:
		Lab.close()
	if mode < 0:   # (from the main menu: straight into it, as its PLAY goes into VERTIGO)
		Net.leave()   # (still joining a friend: not any more)
		Trip.clear()
		SceneLoader.warm_mode(id)
	play(id)


## This mode again, from its start.
static func restart() -> void:
	_close_menus()
	Fx.clear()
	Transition.reload()


static func to_menu() -> void:
	_close_menus()
	Fx.clear_dead()
	PlayAlone.place = null
	Transition.go(MENU)


## Lab.play_mode is this mode now. True: that is somewhere else, so the Lab restarts the scene into it. (Not on the main
## menu. And while a scene runs alone, the saved pick isn't somewhere else: the Lab sets it again whenever it fills itself in.)
static func picked(id: int) -> bool:
	if mode < 0 or id == mode or (PlayAlone.place != null and id == PlayAlone.picked):
		return false
	PlayAlone.place = null
	SceneLoader.warm_mode(id)   # (its place starts reading on a thread now, during the fade)
	return true


# What you had open doesn't lie over the place you go to, and hold it. (Not the Lab: a restart with it open, to try what you
# just changed, leaves it open. Where you pick a place in it, it closes itself.)
static func _close_menus() -> void:
	Telemetry.close_note()
	Codex.set_open(false)
	if Pause.is_open:
		Pause.show_settings(false)   # (the main menu's Settings lie there alone: this is their Back)
		Pause.set_open(false)
