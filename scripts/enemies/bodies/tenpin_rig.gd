@tool
class_name TenpinRig
extends Node3D
## Moves a Tenpin: a bowling pin has no legs, so it walks as a bottle does: over one edge of its foot, down, over the other edge. All of them on the same beat (MarchMover
## keeps it). It leans back on its heel with its mouth dropped open, and falls on you with its head.

const FOOT := 0.20           ## how far its edge is from its middle (metres): it turns over that
const FAT := [[0.60, 0.395], [1.65, 0.215]]   ## how wide it is further up [how high, how wide]: lying, it lies on that
const BACK := 0.40           ## how far it leans back (radians)
const FALLS := 0.80          ## how far over it goes with its blow (radians)
const JAW := 1.30            ## how far its mouth drops open (radians)

@export_group("Pose")
## How far its mouth hangs open.
@export_range(0.0, 1.0) var open := 0.0
## Leaning back on its heel, about to strike.
@export_range(0.0, 1.0) var rear := 0.0
## Fallen forward, its head on you.
@export_range(0.0, 1.0) var butt := 0.0
## It lies on its back.
@export_range(0.0, 1.0) var down := 0.0
## It staggers round on its edge as a pin does that may still fall.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("Marching")
## How far it tips over its edge with each step, in degrees. More = it waddles, less = it slides along.
@export_range(0.0, 45.0, 0.5) var tips := 15.0
## How far it swings round with each step, in degrees.
@export_range(0.0, 60.0, 0.5) var swings := 17.0
## How high it hops with each step, in metres.
@export_range(0.0, 1.0, 0.01) var hops := 0.15
## The sound of a step.
@export var stomp: SoundDef
## How many of them you hear with each step. More = a heavier march, 0 = none.
@export_range(0, 10) var stomps_heard := 3
## You hear them march from this far, in metres.
@export_range(1.0, 100.0, 1.0) var stomps_from := 40.0
@export_group("Dead, it rolls")
## The sound of it hitting a floor or a wall.
@export var clack: SoundDef
## Shot, it breaks at the neck and its head flies off this fast, in metres per second. 0 = the neck only gives way.
@export_range(0.0, 30.0, 0.5) var snaps_off := 8.0
## The shards of bone that fly off it when it's killed.
@export var splinters: SparkLook
## The marrow that comes out with them, in lumps.
@export var marrow: SparkLook
## How many small chips fly off it when, dead, it hits a floor or a wall hard; fewer from a softer hit. 0 = none.
@export_range(0, 60) var chips := 7

static var _stomps_at := -1      # the step that was heard last, and how many of them
static var _stomps := 0
static var _clacks := 0.0        # how many clacks may be heard now, and since when that is
static var _clacks_at := 0.0

var _f: Fighter
var _t := 0.0
var _going := 0.0            # how much it marches: 0 = it stands, 0.5 = on the spot, 1 = flat out
var _lies := 0.0
var _was := Vector3.INF
var _speed := 0.0
var _step := 0.0

@onready var belly: MeshInstance3D = $Belly
@onready var jaw: MeshInstance3D = $Belly/Jaw
@onready var head: MeshInstance3D = $Belly/Head


func lab_needs() -> Dictionary:
	return {"stomps_from": {"stomps_heard": [LabKnobs.SOME]}}


func _ready() -> void:
	_t = randf() * 10.0
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	process_physics_priority = 1   # (after its fighter moved)
	_f = Fighter.over(self)
	scale = Vector3.ONE * randf_range(0.95, 1.05)
	for m: MeshInstance3D in [belly, jaw, head]:
		m.set_instance_shader_parameter(&"shift", _t)   # (no two look quite the same)
	if _f != null:
		_f.died.connect(_dies)


