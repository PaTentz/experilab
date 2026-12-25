class_name CutBullet
extends PlayerPart
## A bullet of yours, cut in two by your own blade: shoot, and cut while the shot's line still hangs in front of you (or cut
## and shoot at once). It comes apart on the blade, and both halves fly where you look, each as good as a shot; who they
## kill falls apart along your cut. For two weapons at once (Arsenal.two_weapons).
## What two weapons do together is always a file like this one: it listens to both, and neither weapon knows of it
## (docs/weapons.md, "What two weapons do together").

const HALF := &"half"            ## what a half's hits are called (GunShot.id)
const MEETS := 0.75              ## metres out of the barrel, along the line: where the blade meets the bullet
const APART := 0.24              ## metres between that and where each half is first seen, on its side of the cut (beside the arc your blade leaves, not under it)
const BLADE_STAYS := 0.08        ## seconds a cut still catches a bullet after the blade went through (both clicked at once)

signal split                     ## a bullet just came apart

## Cutting your own bullet with your blade splits it in two, while you hold a gun and a blade at once. Off: a cut does nothing to it.
@export var on := true
## How long the shot's line hangs in the air for you to cut it, in seconds. More = you can take your time; less = the cut has to come right after the shot.
@export_range(0.05, 1.5, 0.01) var hang_time := 0.3
## What each half does, next to the whole bullet: 1 = both hit as hard as the shot itself did, 0.5 = the two together do as much as one shot.
@export_range(0.0, 3.0, 0.05) var half_damage := 1.0
## How long the second half waits after the first, in seconds: you feel two hits instead of one. 0 = both at once.
@export_range(0.0, 0.3, 0.01) var second_waits := 0.06
## How far the two fly apart, in degrees. 0 = both go exactly where you aim. More = they spread to the two sides of your cut.
@export_range(0.0, 20.0, 0.25) var fly_apart := 0.0
## How long the game freezes as the blade meets the bullet, in seconds. 0 = not at all.
@export_range(0.0, 0.2, 0.005) var cut_freeze := 0.045
## How hard the screen shakes then.
@export_range(0.0, 1.0, 0.05) var cut_shake := 0.3
## How big the flash and the sparks are where they meet. 0 = none.
@export_range(0.0, 4.0, 0.1) var cut_flash := 0.9

@export_group("How it looks")
## How thick the line hanging in the air is: 1 = 3.5 cm. 0 = you don't see it (you can still cut it).
@export_range(0.0, 10.0, 0.25) var line_width := 1.5
## How thick a half is, next to the shot it came from.
@export_range(0.1, 2.0, 0.05) var half_width := 0.4
## How long a half is, in metres.
@export_range(0.5, 20.0, 0.5) var half_length := 4.0
## How fast you see the halves fly, in metres per second. They hit at once whatever you set, like every bullet.
@export_range(20.0, 600.0, 10.0) var half_speed := 160.0
## How long the thin line each half leaves stays in the air, in seconds: you see the one line become two. 0 = none.
@export_range(0.0, 1.0, 0.01) var half_trail := 0.16

var _hanging: Array[Dictionary] = []   # your shots that can be cut: {shot, left, lines}
var _halves: Array[Dictionary] = []    # on their way out: {shot, slot, side, wait}
var _mine := false                     # (a half leaves: not a shot to be cut again)
var _felt := 0                         # the slash that gave its flash, shake and freeze: once a slash, however many bullets it cuts


func _init() -> void:
	lab_section = "Cut bullet"
	lab_tab = "Weapons"


func lab_needs() -> Dictionary:
	var out := {"on": {"Switching/two_weapons": [true]}}
	for p: String in ["hang_time", "half_damage", "second_waits", "fly_apart", "cut_freeze", "cut_shake", "cut_flash", "line_width", "half_width", "half_length", "half_speed", "half_trail"]:
		out[p] = {"on": [true], "Switching/two_weapons": [true]}
	return out


func setup() -> void:
	player.gun.shot.connect(_on_shot)
	player.arsenal.swapped.connect(func(_slot: int) -> void: _forget())
	split.connect(func() -> void: player.did.emit(&"bullet_cut"))   # (what your two weapons did together: your state hears it, and the style meter can)


