class_name Brood
## What hatches where an enemy's shot lands (ShotDef "Hatching"): the young come out, know where you are, and belong to
## the one that threw them. They go when its fight ends, and never count as enemies you still have to beat.

const GROUP := "projectiles_left"   ## (Volley.clear_all takes them away with the rest of what it fired)

static var _scenes := {}   # path -> PackedScene


## `def`'s young hatch at `at` (`normal`: away from what it landed on). Returns them.
static func hatch(def: ShotDef, mother: Fighter, at: Vector3, normal: Vector3, parent: Node) -> Array[Fighter]:
	var out: Array[Fighter] = []
	if def.hatches == "" or def.hatch_count <= 0 or not is_instance_valid(mother) or mother.health.is_dead:
		return out
	var many := mini(def.hatch_count, def.hatch_most - alive_of(mother).size())
	if many <= 0:
		return out
	var scene := scene_of(def.hatches)
	if scene == null:
		return out
	var up := normal if normal.length() > 0.5 else Vector3.UP
	var turn := randf() * TAU
	for i in many:
		var f := scene.instantiate() as Fighter
		if f == null:
			return out
		f.mother = mother
		f.set_meta(&"from", mother)
		parent.add_child(f)
		f.add_to_group(GROUP)
		var out_way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * i / many)
		f.place_at(at + up * 0.5 + out_way * 0.25)
		f.look_at(f.global_position + out_way)
		f.velocity = out_way * randf_range(4.0, 7.0) + up * 2.0 + Vector3.UP * randf_range(3.0, 5.0)
		if def.hatch_dies_with_it:
			mother.died.connect(f.dies_with_mother)
		f.notice_if_idle.call_deferred()
		out.append(f)
	return out


## The young of `mother` still alive.
static func alive_of(mother: Fighter) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for f in Fighters.all():
		if f.mother == mother and not f.health.is_dead:
			out.append(f)
	return out


static func scene_of(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = BackgroundReader.here(path) as PackedScene
	return _scenes[path]
