class_name Hunter
extends Critter
## Hunter: a lean, quick pack animal (see HunterPack). Circles you with the others; when
## the pack gives it the turn it runs in weaving side to side, crouches and glows for a
## moment, snaps a short lunge, then pulls back out to the ring - that pull-back is your
## window. Fragile: hit it and it hops aside. Jumps between floors on jump links, like
## the charger. Sees some attacks coming while it circles and hops aside (Lab: Reading you).

@export_group("Hunter")
@export var circle_speed := 8.0   ## how fast it moves round the ring, in m/s
@export var strike_speed := 11.0   ## how fast it runs in on its turn, in m/s (you run 9.5)
@export var weave := 3.0   ## how far it swerves side to side running in, in metres (0 = a straight line)
@export var strike_range := 3.0   ## it crouches to lunge when this close, in metres
@export var windup := 0.3   ## seconds it crouches and glows before the lunge: your warning
@export var lunge_speed := 16.0   ## how fast the lunge moves, in m/s
@export var lunge_time := 0.18   ## how long the lunge lasts, in seconds
@export var damage := 12.0   ## damage of the lunge
@export var retreat_time := 0.9   ## seconds it spends running back out after a lunge: your window to hit it
@export var dodge_speed := 9.0   ## hit, it hops sideways this fast (m/s)...
@export var dodge_cooldown := 1.5   ## ...at most once every this many seconds
@export var can_leap := true   ## it jumps between floors where the level has a jump link
@export var leap_windup := 0.25   ## seconds it crouches before a jump
@export var leap_clear := 1.2   ## how high above the landing its jump arcs, in metres
@export var leap_cooldown := 1.0   ## seconds after landing before it can jump again
@export_group("Reading you")
@export var reads_attacks := true   ## it sees some attacks coming and hops out of the way while it circles: a long aim or a rail charge at it, a dash or a slam at it (never mid-lunge: that stays your window)
@export var read_time := 0.25   ## seconds it takes to react once it sees one (higher = slower, easier to catch)
@export_range(0.0, 1.0) var read_chance := 0.5   ## how often it reacts to an attack it sees (1 = every time, 0 = never)
@export var read_cooldown := 2.5   ## after hopping away from one, it can't react again for this many seconds: bait a hop, then hit it

enum S { IDLE, CIRCLE, RUN_IN, WINDUP, LUNGE, RETREAT, DODGE }
var state := S.IDLE
var pack: HunterPack

var _t := 0.0
var _weave_t := 0.0
var _lunge_dir := Vector3.FORWARD
var _hit_done := false
var _dodge_cd := 0.0
var _wander := Vector3.ZERO
var _wander_t := 0.0
var sense: ThreatSense


func _init() -> void:
	kind = "hunter"
	coins = 2
	color = Color(0.62, 0.36, 0.95)
	body_radius = 0.42
	body_height = 1.35
	head_height = 0.95
	max_health = 16.0
	aggro_range = 30.0
	forget_range = 50.0


func _ready() -> void:
	super._ready()
	sense = ThreatSense.attach(self, ThreatReader.AIM | ThreatReader.CHARGE | ThreatReader.DASH | ThreatReader.SLAM, _on_attack_seen)


func _build_visual() -> void:
	super._build_visual()
	var ear_mat := Shapes.lit(color.darkened(0.3))
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = Shapes.cylinder(0.0, 0.13, 0.35, 12)
		ear.material_override = ear_mat
		ear.position = Vector3(side * 0.2, body_height + 0.05, 0.0)
		ear.rotation.z = -side * 0.35
		visual.add_child(ear)


