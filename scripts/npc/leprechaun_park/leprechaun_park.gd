class_name LeprechaunPark
extends Node3D
## VERTIGO's park: an open, walled lawn south of the spawn, through the arch in the city's
## south wall, full of leprechauns (see Leprechaun): knee-high, every one different, all of
## them after you. Design: docs/design/leprechaun_park.md. Lines: dialogue/leprechauns.dialogue.
##
## Its parts:
##   ParkGrounds      the place (scenes/levels/vertigo/park.tscn: lawn, statue, fountain, bandstand, pond,
##                    hill, swings, benches, trees...), its shape, where they spend their time,
##                    ducks and pigeons
##   ParkSplats       the white splatters, one more each time you're caught
##   ParkCatchScreen  the green-out
## This script runs the crowd:
##   heat      you said maybe: the whole park gets worked up (more of them come, faster)
##   the catch enough of them on your legs at once: the screen goes green, giggling, you
##             wake on a bench, there's a new white splatter somewhere, the count goes up
##   barks     one line at a time across the park, fetched from the dialogue
##   memory    the count, the splatters and what each one remembers are saved

signal caught(count: int)

const ID := "leprechauns"
const DIALOGUE_PATH := "res://dialogue/leprechauns.dialogue"
const CENTER := ParkGrounds.CENTER   ## (the park's middle)
const POSES := ["stand", "walk", "sit", "lie", "dance", "swing", "fish", "grab"]   ## (online) LeprechaunLook.pose, by number
const NET_FLOATS := 9   ## (online) numbers per leprechaun: where (3), facing, swing tilt, pose, speed, head turn, shown
const NAMES := ["Seamus", "Paddy", "Fergus", "Declan", "Finn", "Colm", "Ronan", "Eamon", "Cormac",
	"Niall", "Darragh", "Ciaran", "Dermot", "Oisin", "Padraig", "Tadhg", "Lorcan", "Brendan"]
## Who's who (by place in NAMES): 7 bold, 4 shy, 3 grumpy, 4 drunk.
const KIND_OF := ["bold", "bold", "drunk", "shy", "bold", "grumpy", "bold", "shy", "drunk", "bold",
	"grumpy", "shy", "bold", "drunk", "grumpy", "shy", "bold", "drunk"]

@export_group("Noticing you")
@export var notice_range := 14.0      ## they notice you within this many metres
@export var lose_range := 26.0        ## ...and lose interest past this (or when you leave the park)
@export var bold_speed := 3.4         ## how fast a bold one waddles after you, in m/s (shy, grumpy and drunk ones are a bit slower)
@export var rush_heat := 3.0          ## after this many "maybe"s the whole park rushes you
@export var rush_mult := 1.6          ## ...this much faster
@export var heat_fade := 45.0         ## seconds for one "maybe" to wear off

@export_group("The catch")
@export var still_speed := 3.0        ## moving slower than this (m/s) counts as standing still: they can grab your legs
@export var grab_range := 0.9         ## how close one has to be to grab, in metres
@export var grab_delay := 0.5         ## seconds close to you (and you slow) before it grabs on
@export var pile_size := 4            ## this many on your legs at once and you're caught
@export var hold_slow := 0.2          ## each one on your legs takes this much of your speed (0.2 = 20%)
@export var kick_time := 2.5          ## seconds a kicked-off one waits before it can grab again (jump or dash to kick one off)
@export var fade_time := 2.4          ## how long the green-out lasts when you're caught, in seconds

@export_group("Hits and lines")
@export var pop_time := 6.0           ## seconds a popped one is gone before it comes back
@export var bark_every := 9.0         ## each one says something at most this often (seconds, a bit random)
@export var bark_gap := 1.6           ## at least this many seconds between two lines anywhere in the park
@export var snub_time := 40.0         ## after you say no, that one leaves you alone this long
@export var max_splatters := 60       ## the most white splatters kept in the park (the count keeps going)


