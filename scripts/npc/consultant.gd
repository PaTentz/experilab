class_name Consultant
extends StaticBody3D
## The Real Estate Consultant: VERTIGO's first NPC. Stands in his sales booth, thinks he's
## the most macho man alive, won't tell you his name. Talk to him (E) and, over many
## conversations, argue him down a ladder of 20 ever-worse job titles (ConsultantMind has
## the ladder and the rules; dialogue/consultant.dialogue has every word he says).
## Around the talks:
##   - his sign and the tag over his head show his current title
##   - his fake muscles deflate a little with every title
##   - he calls out to you when you walk past (barks)
##   - fire near him, charge the rail at him, swing near him, dash at him: he squeaks and
##     ducks behind the desk (a plain aim doesn't count: you look at him to talk)
##     (a ThreatSense, like the enemies that read you; he only flinches)
##   - enemies don't appear near his booth (quiet_radius), and nothing hurts him
## What he remembers is saved (Progress.npcs).

signal cue(sound: StringName)   ## a sound to play here (Sfx)

const DIALOGUE_PATH := "res://dialogue/consultant.dialogue"   ## every word he says (loaded, not preloaded: the importer is a plugin)
const ID := "consultant"
const SIZE := 1.2          ## he's a bit bigger than you (it's the shoulders)

@export_group("Talk")
@export var doubts_to_break := 3       ## while you're strangers, how many good pushes it takes to break his first titles (they count across visits)
@export var rapport_to_know := 8       ## how much chatting (topics, titles) before you start getting to know him: more = a longer stranger phase
@export var rapport_to_known := 22     ## ...and before you really know him, when titles come easy and he gives himself new ones
@export_range(0.0, 1.0, 0.05) var self_title_chance := 0.4   ## once you know him, the chance he greets you with a new title he came up with himself

@export_group("Barks")
@export var barks := true              ## he calls out to you when you walk past
@export var bark_range := 9.0          ## ...when you're within this many metres
@export var bark_every := 9.0          ## ...at most once every this many seconds
@export var bark_time := 3.5           ## how long a bark stays over his head, in seconds

@export_group("Flinch")
@export var reads_attacks := true      ## he flinches when you fire near him, charge the rail at him, swing or dash at him, slam near him or rush him with the sword (just looking at him with a gun out doesn't count)
@export var read_time := 0.12          ## how fast he flinches, in seconds
@export_range(0.0, 1.0, 0.05) var read_chance := 1.0   ## the chance he flinches at each new threat
@export var read_cooldown := 2.5       ## seconds before he can flinch again
@export var flinch_time := 1.4         ## how long he hides behind the desk

@export_group("Booth")
@export var quiet_radius := 35.0       ## no enemy appears within this many metres of his booth

var mind := ConsultantMind.new()
var dialogue: DialogueResource
var sense: ThreatSense
var talking := false

var _visual: Node3D
var _body: Node3D
var _head: Node3D
var _muscles: Array[Node3D] = []
var _sign: Label3D
var _tag: Label3D
var _bark: Label3D
var _bark_t := 0.0
var _bark_cd := 3.0
var _flinch_t := 0.0
var _player: Node3D
var _fetching := false


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("npcs")
	add_to_group("threat_watchers")
	add_to_group("quiet_zones")
	collision_layer = 1
	collision_mask = 0
	dialogue = load(DIALOGUE_PATH) as DialogueResource
	mind.from_dict(Progress.npc(ID))
	_tune()
	mind.title_changed.connect(_on_title)
	_build()
	_show_title(false)
	sense = ThreatSense.attach(self, ThreatReader.CHARGE | ThreatReader.SHOT \
		| ThreatReader.SWING | ThreatReader.DASH | ThreatReader.SLAM | ThreatReader.CLOSING, _on_threat)
	Talk.ended.connect(_on_talk_ended)


## The Lab's knobs into his mind (Lab changes land on the next talk).
func _tune() -> void:
	mind.doubts_to_break = doubts_to_break
	mind.rapport_to_know = rapport_to_know
	mind.rapport_to_known = rapport_to_known
	mind.self_title_chance = self_title_chance


# ---------------------------------------------------------------- interactable (E)

func interact_point() -> Vector3:
	return _head.global_position


func interact_prompt() -> String:
	return "talk"


