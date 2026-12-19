class_name RageArcade
extends Node

# HOSTED MODE: the rage tower inside another game's arcade cabinet (EXPERILAB's ArcadeCabinet). The cabinet runs
# scenes/rage_arcade.tscn in its own screen (a SubViewport); this node stands between the two, so neither has to
# know the other. The normal game never uses it: scenes/rage.tscn runs on its own there (RageManager.host == null).
#
# What the cabinet expects, and what this does:
#   wallet      set before we enter the tree. The tower has no money; only `read_only` matters: a machine nobody
#               plays. Idle = the main menu on show, NOTHING written to the save.
#   closed      said when the player leaves from the main menu (Esc or "Leave game").
#   paused tree the cabinet pauses its world while you play. So we run ALWAYS, never touch get_tree().paused, and
#               turn 2D physics back on ourselves (a paused tree stops it, and the knight would hang in the air).
#   1280x720    the cabinet draws at that size; the tower is made for 640x360 with sharp pixels, so it sets its own
#               screen's size and filter.
# It opens on the MAIN MENU (rage_menu.gd); the tower's "Main menu" (or Esc) saves the climb and comes back to it.
# Our pause menu freezes only the tower; Restart rebuilds only the tower.
#
# tools/export_to_experilab.gd makes the copy EXPERILAB runs. In it `Juice` becomes RageArcade.juice, and the other
# autoloads (never reached in hosted mode) become RageArcade.absent.

signal closed

const CANVAS := Vector2i(640, 360)
const BACKDROP_SETTING := "game/backdrop/pixel_scale"
const JUICE := preload("res://prototypes/tower/scripts/juice.gd")
# A host has none of our audio buses, so what they add (default_bus_layout.tres) goes on the sounds themselves.
const SFX_BUS_DB := 14.04
const MUSIC_BUS_DB := 2.08
const SONG_FADE := 0.7          # music.gd SWITCH_TIME
const SONG_DB := -16.0          # music.gd NORMAL_VOLUME
const MENU_SONG := preload("res://prototypes/tower/assets/music/bouncyrunner-halloween-retro-gaming-music-no-copyright-401542.mp3")
const TOWER_SONG := preload("res://prototypes/tower/assets/music/time_for_adventure.mp3")

# The cabinet turns every game down to its own sound setting (0.4 = -8 dB by default). This puts it back, so the
# tower sounds as loud there as at home (measured: still about 6 dB under THREE LEMONS' peaks).
@export var louder_db := 8.0

static var juice: Node          # the copy's Juice (see above)
static var absent: Variant      # always null

@export var tower_scene: PackedScene
@export var menu_scene: PackedScene

var wallet: Object = null
var idle := false
var _menu: Control = null
var _tower: Node = null
var _song: AudioStreamPlayer = null
var _song_now: AudioStream = null
var _song_db := 0.0
var _fade: Tween = null
var _left := false


func _enter_tree() -> void:
	idle = wallet != null and bool(wallet.get("read_only"))
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # the knight smooths itself (smooth_visuals)
	RageSave.read_only = idle
	if Engine.has_meta("tl_nosave"):   # the cabinet's automated tests: never read or write a real save
		RageSave.read_only = true
		RageSave.blank = true
	if not ProjectSettings.has_setting(BACKDROP_SETTING):
		ProjectSettings.set_setting(BACKDROP_SETTING, 1)   # in memory only: the cheap low-resolution backdrop
	var screen := get_viewport() as SubViewport
	if screen != null:
		screen.size_2d_override = CANVAS
		screen.size_2d_override_stretch = true
		screen.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	get_tree().node_added.connect(_on_node_added)


func _ready() -> void:
	juice = JUICE.new()
	add_child(juice)
	if not idle:
		_song = AudioStreamPlayer.new()
		_song.volume_db = SONG_DB
		add_child(_song)
	_open_menu()


