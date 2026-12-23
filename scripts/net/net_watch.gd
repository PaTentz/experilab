class_name NetWatch
extends Node
## Online, a boss only the one who opened his door fights, while the friends who went in with them watch (Net.watch;
## ModeInfo.friends_watch says which). Their game runs him. On the friends' screens he is a copy (WatchedFighter) that stands, moves, gets
## hurt and dies as he does there: he leaves them alone, and nothing of theirs reaches him.
##
## The game that runs him tells two things:
##   how he is    about 30 times a second (Msg.BOSS): the frame below, drawn a moment later like a friend's figure (NetTracks)
##   what happens once, as it happens (Msg.BOSS_DID): a cut leaves his blade, steel on steel, blades come out of the floor, his death...
##                Each carries that game's clock and waits here until he's drawn at that moment, so it all fits together.

## A frame. (NetTracks slides the place, the yaw, the health, and the time while it goes up.)
enum {
	CLOCK,    ## that game's, seconds
	AT,       ## where he is
	YAW,
	HEALTH,   ## his share left, 0..1
	TRY,      ## which try this is: a new one starts the arena again here too
	PHASE,
	SHOWS,    ## his animation: its number in his player's list (-1: none)
	SWING,    ## his moves, counted (Fighter.swing)
	DOES,     ## Fighter.SITUATIONS, its number
	BITS,     ## IN_THE_AIR, MOVING, and from STAGE_BIT on his Fighter.Stage
	OPEN,     ## how much of his opening is left, 0..1 (Fighter.open_left)
	TIME,     ## how far into that animation, seconds (below 0: it was stopped)
	SIZE,
}
const IN_THE_AIR := 1
const MOVING := 2
const STAGE_BIT := 2

const TRACK := "boss"          ## his frames in Net.tracks
const MOST_WAITING := 400      ## more things than this waiting to happen: the oldest go
const MOST_BLADES := 60
const MOST_CUTS_IN_A_WALL := 100
const ASKS_AGAIN := 1.0        ## no answer about the wall: it asks again after this many seconds
const WALL_LEFT := 0.5         ## a cut that ended by itself there gets this long to end here, seconds
const TOO_LATE := 1.0          ## what happened this long before the moment he's drawn at isn't shown any more (you've only just come in), seconds

var frames_sent := 0           ## (tests) ...and the rest of these
var things_sent := 0
var cuts_shown := 0
var blades_shown := 0
var clashes_shown := 0
var walls_shown := 0
var deaths_shown := 0

var _arena_id := 0             # the arena this try is in
var _try := 0                  # counted by the game that runs him
# The game that runs him:
var _he: Fighter
var _names: PackedStringArray  # (his animations)
var _next_send := 0
var _next_id := 1
var _ended := &""              # the animation that ran out by itself (then it holds its last pose)
var _answers := 0              # what his rally had answered so far
var _new: Array = []           # what he sent this frame (told once it's placed)
var _drawing := {}             # id -> a cut he still draws
# The ones who watch:
var _coming: Array = []        # what happened there and is still to happen here, oldest first
var _copies := {}              # id -> the copy of a cut of his
var _wall_for := 0             # the place whose wall has come (its WallCuts)
var _wall_in := 0.0
var _sounded: Resource         # (one sound for all the cuts of one swing)
var _sounded_at := -1.0


## Each frame (Net).
func tick() -> void:
	if not Net.fights.watched_place():
		if _arena_id != 0:
			reset()
		return
	var run := Run.current
	if run == null or not is_instance_valid(run) or not is_instance_valid(run.fight):
		return
	if Net.fights.leader() == Net.my_id():
		_tell(run.fight)
	elif run.fight.watched:
		_follow(run.fight)


## Out of it.
func reset() -> void:
	if is_inside_tree() and get_tree().node_added.is_connected(_on_node_added):   # (not as the game closes)
		get_tree().node_added.disconnect(_on_node_added)
	_arena_id = 0
	_try = 0
	_he = null
	_ended = &""
	_answers = 0
	_new.clear()
	_drawing.clear()
	_coming.clear()
	_copies.clear()
	_wall_for = 0
	Net.tracks.forget(TRACK)


