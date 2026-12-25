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
##     ducks behind the desk (ThreatSense; a plain aim doesn't count: you look at him to talk)
##   - hit him with anything and he reacts (each weapon its own way: a jolt, a spin, a hop,
##     a shorter tie) with a line for it; keep going and he loses it. Nothing hurts him, and
##     next time you talk he brings it up (then forgives you)
##   - when nobody's talking to him he gets up to things (ConsultantIdle): flexes in a hand
##     mirror, push-ups behind the desk, a call on a banana, shadow-boxing (pulls a muscle), a
##     nap standing up. Walk up and he's caught (an excuse, and he brings it up when you talk);
##     a nap only ends with a scare or a hit
##   - his booth is a quiet spot (quiet_radius) for the day enemies come to a hub: nothing uses it yet
## What he remembers is saved (Progress.npcs).

signal cue(sound: StringName)   ## a sound to play here (Sfx)

const ID := "consultant"
const SIZE := 1.2          ## he's a bit bigger than you (it's the shoulders)
const OW_LINE_TIME := 3.2   ## how long the pulled-muscle line stays up
const CAUGHT_TIME := 20.0   ## you caught him at something: how long he still brings it up when you talk, in seconds
const WORDS_LYING := 0.42  ## his words are this far over the middle of his head when he lies down (standing: his scene says)

## Every word he says (dialogue/consultant.dialogue). Set in his scene, so it's read along with the
## level (in the background while the menu is up), not in the middle of a frame.
@export var dialogue: DialogueResource
## What his body and his booth look like in the game (none, or Lab > World > New Park off: the plain shapes of his scene).
@export var models: ModelPack

@export_group("Talk")
@export var doubts_to_break := 3       ## while you're strangers, how many good pushes it takes to break his first titles (they count across visits)
@export var rapport_to_know := 8       ## how much chatting (topics, titles) before you start getting to know him: more = a longer stranger phase
@export var rapport_to_known := 22     ## ...and before you really know him, when titles come easy and he gives himself new ones
@export_range(0.0, 1.0, 0.05) var self_title_chance := 0.4   ## once you know him, the chance he greets you with a new title he came up with himself

@export_group("Barks")
@export var barks := true              ## he calls out to you when you walk past
@export var bark_range := 5.0          ## he calls out when you're within this many metres. You only see it within Text Range. It also decides when he starts doing things by himself (push-ups, a nap): only while you're more than 3 metres further away than this, so more = he does it less often
@export var bark_every := 9.0          ## ...at most once every this many seconds
@export var bark_time := 3.5           ## how long a bark stays over his head, in seconds
@export var text_range := 5.0:   ## everything he says over his head shows only when you're this close, in metres (it shows through walls). More = you read him from further away. With Bark Range or Mutter Range above this he talks where you can't see it
	set(v):
		text_range = v
		if _bark != null:
			_bark.read_from = v
@export var tag_range := 10.0:        ## the name tag over his head shows only when you're this close, in metres
	set(v):
		tag_range = v
		if _tag != null:
			_tag.visibility_range_end = v

@export_group("Flinch")
@export var reads_attacks := true      ## he flinches when you fire near him, charge the rail at him, swing or dash at him, slam near him or rush him with the sword (just looking at him with a gun out doesn't count)
@export var read_time := 0.12          ## how fast he flinches, in seconds
@export_range(0.0, 1.0, 0.05) var read_chance := 1.0   ## the chance he flinches at each new threat
@export var read_cooldown := 2.5       ## seconds before he can flinch again
@export var flinch_time := 1.4         ## how long he hides behind the desk

@export_group("Hits")
@export var hit_reactions := true      ## he reacts when you shoot, punch, cut or slam him (off: he takes it like a wall)
@export var line_every := 1.2          ## a new line over his head at most this often while you keep hitting him, in seconds
@export var streak_at := 4             ## after this many hits in a row he starts begging (a "time out" line)
@export var meltdown_at := 9           ## ...and after this many he falls apart completely
@export var streak_reset := 5.0        ## seconds without a hit before the count starts over