func _exit_tree() -> void:
	# The tower (our child) has already left and saved.
	get_tree().node_added.disconnect(_on_node_added)
	if not idle:
		PhysicsServer2D.set_active(not get_tree().paused)   # back to what the host's own pause says
	RageSave.read_only = false
	RageSave.blank = false


func _notification(what: int) -> void:
	# The cabinet says this to its game when the player is pulled away mid-game.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(_tower):
		_tower.notification(NOTIFICATION_WM_CLOSE_REQUEST)


# --- what the tower asks of its host ---------------------------------------------------------

# The tower's pause: stops its scripts AND the 2D physics step, and leaves every body exactly where it is.
func hold(on: bool) -> void:
	_tower.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	PhysicsServer2D.set_active(not on)


# Restart: a new tower in place of the old one, the host's scene untouched.
func rebuild() -> void:
	if _left or not is_instance_valid(_tower):
		return
	var old := _tower
	remove_child(old)
	old.queue_free()
	_build()
	PhysicsServer2D.set_active(true)


# The tower's way out: back to the main menu (the tower has saved the climb). Called deferred: the button or key that
# asked for it is still being handled inside the tower.
func to_menu() -> void:
	if _left or not is_instance_valid(_tower):
		return
	remove_child(_tower)
	_tower.queue_free()
	_tower = null
	_open_menu()


func leave() -> void:
	if _left or idle:
		return
	_left = true
	closed.emit()


func _open_menu() -> void:
	juice.home = self
	_menu = menu_scene.instantiate()
	add_child(_menu)
	_menu.connect("play_pressed", _play, CONNECT_DEFERRED)
	_menu.connect("leave_pressed", leave)
	if idle:
		for c in _menu.get_children():
			if c.process_mode == Node.PROCESS_MODE_ALWAYS:
				c.process_mode = Node.PROCESS_MODE_INHERIT   # the cabinet switches a far-off machine off: all of it
	_sing(MENU_SONG)


func _play() -> void:
	if _left or idle or _menu == null:
		return
	remove_child(_menu)
	_menu.queue_free()
	_menu = null
	_build()
	PhysicsServer2D.set_active(true)


# The tower says which of its two songs fits (RageManager.SPOOKY_FROM). The spooky one is the menu's.
func set_scary(on: bool) -> void:
	_sing(MENU_SONG if on else TOWER_SONG)


# One player: the old song sinks, the new one swells. The same song just plays on.
func _sing(song: AudioStream) -> void:
	if _song == null or song == _song_now:
		return
	_song_now = song
	if not _song.playing:
		_start_song(song)
		return
	if _fade != null and _fade.is_running():
		_fade.kill()
	else:
		_song_db = _song.volume_db
	_fade = create_tween()
	_fade.tween_property(_song, "volume_db", _song_db - 24.0, SONG_FADE)
	_fade.tween_callback(_start_song.bind(song))
	_fade.tween_property(_song, "volume_db", _song_db, SONG_FADE)


func _start_song(song: AudioStream) -> void:
	(song as AudioStreamMP3).loop = true
	_song.stream = song
	_song.play()


func _build() -> void:
	_tower = tower_scene.instantiate()
	_tower.set("host", self)
	add_child(_tower)
	for b: CollisionObject2D in _tower.find_children("*", "CollisionObject2D", true, false):
		b.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE   # hold() must not take bodies out of the world


func _on_node_added(n: Node) -> void:
	if not is_ancestor_of(n):
		return
	if n is AudioStreamPlayer:
		if n == _song:
			_song.volume_db += _bus_db(&"Music", MUSIC_BUS_DB)
		else:
			(n as AudioStreamPlayer).volume_db += _bus_db(&"SFX", SFX_BUS_DB)
	elif n is SubViewport:   # the backdrop: drawn only when the cabinet's screen is
		(n as SubViewport).render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE


func _bus_db(bus: StringName, gain: float) -> float:
	return 0.0 if AudioServer.get_bus_index(bus) >= 0 else gain + louder_db
