class_name LastAct
extends Node
## Plays how a fighter's next phase begins (LastActDef): it goes limp on its blade, leaps to the wall, cuts once round the whole hall, leaps to
## the middle, and the whole floor (LooseFloor) goes down with you both on it. Then it gets dark, the arena turns into its next place
## (FightArena.turn_into), and the fight goes on there, on that same floor, each of you where you were on it. You can move all the time and
## nothing can hurt you (FightArena.begin_interlude); it can't be hurt either (it's dead to everybody else). Fighter starts it (begins).

enum Is { LIMP, TO_WALL, ROUND, DOWN, FALLING, DARK, LIGHT }

const FROM_CUT := 1.15      ## it runs this far inside its cut (metres): its blade reaches out to it
const ROOM := 4.5           ## it comes down no closer to you than this
const INSIDE := 2.0         ## in the next place you're at least this far from its walls (metres)...
const OVER := 6.0           ## ...and no higher than this over its floor
const FASTEST := 16.0       ## the floor falls no faster than this (metres a second)
const WALLS_LIT := 75.0     ## how far its light reaches as the floor goes down, metres
const WAITS := 2.5          ## you hang on somewhere (a wall, a rope): seconds until it gets dark anyway
const TURNS := 22.0         ## how fast it turns in its leaps, radians a second
const STONE: Array[Color] = [Color(0.11, 0.11, 0.12), Color(0.06, 0.06, 0.07), Color(0.17, 0.17, 0.18)]
const LIT_STONE: Array[Color] = [Color(0.42, 0.45, 0.50), Color(0.26, 0.28, 0.31), Color(0.34, 0.32, 0.31)]   ## (beside its lamp)

var def: LastActDef
var phase: PhaseDef          ## the one that begins with it
var who: Fighter
var floor_: LooseFloor       ## the hall's floor, that goes down
var arena: FightArena
var state := Is.LIMP
var dark := 0.0              ## 0 = you see, 1 = black
var _t := 0.0                # (seconds in this part of it)
var _from := Vector3.ZERO    # (its leap: from here...)
var _to := Vector3.ZERO      # (...to there)
var _at := 0.0               # (the way round it starts from, radians)
var _fell := 0.0             # (it's caught in the air: how fast it falls)
var _falls_for := 0.0        # (seconds you've been falling with the floor)
var _bit := 0.0              # (seconds until its blade throws up sparks again)
var _stone := 0.0            # (...and stones)
var _player: Player
var _plane_was := 0.0
var _lamp: OmniLight3D
var _black: ColorRect
var _lump: Mesh = FloorBreak.lump()


## This phase begins that way, and there's a floor for it: it's on.
static func begins(f: Fighter, p: PhaseDef) -> bool:
	if p.last_act == null or not p.last_act.on or f.arena == null or not is_instance_valid(f.arena) or f.arena.lost or Net.online():
		return false
	var fl := LooseFloor.of(f.arena)
	if fl == null or fl.loose:
		return false
	var a := LastAct.new()
	a.def = p.last_act
	a.phase = p
	a.who = f
	a.floor_ = fl
	a.arena = f.arena
	a.name = "LastAct"
	f.steps_out()
	f.arena.add_child(a)
	return true


func _ready() -> void:
	add_to_group("last_acts")
	arena.begin_interlude(self)
	_player = Players.local()
	if _player != null:
		_plane_was = _player.kill_plane_y
		_player.kill_plane_y = -1.0e6   # (it's a long way down, and it isn't a death)
	Volley.clear_all(get_tree(), arena.all_fighters())
	if def.glow > 0.0:
		_make_lamp()
	BossPose.play(who, &"end_limp", def.limp_for)
	Sfx.play_def(def.limp_sound, who.global_position)
	Fx.hitstop(0.14)
	Fighters.music_check()


func _exit_tree() -> void:
	if _player != null and is_instance_valid(_player) and state != Is.LIGHT:   # (else it's the shaft's)
		_player.kill_plane_y = _plane_was


# Its own light: it walks along the dark wall in it.
func _make_lamp() -> void:
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.80, 0.88, 1.0)
	_lamp.light_energy = 0.0
	_lamp.omni_range = 18.0
	_lamp.light_specular = 0.3   # (no white blob on the wet floor)
	_lamp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	add_child(_lamp)
	_lamp.global_position = who.global_position + Vector3.UP * 1.6
	_lamp.reset_physics_interpolation()