@export_group("Idle")
@export var idle_acts := true          ## when nobody's talking to him he does things: flexes in a mirror, push-ups, a call on a banana, shadow-boxing, a nap. He starts one only while you're more than Bark Range + 3 metres away
@export var idle_gap := 5.0            ## seconds of standing around between two of them (a bit random)
@export var idle_time := 16.0          ## how long each one goes on, in seconds (a bit random)
@export var mutter_every := 6.0        ## while at it, a line to himself this often, in seconds (each stays up long enough to read)
@export var mutter_range := 5.0       ## ...only when you're within this many metres. You only see it within Text Range
@export var catch_range := 3.5         ## walk this close (metres) and you catch him at it: he stops and covers for himself. Less = you can stand and watch (and read his lines) longer before he notices
# (idle_allowed reads these by name: do_ and the act, as ConsultantIdle.ACTS has it)
@export var do_mirror := true          ## flexing in a hand mirror (kisses his bicep)
@export var do_pushups := true         ## push-ups behind the desk (gives up after three)
@export var do_phone := true           ## a very important call on a banana
@export var do_boxing := true          ## shadow-boxing, then he pulls a muscle
@export var do_nap := true             ## naps standing up (only a scare or a hit wakes him; walking up doesn't)

@export_group("Booth")
@export var quiet_radius := 35.0       ## no enemy should appear within this many metres of his booth. Nothing uses it yet: no enemies live in a hub

var lab_section := "NPCs"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in

var mind := ConsultantMind.new()
var idle := ConsultantIdle.new()
var sense: ThreatSense
var talking := false

var _bark_cd := 3.0
var _flinch_t := 0.0
var _player: Node3D          ## whoever is closest (online on the host: friends too)
var _was_copy := false       ## (online, a friend) last frame he was the host's copy
var _talk_here := false      ## (online, a friend) you are the one talking to him (on your PC)
var _net_flinch := false
var _fetching := false
var _say_id := 0
var _hit_frame := -1        ## the physics frame he last reacted on (a shotgun blast = one reaction)
var _streak := 0
var _streak_t := 0.0
var _line_t := 0.0         ## seconds since the last hit line
var _tier := 0             ## 0 one weapon, 1 streak, 2 meltdown
var _jolt := Vector3.ZERO  ## knocked tilt (radians), springs back
var _jolt_v := Vector3.ZERO
var _spin := 0.0           ## a turn left to spin (rail, hook)
var _hop := 0.0            ## height off the ground (slam)
var _hop_v := 0.0
var _duck := 0.0
var _idle_cd := 4.0
var _mutter_t := 0.0
var _caught := ""          ## what you just caught him doing (he brings it up if you talk soon)
var _caught_t := 0.0
var _act_y := 0.0

# His booth and body are the scene (scenes/npc/consultant.tscn): the parts he moves.
@onready var _body: Node3D = %Body
@onready var _head: Node3D = %Head
@onready var _muscles: Array[Node3D] = [%ArmL, %ArmR]
@onready var _tie: MeshInstance3D = %Tie
@onready var _mirror: MeshInstance3D = %Mirror
@onready var _banana: MeshInstance3D = %Banana
@onready var _sign: Label3D = %Sign
@onready var _tag: Label3D = %Tag
@onready var _zzz: Label3D = %Zzz
@onready var _bark: SpeechBubble = %Bark
@onready var _words_at := _bark.position.y   ## how high his words are, as set in his scene
@onready var _title_at := _tag.position.y    ## ...and his title
@onready var _hitbox: CollisionShape3D = %Hitbox


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("npcs")
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section)
	add_to_group(ThreatReader.WATCHERS)
	add_to_group("quiet_zones")
	add_to_group("hittable")   # punches, cuts and slams land on him (Combat.hittables)
	collision_layer = Layers.SOLID
	collision_mask = 0
	text_range = text_range   # (they show through walls: only up close)
	tag_range = tag_range
	_tag.add_to_group(SpeechBubble.UP_CLOSE)
	if Look.new_park and models != null:
		var b := ConsultantBody.new()
		add_child(b)
		b.wear(self)
	mind.from_dict(Progress.npc(ID))
	_tune()
	mind.title_changed.connect(_on_title)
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
	var up := _head.global_position - _body.global_position
	return _body.global_position + Vector3(up.x, up.y * SIZE / _body.scale.y, up.z)   # (without his breathing: _breathe)