var level: Level                        ## the VertigoLevel that builds us (level geometry goes there)
var grounds: ParkGrounds               ## the place itself
var splatters: ParkSplats
var player: Player
var heat := 0.0
var caught_count := 0
var leps: Array[Leprechaun] = []
var grabbers: Array[Leprechaun] = []
var dialogue: DialogueResource
var catching := false
var was_inside := false

var _catch_screen: ParkCatchScreen
var _crowd: Node3D                     ## the leprechauns hang here (world coordinates)
var _last_bark := -99.0
var _event_cd := {}
var _talker: Leprechaun
var _t := 0.0
var _splat_check := 0.0
var friend_grabs := {}           ## (online, host) a friend's stand-in -> the ones on their legs
var _friend_green := {}          ## (online, host) a friend's stand-in -> msec their green-out ends (nobody grabs them meanwhile)
var _held_n := 0                 ## (online, a friend) how many are on your legs (the host says)
var _was_copy := false
var _net_talk := false           ## (online, a friend) the talk going on is with one of the host's


## The park placed in the level (scenes/levels/vertigo/park.tscn); not there: added now (the level
## takes its pieces in after its code has run).
func _placed_grounds(lvl: Level) -> ParkGrounds:
	for g: Node in lvl.find_children("*", "ParkGrounds", true, false):
		return g as ParkGrounds
	var g := (load("res://scenes/levels/vertigo/park.tscn") as PackedScene).instantiate() as ParkGrounds
	lvl.add_child(g)
	return g


## Build everything (called by VERTIGO's _build, so the solid parts make it into the navmesh).
func build(lvl: Level) -> void:
	level = lvl
	position = CENTER
	add_to_group("leprechaun_park")
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)
	add_to_group("quiet_zones")
	grounds = _placed_grounds(lvl)
	dialogue = grounds.dialogue if grounds.dialogue != null else load(DIALOGUE_PATH) as DialogueResource   # (the scene holds it: read with the level)
	grounds.build(lvl)
	splatters = ParkSplats.new()
	splatters.name = "Splatters"
	splatters.position = -CENTER
	add_child(splatters)
	_crowd = Node3D.new()
	_crowd.name = "Leprechauns"
	_crowd.position = -CENTER
	add_child(_crowd)
	_load()
	_leprechauns()
	splatters.redraw()


var quiet_radius: float:   ## no enemy is sent in at the park or right by its gate (for an enemy spawner)
	get:
		return 40.0


# ---------------------------------------------------------------- the leprechauns

func _leprechauns() -> void:
	var saved: Dictionary = Progress.npc(ID).get("leps", {})
	var order := ["picnic", "fish", "jig", "wander", "swing", "nap", "picnic", "fish", "jig", "wander",
		"picnic", "fish", "swing", "jig", "nap", "wander", "picnic", "wander"]
	var used := {}
	for i in NAMES.size():
		var lep := Leprechaun.new()
		lep.name = "Leprechaun_" + NAMES[i]
		lep.park = self
		lep.mind.name = NAMES[i]
		lep.mind.kind = KIND_OF[i]
		lep.mind.from_dict(saved.get(NAMES[i], {}))
		lep.grab_slot = i
		lep.home = _free_spot(order[i], used)
		_crowd.add_child(lep)
		lep.dress(hash(NAMES[i]))
		lep.global_position = lep.home["pos"]
		lep.rotation.y = lep.home["yaw"]
		lep._sit_down()
		lep.cue.connect(func(c: StringName) -> void:
			Fx.mirror += int(c != &"coins")   # (online, host: friends hear it too; a pop's coins they make themselves)
			Sfx.play(String(c), lep.global_position + Vector3.UP * 0.4)
			Fx.mirror -= int(c != &"coins"))
		leps.append(lep)
		if lep.home.has("swing"):
			grounds.swings[int(lep.home["swing"])]["lep"] = lep


func _free_spot(act: String, used: Dictionary) -> Dictionary:
	for s: Dictionary in grounds.spots:
		if s["act"] == act and not used.has(s):
			used[s] = true
			return s
	for s: Dictionary in grounds.spots:   # none of that kind left: wander
		if s["act"] == "wander":
			return s
	return grounds.spots[0]


