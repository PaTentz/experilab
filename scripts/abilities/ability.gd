@icon("res://assets/editor_icons/ability.svg")
class_name Ability
extends Node
## One move of yours: the dash, the slam... Each is a node under Abilities in player.tscn. Abilities runs them all inside the
## player's physics step, in the nodes' order; every function below is one point of that step, and a move answers only the ones
## it needs. The hook and the fist are moves too (they act after your step: after_step).
## The order, and how to add a move: abilities.gd, at the top.

## (Online) Something friends should see: their game calls this kind's show_remote with it.
@warning_ignore("unused_signal")
signal net_event(kind: String, args: Array)

## When it may start in the step: EARLY = before ledge grabs (the slam), LATE = after
## sprinting is decided, right before you move (the dash).
enum Phase { EARLY, LATE }

var id := &""             ## stable: sent online and written in recordings. Never reuse one.
var lab_section := ""     ## its section in the Lab
var lab_tab := "Movement"   ## the Lab tab that section sits in
var lab_fight := true      ## (Lab) changing its knobs changes the fight
var phase := Phase.LATE
var player: Player   ## (Abilities sets it, before setup)


## Its start: the player, its parts and the other moves can be asked and listened to from here on (in _ready they can't yet).
func setup() -> void:
	pass


## Doing it right now.
func active() -> bool:
	return false


## While true, other moves can't start (default: while it's going on).
func blocks_others() -> bool:
	return active()


## Every step, first: timers and recharges.
func tick(_delta: float, _on_floor: bool) -> void:
	pass


## Every drawn frame (looks only: flashes that fade).
func frame(_delta: float) -> void:
	pass


## At its phase: start if its key was pressed and it's allowed.
func try_start(_on_floor: bool, _hvel: Vector3, _wish: Vector3) -> void:
	pass


## While true, it moves you instead of running and air control (the player calls drive).
func drives() -> bool:
	return false


## Your flat velocity this step while it drives.
func drive(_delta: float, hvel: Vector3, _wish: Vector3) -> Vector3:
	return hvel


## While true, in the air it sets your fall instead of air control and wall-runs (fall).
func holds_fall() -> bool:
	return false


func fall(_delta: float, hvel: Vector3) -> Vector3:
	return hvel


## Right before ordinary moving (each step it isn't taken over): keys that change your
## body (the slide key), looking around (walls...). Returns your flat velocity (changed or not).
func before_move(_on_floor: bool, hvel: Vector3) -> Vector3:
	return hvel


## On the ground, instead of running: your new flat velocity, or null to leave it be.
func ground(_delta: float, _hvel: Vector3, _wish: Vector3) -> Variant:
	return null


## In the air, instead of air control: your new flat velocity, or null to leave it be.
func air(_delta: float, _hvel: Vector3, _wish: Vector3) -> Variant:
	return null


## A jump press it answers with its own jump (after the ground jump; the nodes' order decides
## between moves: the wall kick, then the saved jump, then the double jump): set the upward
## speed, call player.jump_done(), and return your new flat velocity. null = not this one.
func jump(_hvel: Vector3, _wish: Vector3) -> Variant:
	return null


## You jumped off the ground (or within coyote time). Returns your flat velocity.
func jumped_off_ground(hvel: Vector3) -> Vector3:
	return hvel


## Your air jumps come back (an updraft, the rope).
func refill_air() -> void:
	pass


## While true it runs your whole step itself (step), instead of everything else: the player
## skips moving, jumping and starting other moves (a ledge climb).
func owns_step() -> bool:
	return false


func step(_delta: float) -> void:
	pass


## While true nothing can hurt you (checked before any dodge: no dodge fires).
func untouchable() -> bool:
	return false


## While true: no air jumps, and a rising jump can't be cut short.
func stops_jumps() -> bool:
	return false


## After your whole step, once you've moved (the player calls it last in its physics tick): what
## acts on where you ended up (the punch's sweep, the hook flying out and catching). Skipped
## while your hands are off (staggered, crawling, controls locked: Player.sync_hands).
func after_step(_delta: float) -> void:
	pass


## You just landed (fall = how fast you came down).
func landed(_fall: float) -> void:
	pass


## A hit is about to land: true = it misses you (a dodge). Read the hit's flags (HitInfo:
## can_dodge), never who threw it.
func evades(_hit: HitInfo) -> bool:
	return false


## You're thrown (Player.launch), or another move starts: it makes way if it has to. Most go on as they were (the table in
## abilities.gd).
func give_way() -> void:
	pass


## You're knocked out of it (staggered, down, hands off for the 3-2-1): it's over, and doesn't pick up again later. If it says
## nothing of its own here, it does what it does to make way.
func stop() -> void:
	give_way()


## Your PlayerState flags while it's doing its thing (PlayerState.DASHING...; 0: none). The state
## asks every move, so a new move only says its own here (its bit is in PlayerState: saved files
## use the numbers).
func state_flags() -> int:
	return 0


## What friends' copies of you show of it online (RemotePlayer.F_DASH...; 0: nothing). Net asks
## every move.
func net_flags() -> int:
	return 0


## Its charges on the HUD panel: [have (a fraction fills a pip), most]; [] = none shown.
func charges_readout() -> Array:
	return []


## It draws something of its own around the crosshair (draw_meter).
func has_meter() -> bool:
	return false


## Draw it: on `cv`, `c` = the crosshair's middle, `outline` = the crosshair's edge colour.
func draw_meter(_hud: Hud, _cv: CanvasItem, _c: Vector2, _outline: Color) -> void:
	pass


## A respawn: as if it never happened (only the slide goes on, if you still hold its key).
func reset() -> void:
	stop()


## Count what the recordings keep of it (Telemetry calls it once, as a run starts).
func bind_telemetry() -> void:
	pass


## (Lab) Its settings that only do something with another one set: {setting: {switch: [values it works with]}}. The Lab
## shows them only then.
func lab_needs() -> Dictionary:
	return {}


## (Lab) A line over its settings, worked out from them ("" = none).
func lab_readout() -> String:
	return ""


## (Online, a friend's screen) Show what net_event said, on their stand-in `r` at `at`.
func show_remote(_kind: String, _args: Array, _r: Node3D, _at: Vector3) -> void:
	pass


## For lab_needs(): every setting of this move only does something with `switch` (one of them) on, but the ones in `except`.
func needs_all(switch: String, except: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {}
	for p: Dictionary in (get_script() as Script).get_script_property_list():
		var setting: String = p["name"]
		if p["usage"] & PROPERTY_USAGE_EDITOR and p["type"] != TYPE_NIL and setting != switch and not except.has(setting):
			out[setting] = {switch: [true]}
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:   # (every class in the chain gets this, whatever _init each one has)
		add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section, set by each one)