func interact_prompt() -> String:
	return "talk"


func interact(_by: Node = null) -> void:
	if talking or Talk.busy():
		return
	if NetNpcs.copies():   # (the host has him: ask)
		Net.npcs.to_host("c_talk")
		return
	_tune()
	_begin_talk(_was_caught_at())
	Telemetry.log_event("npc_talk", {"npc": ID, "title": mind.title_i, "phase": mind.phase(), "talks": mind.talks})
	Talk.start(dialogue, "start", [{"him": mind}], _bark)   # (his lines over his head, in his bubble's look)


## caught: what you walked in on, for him to explain ("" = nothing).
func _begin_talk(caught: String) -> void:
	talking = true
	_bark.hide_line()
	mind.begin(_now(), Progress.last_fight)
	mind.caught = caught
	Progress.last_fight = {}


func _on_talk_ended(walked_off: bool) -> void:
	if _talk_here:   # (online, a friend) your talk with the host's consultant: what he thinks now goes back
		_talk_here = false
		talking = false
		mind.end(_now())
		_grow_tie()
		Net.npcs.to_host("c_done", [mind.to_dict()])
		return
	if not talking:
		return
	talking = false
	mind.end(_now())
	_grow_tie()
	_bark_cd = bark_every
	_save()
	Telemetry.log_event("npc_talk_end", {"npc": ID, "title": mind.title_i, "phase": mind.phase(), "walked_off": walked_off})