func _physics_process(delta: float) -> void:
	for h: Dictionary in _halves.duplicate():
		h.wait -= delta
		if h.wait <= 0.0:
			_halves.erase(h)
			_let_go(h)
	for s: Dictionary in _hanging.duplicate():
		s.left -= delta
		if s.left <= 0.0:
			_hanging.erase(s)
	if not _hanging.is_empty() and _blade_cuts():
		var all := _hanging
		_hanging = []
		for s in all:
			_split(s)
		var slash := player.sword.swing.get_instance_id()
		if slash != _felt:
			_felt = slash
			_feel()


## A bullet left your gun: its line hangs there. (A shot of many pellets: one shot, many lines.)
func _on_shot(_from: Vector3, to: Vector3, _hit_target: bool, _hit_world: bool) -> void:
	var gun := player.gun
	if _mine or not on or not player.arsenal.paired() or gun.last_shot == null:
		return
	if _hanging.is_empty() or _hanging[-1].shot != gun.last_shot:
		_hanging.append({shot = gun.last_shot, left = hang_time, lines = []})
	if line_width > 0.0:
		_hanging[-1].lines.append(Fx.tracer(gun.view.muzzle_at(), to, gun.def().streak_now().color, line_width, hang_time))


## Your blade is going through the air in front of you now.
func _blade_cuts() -> bool:
	var s := player.sword.swing
	if not player.sword.in_hand() or not s.on():
		return false
	if s.held_back():   # (a slash in a dash: drawn back at your hip, or going through with you)
		return s.goes_through()
	return s.time >= s.cuts_from() and s.time <= s.cuts_till() + BLADE_STAYS


## The one line becomes two.
func _split(hanging: Dictionary) -> void:
	_drop_lines(hanging)
	var shot: GunShot = hanging.shot
	var along := player.sword.hits.blade_cut(_where())
	var slot := player.arsenal.slot_of(player.gun)
	for i in 2:
		var half := shot.half(half_damage, along)
		half.look = _look()
		_halves.append({shot = half, slot = slot, side = 1.0 - 2.0 * i, wait = second_waits * i})
	Telemetry.count("bullets_cut")
	split.emit()


## What you see and feel of it.
func _feel() -> void:
	if cut_flash > 0.0:
		var at := _where()
		Fx.clash(at, player.sword.hits.blade_cut(at).travel, cut_flash, 18, 1.35)   # (its sparks go along with the blade)
	player.camera.add_trauma(cut_shake)
	if cut_freeze > 0.0:
		Fx.hitstop(cut_freeze)


## Your eyes, without the turn the slash itself gives the picture: the halves go where you aim.
func _eye() -> Transform3D:
	return Transform3D(player.camera.aimed, player.camera.global_position)


## Where the blade crosses the line now: a bit out of the barrel, on the way to what you look at.
func _where() -> Vector3:
	var from := player.gun.view.muzzle_at()
	var to := _eye() * Vector3(0.0, 0.0, -12.0)
	return from + (to - from).normalized() * MEETS


## Half a bullet leaves from the blade, where you look now.
func _let_go(h: Dictionary) -> void:
	if player.arsenal.slot_of(player.gun) != h.slot or player.health <= 0.0:   # (that gun is gone from your hand)
		return
	var shot: GunShot = h.shot
	var eye := _eye()
	var out: Vector3 = shot.cut.plane.normal * h.side
	shot.seen_from = _where() + out * APART
	if fly_apart > 0.0:
		eye.basis = eye.basis.rotated(eye.basis.z.cross(out).normalized(), -deg_to_rad(fly_apart) * 0.5)
	_mine = true
	player.gun.let_go(shot, eye)
	_mine = false


## The gun's own bullet, thinner, and one you see fly.
func _look() -> StreakDef:
	var look := player.gun.def().streak_now().duplicate() as StreakDef
	look.width *= half_width
	look.length = half_length
	look.speed = half_speed
	look.back_width = 0.2
	look.trail_time = 0.0
	look.trail_stays = half_trail * 0.4
	look.trail_fade_time = half_trail * 0.6
	look.trail_width = 0.5
	look.trail_strength = 0.9
	return look


func _forget() -> void:
	for s in _hanging:
		_drop_lines(s)
	_hanging.clear()
	_halves.clear()


func _drop_lines(hanging: Dictionary) -> void:
	for line: Variant in hanging.lines:   # (gone by itself, or none was made)
		if is_instance_valid(line):
			(line as Node).queue_free()