## A message about him.
func take(from: int, m: Array) -> void:
	if m.size() < 3 or not m[1] is int or not m[2] is Array or int(m[1]) != Net.place() or not Net.fights.watched_place():
		return
	var a: Array = m[2]
	if Net.fights.leader() == Net.my_id():
		if int(m[0]) == Net.Msg.BOSS_DID and NetLink.fits(a, [NetLink.NUMBER, TYPE_INT, TYPE_STRING, TYPE_INT]) and a[2] == "look":
			_show_the_wall(from, int(a[3]))
	elif from == Net.fights.leader():
		if int(m[0]) == Net.Msg.BOSS:
			if _reads(a):
				Net.tracks.file(TRACK, from, a)
		elif NetLink.fits(a, [NetLink.NUMBER, TYPE_INT, TYPE_STRING]):
			_coming.append(a)
			if _coming.size() > MOST_WAITING:
				_coming.pop_front()


# Is it a frame?
static func _reads(a: Array) -> bool:
	if a.size() != SIZE or not a[AT] is Vector3 or not (a[AT] as Vector3).is_finite():
		return false
	for i in SIZE:
		if i != AT and not (a[i] is int or (a[i] is float and is_finite(a[i]))):
			return false
	return true


# ---------------------------------------------------------------- the game that runs him

func _tell(a: FightArena) -> void:
	if a.get_instance_id() != _arena_id:
		_arena_id = a.get_instance_id()
		_try += 1
		_he = null
		_new.clear()
		_drawing.clear()
		if not get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.connect(_on_node_added)
	if not is_instance_valid(_he):
		_he = a.main_fighter()
		if _he == null:
			return
		_hear()
	_tell_what_he_sent()
	_tell_let_go()
	if _he.rally.answers != _answers:
		_answers = _he.rally.answers
		_tell_answer()
	var now := Time.get_ticks_msec()
	if now < _next_send or not _he.is_inside_tree():
		return
	_next_send = now + int(1000.0 / maxf(Net.send_rate, 1.0))
	frames_sent += 1
	_to_those_here([Net.Msg.BOSS, Net.place(), frame_of(_he)], false)


func _hear() -> void:
	_ended = &""
	_answers = _he.rally.answers
	_names = names_of(_he)
	if _he._anim != null:
		_he._anim.animation_finished.connect(func(id: StringName) -> void: _ended = id)
	_he.guarded.connect(_on_guarded)
	_he.hook_parried.connect(_on_hook_parried)
	_he.died.connect(_on_died)


## His animations, in an order that is the same in every game.
static func names_of(f: Fighter) -> PackedStringArray:
	return f._anim.get_animation_list() if f._anim != null else PackedStringArray()


## How he is now.
func frame_of(f: Fighter) -> Array:
	var shows := -1
	var time := -1.0
	if f._anim != null:
		var id := StringName(f._anim.assigned_animation)
		shows = _names.find(id)
		if f._anim.is_playing():
			_ended = &""
			time = f._anim.current_animation_position
		elif _ended != &"" and _ended == id:
			time = f._anim.get_animation(id).length
	var bits := (IN_THE_AIR if f.in_air() else 0) | (MOVING if f.move != null else 0) | (int(f.stage) << STAGE_BIT)
	return [NetTracks.now(), f.get_global_transform_interpolated().origin, f.rotation.y, f.health.health / maxf(f.health.max_health, 1.0), _try, f.phase,
		shows, f.swing, Fighter.SITUATIONS.find(f.situation), bits, f.open_left(), time]


# To every friend who is in here too.
func _to_those_here(m: Array, reliable := true) -> void:
	for id: int in Net.remotes:
		Net.send_to(id, m, reliable)


func _say(what: String, args: Array) -> void:
	if not Net.fights.watched_place() or Net.fights.leader() != Net.my_id():
		return
	things_sent += 1
	_to_those_here([Net.Msg.BOSS_DID, Net.place(), [NetTracks.now(), _try, what] + args])