func _save() -> void:
	if NetNpcs.copies():
		return   # (the host's game remembers him, not yours)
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
			var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # (goes on while the game is paused)
			tw.tween_property(m, "scale", to * 0.8, 0.12)
			tw.tween_property(m, "scale", to, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		else:
			m.scale = to


# ---------------------------------------------------------------- flinch

## Something's pointed at him: squeak, duck, then pretend nothing happened.
func _on_threat(_kind: int, _travel: Vector3) -> void:
	if talking or _flinch_t > 0.0:
		return
	if NetNpcs.copies():   # (the host's game decides)
		sense.acted()
		Net.npcs.to_host("c_threat")
		return
	if idle.act == "nap":   # startled awake (no duck, he just shoots up)
		_wake()
		cue.emit(&"squeak")
		sense.acted()
		_say_from("idle_wake", bark_time, true)
		return
	_stop_act()
	_flinch_t = flinch_time
	mind.flinches += 1
	cue.emit(&"squeak")
	sense.acted()
	_say_from("flinch", flinch_time + 0.3)


## Body for the threat reader (aim, swings).
func get_hit_capsule() -> Array:
	var base := global_position
	return [base + Vector3.UP * 0.6, base + Vector3.UP * 1.6, 0.6]


# ---------------------------------------------------------------- getting hit

## A bullet, a pellet, a rail beam or a slam. Nothing hurts him (damage 0).
func take_hit(_amount: float, at: Vector3) -> HitResult:
	var p := Players.nearest(global_position)
	var kind := "bullet"
	if Combat.now.kind == &"slam":
		kind = "slam"
	elif Combat.now.weapon != null and not Combat.now.weapon.is_melee():   # (what each weapon feels like: its WeaponDef says; a shot you fired earlier: that weapon)
		kind = Combat.now.weapon.hit_word
	elif p != null and p.gun != null and p.arsenal.def() != null and not p.arsenal.def().is_melee():
		kind = p.arsenal.def().hit_word
	hit(kind, at)
	return HitResult.new()


## A punch, or a sword cut (the sword calls this too).
func take_punch(_amount: float, at: Vector3) -> HitResult:
	var p := Players.nearest(global_position)
	var blade: WeaponDef = Combat.now.weapon if Combat.now.weapon != null else (p.arsenal.def() if p != null and p.gun != null else null)
	hit(blade.hit_word if blade != null and blade.is_melee() else "punch", at)
	return HitResult.new()


## Hooked and punched on arrival (or a grapple strike).
func take_hook_punch(_amount: float, at: Vector3) -> HitResult:
	hit("hook", at)
	return HitResult.new()


## React to a hit: kind is bullet, shotgun, rail, punch, hook, sword or slam.
## Every hit moves him; a line shows at most every line_every seconds (or when he gets
## more upset). Pellets of one blast (same physics frame) are one reaction.
## by: (online, host) the friend whose hit it was (they showed it already).
func hit(kind: String, at: Vector3, by := 0) -> void:
	if not hit_reactions or talking:
		return
	var frame := Engine.get_physics_frames()
	if frame == _hit_frame:
		return
	_hit_frame = frame
	if NetNpcs.copies():   # (online, a friend) it shows now; the host's game takes it
		react(kind, at)
		Net.npcs.to_host("c_hit", [kind, at])
		return
	_wake()
	_streak += 1
	_streak_t = streak_reset
	mind.got_hit()
	react(kind, at)
	Net.npcs.to_friends("c_react", [kind, at], by)
	var tier := 2 if _streak >= meltdown_at else (1 if _streak >= streak_at else 0)
	Telemetry.log_event("npc_hit", {"npc": ID, "kind": kind, "streak": _streak})
	if _line_t >= line_every or tier > _tier or not _bark.visible:
		_tier = tier
		_line_t = 0.0
		var own := "hit_" + kind if dialogue.get_cues().has("hit_" + kind) else "hit_bullet"   # (a weapon with no lines of its own: the bullet ones)
		_say_from([own, "hit_streak", "hit_meltdown"][tier], bark_time, true)


## How a hit moves him (and the sound): the same on every screen.
func react(kind: String, at: Vector3) -> void:
	var away := global_position - at
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else global_basis.z
	var local := global_basis.inverse() * away   # which way he gets knocked, in his own space
	var push := 0.25
	match kind:
		"shotgun":
			push = 0.55
		"rail", "sniper":
			_spin += TAU
			push = 0.3
		"punch":
			push = 0.6
		"hook":
			_spin += TAU
			push = 0.8
		"sword":
			push = 0.35
			_set_tie(maxf(_tie.scale.y * 0.7, 0.15))   # shorter every cut
		"slam":
			_hop_v = 6.0
			push = 0.2
	_jolt_v += Vector3(local.z, 0.0, -local.x) * push * 14.0   # tips away from the hit
	_flinch_t = 0.0   # he stands back up to complain
	cue.emit(&"oof" if HitKinds.of(StringName(kind)).rough else &"squeak")   # (a body hit: its HitKind says)


## The jolt springs back, the spin finishes, the hop lands.
func _tick_hits(delta: float) -> void:
	_line_t += delta
	if _streak_t > 0.0:
		_streak_t -= delta
		if _streak_t <= 0.0:
			_streak = 0
			_tier = 0
			_save()   # (once he's calmed down, not every pellet)
	_jolt_v += (-_jolt * 160.0 - _jolt_v * 9.0) * delta   # a wobbly spring
	_jolt += _jolt_v * delta
	_jolt = _jolt.limit_length(0.9)
	if _spin > 0.0:
		var step := minf(_spin, 16.0 * delta)
		_spin -= step
		_body.rotation.y = wrapf(_body.rotation.y + step, -PI, PI)
	else:
		_body.rotation.y = lerp_angle(_body.rotation.y, 0.0, 1.0 - exp(-10.0 * delta))
	_body.rotation.x = _jolt.x
	_body.rotation.z = _jolt.z
	_hop_v -= 22.0 * delta
	_hop = maxf(_hop + _hop_v * delta, 0.0)
	if _hop <= 0.0:
		_hop_v = 0.0


# ---------------------------------------------------------------- idle (nobody's talking to him)

## The kinds he may do now (Lab switches).
func idle_allowed() -> Array:
	var out := []
	for a: String in ConsultantIdle.ACTS:
		if bool(get("do_" + a)):
			out.append(a)
	return out


## Start one (tests and the console can force any of them).
func start_act(what: String) -> void:
	if what == "":
		return
	idle.start(what, idle_time * randf_range(0.8, 1.25))
	_mutter_t = 1.0
	_bark.hide_line()
	Telemetry.log_event("npc_idle", {"npc": ID, "act": what})


func _stop_act() -> void:
	idle.stop()
	_idle_cd = idle_gap * randf_range(0.7, 1.4)


func _tick_idle(delta: float) -> void:
	_caught_t = maxf(_caught_t - delta, 0.0)
	if talking or _flinch_t > 0.0 or _streak > 0:
		return
	var dist := _player.global_position.distance_to(global_position) if _player != null else 999.0
	if idle.act == "":
		if not idle_acts or dist <= bark_range + 3.0:   # not while you're right there
			return
		_idle_cd -= delta
		if _idle_cd <= 0.0:
			start_act(idle.pick(idle_allowed()))
		return
	match idle.tick(delta):
		"ow":
			cue.emit(&"squeak")
			_say_from("idle_boxing_ow", OW_LINE_TIME, true)
			_mutter_t = 99.0
		"done":
			_stop_act()
			return
	if dist <= catch_range and idle.act != "nap":   # you walked up on him
		_say_from("caught_" + idle.act, bark_time, true)
		_catch()
		_bark_cd = bark_every
		return
	_mutter_t -= delta
	if _mutter_t <= 0.0 and not idle.pulled_muscle():
		_mutter_t = mutter_every
		if dist <= mutter_range:
			_say_from("idle_" + idle.act, minf(mutter_every - 0.5, bark_time))


## Woken from a nap (a scare, a hit or a talk).
func _wake() -> void:
	if idle.act == "nap":
		_catch()
	else:
		_stop_act()


## Caught at it: he stops, and brings it up if you talk to him soon.
func _catch() -> void:
	_caught = idle.act
	_caught_t = CAUGHT_TIME
	_stop_act()


## What you caught him at, by talking to him now or just before ("" = nothing): told once.
func _was_caught_at() -> String:
	if idle.act != "":
		_catch()
	var what := _caught if _caught_t > 0.0 else ""
	_caught = ""
	return what


# ---------------------------------------------------------------- barks

func _physics_process(delta: float) -> void:
	if _copy_tick(delta):
		return
	_player = Players.nearest_target(global_position)
	_flinch_t = maxf(_flinch_t - delta, 0.0)
	_tick_hits(delta)
	_tick_idle(delta)
	_bark_cd -= delta
	_animate(delta)
	if not barks or talking or _player == null or _bark_cd > 0.0 or _flinch_t > 0.0 or idle.act != "":
		return
	if _player.global_position.distance_to(global_position) <= bark_range:
		_bark_cd = bark_every
		_say_from("bark", bark_time)


## Show a line from a cue of his dialogue over his head (barks, flinches).
## force: say it even if another line is on its way (that one is dropped).
func _say_from(cue_name: String, time: float, force := false) -> void:
	if _fetching and not force:
		return
	_fetching = true
	_say_id += 1
	var id := _say_id
	var l: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue, cue_name, [{"him": mind}])
	if id != _say_id:
		return   # a newer line took over
	_fetching = false
	if l == null or not is_inside_tree():
		return
	show_line(l.text, time)
	Net.npcs.to_friends("c_say", [l.text, time])