## Where a popped one comes back: its own spot.
func respawn_spot(lep: Leprechaun) -> Dictionary:
	return lep.home


# ---------------------------------------------------------------- running it

func _ready() -> void:
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_t += delta
	if player == null or not is_instance_valid(player):
		player = Players.local()
		if player == null:
			return
		_hook_player()
	if _copy_tick():
		return
	_tick_friends()
	heat = maxf(heat - delta / maxf(heat_fade, 1.0), 0.0)
	var inside_now := ParkGrounds.inside(player.global_position)
	if inside_now != was_inside:
		_crossed(inside_now)
		was_inside = inside_now
	# Your legs: each one on them slows you; enough of them and you're caught.
	if not catching:
		if not grabbers.is_empty() and not inside_now:
			for g: Leprechaun in grabbers.duplicate():
				let_go(g)
		player.held_mult = maxf(1.0 - hold_slow * grabbers.size(), 0.1) if not grabbers.is_empty() else 1.0
		if grabbers.size() >= pile_size:
			_catch()
	_tick_swings()
	_splat_check -= delta
	if _splat_check <= 0.0 and inside_now:
		_splat_check = 2.0
		_near_splat()


func _tick_swings() -> void:
	for s: Dictionary in grounds.swings:
		var lep: Leprechaun = s["lep"]
		var pivot: Node3D = s["pivot"]
		var busy := lep != null and lep.state == "act" and lep.home.has("swing")
		pivot.rotation.x = lerpf(pivot.rotation.x, sin(_t * 2.2 + pivot.global_position.x) * 0.55 if busy else 0.0, 0.1)
		if busy:
			var seat: Node3D = s["seat"]
			lep.global_position = seat.global_position + Vector3.UP * 0.03
			lep.rotation = Vector3(pivot.rotation.x, 0.0, 0.0)
		elif lep != null and lep.state != "act":
			lep.rotation.x = 0.0


## How many "maybe"s are still warm. Heat wears off smoothly; each one counts until it's fully gone.
func maybes() -> int:
	return ceili(heat - 0.001)


func nav_ready() -> bool:
	return level != null and level.nav_ready


func _hook_player() -> void:
	for l: Leprechaun in leps:
		(player as PhysicsBody3D).add_collision_exception_with(l)   # you walk through them (they're shin-high)
	player.jumped.connect(_kick_one)
	player.dashed.connect(_kick_one)
	player.dashed.connect(func() -> void: _event("b_dash"))
	var hook: Grapple = player.grapple
	if hook != null:
		hook.attached.connect(func(_d: float) -> void: _event("b_grapple"))
	player.own_blasted.connect(func(at: Vector3) -> void:   # (a blast of yours: an arrow, a bomb)
		if ParkGrounds.inside(at):
			_event("b_blast"))
	var gun: Gun = player.gun
	if gun != null:
		gun.player.arsenal.swapped.connect(func(w: int) -> void:   # (a weapon with lines of its own: a "b_<weapon id>" cue in the park's words)
			var d := Weapons.def(w)
			if d != null and dialogue != null and dialogue.get_cues().has("b_" + String(d.id)):
				_event("b_" + String(d.id)))


## You walked in or out of the park.
func _crossed(now_inside: bool) -> void:
	Telemetry.log_event("park_enter" if now_inside else "park_leave", {"caught": caught_count, "heat": snappedf(heat, 0.1)})
	if now_inside:
		var near := _nearest(player.global_position, 30.0)
		if near != null:
			bark(near, "b_boss" if randf() < 0.3 and not Progress.beaten.is_empty() else "b_enter", true)
	else:
		for l: Leprechaun in leps:
			if l.state == "follow":
				bark(l, "b_leave", true)
				break


# ---------------------------------------------------------------- your legs

