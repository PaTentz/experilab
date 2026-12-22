@tool
class_name WayThrough
extends LevelZone
## A way into another place without a door: a hole you fall into, a shaft you're lifted up (docs/zones.md). Go into
## its box and you come out of the WayThrough called `out_of` over there, moving the way that one throws you.
## Both ends are one of these, so you can go back the way you came.

const ARENA_DEFAULT := "beast"   ## the Pit's fight when you didn't come from one

@export_group("Placed")
## The place it leads to: its key ("throat"). Empty = the fight you came from.
@export var to := "":
	set(v):
		to = v
		update_configuration_warnings()
## The node name of the WayThrough you come out of there.
@export var out_of := "":
	set(v):
		out_of = v
		update_configuration_warnings()
## How fast you come out of this one, and which way (its own space), m/s.
@export var throws := Vector3(0, 10, 0)
## The skin over it (TornSkin): torn while you come out, then it grows shut behind you. Empty = none.
@export var skin: NodePath
@export_group("")

var _not_yet: Array[Player] = []   # (they came out here: it takes them again once they've left it)
var _holding: Player
var _hold_for := 0   ## physics ticks it holds them at least (a new place: the Lab puts your jump on you a moment later, the throw goes by it)
var _shut := false


func zone_color() -> Color:
	return Color(0.9, 0.2, 0.2)


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if to != "" and Portal.mode_named(to) == null:
		out.append("There's no place called \"%s\": To is a mode's key (the files in resources/modes), or empty for the fight you came from." % to)
	if out_of == "":
		out.append("You'd come out at that place's start: write in Out Of the name of the WayThrough you come out of there.")
	return out


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	var s := _skin()
	if s != null:
		s.opened.connect(_warm)
	else:
		_warm.call_deferred()


func _skin() -> TornSkin:
	return get_node_or_null(skin) as TornSkin if not skin.is_empty() else null


## The mode it leads to.
func leads_to() -> int:
	if to != "":
		return Modes.id_for_key(to)
	var m := Modes.get_mode(Progress.fight_left)
	return m.id if m != null and m.is_kit() else Modes.id_for_key(ARENA_DEFAULT)


# (the other place is read while you're still on your way)
func _warm() -> void:
	if DisplayServer.get_name() != "headless":
		Run.warm_mode(leads_to())


func _on_enter(p: Player) -> void:
	if p != Players.local() or _not_yet.has(p) or Run.current == null:
		return
	Run.current.go_through(self)


func _on_leave(p: Player) -> void:
	_not_yet.erase(p)


## Someone came through: out of here with them.
func bring_out(p: Player) -> void:
	_not_yet.append(p)
	p.global_position = global_position + Vector3.UP * size.y * 0.4
	p.rotation.y = global_basis.get_euler().y
	p.velocity = p.fit_throw(global_basis * throws)   # (as high as it was built to, whatever your jump is)
	p.reset_physics_interpolation()
	_holding = p
	_hold_for = 5
	var s := _skin()
	if s != null and not s.open:
		s.tear(true)
		_shut = true


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint():
		return
	if _holding != null:
		if not is_instance_valid(_holding):
			_holding = null
		elif _hold_for > 0 or Transition.phase == Transition.Phase.OUT or Transition.phase == Transition.Phase.WAIT:   # (the screen's still black: wait, or you miss it)
			_holding.global_position = global_position + Vector3.UP * size.y * 0.4
			_holding.velocity = _holding.fit_throw(global_basis * throws)
			_hold_for -= 1
		else:
			_holding = null
	if _shut and _holding == null:
		var s := _skin()
		var p := Players.local()
		if s == null or p == null or absf(p.global_position.y - s.global_position.y) > 3.0 and signf(p.global_position.y - s.global_position.y) != signf(global_position.y - s.global_position.y):
			_shut = false
			if s != null:
				s.heal()