func _on_node_added(n: Node) -> void:
	if not is_instance_valid(_he):
		return
	if n is Shot:
		var s := n as Shot
		if not s.cosmetic and not s.yours and s.shooter == _he and s.aims != null:
			_new.append(s)
	elif n is FloorStab and (n as FloorStab).shooter == _he:
		_new.append(n)


func _tell_what_he_sent() -> void:
	var blades: Array[FloorStab] = []
	for n: Variant in _new:
		if not is_instance_valid(n) or not (n as Node).is_inside_tree():
			continue
		if n is FloorStab:
			blades.append(n as FloorStab)
		else:
			_tell_cut(n as Shot)
	_new.clear()
	if blades.is_empty():
		return
	var rows := []
	for b in blades:
		rows.append([b.global_position, -b.global_basis.z, maxf(b.wait - b._t, 0.0)])
	_say("blades", [blades[0].def.resource_path, blades[0].title, rows])


func _tell_cut(s: Shot) -> void:
	var id := _next_id
	_next_id += 1
	_say("cut", [id, s.aims.resource_path, s.global_position, s.velocity, s.way(), s.speed_k, s.age])
	if s.drawing():
		_drawing[id] = s
	s.parried_shot.connect(func() -> void: _say("back", [id, s.global_position, s.velocity]))
	s.tree_exiting.connect(func() -> void:
		_drawing.erase(id)
		_say("gone", [id, _ended_by_itself(s)]))


# He let go of a cut he was drawing: from here, that way.
func _tell_let_go() -> void:
	for id: int in _drawing.keys():
		var s: Shot = _drawing[id]
		if not s.drawing():
			_drawing.erase(id)
			if not s.is_parried and not s.ended:
				_say("flies", [id, s.global_position, s.velocity])


# Did it end on a wall (it stopped where its next step met it), or was its time up? Else it hit somebody, or was stopped.
static func _ended_by_itself(s: Shot) -> bool:
	return s.ended and (s.life <= 0.0 or s.velocity.length() > 0.01 and s.is_inside_tree()
		and not s.level_hit(s.global_position, s.global_position + s.velocity * 0.05).is_empty())


# Steel on steel: his guard, your hook, his answer to a parry.
func _on_guarded(hit: HitInfo) -> void:
	_say("clash", [hit.at, _to_you(hit.at), 1.8, 22, 1.0])


func _on_hook_parried(at: Vector3) -> void:
	_say("hook", [at, _to_you(at)])


func _tell_answer() -> void:
	var way := _to_you(_he.global_position + Vector3.UP * 1.2)
	_say("clash", [_he.global_position + Vector3.UP * 1.4 + way * 0.9, way, 1.8, 22, 1.0 + 0.12 * maxi(_he.rally.n - 1, 0)])


func _to_you(from: Vector3) -> Vector3:
	var p := Players.local()
	return (p.global_position + Vector3.UP * 1.2 - from).normalized() if p != null else Vector3.UP


func _on_died() -> void:
	var d := _he.death
	var cut := []
	if d.cut != null:
		cut = [d.cut.plane.get_center() if d._hit_at == Vector3.ZERO else d.cut.plane.project(d._hit_at), d.cut.plane.normal, d.cut.travel, d.cut.color]
	_say("died", [d.hit_way, d._hit_at, d._thrown, d._blasted, cut])


# Somebody who watches is in this place of the arena now: what your tries have cut into its wall.
func _show_the_wall(to: int, place: int) -> void:
	var a := Run.current.fight if Run.current != null and is_instance_valid(Run.current.fight) else null
	var w := WallCuts.of(a)
	if w != null and a.place == place:
		Net.send_to(to, [Net.Msg.BOSS_DID, Net.place(), [NetTracks.now(), _try, "wall", place, w.list().duplicate(true)]])


# ---------------------------------------------------------------- the ones who watch

## How he is at the moment he's drawn at ([]: nothing has come yet, or it's of another try).
func he_now() -> Array:
	if not Net.fights.watching():
		return []
	var s := Net.tracks.sample(TRACK, Net.fights.leader())
	return s if not s.is_empty() and int(s[TRY]) == _try else []