## A line over his head for `time` seconds.
func show_line(text: String, time: float) -> void:
	_bark.who = mind.title()
	_bark.say(text, time)


# ---------------------------------------------------------------- look

## Breathing (puffing up). His words and the E on him stay where they are: they'd go up and down with it.
func _breathe(t: float) -> void:
	var puff := 1.0 + sin(t * 1.6) * 0.015
	_body.scale = Vector3(SIZE, SIZE * puff, SIZE)
	_bark.position.y = _words_at / puff


## He lies down (ConsultantBody, for his push-ups; 0 = he stands, 1 = he lies): his words and his title stay up, over his head, not where the top of it points, into the desk.
## (Over the spot where he stands: his head goes to and fro, and you'd be in and out of Text Range with it.)
func words_over_head(lying: float) -> void:
	if lying <= 0.0:   # (up again: as his scene has them)
		_bark.position = Vector3(0.0, _bark.position.y, 0.0)
		_tag.position = Vector3(0.0, _title_at, 0.0)
		return
	var up := Vector3.UP * SIZE
	_bark.global_position = Vector3(global_position.x, _head.global_position.y, global_position.z) + up * lerpf(_words_at - _head.position.y, WORDS_LYING, lying)
	_tag.global_position = _bark.global_position + up * (_title_at - _words_at)