func interact(_by: Node = null) -> void:
	if talking or Talk.is_open:
		return
	_tune()
	talking = true
	_hide_bark()
	mind.begin(_now(), Progress.last_fight)
	Progress.last_fight = {}
	Telemetry.log_event("npc_talk", {"npc": ID, "title": mind.title_i, "phase": mind.phase(), "talks": mind.talks})
	Talk.start(dialogue, "start", [{"him": mind}])


func _on_talk_ended(walked_off: bool) -> void:
	if not talking:
		return
	talking = false
	mind.end(_now())
	_bark_cd = bark_every
	_save()
	Telemetry.log_event("npc_talk_end", {"npc": ID, "title": mind.title_i, "phase": mind.phase(), "walked_off": walked_off})


func _save() -> void:
	Progress.save_npc(ID, mind.to_dict())


func _now() -> float:
	return Time.get_unix_time_from_system()


# ---------------------------------------------------------------- his title

func _on_title(i: int) -> void:
	_show_title(true)
	cue.emit(&"title_up")
	Telemetry.log_event("npc_title", {"npc": ID, "title": i, "name": mind.title()})
	_save()


## Sign + tag text, and the muscles: big at the start, a little less with every title.
func _show_title(animate: bool) -> void:
	_sign.text = mind.title().to_upper()
	_tag.text = mind.title()
	var k := 1.0 - 0.65 * float(mind.title_i) / float(ConsultantMind.LAST)
	for m: Node3D in _muscles:
		var to := Vector3.ONE * k
		if animate:
			var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # deflates while the talk has the game paused
			tw.tween_property(m, "scale", to * 0.8, 0.12)
			tw.tween_property(m, "scale", to, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		else:
			m.scale = to


# ---------------------------------------------------------------- flinch

## Something's pointed at him: squeak, duck, then pretend nothing happened.
func _on_threat(_kind: int, _travel: Vector3) -> void:
	if talking or _flinch_t > 0.0:
		return
	_flinch_t = flinch_time
	mind.flinches += 1
	cue.emit(&"squeak")
	sense.acted()
	_say_from("flinch", flinch_time + 0.3)


## Body for the threat reader (aim, swings).
func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 0.6, base + Vector3.UP * 1.6, 0.6]


# ---------------------------------------------------------------- barks

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_flinch_t = maxf(_flinch_t - delta, 0.0)
	_bark_cd -= delta
	if _bark_t > 0.0:
		_bark_t -= delta
		if _bark_t <= 0.0:
			_hide_bark()
	_animate(delta)
	if not barks or talking or _player == null or _bark_cd > 0.0 or _flinch_t > 0.0:
		return
	if _player.global_position.distance_to(global_position) <= bark_range:
		_bark_cd = bark_every
		_say_from("bark", bark_time)


## Show a line from a cue of his dialogue over his head (barks, flinches).
func _say_from(cue_name: String, time: float) -> void:
	if _fetching:
		return
	_fetching = true
	var l: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue, cue_name, [{"him": mind}])
	_fetching = false
	if l == null or not is_inside_tree():
		return
	_bark.text = l.text
	_bark.visible = true
	_bark_t = time


func _hide_bark() -> void:
	_bark.visible = false
	_bark_t = 0.0


# ---------------------------------------------------------------- look

func _animate(delta: float) -> void:
	# Ducks behind the desk while flinching; otherwise stands tall and puffs up a little.
	var duck := 1.0 if _flinch_t > 0.0 else 0.0
	_body.position.y = lerpf(_body.position.y, -1.0 * duck, 1.0 - exp(-18.0 * delta))
	var t := Time.get_ticks_msec() * 0.001
	_body.scale = Vector3(SIZE, SIZE * (1.0 + (0.0 if duck > 0.0 else sin(t * 1.6) * 0.015)), SIZE)   # breathing (puffing up)
	# Looks at you when you're close.
	if _player != null and _player.global_position.distance_to(global_position) < 14.0:
		var to := _player.global_position - _head.global_position
		var yaw := atan2(-to.x, -to.z) - global_rotation.y
		_head.rotation.y = lerp_angle(_head.rotation.y, clampf(wrapf(yaw, -PI, PI), -1.1, 1.1), 1.0 - exp(-6.0 * delta))
	else:
		_head.rotation.y = lerp_angle(_head.rotation.y, 0.0, 1.0 - exp(-3.0 * delta))