## The one who fights him, as you see them (null: not here).
func who_fights() -> RemotePlayer:
	var r: Variant = Net.remotes.get(Net.fights.leader())
	return r as RemotePlayer if is_instance_valid(r) else null


func _follow(a: FightArena) -> void:
	_arena_id = a.get_instance_id()
	var s := Net.tracks.sample(TRACK, Net.fights.leader())
	if s.is_empty():
		return
	if int(s[TRY]) != _try:
		var again := _try != 0
		_try = int(s[TRY])
		if again:   # (they try again: the arena as it was at the start, you where you are)
			_copies.clear()
			a.retry()
			return
	_ask_for_the_wall(a)
	var now := Net.tracks.drawn_at(Net.fights.leader())
	while not _coming.is_empty() and float(_coming[0][0]) <= now and int(_coming[0][1]) <= _try:
		var t: Array = _coming.pop_front()
		if int(t[1]) == _try and (now - float(t[0]) < TOO_LATE or t[2] in ["wall", "died"]):
			_happens(a, String(t[2]), t.slice(3), now - float(t[0]))


func _ask_for_the_wall(a: FightArena) -> void:
	_wall_in -= get_process_delta_time()
	if _wall_in > 0.0:
		return
	_wall_in = 0.1
	var w := WallCuts.of(a)
	if w == null or w.get_instance_id() == _wall_for:
		return
	_wall_in = ASKS_AGAIN
	Net.send_to(Net.fights.leader(), [Net.Msg.BOSS_DID, Net.place(), [NetTracks.now(), _try, "look", a.place]])


# Something that happened there happens here. `late`: how long before the moment he's drawn at, seconds (a hiccup on the line held it up): what
# flies is already that much further.
func _happens(a: FightArena, what: String, args: Array, late: float) -> void:
	for x: Variant in args:
		if (x is Vector3 and not (x as Vector3).is_finite()) or (x is float and not is_finite(x)):
			return
	if what == "wall":
		if NetLink.fits(args, [TYPE_INT, TYPE_ARRAY]):
			_wall(a, int(args[0]), args[1])
		return
	var he := a.main_fighter() as WatchedFighter
	if he == null or he.health.is_dead:
		return
	match what:
		"clash":
			if NetLink.fits(args, [TYPE_VECTOR3, TYPE_VECTOR3, NetLink.NUMBER, TYPE_INT, NetLink.NUMBER]):
				clashes_shown += 1
				Fx.clash(args[0], args[1], clampf(float(args[2]), 0.1, 5.0), clampi(int(args[3]), 1, 60), clampf(float(args[4]), 0.5, 3.0))
		"hook":
			if NetLink.fits(args, [TYPE_VECTOR3, TYPE_VECTOR3]):
				clashes_shown += 1
				Fx.clash(args[0], args[1], 1.6, 18)
				he.hook_parried.emit(args[0])
		"cut":
			if NetLink.fits(args, [TYPE_INT, TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, NetLink.NUMBER, NetLink.NUMBER]):
				_cut(he, args, late)
		"flies", "back":
			if NetLink.fits(args, [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3]) and is_instance_valid(_copies.get(int(args[0]))):
				var fast := (args[2] as Vector3).limit_length(300.0)
				(_copies[int(args[0])] as Shot).goes_on_from(_further(he, args[1], fast, late), fast, what == "back")
		"gone":
			if NetLink.fits(args, [TYPE_INT, TYPE_BOOL]):
				_cut_gone(int(args[0]), args[1])
		"blades":
			if NetLink.fits(args, [TYPE_STRING, TYPE_STRING, TYPE_ARRAY]):
				_blades(he, args[0], args[1], args[2], late)
		"died":
			if NetLink.fits(args, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL, TYPE_ARRAY]):
				deaths_shown += 1
				var c: Array = args[4]
				var cut: BladeCut = null
				if NetLink.fits(c, [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_COLOR]) and (c[0] as Vector3).is_finite() and (c[1] as Vector3).is_normalized() and (c[2] as Vector3).is_finite():
					cut = BladeCut.make(c[0], c[1], c[2], c[3])
				he.dies_like(args[0], args[1], (args[2] as Vector3).limit_length(100.0), args[3], cut)
				a.friend_won()