func _animate(delta: float) -> void:
	# Ducks behind the desk while flinching; otherwise stands tall and puffs up a little.
	# What he's up to (ConsultantIdle) adds its pose on top: arms, head, how high he is, a prop.
	var p := idle.pose()
	var duck := 1.0 if _flinch_t > 0.0 else 0.0
	var k := 1.0 - exp(-12.0 * delta)
	_duck = lerpf(_duck, -1.0 * duck, 1.0 - exp(-18.0 * delta))
	_act_y = lerpf(_act_y, float(p.body_y), k)
	_body.position.y = _duck + _hop + _act_y
	_hitbox.position.y = _body.position.y + 1.05 * SIZE   # his body moves with him (ducked: only the head shows)
	var t := Time.get_ticks_msec() * 0.001
	_breathe(0.0 if duck > 0.0 else t)
	for i in _muscles.size():
		var to: Vector3 = p.arms[i]
		_muscles[i].rotation = _muscles[i].rotation.lerp(to, 1.0 - exp(-16.0 * delta))
	_head.rotation.x = lerpf(_head.rotation.x, float(p.head_x), k)
	_mirror.visible = p.prop == "mirror"
	_banana.visible = p.prop == "banana"
	_tag.visible = not (Talk.is_open and Talk.bubble == _bark) and Talk.passing.box_of(_bark) == null   # (his title is on the bubble you see then)
	_zzz.visible = bool(p.zzz)
	if _zzz.visible:   # z, z Z, z Z z... drifting up
		_zzz.text = ["z", "z Z", "z Z z"][int(t * 1.5) % 3]
		_zzz.position.y = 1.85 + fmod(t * 0.3, 0.3)
	if p.head_y != null:   # busy: his head goes where the act puts it
		_head.rotation.y = lerp_angle(_head.rotation.y, float(p.head_y), k)
	elif _player != null and _player.global_position.distance_to(global_position) < 14.0:   # looks at you when you're close
		var to := _player.global_position - _head.global_position
		var yaw := atan2(-to.x, -to.z) - global_rotation.y
		_head.rotation.y = lerp_angle(_head.rotation.y, clampf(wrapf(yaw, -PI, PI), -1.1, 1.1), 1.0 - exp(-6.0 * delta))
	else:
		_head.rotation.y = lerp_angle(_head.rotation.y, 0.0, 1.0 - exp(-3.0 * delta))


## After a talk his tie is back to full length (he says he's growing it out).
func _grow_tie() -> void:
	_set_tie(1.0)


## How long his tie is (1 = whole): it hangs from the knot.
func _set_tie(length: float) -> void:
	_tie.scale.y = length
	_tie.position.y = 1.24 - 0.19 * length


# ---------------------------------------------------------------- online (NetNpcs)
# Nothing below does anything when you play alone. The host's game runs him. A friend's PC shows
# a copy: the host's act, flinch, title, tie and lines; hits and scares there go to the host; a
# talk there runs on the friend's PC with his mind as the host has it, and goes back at the end.