func try_grab(lep: Leprechaun, on: Node3D = null) -> void:
	if on is FriendTarget:   # (online, host) a friend's legs
		_grab_friend(lep, on as FriendTarget)
		return
	if catching or grabbers.has(lep) or grabbers.size() >= 6:
		return
	grabbers.append(lep)
	lep.held_on = player
	lep.start_grab(grabbers.size() - 1)
	if grabbers.size() == 1 or randf() < 0.4:
		bark(lep, "b_grab", true)
	Telemetry.log_event("lep_grab", {"name": lep.mind.name, "on": grabbers.size()})


func let_go(lep: Leprechaun) -> void:
	grabbers.erase(lep)
	for t: Variant in friend_grabs.keys():
		if (friend_grabs[t] as Array).has(lep):
			(friend_grabs[t] as Array).erase(lep)
			_send_held(t)
	lep.release()


## Jumped or dashed: the newest one on your legs flies off.
func _kick_one() -> void:
	if grabbers.is_empty() or catching:
		return
	var lep: Leprechaun = grabbers.pop_back()
	lep.kicked(player.global_position)


# ---------------------------------------------------------------- the catch

func _catch() -> void:
	catching = true
	caught_count += 1
	Telemetry.log_event("caught", {"count": caught_count, "on": grabbers.size()})
	player.held_mult = 0.0
	if _catch_screen == null:
		_catch_screen = ParkCatchScreen.new()
		add_child(_catch_screen)
	_catch_screen.play(caught_count, fade_time, _while_green, _after_catch)
	for i in 4:   # giggling over the green
		get_tree().create_timer(0.2 + i * 0.35).timeout.connect(func() -> void: Sfx.play("giggle", null, 0.9, randf_range(0.85, 1.3)))
	caught.emit(caught_count)


## Under the green: everyone lets go, you're on a bench, there's a new splatter.
func _while_green() -> void:
	for g: Leprechaun in grabbers.duplicate():
		let_go(g)
	grabbers.clear()
	_drop_friend_grabs()
	heat = 0.0
	for l: Leprechaun in leps:
		if l.state != "popped":
			l.release()
	var b: Dictionary = grounds.benches[randi() % grounds.benches.size()]
	var f: Vector3 = b["f"]
	var p: Vector3 = b["pos"] + f * 0.9 + Vector3.UP * 0.1
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.rotation.y = atan2(-f.x, -f.z)
	add_splat()
	_save()


func _after_catch() -> void:
	catching = false
	player.held_mult = 1.0
	var near := _nearest(player.global_position, 25.0)
	if near != null:
		bark(near, "b_wake", true)


# ---------------------------------------------------------------- splatters

## A new white splatter somewhere in the park (it lands on whatever's there: grass, a
## bench, the statue, the gazebo roof, a tree; never on a leprechaun. Players are on
## a layer (Layers.PLAYER) the drop never hits, so it can't land on you either).
func add_splat() -> void:
	var skip: Array[RID] = []
	for l: Leprechaun in leps:
		skip.append(l.get_rid())
	splatters.max_splatters = max_splatters
	if splatters.add(skip):
		Net.npcs.park_changed()   # (online, host) friends see it too, and the count


## Standing by one: a leprechaun nearby says something about it (not too often).
func _near_splat() -> void:
	if _cooling("b_splat", 25.0) or not splatters.near(player.global_position, 2.5):
		return
	var near := _nearest(player.global_position, 10.0)
	if near != null:
		bark(near, "b_splat")
		_event_cd["b_splat"] = _t


# ---------------------------------------------------------------- barks

## One line over a leprechaun's head (one at a time across the park, unless forced).
func bark(lep: Leprechaun, cue: String, force := false) -> void:
	if NetNpcs.copies():
		return   # (online, a friend: the host's game says their lines)
	if lep == null or not is_instance_valid(lep) or lep.state == "popped" or dialogue == null:
		return
	if not force and _t - _last_bark < bark_gap:
		return
	_last_bark = _t
	if cue == "chat":
		_chat(lep)
		return
	if cue == "b_legend" and randf() < 0.3:   # sometimes the count instead
		cue = "b_caught_0" if caught_count == 0 else ("b_caught_few" if caught_count < 20 else "b_caught_lots")
	lep.mind.caught_total = caught_count
	lep.mind.bosses = Progress.beaten.keys()
	var l: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue, cue, [{"lep": lep.mind}])
	if l == null and cue == "b_boss":   # only bosses with no line of their own beaten: a plain hello
		l = await DialogueManager.get_next_dialogue_line(dialogue, "b_enter", [{"lep": lep.mind}])
	if l == null or not is_instance_valid(lep) or lep.state == "popped":
		return
	_show(lep, l.text, Speech.read_time(l.text))