func _light_lamp(delta: float) -> void:
	_lamp.light_energy = move_toward(_lamp.light_energy, def.glow if state != Is.LIMP else 0.0, def.glow * 3.0 * delta)
	_lamp.global_position = who.global_position + Vector3.UP * 1.6
	if floor_.falling:   # (up to the walls: you see them go by)
		_lamp.omni_range = move_toward(_lamp.omni_range, WALLS_LIT, WALLS_LIT * 2.0 * delta)
		_lamp.omni_attenuation = move_toward(_lamp.omni_attenuation, 0.5, 2.0 * delta)
		_lamp.light_specular = move_toward(_lamp.light_specular, 0.04, delta)
		_lamp.global_position.y += 5.0 * smoothstep(0.0, 0.4, _t if state == Is.FALLING else 1.0)


func _goes(s: Is) -> void:
	state = s
	_t = 0.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(who) or state != Is.LIGHT and not is_instance_valid(floor_):
		queue_free()
		return
	_t += delta
	if state == Is.LIGHT:
		_see_again()
		return
	if _lamp != null:
		_light_lamp(delta)
	_ride(floor_.moves(delta, FASTEST))
	match state:
		Is.LIMP:
			_hang_limp(delta)
		Is.TO_WALL:
			_leap(def.leap_for, 2.5, _along(0.0), delta)
			if _t >= def.leap_for:
				Fx.shake(def.thud * 0.5)
				Sfx.play_def(def.cut_sound, who.global_position)
				_goes(Is.ROUND)
		Is.ROUND:
			_cut_round(delta)
		Is.DOWN:
			_come_down(delta)
		Is.FALLING:
			_fall(delta)
		Is.DARK:
			_get_dark()


# ---------------------------------------------------------------- it cuts the floor out

func _hang_limp(delta: float) -> void:
	var mid := floor_.global_position
	_fell += 40.0 * delta   # (caught in the air: down it comes)
	who.global_position.y = maxf(who.global_position.y - _fell * delta, minf(who.global_position.y, mid.y))
	if _t < def.limp_for:
		return
	var out := (who.global_position - mid) * Vector3(1, 0, 1)
	if out.length() < 1.0:
		out = -who.global_basis.z * Vector3(1, 0, 1)
	_at = atan2(out.x, out.z)
	_from = who.global_position
	_to = _on_ring(0.0)
	BossPose.play(who, &"end_round", 1.0)
	_goes(Is.TO_WALL)


func _cut_round(delta: float) -> void:
	var far := round_at(_t / def.round_for) * TAU
	who.global_position = _on_ring(far)
	who.rotation.y = _along(far)
	floor_.cut(_at, far)
	_grind(delta, far)
	if _t < def.round_for:
		return
	floor_.come_loose(def.drop)
	Sfx.play_def(def.drop_sound, _ear())
	Fx.shake(def.thud)
	_from = who.global_position
	_to = _middle_or_beside_you()
	BossPose.play(who, &"end_down", def.down_for)
	_goes(Is.DOWN)


func _come_down(delta: float) -> void:
	var to := _to - _from
	_leap(def.down_for, 11.0, atan2(-to.x, -to.z), delta)
	if _t < def.down_for:
		return
	who.global_position = _to
	floor_.falls()
	Sfx.play_def(def.break_sound, _ear())
	Fx.shake(def.thud * 1.4)
	_rubble()
	_goes(Is.FALLING)