# One of his cuts, the same file from the same place: it flies, burns the floor and marks the wall, and hurts nobody.
func _cut(he: WatchedFighter, args: Array, late: float) -> void:
	var v := he.thing_at(args[1]) as VolleyDef
	if v == null or v.shot == null or _copies.has(int(args[0])):
		return
	var id := int(args[0])
	var k := Shot.new()
	k.def = v.shot
	k.aims = v
	k.cosmetic = true
	k.only_shown = true
	k.shooter = he
	k.source = he
	k.target = who_fights()
	k.spawn_at = args[2]
	k.velocity = (args[3] as Vector3).limit_length(300.0)
	k.way_kept = args[4]
	k.speed_k = clampf(float(args[5]), 0.05, 10.0)
	k.age = clampf(float(args[6]) + late, 0.0, 5.0)
	if v.shot.draws <= 0.0:
		k.spawn_at = _further(he, args[2], k.velocity, late)
	he.get_parent().add_child(k)
	cuts_shown += 1
	_copies[id] = k
	k.tree_exiting.connect(func() -> void: _copies.erase(id))
	if v.shot.fire_sound != null and v.shot.draws <= 0.0 and (_sounded != v or Fx.now() - _sounded_at > 0.05):
		_sounded = v
		_sounded_at = Fx.now()
		Sfx.play_def(v.shot.fire_sound, args[2], 1.0, he.voice)


# Where a cut is that was at `from` that long ago: that much further, but not past a wall (it's to meet it here).
static func _further(he: WatchedFighter, from: Vector3, velocity: Vector3, late: float) -> Vector3:
	var to := from + velocity * late
	var hit := Shot.level_on(he.get_world_3d().direct_space_state, from, to)
	return to if hit.is_empty() else (hit["position"] as Vector3) - velocity.normalized() * minf(0.1, from.distance_to(hit["position"]))


# It's over there. By itself: here it's just about to end the same way (a wall gets its mark, the line in the floor burns). Else somebody stopped it.
func _cut_gone(id: int, by_itself: bool) -> void:
	var k: Variant = _copies.get(id)
	_copies.erase(id)
	if not is_instance_valid(k):
		return
	if by_itself:
		var its := (k as Shot).get_instance_id()
		get_tree().create_timer(WALL_LEFT, false).timeout.connect(func() -> void:
			if is_instance_id_valid(its):
				(instance_from_id(its) as Node).queue_free())
	else:
		(k as Shot).absorb()


func _blades(he: WatchedFighter, path: String, title: String, rows: Array, late: float) -> void:
	var d := he.thing_at(path) as StabDef
	if d == null:
		return
	var first := Vector3.INF
	for r: Variant in rows.slice(0, MOST_BLADES):
		if not r is Array or not NetLink.fits(r, [TYPE_VECTOR3, TYPE_VECTOR3, NetLink.NUMBER]) or not (r[0] as Vector3).is_finite() or not (r[1] as Vector3).is_finite():
			continue
		var way := (r[1] as Vector3) * Vector3(1, 0, 1)
		if way.length() < 0.01:
			continue
		var s := FloorStab.new()
		s.def = d
		s.shooter = he
		s.title = title
		s.wait = clampf(float(r[2]) - late, 0.0, 10.0)
		he.get_parent().add_child(s)
		s.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), r[0])
		s.reset_physics_interpolation()
		blades_shown += 1
		if first == Vector3.INF:
			first = r[0]
	if first != Vector3.INF:
		Sfx.play_def(d.warn_sound, first)


func _wall(a: FightArena, place: int, cuts: Array) -> void:
	var w := WallCuts.of(a)
	if w == null or a.place != place:
		return
	_wall_for = w.get_instance_id()
	walls_shown += 1
	w.show_these(cuts.slice(0, MOST_CUTS_IN_A_WALL))