## A line said into the air where something just happened (a popped one's last words).
func bark_text(at: Vector3, cue: String, mind: LeprechaunMind) -> void:
	var near := _nearest(at, 6.0)
	if near != null:
		bark(near, cue, true)
	var _unused := mind


## Two of them talking to each other as you pass.
func _chat(a: Leprechaun) -> void:
	var b: Leprechaun = null
	var best := 6.0
	for l: Leprechaun in leps:
		if l != a and l.state not in ["popped", "grab"] and l.global_position.distance_to(a.global_position) < best:
			best = l.global_position.distance_to(a.global_position)
			b = l
	if b == null:   # nobody to talk to: a line of its own instead
		_last_bark = -99.0
		bark(a, "b_legend")
		return
	var l: DialogueLine = await DialogueManager.get_next_dialogue_line(dialogue, "chat", [{"lep": a.mind}])
	if l == null:
		return
	var halves := l.text.split("||")
	_show(a, halves[0].strip_edges(), Speech.read_time(halves[0]))
	if halves.size() > 1 and is_instance_valid(b):
		await get_tree().create_timer(1.9).timeout
		if is_instance_valid(b) and b.state != "popped":
			_show(b, halves[1].strip_edges(), Speech.read_time(halves[1]))


## Something you did that they comment on (each kind at most every 8 s).
## at: where (default: you; online on the host a friend's spot).
func _event(cue: String, at: Variant = null) -> void:
	if player == null:
		return
	var where: Vector3 = at if at is Vector3 else player.global_position
	if not ParkGrounds.inside(where) or _cooling(cue, 8.0):
		return
	var near := _nearest(where, 14.0)
	if near != null:
		_event_cd[cue] = _t
		bark(near, cue, true)


func _cooling(cue: String, gap: float) -> bool:
	return _t - float(_event_cd.get(cue, -99.0)) < gap


func _nearest(at: Vector3, within: float) -> Leprechaun:
	var best: Leprechaun = null
	var bd := within
	for l: Leprechaun in leps:
		if l.state in ["popped"] or l.talking:
			continue
		var d := l.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = l
	return best


## One got popped: a neighbour comments.
func on_popped(lep: Leprechaun) -> void:
	Telemetry.log_event("lep_pop", {"name": lep.mind.name})
	_save()
	for l: Leprechaun in leps:
		if l != lep and l.state != "popped" and l.global_position.distance_to(lep.global_position) < 10.0:
			get_tree().create_timer(0.8).timeout.connect(func() -> void: bark(l, "b_hit_other", true))
			return


# ---------------------------------------------------------------- talking

func talk_to(lep: Leprechaun) -> void:
	if NetNpcs.copies():   # (online, a friend) the host has it: ask
		Net.npcs.to_host("p_talk", [leps.find(lep)])
		return
	_talker = lep
	lep.talking = true
	lep.hide_line()
	lep.mind.begin()
	lep.mind.caught_total = caught_count
	lep.mind.bosses = Progress.beaten.keys()
	if not Talk.ended.is_connected(_on_talk_ended):
		Talk.ended.connect(_on_talk_ended)
	Telemetry.log_event("lep_talk", {"name": lep.mind.name, "kind": lep.mind.kind, "last": lep.mind.last})
	Talk.start(dialogue, "start", [{"lep": lep.mind}], lep.line_label())   # (its lines over its head)