func _process(delta: float) -> void:
	pose_now(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	pose_now(delta)


## Puts all of it where it is now.
func pose_now(delta: float) -> void:
	_t += delta
	_measure(delta)
	var free := clampf(1.0 - rear - butt - _lies - stagger, 0.0, 1.0)
	var side := 1.0 if posmod(floori(_step), 2) == 0 else -1.0
	var on := fposmod(_step, 1.0)   # (0 and 1 = it comes down)
	var k := _going * free
	_lies = down if down > _lies or Engine.is_editor_hint() else move_toward(_lies, down, delta * 4.0)
	var yaw := side * deg_to_rad(swings) * k * -cos(on * PI)
	var tip := side * deg_to_rad(tips) * k * sin(on * PI)
	var pitch := -0.10 * k + BACK * rear - FALLS * butt + PI * 0.5 * _lies + 0.03 * sin(_t * 1.6) * (1.0 - _going) * free
	var reel := Vector3(sin(_t * 15.0), 0.0, cos(_t * 15.0)) * 0.34 * stagger   # (round and round on its edge)
	var rock := 0.35 * _lies * sin(_t * 5.0) * down   # (on its back it rocks from side to side)
	var turns := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(pitch + reel.x, 0.0, reel.z)) * Basis(Vector3.UP, rock) * Basis(Vector3.BACK, tip)
	var landed := exp(-on * 7.0) * k   # (just come down)
	var hop := hops * k * sin(on * PI)
	belly.transform = Transform3D(turns, _on_its_edge(turns) + Vector3.UP * hop)
	var gape := clampf(open + 0.12 * k * landed + 0.35 * _lies + 0.05 * (1.0 - _going) * free * absf(sin(_t * 1.6)), 0.0, 1.0)
	jaw.rotation.x = -JAW * gape
	head.rotation = Vector3(-0.10 * rear + 0.34 * butt, 0.0, -tip * 0.35)


# Where its middle is, standing on the edge it's tipped over: that edge stays where it is on the floor, and nothing of it goes through the floor.
func _on_its_edge(turns: Basis) -> Vector3:
	var up := turns.y
	var over := Vector3(up.x, 0.0, up.z)
	var tilt := over.length()
	if tilt < 0.001:
		return Vector3.ZERO
	var edge := over / tilt * FOOT * minf(tilt / 0.06, 1.0)
	var low := -edge.length() * tilt
	for e: Array in FAT:
		low = minf(low, up.y * float(e[0]) - float(e[1]) * tilt)
	return Vector3(edge.x * (1.0 - absf(up.y)), -low, edge.z * (1.0 - absf(up.y)))


# How fast it goes and where in its step it is.
func _measure(delta: float) -> void:
	if delta <= 0.0:
		return
	if _f == null:   # (alone: it marches on the spot, in the editor it stands)
		_going = 0.0
		return
	var at := _f.global_position
	var v := (at - _was) / delta if _was != Vector3.INF else Vector3.ZERO
	_was = at
	v.y = 0.0
	_speed = lerpf(_speed, minf(v.length(), 30.0), 1.0 - exp(-6.0 * delta))
	var march := _f.mover as MarchMover
	var fights := _f.situation == &"fight" or _f.situation == &"move"
	var want := 0.0 if _f.in_air() or not fights else clampf(_speed / maxf(_f.def.walk_speed, 0.1), 0.5, 1.15)
	_going = lerpf(_going, want, 1.0 - exp(-10.0 * delta))
	var before := floori(_step)
	_step = march.steps() if march != null else _step + delta * 2.5
	if floori(_step) != before and _going > 0.3 and rear + butt + _lies < 0.2:
		_comes_down()


# A step of it, heard: the first few of them, and only once a beat.
func _comes_down() -> void:
	if floori(_step) != _stomps_at:
		_stomps_at = floori(_step)
		_stomps = 0
	if _stomps >= stomps_heard or not _near(global_position, stomps_from):
		return
	_stomps += 1
	Sfx.play_def(stomp, global_position, 0.75, _f.voice * randf_range(0.94, 1.06))


# How it's killed says how it falls: a shot breaks it at the neck, an explosion tears it apart; cut or knocked over it's one stiff piece.
func _dies() -> void:
	var hit := _f.death.last
	if hit == null or hit.cut != null or hit.throws != Vector3.ZERO:
		($Belly/Head/Part/CollisionShape3D as CollisionShape3D).shape = null
	if hit != null:
		var way := hit.throws if hit.throws != Vector3.ZERO else hit.from_dir
		for look: SparkLook in [splinters, marrow]:
			if look != null:
				Fx.spray(look, hit.at, (way.normalized() + Vector3.UP * 0.4).normalized(), [])
	if hit == null or (hit.throws == Vector3.ZERO and not hit.has("explosive")):   # (it falls where it is: only one that's thrown knocks others over)
		_f.death.speed = _f.death.speed.limit_length(3.0)
	Fx.world().add_child(TenpinRolls.new(self, _f))


## A clack of bone at `at`, if there haven't been too many.
static func clacks(sound: SoundDef, at: Vector3, loud: float, pitch: float) -> void:
	var now := Fx.now()
	_clacks = minf(_clacks + (now - _clacks_at) * 24.0, 6.0)
	_clacks_at = now
	if _clacks < 1.0 or not _near(at, 50.0):
		return
	_clacks -= 1.0
	Sfx.play_def(sound, at, loud, pitch)


static func _near(at: Vector3, far: float) -> bool:
	var cam := Fx.get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(at) < far * far