func _think(delta: float) -> void:
	_t -= delta
	_dodge_cd -= delta
	if leaping:
		if update_leap(delta, leap_windup, leap_clear, leap_cooldown) and state == S.RUN_IN:
			nav.reset()
		return
	if aggro and pack != null and state == S.IDLE:
		pack.alert()
	match state:
		S.IDLE:
			tell(0.0)
			_wander_t -= delta
			if _wander_t <= 0.0:
				_wander_t = randf_range(1.5, 3.5)
				_wander = home + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
			walk_toward(_wander, 3.0, delta)
			face(global_position + velocity, delta, 6.0)
			if aggro:
				state = S.CIRCLE
				_t = randf_range(0.6, 1.2)   # find its spot in the ring before anyone goes in
		S.CIRCLE:
			if not aggro:
				state = S.IDLE
				return
			tell(0.0)
			var slot := pack.slot_for(self, player.global_position) if pack != null else player.global_position
			var step := nav.next(self, slot, delta)
			if can_leap and start_leap_if_ready(leap_windup):
				return
			walk_toward(step, circle_speed, delta, 50.0)
			face(player.global_position, delta, 8.0)
			if _t <= 0.0 and (pack == null or pack.ask_turn(self)):
				state = S.RUN_IN
				_weave_t = randf() * TAU
				Sfx.play("windup", global_position, 0.35, 1.6)
		S.RUN_IN:
			var to := player.global_position - global_position
			var flat := Vector2(to.x, to.z).length()
			var step := nav.next(self, player.global_position, delta)
			if can_leap and start_leap_if_ready(leap_windup):
				return
			if not nav.detour and flat > strike_range + 1.0:   # weave on the open run in
				_weave_t += delta * 5.0
				var side := Vector3(-to.z, 0, to.x).normalized()
				step += side * sin(_weave_t) * weave
			walk_toward(step, strike_speed, delta, 60.0)
			face(player.global_position, delta, 12.0)
			tell(0.25)
			if flat < strike_range and absf(to.y) < 1.8 and is_on_floor():
				state = S.WINDUP
				_t = windup
			elif not aggro:
				_back_out()
		S.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 50.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 50.0 * delta)
			face(player.global_position, delta, 16.0)
			tell(1.0 - _t / windup)
			visual.scale = Vector3(1.15, 0.8, 1.15)
			if _t <= 0.0:
				var to := player.global_position - global_position
				to.y = 0.0
				_lunge_dir = to.normalized() if to.length() > 0.1 else forward()
				state = S.LUNGE
				_t = lunge_time
				_hit_done = false
				visual.scale = Vector3(0.85, 1.15, 0.85)
		S.LUNGE:
			tell(1.0)
			velocity.x = _lunge_dir.x * lunge_speed
			velocity.z = _lunge_dir.z * lunge_speed
			if not _hit_done:
				var d := player.global_position - global_position
				if Vector2(d.x, d.z).length() < body_radius + 1.0 and absf(d.y) < 1.6:
					_hit_done = true
					player.call("take_hit", damage, _lunge_dir, "hunter")
			if _t <= 0.0:
				_back_out()
		S.RETREAT:
			tell(0.0)
			visual.scale = Vector3.ONE
			var slot := pack.slot_for(self, player.global_position) if pack != null else home
			walk_toward(nav.next(self, slot, delta), strike_speed, delta, 50.0)
			face(global_position + velocity, delta, 10.0)
			if _t <= 0.0:
				state = S.CIRCLE if aggro else S.IDLE
				_t = 0.5
		S.DODGE:
			if _t <= 0.0 and is_on_floor():
				state = S.CIRCLE if aggro else S.IDLE
				_t = 0.5


## Done with its turn: run back out to the ring (the window to punish it).
func _back_out() -> void:
	state = S.RETREAT
	_t = retreat_time
	if pack != null:
		pack.end_turn(self)


## Hit and still standing: hop sideways (once in a while), dropping its turn.
func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	super._on_damaged(amount, at, crit)
	if health.is_dead or _dodge_cd > 0.0 or leaping or player == null:
		return
	_dodge_cd = dodge_cooldown
	_hop_aside(ThreatReader.flat(global_position - player.global_position))


## It saw an attack coming (ThreatSense): hop out of its way - only while circling
## (on its turn it's committed, and pulling back is your window).
func _on_attack_seen(_kind: int, travel: Vector3) -> void:
	if state != S.CIRCLE or leaping or not is_on_floor() or health.is_dead or staggered():
		return
	_hop_aside(travel)
	Sfx.play("dash", global_position, 0.4, 1.4)
	sense.acted()


## Hop sideways across the attack's path (and a little back along it).
func _hop_aside(travel: Vector3) -> void:
	var side := Vector3(-travel.z, 0, travel.x) * (1.0 if randf() < 0.5 else -1.0)
	velocity = side * dodge_speed + travel * 3.0 + Vector3.UP * 4.5
	state = S.DODGE
	_t = 0.2
	tell(0.0)
	visual.scale = Vector3.ONE
	if pack != null:
		pack.end_turn(self)


func _on_death() -> void:
	state = S.IDLE
	tell(0.0)
	visual.scale = Vector3.ONE
	if pack != null:
		pack.member_died(self)


## Staggered (a hook punch): the lunge or its wind-up is off; it starts over.
func _on_stagger() -> void:
	state = S.IDLE
	_t = 0.0
	_hit_done = true
	visual.scale = Vector3.ONE