func _on_talk_ended(_walked_off: bool) -> void:
	var lep := _talker
	_talker = null
	if lep == null or not is_instance_valid(lep):
		return
	lep.talking = false
	if _net_talk:   # (online, a friend) your answer goes to the host's park
		_net_talk = false
		Net.npcs.to_host("p_done", [leps.find(lep), lep.mind.to_dict(), lep.mind.answer])
		return
	_after_answer(lep, lep.mind.answer)


## What your answer does: no, it sulks off; maybe, the whole park hears it.
func _after_answer(lep: Leprechaun, a: String) -> void:
	Telemetry.log_event("lep_answer", {"name": lep.mind.name, "answer": a})
	if a == "no":
		lep.snub_t = snub_time
		lep.noticed = false
		if lep.state == "popped":   # (hit while you talked: it comes back on its own, or it would walk about unseen for good)
			_save()
			return
		lep.state = "go"
		get_tree().create_timer(2.5).timeout.connect(func() -> void:
			if is_instance_valid(lep):
				bark(lep, "b_no_sulk", true))
	elif a == "maybe":
		answer_maybe(lep)
	_save()


## "Maybe": the whole park hears it.
func answer_maybe(from: Leprechaun) -> void:
	heat += 1.0
	var shouted := 0
	for l: Leprechaun in leps:
		if l.state == "popped" or l.global_position.distance_to(from.global_position) > 35.0:
			continue
		l.noticed = true
		l.snub_t = 0.0
		l.heart()
		if l != from and shouted < 2:
			shouted += 1
			get_tree().create_timer(0.6 + shouted * 0.9).timeout.connect(func() -> void: bark(l, "b_maybe_shout", true))


# ---------------------------------------------------------------- saving

func _load() -> void:
	var d := Progress.npc(ID)
	caught_count = int(d.get("caught", 0))
	splatters.splats = (d.get("splats", []) as Array).duplicate(true)
	grounds.show_count(caught_count)


func _save() -> void:
	if NetNpcs.copies():
		return   # (the host's game remembers the park, not yours)
	var minds := {}
	for l: Leprechaun in leps:
		minds[l.mind.name] = l.mind.to_dict()
	Progress.save_npc(ID, {"caught": caught_count, "splats": splatters.splats, "leps": minds})
	grounds.show_count(caught_count)




# ---------------------------------------------------------------- online (NetNpcs)
# The host's game runs the park. The leprechauns go after whoever is nearest, friends too
# (their stand-ins, FriendTarget); a friend's legs, kicks and catch are counted here and
# shown on their screen. A friend's PC shows copies of the leprechauns, the host's count and
# splatters, and the host's lines.