## (friend) A frame as the host's copy: the look goes on, the thinking is the host's.
## True while he's a copy (the rest of his frame is skipped).
func _copy_tick(delta: float) -> bool:
	var copy := NetNpcs.copies()
	if copy != _was_copy:
		_was_copy = copy
		if not copy:   # back to your own game: he's yours again, as your save has him
			mind.from_dict(Progress.npc(ID))
			talking = false
			_talk_here = false
			idle.stop()
			_show_title(false)
			_grow_tie()
	if not copy:
		return false
	_player = Players.nearest_target(global_position)
	if idle.act != "":
		idle.t += delta
	_flinch_t = maxf(_flinch_t - delta, 0.0)
	_tick_hits(delta)
	_animate(delta)
	return true


## (host) How he is now, for friends: [act, seconds into it, pulled muscle, flinching,
## talking, title, tie length].
func net_state() -> Array:
	return [idle.act, idle.t, idle.pulled_muscle(), _flinch_t > 0.0, talking, mind.title_i, _tie.scale.y]


## (friend) The host says how he is.
func net_apply(s: Array) -> void:
	if s.size() < 7 or not s[0] is String:
		return
	idle.follow(s[0], float(s[1]), bool(s[2]))
	var flinching := bool(s[3])
	if flinching and not _net_flinch:
		cue.emit(&"squeak")
	_net_flinch = flinching
	_flinch_t = 0.3 if flinching else 0.0   # (kept up by every update while it lasts)
	if not _talk_here:
		talking = bool(s[4])
		if talking:
			_bark.hide_line()
		var tie := clampf(float(s[6]), 0.1, 1.0)
		if absf(tie - _tie.scale.y) > 0.01:
			_set_tie(tie)
	var title := clampi(int(s[5]), 0, ConsultantMind.LAST)
	if title != mind.title_i:
		mind.title_i = title
		_show_title(true)
		cue.emit(&"title_up")


## (host) A friend scared him (fired near him, dashed at him...).
func net_threat() -> void:
	_on_threat(0, Vector3.ZERO)


## (host) A friend wants to talk: he's theirs now. Returns [his mind, what they caught him at].
func net_talk_starts() -> Array:
	_tune()
	var caught := _was_caught_at()
	talking = true
	_bark.hide_line()
	Telemetry.log_event("npc_talk", {"npc": ID, "title": mind.title_i, "phase": mind.phase(), "talks": mind.talks, "friend": true})
	return [mind.to_dict(), caught]


## (friend) The host let you talk: the talk runs here, with his mind as the host has it.
func net_talk(d: Dictionary, caught: String) -> void:
	if Talk.busy():
		Net.npcs.to_host("c_done", [d])   # (can't now: give him back as he was)
		return
	mind.from_dict(d)
	_show_title(false)
	_talk_here = true
	_begin_talk(caught)
	Talk.start(dialogue, "start", [{"him": mind}], _bark)   # (his lines over his head, in his bubble's look)


## (host) A friend's talk ended: what he thinks now is what they left him with.
func net_talk_ended(d: Dictionary) -> void:
	var before := mind.title_i
	mind.from_dict(d)
	talking = false
	_grow_tie()
	_bark_cd = bark_every
	if mind.title_i != before:
		_on_title(mind.title_i)
	else:
		_save()


# ---------------------------------------------------------------- in the Lab (LabKnobs)

## The settings that only do something with a switch set: the Lab shows each only then.
## (Bark Range says when he starts his idle acts too.)
func lab_needs() -> Dictionary:
	var out := {"bark_every": {"barks": [true]}, "bark_range": {LabKnobs.ANY: [{"barks": [true]}, {"idle_acts": [true]}]}}
	for p: String in ["read_time", "read_chance", "read_cooldown", "flinch_time"]:
		out[p] = {"reads_attacks": [true]}
	for p: String in ["line_every", "streak_at", "meltdown_at", "streak_reset"]:
		out[p] = {"hit_reactions": [true]}
	for p: String in ["idle_gap", "idle_time", "mutter_every", "mutter_range", "catch_range"] + ConsultantIdle.ACTS.map(func(a: String) -> String: return "do_" + a):
		out[p] = {"idle_acts": [true]}
	return out


## Not in the Lab: nothing uses it yet.
func lab_leaves_out() -> Array:
	return ["quiet_radius"]
