class_name PotluckRag
extends Node
## The empty sack of a dead Potluck: the air goes out of it, it falls in on itself and lies flat; flying it hangs limp and flutters, and it jerks up when you hit it.
## The last hit leaves only scraps of cloth. It hangs on the dead body (DeadBody), and goes with it.

const EMPTIES := 9.0     # how soon the fat is out of it
const FALLS := 60.0      # how hard what still stands of it is pulled down (or up, as long as it flies)
const SLOWS := 9.0       # ...and how soon that stops swinging
const HANGS := 0.75      # so much of it hangs down while it flies: 1 = as long as it was, 0 = flat
const TRAILS := 0.055    # how far its top trails behind, for each m/s it flies
const FLOPS := 0.9       # its top falls over to one side this far as it goes down (metres)

var _dead: DeadBody
var _sack: MeshInstance3D
var _fat := 0.0          # how much of the fat sack is left of it
var _thin := 0.0         # ...and of the empty one that still stands
var _goes := 0.0
var _flaps := 0.0
var _side := Vector3.RIGHT   # it falls over that way (its own space)
var _hits := 0.0
var _scraps := 0
var _rules := {}
var _holes := PackedFloat32Array()
var _at := Vector3.ZERO


## Looks after the sack `f` leaves; `fat` = how fat it was, `holes` = where it's torn.
static func watch(rig: PotluckRig, f: Fighter, fat: float, holes: PackedFloat32Array) -> void:
	var n := PotluckRag.new()
	n.name = "Rag"
	n._fat = fat
	n._thin = 1.0 - fat
	n._side = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	n._holes = holes
	n._scraps = rig.scraps
	n._rules = rig.thing_rules()
	n._find(f)


# (Its body is made a moment after it died: once the slow motion of a dash slash is over, too.)
func _find(f: Fighter) -> void:
	var id := f.get_instance_id()
	var tree := f.get_tree()
	while is_instance_valid(f):
		for d: DeadBody in DeadBodies.all:
			if d.was_alive == id:
				_dead = d
				_sack = d.first.skins[0]
				_level(d.first)
				d.add_child(self)
				_put()
				_sack.set_instance_shader_parameter(&"holes_a", Vector4(_holes[0], _holes[1], _holes[2], _holes[3]))
				_sack.set_instance_shader_parameter(&"holes_b", Vector4(_holes[4], _holes[5], _holes[6], _holes[7]))
				return
		await tree.process_frame
	queue_free()   # (never a bare free(): an exe does not know it, and then none of this script works there)


# (Cloth floats down flat: it doesn't tip over like a board.)
func _level(p: DeadPiece) -> void:
	p.global_basis = Basis(Vector3.UP, p.global_rotation.y)
	p.angular_velocity = Vector3(0.0, p.angular_velocity.y, 0.0)
	p.axis_lock_angular_x = true
	p.axis_lock_angular_z = true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_sack) or not is_instance_valid(_dead.first):
		return
	var p := _dead.first
	_at = p.middle()
	if _dead.hits > _hits:
		_hits = _dead.hits
		_goes += 6.5
		_flaps = 0.14
	var fast := p.linear_velocity.length()
	var flies := p.get_contact_count() == 0 and fast > 3.0
	var goes_out := _fat * (1.0 - exp(-EMPTIES * delta))   # (what isn't fat any more hangs)
	_fat -= goes_out
	_thin += goes_out
	_goes += (((HANGS if flies else 0.0) - _thin) * FALLS - _goes * SLOWS) * delta
	_thin = clampf(_thin + _goes * delta, 0.0, 1.0 - _fat)
	_flaps = move_toward(_flaps, clampf((fast - 2.0) * 0.012, 0.0, 0.14) if flies else 0.0, delta * 0.4)
	_put()


func _put() -> void:
	_sack.set("blend_shapes/fat", _fat)
	_sack.set("blend_shapes/thin", _thin)
	_sack.set_instance_shader_parameter(&"cloth", Vector3(_fat, _flaps, 0.0))
	var trails := (_dead.first.global_basis.inverse() * _dead.first.linear_velocity * -TRAILS).limit_length(0.9)
	var over := _side * FLOPS * (1.0 - _fat) * (1.0 - _thin) + trails
	_sack.set_instance_shader_parameter(&"sway", Vector3(over.x, 0.0, over.z))


func _exit_tree() -> void:
	if _dead == null or _dead.hits < _dead.look.hits_to_burst - 0.001:
		return
	for i in _scraps:
		var way := Vector3(randfn(0.0, 0.8), randf_range(0.6, 1.8), randfn(0.0, 0.8))
		PotluckThings.throw.call_deferred(PotluckThings.SCRAP, _at + way * 0.25, way * 5.0, _rules)