## Who a leprechaun at `at` goes after: the nearest player in the park (else the nearest).
func target_for(at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for t: Node3D in Players.targets():
		if t is FriendTarget and int(_friend_green.get(t, 0)) > Time.get_ticks_msec():
			continue   # (green: on a bench, waking up)
		var d := at.distance_to(t.global_position) + (0.0 if ParkGrounds.inside(t.global_position) else 1000.0)
		if d < best_d:
			best_d = d
			best = t
	return best if best != null else player


## How fast someone is going, flat (standing still = they can be grabbed).
func speed_of(t: Node3D) -> float:
	if t == null:
		return 0.0
	var v: Vector3 = t.get("velocity")
	return Vector2(v.x, v.z).length()


## A line over one's head (and, hosting, over its copy on friends' screens).
func _show(lep: Leprechaun, text: String, time: float) -> void:
	lep.show_line(text, time)
	Net.npcs.to_friends("p_line", [leps.find(lep), text, time])


func _grab_friend(lep: Leprechaun, t: FriendTarget) -> void:
	if int(_friend_green.get(t, 0)) > Time.get_ticks_msec():
		return
	var list: Array = friend_grabs.get(t, [])
	if list.has(lep) or list.size() >= 6:
		return
	list.append(lep)
	friend_grabs[t] = list
	lep.held_on = t
	lep.start_grab(list.size() - 1)
	if list.size() == 1 or randf() < 0.4:
		bark(lep, "b_grab", true)
	_send_held(t)


func _send_held(t: Variant) -> void:
	if t is FriendTarget and is_instance_valid(t) and is_instance_valid((t as FriendTarget).friend):
		Net.npcs.to_friend((t as FriendTarget).friend.peer_id, "p_held", [(friend_grabs.get(t, []) as Array).size()])


func _drop_friend_grabs() -> void:
	for t: Variant in friend_grabs.keys():
		for g: Leprechaun in (friend_grabs[t] as Array).duplicate():
			g.release()
		friend_grabs[t] = []
		_send_held(t)
	friend_grabs.clear()


## (host) Each frame: friends who left the park are let go; enough on a friend's legs and they're caught.
func _tick_friends() -> void:
	for t: Variant in friend_grabs.keys():
		var list: Array = friend_grabs[t]
		if not is_instance_valid(t) or not (t as Node3D).is_inside_tree() or not ParkGrounds.inside((t as Node3D).global_position):
			for g: Leprechaun in list.duplicate():
				g.release()
			friend_grabs.erase(t)
			_send_held(t)
		elif list.size() >= pile_size:
			_catch_friend(t as FriendTarget)


## (host) A friend jumped or dashed: the newest one on their legs flies off.
func kick_friend(peer: int, dashed: bool) -> void:
	for t: Variant in friend_grabs.keys():
		if is_instance_valid(t) and is_instance_valid((t as FriendTarget).friend) and (t as FriendTarget).friend.peer_id == peer:
			var list: Array = friend_grabs[t]
			if dashed:
				_event("b_dash", (t as Node3D).global_position)
			if not list.is_empty():
				var lep: Leprechaun = list.pop_back()
				lep.kicked((t as Node3D).global_position)
				_send_held(t)
			return


## (host) A friend is caught: the count goes up, they get the green-out and a bench on their
## screen, everyone lets go, and under the green there's a new splatter.
func _catch_friend(t: FriendTarget) -> void:
	caught_count += 1
	Telemetry.log_event("caught", {"count": caught_count, "on": (friend_grabs.get(t, []) as Array).size(), "friend": true})
	for g: Leprechaun in (friend_grabs.get(t, []) as Array).duplicate():
		g.release()
	friend_grabs.erase(t)
	_friend_green[t] = Time.get_ticks_msec() + int(fade_time * 1000.0) + 500
	heat = 0.0
	for l: Leprechaun in leps:
		if l.state == "follow":
			l.release()
	var b: Dictionary = grounds.benches[randi() % grounds.benches.size()]
	var f: Vector3 = b["f"]
	var peer := t.friend.peer_id if is_instance_valid(t.friend) else 0
	Net.npcs.to_friend(peer, "p_caught", [caught_count, b["pos"] + f * 0.9 + Vector3.UP * 0.1, atan2(-f.x, -f.z)])
	get_tree().create_timer(fade_time * 0.5).timeout.connect(func() -> void:
		add_splat()
		_save())


## (host) The park for friends: [version, heat, every leprechaun's NET_FLOATS numbers].
func net_state() -> Array:
	var all := PackedFloat32Array()
	for l: Leprechaun in leps:
		var at := l.global_position
		all.append_array([at.x, at.y, at.z, l.rotation.y, l.rotation.x, float(maxi(POSES.find(l.look.pose), 0)),
			l.look.move_speed, l.look.head_turn, (1.0 if l.visible else 0.0) + (2.0 if l.state not in ["popped", "grab"] else 0.0)])
	return [Net.npcs.park_version, heat, all]


## (friend) One leprechaun where the host had it (a NetTracks frame: clock, where, facing, 0, the rest).
func net_place(i: int, f: Array) -> void:
	var l := leps[i]
	if f.size() < 9:
		return
	l.global_position = f[1]
	l.rotation.y = float(f[2])
	l.rotation.x = float(f[4])
	l.look.pose = POSES[clampi(int(round(float(f[5]))), 0, POSES.size() - 1)]
	l.look.move_speed = float(f[6])
	l.look.head_turn = float(f[7])
	var flags := int(round(float(f[8])))
	if Time.get_ticks_msec() > l.net_hide_until:
		l.visible = flags & 1 != 0
	var solid := flags & 2 != 0
	l._col.disabled = not solid
	if solid != l.is_in_group("hittable"):
		if solid:
			l.add_to_group("hittable")
		else:
			l.remove_from_group("hittable")
	l._usable(solid)


## (friend) The park's count and splatters, as the host's game has them.
func net_take_state(count: int, splats: Array) -> void:
	caught_count = maxi(count, 0)
	var good: Array = []
	for s: Variant in splats:
		if s is Array and (s as Array).size() == 9:
			good.append((s as Array).duplicate())
	splatters.splats = good
	splatters.redraw()
	grounds.show_count(caught_count)


## (host) A friend wants to talk to this one: it's theirs now. Returns [its mind, the count].
func net_talk_starts(lep: Leprechaun) -> Array:
	lep.talking = true
	lep.hide_line()
	Telemetry.log_event("lep_talk", {"name": lep.mind.name, "kind": lep.mind.kind, "last": lep.mind.last, "friend": true})
	return [lep.mind.to_dict(), caught_count]


## (friend) The host let you talk to it: the talk runs here.
func net_talk(lep: Leprechaun, d: Dictionary, count: int) -> void:
	if Talk.busy():
		Net.npcs.to_host("p_done", [leps.find(lep), d, ""])
		return
	lep.mind.from_dict(d)
	_talker = lep
	_net_talk = true
	lep.talking = true
	lep.hide_line()
	lep.mind.begin()
	lep.mind.caught_total = count
	lep.mind.bosses = Progress.beaten.keys()
	if not Talk.ended.is_connected(_on_talk_ended):
		Talk.ended.connect(_on_talk_ended)
	Talk.start(dialogue, "start", [{"lep": lep.mind}], lep.line_label())   # (its lines over its head)


## (host) A friend's talk with one ended: their answer counts like yours.
func net_talk_ended(lep: Leprechaun, d: Dictionary, answer: String) -> void:
	lep.mind.from_dict(d)
	lep.talking = false
	_after_answer(lep, answer)


## (friend) How many are on your legs (they slow you down).
func net_held(n: int) -> void:
	_held_n = clampi(n, 0, 6)


## (friend) You're caught: the green-out, and you wake on the bench the host picked.
func net_caught(count: int, at: Vector3, yaw: float) -> void:
	if catching or player == null:
		return
	catching = true
	caught_count = maxi(count, caught_count)
	_held_n = 0
	player.held_mult = 0.0
	if _catch_screen == null:
		_catch_screen = ParkCatchScreen.new()
		add_child(_catch_screen)
	_catch_screen.play(caught_count, fade_time, func() -> void:
		player.global_position = at
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		player.rotation.y = yaw, func() -> void:
		catching = false
		player.held_mult = 1.0)
	for i in 4:
		get_tree().create_timer(0.2 + i * 0.35).timeout.connect(func() -> void: Sfx.play("giggle", null, 0.9, randf_range(0.85, 1.3)))
	Telemetry.log_event("caught", {"count": caught_count, "online": true})


## (friend) A frame as the host's copy. True while it is (the rest of the frame is skipped).
func _copy_tick() -> bool:
	var copy := NetNpcs.copies()
	if copy != _was_copy:
		_was_copy = copy
		if not copy:   # back to your own game: your park again, as your save has it
			_held_n = 0
			_net_talk = false
			_load()
			splatters.redraw()
			var saved: Dictionary = Progress.npc(ID).get("leps", {})
			for l: Leprechaun in leps:
				l.mind.from_dict(saved.get(l.mind.name, {}))
				l.visible = true
				l.talking = false
				l.release()
				l._usable(true)
				l._col.disabled = false
				if not l.is_in_group("hittable"):
					l.add_to_group("hittable")
				l.state = "go"
			player.held_mult = 1.0
	if not copy:
		return false
	if not catching:
		player.held_mult = maxf(1.0 - hold_slow * _held_n, 0.1) if _held_n > 0 else 1.0
	return true


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Leprechauns"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