func _build() -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.2, 0.85, 1.0)   # the desk; he stands behind it
	col.shape = shape
	col.position = Vector3(0, 0.425, -0.75)
	add_child(col)
	_visual = Node3D.new()
	add_child(_visual)
	var suit := _mat(Color(0.18, 0.2, 0.32))
	var skin := _mat(Color(0.95, 0.72, 0.58))
	var shirt := _mat(Color(0.95, 0.95, 0.98))
	var gold := _mat(Color(1.0, 0.82, 0.3), 0.6)
	var wood := _mat(Color(0.55, 0.34, 0.2))
	# The booth: a desk in front, two posts and a sign board over him.
	_box(_visual, Vector3(3.2, 0.85, 1.0), Vector3(0, 0.425, -0.75), wood)
	_box(_visual, Vector3(3.3, 0.08, 1.1), Vector3(0, 0.87, -0.75), gold)
	for x: float in [-1.6, 1.6]:   # posts behind him, the board on top facing the street (-Z)
		_box(_visual, Vector3(0.14, 4.7, 0.14), Vector3(x, 2.35, 0.45), wood)
	_box(_visual, Vector3(3.6, 1.0, 0.12), Vector3(0, 4.6, 0.45), _mat(Color(0.1, 0.06, 0.18)))
	_sign = _label(_visual, Vector3(0, 4.68, 0.38), 34, UiStyle.GOLD)
	_sign.rotation.y = PI
	_sign.width = 600.0   # long titles wrap onto two lines
	_sign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_sign.fixed_size = false
	_sign.pixel_size = 0.0055
	_sign.no_depth_test = false
	var sub := _label(_visual, Vector3(0, 4.25, 0.38), 24, Color(1, 1, 1, 0.85))
	sub.rotation.y = PI
	sub.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sub.fixed_size = false
	sub.pixel_size = 0.005
	sub.no_depth_test = false
	sub.text = "PRIME PROPERTY · ASK ME"
	# Him: little legs, a suit, enormous (fake) shoulders and arms, sunglasses.
	_body = Node3D.new()
	_visual.add_child(_body)
	for x: float in [-0.14, 0.14]:
		_box(_body, Vector3(0.16, 0.7, 0.18), Vector3(x, 0.35, 0), suit)
	_box(_body, Vector3(0.55, 0.65, 0.32), Vector3(0, 1.0, 0), suit)
	_box(_body, Vector3(0.2, 0.5, 0.02), Vector3(0, 1.05, -0.17), shirt)
	_box(_body, Vector3(0.08, 0.38, 0.02), Vector3(0, 1.05, -0.185), _mat(Color(0.85, 0.15, 0.2)))   # the tie
	for side: float in [-1.0, 1.0]:
		var m := Node3D.new()   # shoulder + arm, scaled as a block (they deflate)
		m.position = Vector3(side * 0.3, 1.28, 0)
		_body.add_child(m)
		_box(m, Vector3(0.5, 0.36, 0.42), Vector3(side * 0.2, 0, 0), suit)
		_box(m, Vector3(0.34, 0.62, 0.34), Vector3(side * 0.32, -0.42, -0.04), suit)
		_box(m, Vector3(0.18, 0.18, 0.18), Vector3(side * 0.32, -0.8, -0.08), skin)
		_muscles.append(m)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.5, 0)
	_body.add_child(_head)
	_box(_head, Vector3(0.36, 0.42, 0.36), Vector3(0, 0.21, 0), skin)
	_box(_head, Vector3(0.38, 0.1, 0.38), Vector3(0, 0.44, 0), _mat(Color(0.25, 0.15, 0.08)))   # hair, slicked
	_box(_head, Vector3(0.4, 0.1, 0.04), Vector3(0, 0.27, -0.19), _mat(Color(0.05, 0.05, 0.08), 0.2))   # sunglasses
	_tag = _label(_body, Vector3(0, 2.35, 0), 22, Color(1, 1, 1, 0.9))   # rides on his body (ducks with him)
	_tag.visibility_range_end = 40.0   # (it shows through walls: only nearby)
	_bark = _label(_body, Vector3(0, 2.65, 0), 26, UiStyle.GOLD)
	_bark.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM   # grows upward, clear of his tag
	_bark.visible = false
	_bark.width = 520.0
	_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _label(parent: Node3D, at: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0035
	l.font_size = size
	l.outline_size = 8
	l.modulate = color
	l.outline_modulate = Color(UiStyle.INK, 0.9)
	l.no_depth_test = true
	parent.add_child(l)
	return l


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m