## How far round it is (0..1) after this share of its time: it starts slow and ends at full speed.
static func round_at(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return lerpf(k * k, k, 0.3)


func _on_ring(far: float) -> Vector3:
	var a := _at + far
	return floor_.global_position + Vector3(sin(a), 0, cos(a)) * (floor_.cut_radius - FROM_CUT)


# Facing along the wall, the wall on its right: that's the arm with the blade.
func _along(far: float) -> float:
	var a := _at + far
	return atan2(-cos(a), sin(a))


func _leap(over: float, height: float, face: float, delta: float) -> void:
	var k := clampf(_t / maxf(over, 0.05), 0.0, 1.0)
	who.global_position = _from.lerp(_to, k) + Vector3.UP * height * 4.0 * k * (1.0 - k)
	who.rotation.y = rotate_toward(who.rotation.y, face, TURNS * delta)


# The floor went down by this much: what's on it or over it goes with it, so you stand, run and jump on it as on any floor. Not you on a rope or
# on the wall of the hall: that stays.
func _ride(by: float) -> void:
	if by <= 0.0:
		return
	if state == Is.FALLING or state == Is.DARK:
		who.global_position.y -= by
	if _player == null or _player.grapple.is_pulling() or _player.wallrun.active():
		return
	var off := _player.global_position - floor_.top()
	if Vector2(off.x, off.z).length() < floor_.cut_radius and off.y > -by - 0.2:
		_player.global_position.y -= by


func _ear() -> Vector3:
	return _player.global_position if _player != null else floor_.global_position


# The middle of the hall, or beside you if you stand there.
func _middle_or_beside_you() -> Vector3:
	var at := floor_.global_position + Vector3.DOWN * def.drop
	if _player == null:
		return at
	var off := (at - _player.global_position) * Vector3(1, 0, 1)
	if off.length() < ROOM:
		var way := off.normalized() if off.length() > 0.2 else -_player.global_basis.z * Vector3(1, 0, 1)
		at += way.normalized() * (ROOM - off.length())
	return at


# Its blade throws up bits where it cuts, and the hall shakes.
func _grind(delta: float, far: float) -> void:
	if def.rumble > 0.0:
		Fx.shake(def.rumble * 2.2 * delta * lerpf(0.6, 1.4, _t / def.round_for))
	_bit -= delta
	if _bit <= 0.0 and def.sparks != null:
		_bit = 0.03
		var a := _at + far
		var out := Vector3(sin(a), 0, cos(a))
		Fx.spray(def.sparks, floor_.global_position + out * floor_.cut_radius + Vector3.UP * 0.1, Vector3.UP - out * 0.5 - out.cross(Vector3.DOWN) * 0.6, [Color.WHITE])
	_stone -= delta
	if _stone <= 0.0 and def.stones != null:
		_stone = 0.07
		var b := _at + far - 0.04
		Fx.spray(def.stones, floor_.global_position + Vector3(sin(b), 0, cos(b)) * floor_.cut_radius + Vector3.UP * 0.1, Vector3.UP, LIT_STONE if _lamp != null else STONE, 1.0, -1, 1.0, 1.0, -1.0, _lump)


# Out of the cut, where it's nearest to you, and where it came down.
func _rubble() -> void:
	if def.rubble == null:
		return
	var spots: Array[Vector3] = [_to]
	var off := _ear() - floor_.global_position
	var at := atan2(off.x, off.z)
	for i in 5:
		var a := at + (i - 2) * 0.16
		spots.append(floor_.global_position + Vector3(sin(a), 0, cos(a)) * floor_.cut_radius + Vector3.DOWN * def.drop)
	for p in spots:
		Fx.spray(def.rubble, p, Vector3.UP, STONE, 1.0, -1, 1.0, 1.0, -1.0, _lump)


# ---------------------------------------------------------------- down it goes, into the next place

func _fall(delta: float) -> void:
	if _player == null or _player.global_position.y < floor_.global_position.y - def.drop - 0.3:
		_falls_for += delta
	if _falls_for < def.fall_for and _t < def.fall_for + WAITS:
		return
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 0   # (over the world, under the HUD and the win screen)
	add_child(layer)
	layer.add_child(_black)
	_goes(Is.DARK)


func _get_dark() -> void:
	dark = clampf(_t / def.dark_for, 0.0, 1.0)
	_black.color.a = smoothstep(0.0, 1.0, dark)
	if dark >= 1.0:
		_next_place()


# All dark: the next place, and it goes on from there as soon as you see again.
func _next_place() -> void:
	var was := floor_.top()
	var me := _player.global_position - was if _player != null else Vector3.ZERO
	var it := who.global_position - was
	if _lamp != null:
		_lamp.queue_free()
	_goes(Is.LIGHT)
	arena.turn_into(who.phase + 1, true)
	var room := PitRoom.of(arena)
	var mid := room.global_position if room != null else arena.global_position
	var far := (room.shaft if room != null else floor_.cut_radius) - INSIDE
	who.global_position = mid + _in(it, far, 0.05)
	who.reset_physics_interpolation()
	if _player != null:
		_player.global_position = mid + _in(me, far, OVER)
		_player.velocity.y = minf(_player.velocity.y, 0.0)
		_player.reset_physics_interpolation()
		_player.kill_plane_y = _plane_was


# You see again: the fight goes on.
func _see_again() -> void:
	dark = clampf(1.0 - _t / def.light_for, 0.0, 1.0)
	_black.color.a = smoothstep(0.0, 1.0, dark)
	if dark > 0.0:
		return
	arena.end_interlude(self)
	who.comes_back()
	who.enter_phase(phase)
	queue_free()


# Where that is in the next place, no further than `far` from its middle.
static func _in(off: Vector3, far: float, high: float) -> Vector3:
	var flat := Vector2(off.x, off.z).limit_length(far)
	return Vector3(flat.x, clampf(off.y, 0.05, high), flat.y)
