class_name Argosy
extends BossBase
## ARGOSY - the sky boss. A huge ray (36 m across) with the ruins of something on its back,
## circling THE SHOALS. You don't fight it from the ground: you board it.
##   Fins    - four glowing lanterns along its wings. Shooting them draws it in: fill the
##             lure (the boss bar line) and it swoops low past your rock. It also swoops by
##             itself now and then. Fins barely hurt it.
##   Board   - as it swoops past (a faint wind trail shows its line a moment before), hook
##             it: the four gold rings on its back are the easiest to catch. It's a moving
##             floor: it carries you.
##   Vents   - three vents along its spine, one open at a time while you ride. SLAM an open
##             vent (crouch in the air) for a huge hit; it seals. Seal all three in one ride
##             and it falters, wide open. Shots and cuts into an open vent do far less.
##   Ride    - it doesn't want you there. Bank: it tilts and you slide (walk uphill, or hold
##             a rope). Shake-off: one wing lifts with a whistle, then it tips hard - only a
##             rope hooked to it keeps you on. Spines: rows of spines burst up along its back
##             (red lines first): jump them. Plunge: it dives into the clouds with you.
##   Rocks   - from a rock it strafes you (a line of bolts across your rock: step aside),
##             gusts you off (wings up, then a blast: hook something to hold on), and if you
##             camp one rock it dives through it and breaks it for good (its shadow and a
##             red pulse come first).
##   Reading - it passes higher if you board it easily, lower if you keep missing; it
##             swoops from a new side each time; camping gets your rock smashed; holding a
##             rope the whole ride gets you plunged; drinking a heal in its sight brings a
##             strafe.
## Phase 2 (2/3 health): the storm - the clouds rise and swallow the low rocks, lightning hits
## rocks (blue flicker first: get off, and off any rope hooked to it), and small fliers drop
## from its belly. Phase 3 (1/3): it hunts - it stops circling, dives into the clouds and
## bursts up beside your rock (a ring on the clouds first), all vents open, and it tries to
## shake you off much more often.

# ---------------------------------------------------------------- knobs

@export_group("Flight")
@export_range(0.5, 2.0, 0.05) var size := 1.0:   ## how big it is (1 = 36 m across). Bigger is easier to hit and to land on, and more imposing
	set(v):
		size = v
		if is_node_ready():
			_apply_size()
@export var cruise_speed := 17.0     ## how fast it flies its circle round the rocks, in m/s
@export var ride_speed := 9.0        ## how fast it flies while you're on its back (slower: you can keep your footing)
@export var turn_rate := 55.0        ## how fast it can turn, in degrees per second (lower = wider, lazier turns)
@export var circle_radius := 58.0    ## how far from the middle it circles, in metres (the rocks reach about 44)
@export var circle_height := 24.0    ## how high it circles, in metres
@export var wing_flap := 2.4         ## how far its wingtips swing up and down as it flies, in metres (looks)

@export_group("Boarding")
@export var swoop_every := 16.0      ## seconds between the swoops it makes by itself (shoot the fins to bring one sooner)
@export var lure_need := 260.0       ## damage on its fins that brings a swoop at once (rifle: about 12 hits; rail: 2)
@export var fin_mult := 0.25         ## how much of a hit on a fin hurts ARGOSY itself (0.25 = a quarter)
@export var swoop_clear := 5.0       ## how far above your rock its belly passes on a swoop, in metres (it adjusts this as it learns you)
@export var swoop_speed := 15.0      ## how fast it passes on a swoop, in m/s
@export var learn_step := 0.6        ## after each swoop it passes this much higher (you boarded) or lower (you missed), in metres

@export_group("On its back")
@export var vent_open_time := 4.0    ## seconds each vent stays open while you ride
@export var vent_slam_mult := 10.0   ## a slam on an open vent does this many times the slam's damage (the big hit)
@export var vent_melee_mult := 2.0   ## cuts and punches into an open vent: this many times their damage
@export var vent_gun_mult := 0.5     ## shots into an open vent: this share of their damage
@export var hide_mult := 0.08        ## hits anywhere else on its back or wings (0.08 = almost nothing)
@export var belly_mult := 0.25       ## hits on its belly, from below
@export var falter_time := 3.0       ## seal all three vents in one ride: it falters this long, everything hits hard
@export var open_mult := 1.5         ## while it falters, hits on its back do this much (x the vent numbers)
@export var ride_gap := 2.2          ## seconds between its tricks while you ride (phase 2 and 3 are quicker)
@export var shake_after := 9.0       ## after this long on its back, the next trick is always a shake-off (phase 3: half)
@export var shake_windup := 1.2      ## seconds the shake-off's tell lasts (one wing lifts, a whistle)
@export var bank_angle := 35.0       ## how far it tilts when it banks, in degrees
@export var bank_slide := 6.0        ## how fast you slide down its back when it banks, in m/s (you run 9.5)
@export var spine_damage := 14.0     ## damage from its spines
@export var throw_damage := 8.0      ## damage when it throws you off
@export var hold_limit := 5.0        ## hang on a rope this long in one ride and its next trick is a plunge into the clouds

@export_group("From a rock")
@export var camp_time := 6.0         ## seconds on one rock before it comes for that rock
@export var gust_windup := 1.0       ## seconds its wings rise before a gust
@export var gust_push := 16.0        ## how hard a gust throws you, in m/s (a rope holds you)
@export var gust_damage := 6.0
@export var smash_windup := 1.8      ## seconds between the red pulse on your rock and its dive through it
@export var smash_damage := 25.0
@export var min_rocks := 5           ## it never breaks a rock if that would leave fewer than this many
@export var strafe_bolts := 9        ## bolts in a strafe
@export var strafe_damage := 12.0
@export var bolt_speed := 34.0

@export_group("Storm (phase 2)")
@export var phase3_at := 0.33        ## phase 3 starts at this share of its health
@export var phase3_speed := 1.35     ## phase 3 tells and pauses are this much faster
@export var strike_every := 7.0      ## seconds between lightning strikes on rocks
@export var strike_warn := 1.3       ## seconds a rock flickers before the lightning hits
@export var strike_damage := 18.0
@export var remoras := 3             ## small fliers it drops at once
@export var remora_every := 15.0     ## seconds between drops
@export var remora_hp := 40.0         ## a remora's health (a rifle bullet does about 10)
@export var remora_life := 24.0       ## seconds a remora lasts before it gives up and falls away
@export var remora_speed := 10.0      ## how fast remoras drift after you, in m/s
@export var remora_dart_speed := 22.0 ## how fast a remora darts at you, in m/s (more = harder to dodge)
@export var remora_damage := 8.0      ## damage of a remora that hits you

@export_group("Hunt (phase 3)")
@export var breach_warn := 1.6       ## seconds the ring shows on the clouds before it bursts up
@export var breach_hover := 2.6      ## seconds it hangs beside your rock after bursting up (jump or hook on)
@export var breach_damage := 30.0    ## damage if you're right over the spot it bursts up through

@export_group("Fight")
@export var souls_rules_fight := true   ## the fight uses souls rules (no regen, the usual heals)
@export var punish_heals := true        ## drinking a heal where it can see you brings a strafe

# ---------------------------------------------------------------- shape (metres at size 1)

const HALF_SPAN := 18.0
const DECK_Y := 2.75                      ## top of the stone deck on its back
const BELLY_Y := -1.8
const VENT_Z := [-3.0, 0.5, 3.6]
const ANCHORS := [Vector3(-2.7, 0.0, -5.0), Vector3(2.7, 0.0, -5.0), Vector3(-2.7, 0.0, 5.0), Vector3(2.7, 0.0, 5.0)]
const PILLAR_H := 2.2
const FIN_X := [-13.0, -7.5, 7.5, 13.0]
const SPINE_ROWS := [-5.4, -3.6, -1.8, 0.0, 1.8, 3.6, 5.4]
const RIDE_ATTACKS := [&"bank", &"shake", &"spines", &"plunge"]
const EDGE_COLOR := Color(0.35, 0.85, 1.0)
const VENT_COLOR := Color(1.0, 0.45, 0.2)
const HEART_COLOR := Color(1.0, 0.3, 0.55)

# ---------------------------------------------------------------- state

var riding := false             ## you're on its back (standing, or just jumped up from it)
var _rider: Node3D = null      ## who rides it (you, or online a friend's stand-in)
var holding := false            ## on its back with a rope hooked to it (rides out a shake-off)
var lure := 0.0                 ## fin damage toward the next swoop
var vents_open: Array[bool] = [false, false, false]
var vents_sealed: Array[bool] = [false, false, false]
var faltered := false           ## sealed all three this ride (it's open)
var swoop_extra := 0.0          ## how much higher than swoop_clear it passes now (learning)
var boards := 0                 ## times you got on (tests, recording)
var throws := 0                 ## times it threw you off
var smashed := 0                ## rocks it broke
var heard := {}                 ## first-time hints already shown

var _pos := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _vy := 0.0
var _spd := 0.0
var _yaw_rate := 0.0
var _roll_add := 0.0            ## extra roll an attack asks for (banks, shake-offs)
var _pitch_add := 0.0
var vel := Vector3.ZERO         ## its world velocity (projectiles, the tow)
var _flap_ph := 0.0
var _flap_amp := 2.4
var _flap_hold := 0.0           ## -1..1: an attack holds the wings (gust: up, then down); 0 = flapping
var _flap_hold_k := 0.0
var _circle_a := PI             ## where on its circle it is
var _ride_seen := 9.0           ## seconds since it last carried you
var _ride_t := 0.0              ## seconds on its back this ride
var _hold_t := 0.0              ## seconds on a rope this ride
var _ride_next := 0.0           ## seconds until its next trick while you ride
var _vent_i := 0
var _vent_t := 0.0
var _swoop_t := 0.0             ## seconds since its last swoop
var _camp_i := -1
var _camp_t := 0.0
var _gusted := false            ## this camp already got a gust
var _strike_t := 0.0
var _remora_t := 6.0
var _target := Vector3.ZERO     ## an attack's point (your rock, the pass line...)
var _line := Vector3.ZERO       ## an attack's direction
var _perch := -1
var _boarded_this := false
var _arena: Node                ## THE SHOALS (null in the classic box)
var _dead_t := 0.0

var _deck: ArgosyDeck
var _body: MeshInstance3D
var _fins: Array[MeshInstance3D] = []
var _fin_shapes: Array[CollisionShape3D] = []
var _fin_flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _vents: Array[Dictionary] = []      ## {core, lid, rim, light}
var _rings: Array[MeshInstance3D] = []
var _ring_mat: StandardMaterial3D
var _spines: Array[Node3D] = []         ## one row node per SPINE_ROWS
var _spine_warn: Array[MeshInstance3D] = []
var _tail: Array[MeshInstance3D] = []
var _tail_pts: Array[Vector3] = []
var _lobes: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _shadow: Decal
var _trails: Array[MeshInstance3D] = []
var _trail_pts: Array = [[], []]
var _ribbon: MeshInstance3D
var _ribbon_mat: StandardMaterial3D

static var _ray_mat: ShaderMaterial

const BODY_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec3 top_col: source_color = vec3(0.10, 0.12, 0.20);
uniform vec3 spot_col: source_color = vec3(0.30, 0.42, 0.66);
uniform vec3 belly_col: source_color = vec3(0.86, 0.88, 0.93);
uniform float half_span = 18.0;
instance uniform float flap = 0.0;
instance uniform float ripple = 0.0;
instance uniform float glow = 1.0;
instance uniform vec4 edge: source_color = vec4(0.35, 0.85, 1.0, 1.0);
instance uniform vec4 tint: source_color = vec4(1.0, 1.0, 1.0, 0.0);
varying vec3 lp;
float bend_s(float x) { return max(abs(x) / half_span - 0.28, 0.0) / 0.72; }
void vertex() {
	lp = VERTEX;
	float s = bend_s(VERTEX.x);
	float wave = 1.0 + 0.22 * sin(ripple - VERTEX.z * 0.22);
	VERTEX.y += flap * wave * s * s;
	float dydx = flap * wave * 2.0 * s / (0.72 * half_span) * sign(VERTEX.x);
	NORMAL = normalize(NORMAL - vec3(dydx * NORMAL.y, 0.0, 0.0));
}
void fragment() {
	float belly = COLOR.r;
	float spots = smoothstep(0.5, 0.85, sin(lp.x * 0.85 + sin(lp.z * 0.5) * 1.5) * sin(lp.z * 0.7 + lp.x * 0.25));
	float stripe = 1.0 - smoothstep(0.8, 2.2, abs(lp.x));
	vec3 top = mix(top_col, spot_col, spots * 0.7) * (1.0 - stripe * 0.3);
	vec3 c = mix(top, belly_col, belly);
	// gill slits on the belly, behind the head: five pale-grey lines each side
	float gills = (1.0 - smoothstep(0.5, 0.8, abs(abs(lp.x) - 2.7))) * step(-5.8, lp.z) * step(lp.z, -2.2);
	c = mix(c, c * 0.55, belly * gills * smoothstep(0.72, 0.8, fract(lp.z * 1.4)));
	float rim = 1.0 - smoothstep(0.0, 0.06, min(UV.x, 1.0 - UV.x));
	rim = max(rim * smoothstep(0.25, 0.6, UV.y), smoothstep(0.92, 1.0, UV.y));
	ALBEDO = mix(c, tint.rgb, tint.a);
	ROUGHNESS = mix(0.4, 0.85, belly);
	SPECULAR = 0.45;
	EMISSION = edge.rgb * rim * glow * 1.8 + tint.rgb * tint.a * 0.5;
}
"""


# ---------------------------------------------------------------- the body (shared mesh)

## Its body: a ray's planform (a broad head, swept wings, a pointed tip) with a thick back
## and a flat saddle where the deck sits. Top and belly are separate halves that meet at the
## edge (the belly's vertices are coloured white, so the shader paints it pale).
static func ray_mesh() -> ArrayMesh:
	return Shapes.shared("argosy_body", func() -> Resource:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nv := 64
		var nw := 24
		for side: float in [1.0, -1.0]:
			var pts := []
			for i in nv + 1:
				var row := []
				for j in nw + 1:
					row.append(_pt(-1.0 + 2.0 * i / nv, float(j) / nw, side))
				pts.append(row)
			for i in nv:
				for j in nw:
					var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
					for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
						var a: Vector3 = pts[tri[0][0]][tri[0][1]]
						var b: Vector3 = pts[tri[1][0]][tri[1][1]]
						var c: Vector3 = pts[tri[2][0]][tri[2][1]]
						# Godot's front faces wind clockwise: (b-a)x(c-a) points away from the viewer.
						if (b - a).cross(c - a).y * side > 0.0:
							var t: Array = tri[1]
							tri[1] = tri[2]
							tri[2] = t
						for k: Array in tri:
							var v: float = -1.0 + 2.0 * k[0] / nv
							var w := float(k[1]) / nw
							st.set_color(Color(0, 0, 0) if side > 0.0 else Color(1, 1, 1))
							st.set_uv(Vector2(w, absf(v)))
							st.set_normal(_normal(v, w, side, nv, nw))
							st.add_vertex(pts[k[0]][k[1]])
		return st.commit())


## A point on the body: v = across (-1 left tip .. 1 right tip), w = nose (0) to tail (1),
## side 1 = back, -1 = belly.
static func _pt(v: float, w: float, side: float) -> Vector3:
	var a := absf(v)
	var le := lerpf(-8.5, 1.5, pow(a, 1.15))
	var te := lerpf(8.0, 1.5, pow(a, 0.7))
	var z := lerpf(le, te, w)
	var t := 0.35 * (1.0 - a) + 4.2 * pow(1.0 - a, 2.2)
	var prof := pow(sin(PI * w), 0.55)
	var y := (0.62 if side > 0.0 else -0.4) * t * prof
	if side > 0.0:   # the saddle the deck sits on
		var x := v * HALF_SPAN
		var mask := (1.0 - smoothstep(3.0, 4.4, absf(x))) * smoothstep(0.08, 0.2, w) * (1.0 - smoothstep(0.86, 0.96, w))
		y = maxf(y, 2.6 * mask)
	y -= 0.9 * a * a   # the wings droop a little toward the tips
	return Vector3(v * HALF_SPAN, y, z)


static func _normal(v: float, w: float, side: float, nv: int, nw: int) -> Vector3:
	var dv := 1.0 / nv
	var dw := 1.0 / nw
	var pv := _pt(clampf(v + dv, -1.0, 1.0), w, side) - _pt(clampf(v - dv, -1.0, 1.0), w, side)
	var pw := _pt(v, clampf(w + dw, 0.0, 1.0), side) - _pt(v, clampf(w - dw, 0.0, 1.0), side)
	var n := pv.cross(pw)
	if n.length_squared() < 1e-8:
		return Vector3.UP * side
	n = n.normalized()
	return n if n.y * side >= 0.0 else -n


static func ray_material() -> ShaderMaterial:
	if _ray_mat == null:
		var sh := Shader.new()
		sh.code = BODY_SHADER
		_ray_mat = ShaderMaterial.new()
		_ray_mat.shader = sh
	return _ray_mat


## The wings' bend at x (the shader does the same): how far a point there is lifted.
func _bend(x: float, flap: float) -> float:
	var s := maxf(absf(x) / HALF_SPAN - 0.28, 0.0) / 0.72
	return flap * s * s


# ---------------------------------------------------------------- setup

func _setup() -> void:
	stationary = true
	collision_layer = 0
	collision_mask = 0
	stars_height = 7.0
	pop_height = 9.0
	stun_word = "FALTERING!"
	stun_message = "IT FALTERS — HIT IT!"
	body_mesh.visible = false   # the scene's Body sphere is only there for BossBase
	_build_looks()
	_deck = ArgosyDeck.new()
	_deck.name = "Deck"
	_deck.boss = self
	add_child(_deck)
	_apply_size()
	_arena = get_tree().get_first_node_in_group("shoals")
	_pos = Vector3(0.0, circle_height, -circle_radius)
	_circle_a = PI
	_yaw = PI * 0.5
	_spd = cruise_speed
	_swoop_t = swoop_every * 0.5
	_tail_pts.clear()
	_place()



func _register_attacks() -> void:
	_add_state(&"swoop", _swoop_enter, _swoop_update)
	_add_state(&"strafe", _strafe_enter, _strafe_update)
	_add_state(&"gust", _gust_enter, _gust_update)
	_add_state(&"smash", _smash_enter, _smash_update)
	_add_state(&"remoras", _remoras_enter, _remoras_update)
	_add_state(&"breach", _breach_enter, _breach_update)
	_add_state(&"ride", _ride_enter, _ride_update)
	_add_state(&"bank", _bank_enter, _bank_update)
	_add_state(&"shake", _shake_enter, _shake_update)
	_add_state(&"spines", _spines_enter, _spines_update)
	_add_state(&"plunge", _plunge_enter, _plunge_update)


func _practice_ready(attack: StringName) -> bool:
	return riding == (attack in RIDE_ATTACKS) and attack != &"ride"


func _speed() -> float:
	return phase3_speed if phase == 3 else (phase2_speed if phase == 2 else 1.0)


# ---------------------------------------------------------------- the frame

func _tick(delta: float) -> void:
	if health.is_dead:
		_death_fall(delta)
		return
	if _arena == null:   # the arena may join its group after we do
		_arena = get_tree().get_first_node_in_group("shoals")
	_read_rider(delta)
	_hsm.update(delta)
	_read_camping(delta)
	if active and phase >= 2:
		_storm_tick(delta)
	_flight_looks(delta)
	_place()
	_tick_looks(delta)


## Turn toward `target` (limited turn rate), settle toward its height (kept clear of the
## rocks), at `speed`. The body banks into turns and pitches with its climb.
func _fly(target: Vector3, speed: float, delta: float, turn_mult := 1.0, clear := true) -> void:
	var to := target - _pos
	var want := atan2(-to.x, -to.z) if Vector2(to.x, to.z).length() > 0.5 else _yaw
	var turn := clampf(angle_difference(_yaw, want), -deg_to_rad(turn_rate) * turn_mult * delta, deg_to_rad(turn_rate) * turn_mult * delta)
	_yaw = wrapf(_yaw + turn, -PI, PI)
	_yaw_rate = lerpf(_yaw_rate, turn / maxf(delta, 0.0001), 1.0 - exp(-6.0 * delta))
	_spd = move_toward(_spd, speed, 12.0 * delta)
	var alt := target.y
	if clear:
		alt = maxf(alt, _clearance(_pos))
	_vy = lerpf(_vy, clampf((alt - _pos.y) * 1.4, -14.0, 12.0), 1.0 - exp(-4.0 * delta))
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	vel = fwd * _spd + Vector3.UP * _vy
	_pos += vel * delta


## Hover in place (slowly drifting to `at`), facing `face`.
func _hover(at: Vector3, face: Vector3, delta: float) -> void:
	var to := face - _pos
	var want := atan2(-to.x, -to.z)
	var turn := clampf(angle_difference(_yaw, want), -deg_to_rad(80.0) * delta, deg_to_rad(80.0) * delta)
	_yaw = wrapf(_yaw + turn, -PI, PI)
	_yaw_rate = lerpf(_yaw_rate, 0.0, 1.0 - exp(-4.0 * delta))
	_spd = move_toward(_spd, 0.0, 14.0 * delta)
	var d := at - _pos
	vel = vel.lerp(d.limit_length(6.0) * 1.2, 1.0 - exp(-3.0 * delta))
	_pos += vel * delta


## The lowest it may fly here: its belly clears any rock under it, its wings clear the rest.
func _clearance(p: Vector3) -> float:
	var low := -INF
	if _arena == null:
		return 9.0 * size
	for pr: Dictionary in _arena.perches:
		if not pr["alive"]:
			continue
		var t: Vector3 = pr["top"]
		var d := Vector2(p.x - t.x, p.z - t.z).length() - float(pr["half"])
		if d < 7.0 * size:
			low = maxf(low, t.y + (BELLY_Y * -1.0 + 4.5) * size)
		elif d < (HALF_SPAN + 1.0) * size:
			low = maxf(low, t.y + 3.0 * size)
	return low


## Where it is, how it's turned: the boss and its deck (the deck moves in the physics step,
## so whatever stands on it is carried).
func _place() -> void:
	_pitch = lerpf(_pitch, clampf(atan2(_vy, maxf(_spd, 4.0)) * 0.7, -0.6, 0.6) + _pitch_add, 0.15)
	var roll_want := clampf(_yaw_rate * 0.55, -0.55, 0.55) * (0.3 if riding else 1.0) + _roll_add
	_roll = lerpf(_roll, roll_want, 0.12)
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, _roll)), _pos)
	_deck.global_transform = global_transform


# ---------------------------------------------------------------- you, on its back

## While someone rides it, that's who it deals with (online: maybe a friend, not the nearest).
func _player() -> Node3D:
	if riding and is_instance_valid(_rider):
		return _rider
	return super()


## Where a player is with its back: [standing on the deck, roped to it, close to it]. A
## friend (their stand-in) says it from their game (on their copy of it).
func _rider_of(p: Node3D) -> Array:
	var on := false
	var roped := false
	if p is Player:
		for i in p.get_slide_collision_count():
			var c: KinematicCollision3D = p.get_slide_collision(i)
			if c.get_collider() == _deck and c.get_normal().y > 0.5:
				on = true
				break
		var g: Grapple = p.grapple
		roped = g != null and g.state == Grapple.HOOKED and g._target == _deck
	elif p != null and p.has_method("stands_on_boss"):
		on = p.stands_on_boss()
		roped = p.roped_to_boss()
	var near := false
	if p != null:
		var lp := (global_transform.affine_inverse() * p.global_position) / size
		near = absf(lp.x) < 14.0 and lp.z > -9.0 and lp.z < 9.0 and lp.y > -0.5 and lp.y < DECK_Y + 6.0
	return [on, roped, near]


## Riding or not, from where the player is (no side effects).
func _ride_state(p: Node3D, delta: float) -> void:
	var s := _rider_of(p)
	_ride_seen = 0.0 if s[0] else _ride_seen + delta
	riding = s[0] or (s[2] and (s[1] and _ride_seen < 3.0 or _ride_seen < 1.4))
	holding = riding and s[1]


## (a friend's copy) Whether you ride it here: its deck tows your rope like the runner's does.
func _copy_tick(delta: float) -> void:
	super(delta)
	_ride_state(Players.local(), delta)


func _read_rider(delta: float) -> void:
	var was := riding
	var who := _player()
	for t: Node3D in Players.targets():   # whoever is on its back (online: a friend too), else the nearest
		var s := _rider_of(t)
		if s[0] or (s[1] and s[2]):
			who = t
			break
	_rider = who
	_ride_state(who, delta)
	if riding and not was:
		_boarded()
	elif was and not riding:
		_left()
	if riding:
		_ride_t += delta
		if holding:
			_hold_t += delta


func _boarded() -> void:
	boards += 1
	_boarded_this = true
	_ride_t = 0.0
	_hold_t = 0.0
	vents_sealed = [false, false, false]
	faltered = false
	_vent_i = randi() % 3
	_vent_t = -1.0   # the first vent opens a moment after you land
	if state_name() == &"swoop":   # got on during a pass: it learns (passes higher next time)
		_learn()
	_ride_next = ride_gap * 0.8 / _speed()
	_camp_i = -1
	_camp_t = 0.0
	_log("argosy_board", {"boards": boards})
	_hint("board", "SLAM THE OPEN VENT", VENT_COLOR)
	if state_name() in [&"recover", &"swoop", &"strafe", &"gust", &"breach", &"remoras"]:
		_go(&"ride")


func _left() -> void:
	for k in 3:
		_set_vent(k, false)
	_log("argosy_off", {"ride": snappedf(_ride_t, 0.1)})
	if state_name() == &"ride":
		_go(&"recover")


## A first-time hint over it, once per fight.
func _hint(key: String, text: String, color := Color(1.0, 0.9, 0.3)) -> void:
	if heard.has(key):
		return
	heard[key] = true
	pop_word(text, color)


# ---------------------------------------------------------------- circling (recover / idle)

func _circle(delta: float, speed := -1.0) -> void:
	_circle_a = wrapf(_circle_a + (speed if speed > 0.0 else cruise_speed) / circle_radius * delta * 0.9, -PI, PI)
	var a := _circle_a + 0.45
	var t := Vector3(sin(a) * circle_radius, circle_height + 4.0 * sin(Time.get_ticks_msec() * 0.0004), cos(a) * circle_radius)
	_fly(t, speed if speed > 0.0 else cruise_speed, delta)


## Where it is on its circle now (after an attack it picks up from there).
func _resync_circle() -> void:
	_circle_a = atan2(_pos.x, _pos.z)


func _idle_enter() -> void:
	current_attack = &""


func _idle_update(delta: float) -> void:
	_circle(delta)
	if active:
		_go(&"recover")


func _recover_enter() -> void:
	current_attack = &""
	_resync_circle()


func _recover_update(delta: float) -> void:
	_t += delta
	_swoop_t += delta
	_circle(delta)
	if not active:
		_go(&"idle")
		return
	if riding:
		_go(&"ride")
		return
	var p := _player()
	if p != null and punish_heals and p.is_using_item() and _t > 0.15:
		_log("heal_punished")
		_go(&"strafe")
		return
	if _t >= recover_time / _speed():
		_go(_pick_attack(0.0))


func _attack_weights(_dist: float) -> Dictionary:
	if riding:
		var w := {&"bank": 1.0, &"spines": 1.0, &"shake": 0.3 + _ride_t / 6.0}
		if _ride_t > 5.0:
			w[&"plunge"] = 0.5
		return w
	if lure >= lure_need:
		return {&"swoop": 1.0}
	if _camp_t >= camp_time:
		var can_smash: bool = _arena != null and _camp_i >= 0 and not _arena.perches[_camp_i]["spire"] and _arena.alive_count() > min_rocks
		if _gusted and can_smash:
			return {&"smash": 1.0}
		return {&"gust": 1.0}
	if phase == 3:
		return {&"breach": 1.6, &"swoop": 0.6, &"strafe": 0.6}
	if _swoop_t >= swoop_every:
		return {&"swoop": 1.0}
	var w := {&"strafe": 1.0, &"gust": 0.55}
	if phase >= 2 and _remora_t <= 0.0 and get_tree().get_nodes_in_group("argosy_remoras").size() < 2:
		w[&"remoras"] = 1.2
	return w


func _pick_attack(dist: float) -> StringName:
	if riding:   # its tricks while you ride: a shake-off once you've been there too long
		var drill := practice_name()
		if drill != &"" and drill in RIDE_ATTACKS:
			return drill
		if _hold_t >= hold_limit:
			return &"plunge"
		if _ride_t >= shake_after / (2.0 if phase == 3 else 1.0):
			return &"shake"
	return super._pick_attack(dist)


## Where you are, for its attacks: the top of your rock if you're on one, else you.
func _your_spot() -> Vector3:
	var p := _player()
	if p == null:
		return Vector3.ZERO
	_perch = _arena.perch_under(p.global_position) if _arena != null else -1
	if _perch < 0 and _arena != null:
		_perch = _arena.nearest_perch(p.global_position)
		if _perch >= 0 and (_arena.perches[_perch]["top"] as Vector3).distance_to(p.global_position) > 14.0:
			_perch = -1
	return (_arena.perches[_perch]["top"] as Vector3) if _perch >= 0 else p.global_position


func _read_camping(delta: float) -> void:
	var p := _player()
	if p == null or _arena == null or riding or not active:
		_camp_t = 0.0
		return
	var i: int = _arena.perch_under(p.global_position)
	if i >= 0 and i == _camp_i:
		_camp_t += delta
	elif i >= 0:
		_camp_i = i
		_camp_t = 0.0
		_gusted = false
	else:
		_camp_t = maxf(_camp_t - delta, 0.0)


func _after_attack() -> void:
	_roll_add = 0.0
	_pitch_add = 0.0
	_flap_hold_k = 0.0
	_ribbon.visible = false
	_go(&"ride" if riding else &"recover")


# ---------------------------------------------------------------- swoop: the way on

## It lines up on your rock from the side away from its last pass, glides low over it (a
## faint trail shows the line first), and climbs away. Its gold rings glow while you can
## reach them.
func _swoop_enter() -> void:
	_begin_attack(&"swoop")
	_swoop_t = 0.0
	lure = 0.0
	_boarded_this = false
	_target = _your_spot()
	var radial := Vector3(_target.x, 0.0, _target.z).normalized() if Vector2(_target.x, _target.z).length() > 1.0 else Vector3.FORWARD
	var tangent := radial.cross(Vector3.UP).normalized()
	_line = tangent if (_pos - _target).dot(tangent) < 0.0 else -tangent   # come from the side it's on
	_hint("swoop", "HOOK IT AS IT PASSES", Color(1.0, 0.8, 0.3))


func _swoop_update(delta: float) -> void:
	_t += delta
	var alt := _target.y + (-BELLY_Y + swoop_clear + swoop_extra) * size
	var along := (_pos - _target).dot(_line)
	match _step:
		0:   # get round to the start of the line
			var start := _target - _line * 48.0 + Vector3.UP * 10.0
			_fly(start, cruise_speed * 1.15, delta, 1.4)
			if Vector2(_pos.x - start.x, _pos.z - start.z).length() < 14.0 or (along < -30.0 and _t > 2.0) or _t > 9.0:
				_step = 1
				_t = 0.0
				_show_ribbon(_target - _line * 30.0 + Vector3.UP * alt, _target + _line * 30.0 + Vector3.UP * alt)
				cue.emit(&"call")
		1:   # the pass
			var aim := _target + _line * 40.0
			aim.y = alt if absf(along) < 26.0 else alt + 6.0
			_fly(aim, swoop_speed, delta, 1.6, false)
			_pos.y = maxf(_pos.y, _clearance_except(_target))
			_ribbon_fade(delta)
			if along > 34.0 or _t > 7.0:
				_learn()
				_after_attack()


## Clearance from every rock but the one it's passing over (that one it skims on purpose).
func _clearance_except(skip: Vector3) -> float:
	var low := -INF
	if _arena == null:
		return low
	for pr: Dictionary in _arena.perches:
		if not pr["alive"] or (pr["top"] as Vector3).distance_to(skip) < 0.5:
			continue
		var t: Vector3 = pr["top"]
		var d := Vector2(_pos.x - t.x, _pos.z - t.z).length() - float(pr["half"])
		if d < 7.0 * size:
			low = maxf(low, t.y + 6.3 * size)
		elif d < (HALF_SPAN + 1.0) * size:
			low = maxf(low, t.y + 3.0 * size)
	return low


## After a pass: you got on = it passes higher next time; you didn't = lower.
func _learn() -> void:
	if _boarded_this:
		swoop_extra = minf(swoop_extra + learn_step, 2.5)
	else:
		swoop_extra = maxf(swoop_extra - learn_step, -1.5)
	_log("argosy_swoop", {"boarded": _boarded_this, "extra": snappedf(swoop_extra, 0.1)})


# ---------------------------------------------------------------- strafe

## It flies past your rock, off to one side, and lays a line of bolts across it, along its
## path. Step aside (or perfect-dodge through).
func _strafe_enter() -> void:
	_begin_attack(&"strafe")
	_target = _your_spot()
	var radial := Vector3(_target.x, 0.0, _target.z).normalized() if Vector2(_target.x, _target.z).length() > 1.0 else Vector3.FORWARD
	_line = radial.cross(Vector3.UP).normalized()
	if (_pos - _target).dot(_line) > 0.0:
		_line = -_line
	_hits_fired = 0


var _hits_fired := 0


func _strafe_update(delta: float) -> void:
	_t += delta
	var side := Vector3(_line.z, 0.0, -_line.x) * 16.0
	var along := (_pos - _target).dot(_line)
	match _step:
		0:
			var start := _target - _line * 50.0 + side + Vector3.UP * 12.0
			_fly(start, cruise_speed * 1.2, delta, 1.4)
			if Vector2(_pos.x - start.x, _pos.z - start.z).length() < 14.0 or (along < -35.0 and _t > 2.0) or _t > 8.0:
				_step = 1
				_t = 0.0
				cue.emit(&"windup")
		1:
			var aim := _target + _line * 50.0 + side + Vector3.UP * 9.0
			_fly(aim, cruise_speed, delta, 1.3)
			var gap := 0.11 / _speed()
			if along > -26.0 and _hits_fired < strafe_bolts and _t > _hits_fired * gap + 0.35:
				var p := _player()
				var me := p.global_position if p != null else _target
				var k := float(_hits_fired) - float(strafe_bolts - 1) * 0.5
				var spot := me + _line * k * 1.6
				spot.y = me.y + 0.6
				var from := global_transform * (Vector3(0, BELLY_Y - 0.3, -4.0) * size)
				var t_fly := from.distance_to(spot) / bolt_speed
				var pr := shoot(from, (spot - from) / t_fly, strafe_damage, 0.4, _hits_fired % 3 == 0)
				pr.source = _deck
				_hits_fired += 1
			if along > 40.0 or _t > 7.0:
				_after_attack()


# ---------------------------------------------------------------- gust

## It pulls up facing your rock, raises its wings (a deep whoosh), and beats them down: a
## blast of wind throws you off your rock. Hooked to something, you hold.
func _gust_enter() -> void:
	_begin_attack(&"gust")
	_gusted = true
	_target = _your_spot()


func _gust_update(delta: float) -> void:
	_t += delta
	var p := _player()
	var away := Vector3(_pos.x - _target.x, 0.0, _pos.z - _target.z)
	away = away.normalized() if away.length() > 1.0 else Vector3.BACK
	var spot := _target + away * 30.0 + Vector3.UP * 8.0
	spot.y = maxf(spot.y, _clearance(spot))
	match _step:
		0:   # get there
			_fly(spot, cruise_speed, delta, 1.5)
			if _pos.distance_to(spot) < 10.0 or _t > 7.0:
				_step = 1
				_t = 0.0
				cue.emit(&"windup_low")
		1:   # wings up
			_hover(spot, _target, delta)
			_flap_hold = 1.0
			_flap_hold_k = minf(_t / (gust_windup / _speed()), 1.0)
			_pitch_add = -0.25 * _flap_hold_k
			if _t >= gust_windup / _speed():
				_step = 2
				_t = 0.0
				_blow(p)
		2:   # down-beat, then away
			_hover(spot, _target, delta)
			_flap_hold = -1.0
			_flap_hold_k = maxf(1.0 - _t / 0.6, 0.0)
			_pitch_add = 0.0
			if _t > 0.7:
				_after_attack()


func _blow(p: Node3D) -> void:
	cue.emit(&"gust")
	Fx.shake(0.4)
	_gust_wave()
	if p == null:
		return
	var d := p.global_position - _pos
	var fwd := -global_basis.z
	if d.length() > 48.0 or Vector3(d.x, 0, d.z).normalized().dot(Vector3(fwd.x, 0, fwd.z).normalized()) < 0.4:
		return
	if p.grapple != null and p.grapple.state == Grapple.HOOKED:
		_hint("gust_held", "HELD ON!", Color(0.6, 1.0, 0.6))
		return
	var push := Vector3(d.x, 0.0, d.z).normalized() * gust_push + Vector3.UP * 7.0
	p.take_hit(gust_damage, push.normalized(), "argosy gust")
	p.launch(push)
	_hint("gust", "HOOK SOMETHING TO HOLD ON", Color(0.7, 0.9, 1.0))


## A ring of wind rolling out from its wings toward you.
func _gust_wave() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 5.5
	tm.outer_radius = 6.2
	tm.rings = 40
	ring.mesh = tm
	var m := Fx.fading(Color(0.85, 0.95, 1.0, 0.45))
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	add_child(ring)
	var fwd := -global_basis.z
	var rx := fwd.cross(Vector3.UP).normalized()
	ring.global_transform = Transform3D(Basis(rx, fwd, rx.cross(fwd)), _pos + fwd * 6.0 * size)   # the ring faces along its blast
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "global_position", _pos + fwd * 40.0, 0.7)
	tw.tween_property(ring, "scale", Vector3.ONE * 2.2, 0.7)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(ring.queue_free)


# ---------------------------------------------------------------- smash: you camped

## You stayed on one rock: it climbs over it, its shadow on the rock darkens and the rock
## pulses red, then it dives straight through and the rock breaks apart for good.
func _smash_enter() -> void:
	_begin_attack(&"smash")
	_perch = _camp_i
	if _perch < 0:   # forced (console, tests): the rock you are on
		_your_spot()
	if _arena != null and _perch >= 0 and _arena.perches[_perch]["spire"]:
		_perch = -1
	var p := _player()
	_target = _arena.perches[_perch]["top"] if _arena != null and _perch >= 0 else (p.global_position if p != null else _pos)
	_camp_t = 0.0


func _smash_update(delta: float) -> void:
	_t += delta
	var above := _target + Vector3.UP * 34.0
	match _step:
		0:
			_fly(above, cruise_speed * 1.2, delta, 1.6, false)
			if Vector2(_pos.x - above.x, _pos.z - above.z).length() < 8.0 or _t > 8.0:
				_step = 1
				_t = 0.0
				if _arena != null:
					_arena.warn(_perch, smash_windup / _speed())
				cue.emit(&"call_low")
		1:   # over it, nose tipping down
			_hover(above, _pos + Vector3(-sin(_yaw), 0.0, -cos(_yaw)), delta)
			_pitch_add = -1.1 * minf(_t / (smash_windup / _speed()), 1.0)
			_shadow.modulate.a = lerpf(0.55, 0.95, minf(_t / (smash_windup / _speed()), 1.0))
			if _t >= smash_windup / _speed():
				_step = 2
				_t = 0.0
		2:   # the dive
			vel = Vector3.DOWN * 38.0
			_pos += vel * delta
			if _pos.y <= _target.y + 2.0 * size:
				_crash()
				_step = 3
				_t = 0.0
		3:   # pull out, low and fast
			_pitch_add = lerpf(_pitch_add, 0.0, 1.0 - exp(-4.0 * delta))
			_shadow.modulate.a = 0.55
			var out := _target + Vector3(_target.x, 0, _target.z).normalized() * 50.0
			_spd = 20.0
			_fly(Vector3(out.x, _target.y + 2.0, out.z), 20.0, delta, 1.2, false)
			if _t > 2.2:
				_after_attack()


func _crash() -> void:
	var p := _player()
	if _arena != null and _perch >= 0:
		if _arena.player_on(_perch, p):
			p.take_hit(smash_damage, Vector3.UP, "argosy smash")
			p.launch(Vector3(randf_range(-4, 4), 14.0, randf_range(-4, 4)))
		_arena.smash(_perch)
		smashed += 1
		_log("argosy_smash", {"rock": _perch})
	elif p != null and p.global_position.distance_to(_target) < 6.0:
		p.take_hit(smash_damage, Vector3.UP, "argosy smash")
	cue.emit(&"boss_land")
	Fx.hitstop(0.08)
	_hint("smash", "DON'T STAY ON ONE ROCK", Color(1.0, 0.45, 0.35))


# ---------------------------------------------------------------- remoras (phase 2+)

func _remoras_enter() -> void:
	_begin_attack(&"remoras")
	_remora_t = remora_every


func _remoras_update(delta: float) -> void:
	_t += delta
	_circle(delta, cruise_speed * 0.8)
	if _step == 0 and _t > 0.5:
		_step = 1
		for i in remoras:
			var r := ArgosyRemora.new()
			r.boss = self
			r.hp = remora_hp
			r.life = remora_life
			r.speed = remora_speed
			r.dart_speed = remora_dart_speed
			r.damage = remora_damage
			get_tree().current_scene.add_child(r)
			r.global_position = global_transform * (Vector3((i - (remoras - 1) * 0.5) * 2.5, BELLY_Y - 1.0, 1.0) * size)
		_hint("remoras", "SHOOT THE SMALL ONES", Color(1.0, 0.6, 0.25))
	if _t > 1.2:
		_after_attack()


# ---------------------------------------------------------------- breach (phase 3)

## It dives into the clouds, then bursts straight up beside your rock (a ring on the clouds
## marks the spot), hangs there a moment level with the rock - jump or hook on - and goes.
func _breach_enter() -> void:
	_begin_attack(&"breach")
	_target = _your_spot()


func _breach_update(delta: float) -> void:
	_t += delta
	var sea: float = _arena.sea_y if _arena != null else -10.0
	var out := Vector3(_target.x, 0.0, _target.z)
	out = out.normalized() if out.length() > 1.0 else Vector3.FORWARD
	var spot := _target + out * (13.0 + float(_arena.perches[_perch]["half"] if _arena != null and _perch >= 0 else 3.0)) * size
	match _step:
		0:   # down into the clouds
			_fly(Vector3(_pos.x, sea - 20.0, _pos.z) - Vector3(sin(_yaw), 0, cos(_yaw)) * 20.0, cruise_speed * 1.3, delta, 1.0, false)
			_pitch_add = -0.5
			if _pos.y < sea - 14.0 or _t > 4.0:
				_step = 1
				_t = 0.0
				_pitch_add = 0.0
				_target = _your_spot()   # where you are now
				_pos = Vector3(spot.x, sea - 26.0, spot.z)
				_vy = 0.0
				_spd = 0.0
				if _arena != null:
					_arena.breach_warn(spot, breach_warn / _speed())
				cue.emit(&"call_low")
		1:   # under the ring
			_pos = Vector3(spot.x, sea - 26.0, spot.z)
			var to := _target - _pos
			_yaw = atan2(-to.z, to.x)   # side-on to your rock: its back faces you
			_pitch_add = 1.35
			if _t >= breach_warn / _speed():
				_step = 2
				_t = 0.0
				cue.emit(&"breach")
				Fx.shake(0.7)
		2:   # bursting up
			var top := _target.y + (DECK_Y * -1.0 + 0.4) * size
			_pos.y = move_toward(_pos.y, top, 30.0 * delta)
			vel = Vector3.UP * 30.0
			var p := _player()
			if p != null and Vector2(p.global_position.x - _pos.x, p.global_position.z - _pos.z).length() < 6.0 * size and p.global_position.y > _pos.y and p.global_position.y < _pos.y + 6.0:
				p.take_hit(breach_damage, Vector3.UP, "argosy breach")
				p.launch(Vector3(0, 16.0, 0))
			if _pos.y >= top - 0.05:
				_step = 3
				_t = 0.0
				Fx.kill_burst(_pos, Color(0.85, 0.9, 1.0))
		3:   # level out and hang there
			_pitch_add = lerpf(_pitch_add, 0.0, 1.0 - exp(-6.0 * delta))
			vel = Vector3.ZERO
			_spd = 0.0
			_vy = 0.0
			if _t >= breach_hover / _speed():
				_step = 4
				_t = 0.0
		4:   # away
			_fly(_pos + Vector3(-sin(_yaw), 0.3, -cos(_yaw)) * 40.0, cruise_speed, delta, 0.6)
			if _t > 1.5:
				_after_attack()


# ---------------------------------------------------------------- riding: its tricks

func _ride_enter() -> void:
	current_attack = &""
	_resync_circle()


func _ride_update(delta: float) -> void:
	_t += delta
	_circle_a = wrapf(_circle_a + ride_speed / (circle_radius * 0.85) * delta, -PI, PI)
	var a := _circle_a + 0.4
	_fly(Vector3(sin(a), 0, cos(a)) * circle_radius * 0.85 + Vector3.UP * (circle_height * 0.6), ride_speed, delta, 0.6)
	_vents_tick(delta)
	if not riding:
		_go(&"recover")
		return
	if not active:
		return
	_ride_next -= delta
	if _ride_next <= 0.0:
		_ride_next = ride_gap / _speed()
		_go(_pick_attack(0.0))


## One vent open at a time, in turn (phase 3: all of them). A sealed vent stays shut for
## the rest of the ride.
func _vents_tick(delta: float) -> void:
	if not riding:
		return
	if phase == 3 or faltered:
		for k in 3:
			_set_vent(k, not vents_sealed[k] or faltered)
		return
	_vent_t += delta
	if _vent_t >= vent_open_time or vents_sealed[_vent_i]:
		_set_vent(_vent_i, false)
		if _vent_t >= vent_open_time + 0.6 or vents_sealed[_vent_i]:
			_vent_t = 0.0
			for _n in 3:
				_vent_i = (_vent_i + 1) % 3
				if not vents_sealed[_vent_i]:
					break
	elif _vent_t >= 0.0:
		_set_vent(_vent_i, true)


func _set_vent(k: int, open: bool) -> void:
	if vents_open[k] == open:
		return
	vents_open[k] = open
	var v: Dictionary = _vents[k]
	var lid: Node3D = v["lid"]
	var tw := lid.create_tween().set_parallel()
	tw.tween_property(lid, "position:x", 1.25 if open else 0.0, 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_property(lid, "rotation:z", -0.5 if open else 0.0, 0.25)
	if open:
		cue.emit(&"vent")


## Bank: it tilts hard to one side for a few seconds; you slide toward the low edge
## (walk uphill, or hold a rope).
var _side := 1.0


func _bank_enter() -> void:
	_begin_attack(&"bank")
	_side = 1.0 if randf() < 0.5 else -1.0


func _bank_update(delta: float) -> void:
	_t += delta
	_ride_fly(delta)
	var hold := 2.6 / _speed()
	var k := clampf(_t / 0.6, 0.0, 1.0) * (1.0 - clampf((_t - hold) / 0.5, 0.0, 1.0))
	_roll_add = deg_to_rad(bank_angle) * _side * k
	var p := _player()
	if riding and not holding and p is Player and k > 0.4:   # (you, on its back here)
		var down := global_basis.x * -_side
		down.y = 0.0
		p.move_and_collide(down.normalized() * bank_slide * k * delta)
	if _t >= hold + 0.5:
		_after_attack()


## Shake-off: one wing lifts slowly with a rising whistle, then it tips hard the other way.
## Anyone on its back without a rope hooked to it is thrown off.
func _shake_enter() -> void:
	_begin_attack(&"shake")
	_side = 1.0 if randf() < 0.5 else -1.0
	_hint("shake", "HOOK ITS BACK TO HOLD ON", Color(1.0, 0.85, 0.3))


func _shake_update(delta: float) -> void:
	_t += delta
	_ride_fly(delta)
	var wind := shake_windup / _speed()
	match _step:
		0:
			_roll_add = deg_to_rad(12.0) * _side * minf(_t / wind, 1.0)
			if _t >= wind:
				_step = 1
				_t = 0.0
		1:
			_roll_add = lerpf(deg_to_rad(12.0) * _side, deg_to_rad(-68.0) * _side, minf(_t / 0.25, 1.0))
			if _t >= 0.18 and _step == 1:
				_step = 2
				_throw()
		2:
			if _t > 0.5:
				_roll_add = lerpf(_roll_add, 0.0, 1.0 - exp(-5.0 * delta))
			if _t > 1.3:
				_ride_t = 0.0 if not riding else _ride_t * 0.4
				_after_attack()


func _throw() -> void:
	Fx.shake(0.5)
	cue.emit(&"gust")
	var p := _player()
	if not riding or p == null:
		return
	if holding:
		_hint("held", "HELD ON!", Color(0.6, 1.0, 0.6))
		_log("argosy_held")
		return
	throws += 1
	var side := global_basis.x * _side
	p.take_hit(throw_damage, side, "argosy shake-off")
	p.launch(vel * 0.4 + Vector3(side.x, 0.0, side.z).normalized() * 12.0 + Vector3.UP * 9.0)
	_log("argosy_throw")


## Spines: rows of spines burst up across its back, tail to nose (or every other row). A red
## line shows each row just before. Jump them.
var _spine_order: Array = []
var _spine_fired: Array[bool] = []   ## rows that already came up this attack (each hits once)
var _spine_got_you := false           ## one spine hit per attack (a bounce can land you on the next row)


func _spines_enter() -> void:
	_begin_attack(&"spines")
	if randf() < 0.5:
		_spine_order = [[6], [5], [4], [3], [2], [1], [0]]
	else:
		_spine_order = [[0, 2, 4, 6], [1, 3, 5]]
	_spine_fired.clear()
	_spine_fired.resize(SPINE_ROWS.size())
	_spine_got_you = false


func _spines_update(delta: float) -> void:
	_t += delta
	_ride_fly(delta)
	var warn := 0.55 / _speed()
	var gap := (0.32 if _spine_order.size() > 2 else 1.0) / _speed()
	for wave in _spine_order.size():
		var t0 := wave * gap
		for r: int in _spine_order[wave]:
			var in_warn := _t >= t0 and _t < t0 + warn
			var up := _t >= t0 + warn and _t < t0 + warn + 0.45
			_spine_warn[r].visible = in_warn
			var row := _spines[r]
			var want := 0.0 if up else -1.6
			row.position.y = move_toward(row.position.y, want, delta * 14.0)
			if up and not _spine_fired[r]:
				_spine_fired[r] = true
				_spine_hit(r)
	if _t > (_spine_order.size() - 1) * gap + warn + 0.6:
		for r in SPINE_ROWS.size():
			_spine_warn[r].visible = false
		_after_attack()


func _spine_hit(r: int) -> void:
	cue.emit(&"crack")
	var p := _player()
	if p == null or not riding:
		return
	var lp := (global_transform.affine_inverse() * p.global_position) / size
	if not _spine_got_you and absf(lp.z - float(SPINE_ROWS[r])) < 0.9 and absf(lp.x) < 3.6 and lp.y < DECK_Y + 0.7:
		_spine_got_you = true
		p.take_hit(spine_damage, Vector3.UP, "argosy spines")
		p.launch(Vector3(p.velocity.x, 6.0, p.velocity.z))


## Plunge: its nose dips with a long low call, then it dives into the clouds (you with it,
## unless you jump off), and climbs back out.
func _plunge_enter() -> void:
	_begin_attack(&"plunge")


func _plunge_update(delta: float) -> void:
	_t += delta
	var sea: float = _arena.sea_y if _arena != null else -10.0
	match _step:
		0:
			_ride_fly(delta)
			_pitch_add = -0.25 * minf(_t / 1.4, 1.0)
			if _t >= 1.5 / _speed():
				_step = 1
				_t = 0.0
		1:
			_pitch_add = -0.45
			_fly(_pos + Vector3(-sin(_yaw), 0, -cos(_yaw)) * 30.0 + Vector3(0, sea - 3.0 * size - _pos.y, 0), ride_speed * 1.6, delta, 0.5, false)
			_pos.y = maxf(_pos.y - 9.0 * delta, sea - 3.0 * size)
			if _pos.y <= sea - 2.9 * size or _t > 5.0:
				_step = 2
				_t = 0.0
		2:
			_pitch_add = lerpf(_pitch_add, 0.3, 1.0 - exp(-3.0 * delta))
			_fly(_pos + Vector3(-sin(_yaw), 0, -cos(_yaw)) * 30.0 + Vector3.UP * 30.0, ride_speed * 1.4, delta, 0.5, false)
			if _t > 2.2:
				_hold_t = 0.0
				_after_attack()


## While you ride, between and during its tricks: a lazy circle, slow.
func _ride_fly(delta: float) -> void:
	_circle_a = wrapf(_circle_a + ride_speed / (circle_radius * 0.85) * delta, -PI, PI)
	var a := _circle_a + 0.4
	_fly(Vector3(sin(a), 0, cos(a)) * circle_radius * 0.85 + Vector3.UP * (circle_height * 0.6), ride_speed, delta, 0.6)
	_vents_tick(delta)


# ---------------------------------------------------------------- the storm (phase 2+)

func _storm_tick(delta: float) -> void:
	_remora_t -= delta
	_strike_t -= delta
	if _strike_t > 0.0 or _arena == null:
		return
	_strike_t = strike_every / _speed()
	var p := _player()
	if p == null or riding:
		return
	var i: int = _arena.perch_under(p.global_position)
	var g: Grapple = p.grapple
	if i < 0 and g != null and g.state == Grapple.HOOKED:
		for k in _arena.perches.size():
			if _arena.player_on(k, p):
				i = k
				break
	if i < 0:
		i = _arena.nearest_perch(p.global_position)
	_arena.strike(i, strike_warn / _speed(), strike_damage)
	_hint("strike", "LIGHTNING — GET OFF THAT ROCK", Color(0.6, 0.8, 1.0))


# ---------------------------------------------------------------- damage

## Where a hit landed on it decides what it does: an open vent (slams are the big one), a fin
## (draws it in), its belly, or its hide (almost nothing).
func _hit(amount: float, at: Vector3) -> HitResult:
	var r := HitResult.new()
	if health.is_dead:
		return r
	var lp := (global_transform.affine_inverse() * at) / size
	var p := hitter()
	var slam: bool = Combat.slamming or (p != null and p.slam.last_slam_frame == Engine.get_physics_frames())   # (a friend's slam: their hit says so)
	var melee := _melee_incoming
	var m := hide_mult
	var part := "hide"
	for k in 3:
		if Vector2(lp.x, lp.z - float(VENT_Z[k])).length() < 1.9 and lp.y > DECK_Y - 1.5:
			if vents_open[k] or faltered or stunned:
				part = "vent"
				m = vent_slam_mult if slam else (vent_melee_mult if melee else vent_gun_mult)
				if stunned:
					m *= open_mult
				r.crit = true
				if slam and not stunned and not faltered:
					_seal(k)
			else:
				part = "shut vent"
			break
	if part == "hide":
		for f in 4:
			if lp.distance_to(_fin_local(f)) < 1.6:
				part = "fin"
				m = fin_mult
				lure += amount
				_fin_flash[f] = 1.0
				if lure >= lure_need:
					_hint("lure", "IT'S COMING — GET READY", Color(0.5, 0.9, 1.0))
				break
	if part == "hide" and lp.y < -0.2:
		part = "belly"
		m = belly_mult
	if part == "hide" and stunned and lp.y > DECK_Y - 1.5 and absf(lp.x) < 4.0:
		part = "vent"
		m = vent_gun_mult * open_mult
	r.armored = part in ["hide", "shut vent", "belly"]
	r.damage = amount * m
	r.killed = health.take_damage(r.damage, at, r.crit)
	_after_hit(r)
	return r


var _melee_incoming := false


func _punch(amount: float, at: Vector3) -> HitResult:
	_melee_incoming = true
	var r := take_hit(amount, at)
	_melee_incoming = false
	return r


func _hook_punch(amount: float, at: Vector3) -> HitResult:
	return take_punch(amount, at)


func _parry_hit(amount: float, at: Vector3, _cracks := 1) -> HitResult:
	return take_hit(amount, at)


func _seal(k: int) -> void:
	vents_sealed[k] = true
	_set_vent(k, false)
	cue.emit(&"call")
	Fx.shake(0.5)
	Fx.hitstop(0.09)
	var core: MeshInstance3D = _vents[k]["core"]
	Fx.kill_burst(core.global_position + Vector3.UP * 0.5, HEART_COLOR)
	_log("argosy_vent", {"vent": k})
	if vents_sealed.all(func(s: bool) -> bool: return s) and not health.is_dead:
		faltered = true
		stun_time = falter_time
		_go(&"stunned")


func _stunned_update(delta: float) -> void:
	_t += delta
	if riding:
		_ride_fly(delta)
	else:
		_circle(delta, cruise_speed * 0.5)
	_roll_add = sin(_t * 9.0) * 0.06
	_stun_tick(delta)
	if _t >= stun_time:
		_roll_add = 0.0
		faltered = false
		vents_sealed = [false, false, false]
		if riding:
			_queued = &"shake"
			_go(&"ride")
		else:
			_go(&"recover")


func _after_hit(r: HitResult) -> void:
	if r.killed:
		return
	var share := health.health / health.max_health
	if phase == 1 and share <= phase2_at:
		_enter_phase2()
	if phase == 2 and share <= phase3_at:
		_enter_phase3()


func _on_phase2() -> void:
	pop_word("THE STORM", Color(0.6, 0.75, 1.0))
	_strike_t = 3.0
	_remora_t = 2.0
	if _arena != null:
		_arena.set_storm(true)
	if riding:
		_queued = &"shake"


func _enter_phase3() -> void:
	phase = 3
	Fx.shake(0.8)
	pop_word("IT HUNTS", Color(1.0, 0.4, 0.35))
	cue.emit(&"call_low")
	if riding:
		_queued = &"shake"
	phase_changed.emit(3)


func _on_damaged(amount: float, at: Vector3, crit: bool) -> void:
	Fx.damage_number(at, amount, crit, 1.6 if crit else 1.1)
	_body.set_instance_shader_parameter("tint", Color(1, 1, 1, 0.35))
	create_tween().tween_method(func(a: float) -> void: _body.set_instance_shader_parameter("tint", Color(1, 1, 1, a)), 0.35, 0.0, 0.12)


func _on_died(_crit: bool) -> void:
	active = false
	_go(&"dead")
	Fx.hitstop(0.25, 0.05)
	Fx.shake(1.0)
	cue.emit(&"call_low")
	for k in 3:
		Fx.kill_burst((_vents[k]["core"] as Node3D).global_position, HEART_COLOR)
	_dead_t = 0.0
	for r in get_tree().get_nodes_in_group("argosy_remoras"):
		(r as ArgosyRemora).die()
	defeated.emit()


## Dead: it rolls over and spirals down into the clouds; its back stops being ground.
func _death_fall(delta: float) -> void:
	_dead_t += delta
	_yaw = wrapf(_yaw + delta * 0.6, -PI, PI)
	_roll = lerpf(_roll, 1.2, 1.0 - exp(-1.2 * delta))
	_pitch = lerpf(_pitch, -0.6, 1.0 - exp(-1.0 * delta))
	_pos += Vector3(-sin(_yaw), 0, -cos(_yaw)) * 10.0 * delta + Vector3.DOWN * minf(_dead_t * 6.0, 16.0) * delta
	global_transform = Transform3D(Basis.from_euler(Vector3(_pitch, _yaw, _roll)), _pos)
	_deck.global_transform = global_transform
	if _dead_t > 1.2 and _deck.collision_layer != 0:
		_deck.collision_layer = 0
	_body.set_instance_shader_parameter("glow", maxf(1.0 - _dead_t * 0.3, 0.0))
	_tick_looks(delta)
	if _dead_t > 7.0:
		visual.visible = false
		_shadow.visible = false
		for t in _trails:
			t.visible = false
		for s in _tail:
			s.visible = false


# ---------------------------------------------------------------- run UI

func status_text() -> String:
	if riding:
		if stunned:
			return "IT FALTERS — HIT IT!"
		return "VENT OPEN — SLAM IT" if vents_open.any(func(o: bool) -> bool: return o) else "ON ITS BACK"
	if state_name() == &"swoop":
		return "SWOOPING — HOOK ON"
	return "FINS %d%%" % int(clampf(lure / maxf(lure_need, 1.0), 0.0, 1.0) * 100.0)


func shell_state() -> Array:
	return [vents_sealed.count(true), 3] if riding else []


func shell_label() -> String:
	return status_text() + " · SEALED"


func is_open() -> bool:
	return stunned or (riding and vents_open.any(func(o: bool) -> bool: return o))


## Body for melee, slams and aim assist: along its spine (on its back: at deck height, so a
## slam next to a vent lands on it), else through its body.
func get_hit_capsule() -> Array:
	if riding:
		return [global_transform * (Vector3(0, DECK_Y, -6.0) * size), global_transform * (Vector3(0, DECK_Y, 6.0) * size), 1.0 * size]
	return [global_transform * (Vector3(0, 0.5, -7.0) * size), global_transform * (Vector3(0, 0.5, 7.0) * size), 3.0 * size]


# ---------------------------------------------------------------- looks

func _build_looks() -> void:
	var v: Node3D = visual
	_body = MeshInstance3D.new()
	_body.name = "Ray"
	_body.mesh = ray_mesh()
	_body.material_override = ray_material()
	v.add_child(_body)
	var stone := (load("res://assets/materials/grid_platform.tres") as StandardMaterial3D)
	var block := (load("res://assets/materials/grid_block.tres") as StandardMaterial3D)
	# the deck: worn stone slabs set into its back
	for i in 4:
		var slab := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(6.6 - (0.5 if i % 2 == 1 else 0.0), 0.4, 3.0)
		slab.mesh = bm
		slab.material_override = stone
		slab.position = Vector3(0.0, DECK_Y - 0.2, -4.5 + i * 3.05)
		slab.rotation.y = (i - 1.5) * 0.015
		v.add_child(slab)
	# the arch at the front, pillars at the back: gold rings on top (hook these)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1.0, 0.75, 0.3)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.6, 0.2)
	_ring_mat.emission_energy_multiplier = 0.6
	for a: Vector3 in ANCHORS:
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.8, PILLAR_H, 0.8)
		pil.mesh = pm
		pil.material_override = block
		pil.position = Vector3(a.x, DECK_Y + PILLAR_H * 0.5, a.z)
		v.add_child(pil)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.7
		ring.mesh = tm
		ring.material_override = _ring_mat
		ring.position = Vector3(a.x, DECK_Y + PILLAR_H + 0.55, a.z)
		ring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		v.add_child(ring)
		_rings.append(ring)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(6.2, 0.6, 0.9)
	lintel.mesh = lm
	lintel.material_override = block
	lintel.position = Vector3(0.0, DECK_Y + PILLAR_H + 0.05, -5.0)
	v.add_child(lintel)
	# a little rubble at the edges (looks only)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 7:
		var rb := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.2, 0.5), rng.randf_range(0.3, 0.7))
		rb.mesh = rbm
		rb.material_override = block
		rb.position = Vector3((3.1 if i % 2 == 0 else -3.1) + rng.randf_range(-0.2, 0.2), DECK_Y + 0.1, rng.randf_range(-5.5, 5.5))
		rb.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		v.add_child(rb)
	# the vents: a rim, a glowing heart under a stone lid that slides open
	for k in 3:
		var z: float = VENT_Z[k]
		var rim := MeshInstance3D.new()
		var rt := TorusMesh.new()
		rt.inner_radius = 0.85
		rt.outer_radius = 1.2
		rim.mesh = rt
		rim.material_override = block
		rim.position = Vector3(0, DECK_Y + 0.02, z)
		v.add_child(rim)
		var core := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 0.85
		cs.height = 0.9
		core.mesh = cs
		var cm := StandardMaterial3D.new()
		cm.albedo_color = HEART_COLOR
		cm.emission_enabled = true
		cm.emission = HEART_COLOR
		cm.emission_energy_multiplier = 1.0
		core.material_override = cm
		core.position = Vector3(0, DECK_Y, z)   # a glowing dome on the deck
		v.add_child(core)
		var lid_pivot := Node3D.new()
		lid_pivot.position = Vector3(0, DECK_Y + 0.52, z)   # the hatch over it
		v.add_child(lid_pivot)
		var lid := MeshInstance3D.new()
		var lc := CylinderMesh.new()
		lc.top_radius = 0.95
		lc.bottom_radius = 1.0
		lc.height = 0.18
		lc.radial_segments = 8
		lid.mesh = lc
		lid.material_override = block
		lid_pivot.add_child(lid)
		var light := OmniLight3D.new()
		light.light_color = HEART_COLOR
		light.omni_range = 4.0
		light.light_energy = 0.0
		light.position = Vector3(0, DECK_Y + 0.6, z)
		v.add_child(light)
		_vents.append({"core": core, "lid": lid_pivot, "rim": rim, "light": light, "mat": cm})
	# spines: rows hidden under the deck, and the red line that warns of each
	var spine_mat := StandardMaterial3D.new()
	spine_mat.albedo_color = Color(0.85, 0.82, 0.75)
	var warn_mat := Fx.unshaded(Color(1.0, 0.2, 0.2))
	for r in SPINE_ROWS.size():
		var row := Node3D.new()
		row.position = Vector3(0, -1.6, 0)
		v.add_child(row)
		for i in 6:
			var sp := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.38, 1.3, 0.38)
			sp.mesh = pm
			sp.material_override = spine_mat
			sp.position = Vector3(-2.75 + i * 1.1, DECK_Y + 0.5, float(SPINE_ROWS[r]))
			row.add_child(sp)
		_spines.append(row)
		var wl := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(6.4, 0.04, 0.55)
		wl.mesh = wm
		wl.material_override = warn_mat
		wl.position = Vector3(0, DECK_Y + 0.03, float(SPINE_ROWS[r]))
		wl.visible = false
		v.add_child(wl)
		_spine_warn.append(wl)
	# fins: lanterns along the wings' leading edges
	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = Color(0.7, 0.97, 1.0)
	fin_mat.emission_enabled = true
	fin_mat.emission = EDGE_COLOR
	fin_mat.emission_energy_multiplier = 2.5
	for f in 4:
		var fin := MeshInstance3D.new()
		var fs := SphereMesh.new()
		fs.radius = 0.75
		fs.height = 1.2
		fin.mesh = fs
		fin.material_override = fin_mat.duplicate()
		v.add_child(fin)
		_fins.append(fin)
	# the head: two curled lobes in front, glowing eyes
	for s: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(s * 2.4, 0.35, -8.1)
		v.add_child(pivot)
		var lobe := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.7, 0.35, 2.6)
		lobe.mesh = lb
		lobe.material_override = _lobe_mat()
		lobe.position = Vector3(0, 0.0, -1.2)
		lobe.rotation = Vector3(0.12, -s * 0.18, s * 0.5)
		pivot.add_child(lobe)
		_lobes.append(pivot)
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.42
		es.height = 0.7
		eye.mesh = es
		eye.material_override = Fx.unshaded(Color(0.75, 1.0, 1.0))
		eye.position = Vector3(s * 3.1, 0.75, -6.6)
		v.add_child(eye)
		_eyes.append(eye)
	# the tail: segments that trail behind (top level: they swing with its turns)
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.1, 0.12, 0.2)
	for i in 14:
		var seg := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		var r0 := lerpf(0.42, 0.03, pow(float(i) / 14.0, 0.8))
		cy.top_radius = r0
		cy.bottom_radius = r0 * 0.85
		cy.height = 1.25
		cy.radial_segments = 8
		seg.mesh = cy
		seg.material_override = tail_mat if i < 13 else Fx.unshaded(EDGE_COLOR)
		seg.top_level = true
		add_child(seg)
		_tail.append(seg)
	# its shadow, cast straight down on the rocks and clouds (so you can track it without looking)
	_shadow = Decal.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 1))
	g.set_color(1, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	_shadow.texture_albedo = gt
	_shadow.modulate = Color(0.05, 0.05, 0.12, 0.55)
	_shadow.top_level = true
	_shadow.cull_mask = 1
	add_child(_shadow)
	# wingtip trails
	for s in 2:
		var tr := MeshInstance3D.new()
		tr.mesh = ImmediateMesh.new()
		var tm2 := StandardMaterial3D.new()
		tm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm2.vertex_color_use_as_albedo = true
		tm2.cull_mode = BaseMaterial3D.CULL_DISABLED
		tr.material_override = tm2
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr.top_level = true
		add_child(tr)
		_trails.append(tr)
	# the swoop line: a faint streak of wind along its next pass
	_ribbon = MeshInstance3D.new()
	var rbx := BoxMesh.new()
	rbx.size = Vector3(1.2, 0.05, 1.0)
	_ribbon.mesh = rbx
	_ribbon_mat = Fx.fading(Color(0.9, 0.97, 1.0, 0.0))
	_ribbon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ribbon.material_override = _ribbon_mat
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon.top_level = true
	_ribbon.visible = false
	add_child(_ribbon)


## Everything sized by `size`: the looks scale, the body's shapes are rebuilt.
func _apply_size() -> void:
	visual.scale = _rest_scale * size
	for c in _deck.get_children():
		c.free()
	_fin_shapes.clear()
	var s := size
	# [centre, box size] at size 1
	var boxes := [
		[Vector3(0, DECK_Y - 0.25, 0.25), Vector3(6.6, 0.5, 12.4)],      # the deck
		[Vector3(0, 0.4, 0.0), Vector3(6.0, 4.3, 15.0)],                 # the hull
		[Vector3(0, 0.5, -7.6), Vector3(5.0, 2.4, 2.6)],                 # the head
		[Vector3(-5.25, 0.2, -0.1), Vector3(4.5, 2.0, 10.6)],            # inner wings
		[Vector3(5.25, 0.2, -0.1), Vector3(4.5, 2.0, 10.6)],
		[Vector3(-9.6, 0.0, 0.4), Vector3(4.2, 1.0, 6.9)],               # middle wings
		[Vector3(9.6, 0.0, 0.4), Vector3(4.2, 1.0, 6.9)],
		[Vector3(0, DECK_Y + PILLAR_H + 0.05, -5.0), Vector3(6.2, 0.6, 0.9)],   # the arch's lintel
	]
	for a: Vector3 in ANCHORS:
		boxes.append([Vector3(a.x, DECK_Y + PILLAR_H * 0.5 + 0.3, a.z), Vector3(0.8, PILLAR_H + 0.6, 0.8)])
	for b: Array in boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = (b[1] as Vector3) * s
		cs.shape = bs
		cs.position = (b[0] as Vector3) * s
		_deck.add_child(cs)
	for f in 4:
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 1.1 * s
		cs.shape = sp
		_deck.add_child(cs)
		_fin_shapes.append(cs)
	_shadow.size = Vector3(30.0, 140.0, 22.0) * s



## A fin's place on the wing right now (it rides the wing's flap), in body space at size 1.
func _fin_local(f: int) -> Vector3:
	var x: float = FIN_X[f]
	var a := absf(x) / HALF_SPAN
	var le := lerpf(-8.5, 1.5, pow(a, 1.15))
	return Vector3(x, -0.25 - 0.9 * a * a + _bend(x, _flap_now()), le + 1.1)


func _flap_now() -> float:
	var free := sin(_flap_ph) * _flap_amp
	return lerpf(free, _flap_hold * 3.6, _flap_hold_k)


func _flight_looks(delta: float) -> void:
	var rate := 0.55 if riding else (0.9 if _spd > cruise_speed * 0.8 else 1.15)
	_flap_ph += delta * TAU * rate
	_flap_amp = lerpf(_flap_amp, wing_flap * (0.35 if riding else 1.0), 1.0 - exp(-2.0 * delta))


func _tick_looks(delta: float) -> void:
	var flap := _flap_now()
	_body.set_instance_shader_parameter("flap", flap)
	_body.set_instance_shader_parameter("ripple", _flap_ph)
	_body.set_instance_shader_parameter("glow", 1.0 + 0.6 * clampf(lure / maxf(lure_need, 1.0), 0.0, 1.0) if not health.is_dead else 0.2)
	visual.position.y = -cos(_flap_ph) * 0.18 * (0.3 if riding else 1.0)   # it bobs with each beat
	# fins: ride the wing, flash when hit, blaze when the lure is full
	var full := lure >= lure_need
	for f in 4:
		var lp := _fin_local(f)
		_fins[f].position = lp
		_fin_shapes[f].position = lp * size
		_fin_flash[f] = maxf(_fin_flash[f] - delta * 4.0, 0.0)
		var m := _fins[f].material_override as StandardMaterial3D
		m.emission_energy_multiplier = 2.5 + 6.0 * _fin_flash[f] + (3.0 + 2.0 * sin(Time.get_ticks_msec() * 0.02) if full else 0.0)
	# vents: open hearts pulse, sealed ones go dark
	for k in 3:
		var vd: Dictionary = _vents[k]
		var cm: StandardMaterial3D = vd["mat"]
		var open: bool = vents_open[k] or (stunned and riding)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012 + k)
		cm.emission_energy_multiplier = 0.15 if vents_sealed[k] else (2.5 + 3.0 * pulse if open else 0.6)
		(vd["light"] as OmniLight3D).light_energy = (2.0 + 2.0 * pulse) if open and not vents_sealed[k] else 0.0
	# gold rings glow while you could hook them (a swoop, a breach, on its back)
	var p := _player()
	var reach := p != null and p.global_position.distance_to(_pos) < 44.0 * size and state_name() in [&"swoop", &"breach", &"ride", &"shake", &"bank", &"spines"]
	_ring_mat.emission_energy_multiplier = lerpf(_ring_mat.emission_energy_multiplier, (2.4 + 1.2 * sin(Time.get_ticks_msec() * 0.015)) if reach else 0.6, 1.0 - exp(-6.0 * delta))
	# head lobes curl, eyes face you
	for i in 2:
		_lobes[i].rotation.x = 0.1 + sin(_flap_ph * 0.5 + i) * 0.12   # the lobes curl and uncurl
	# tail: each segment follows the one in front (it swings out on turns)
	var root := global_transform * (Vector3(0, 0.2, 8.0) * size)
	if _tail_pts.size() != _tail.size() + 1:
		_tail_pts.clear()
		for i in _tail.size() + 1:
			_tail_pts.append(global_transform * (Vector3(0, 0.2, 8.0 + i * 1.25) * size))
	_tail_pts[0] = root
	var back := global_basis.z
	for i in range(1, _tail_pts.size()):
		var sway := global_basis.x * sin(_flap_ph * 0.5 - i * 0.5) * 0.12 * float(i) / _tail.size()
		var want := _tail_pts[i - 1] + (back + sway).normalized() * 1.25 * size
		var d := _tail_pts[i] - _tail_pts[i - 1]
		d = d.lerp(want - _tail_pts[i - 1], 1.0 - exp(-5.0 * delta))
		_tail_pts[i] = _tail_pts[i - 1] + d.normalized() * 1.25 * size
	for i in _tail.size():
		var a := _tail_pts[i]
		var b := _tail_pts[i + 1]
		var dir := (b - a).normalized()
		var up := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD).normalized()
		_tail[i].global_transform = Transform3D(Basis(up.cross(dir).normalized(), dir, up).orthonormalized().scaled(Vector3.ONE * size), (a + b) * 0.5)
	# shadow under it
	_shadow.global_transform = Transform3D(Basis(Vector3.UP, _yaw), _pos - Vector3.UP * 70.0 * size)
	# wingtip trails
	for s in 2:
		var x := (HALF_SPAN - 0.3) * (1.0 if s == 0 else -1.0)
		var tip := global_transform * (Vector3(x, -0.9 + _bend(x, flap), 1.5) * size)
		var pts: Array = _trail_pts[s]
		pts.push_front(tip)
		if pts.size() > 26:
			pts.pop_back()
		_draw_trail(_trails[s], pts)


func _draw_trail(mi: MeshInstance3D, pts: Array) -> void:
	var im := mi.mesh as ImmediateMesh
	im.clear_surfaces()
	if pts.size() < 3 or health.is_dead:
		return
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else _pos + Vector3.UP * 50.0
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in pts.size():
		var p: Vector3 = pts[i]
		var nxt: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var prv: Vector3 = pts[maxi(i - 1, 0)]
		var tan := (prv - nxt).normalized()
		var side := tan.cross((eye - p).normalized()).normalized()
		var k := float(i) / (pts.size() - 1)
		var w := lerpf(0.12, 0.7, k) * size
		var c := Color(0.9, 0.97, 1.0, 0.35 * (1.0 - k) * clampf(_spd / 10.0, 0.0, 1.0))
		im.surface_set_color(c)
		im.surface_add_vertex(p + side * w)
		im.surface_set_color(c)
		im.surface_add_vertex(p - side * w)
	im.surface_end()


## The faint streak of wind along its coming pass.
func _show_ribbon(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	_ribbon.global_transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1.0, 1.0, d.length())), mid)
	_ribbon_mat.albedo_color.a = 0.0
	_ribbon.visible = true
	var tw := create_tween()
	tw.tween_property(_ribbon_mat, "albedo_color:a", 0.35, 0.3)


func _ribbon_fade(delta: float) -> void:
	if _ribbon.visible and _t > 1.0:
		_ribbon_mat.albedo_color.a = maxf(_ribbon_mat.albedo_color.a - delta * 0.4, 0.0)
		if _ribbon_mat.albedo_color.a <= 0.0:
			_ribbon.visible = false


func _exit_tree() -> void:
	if is_inside_tree():
		for r in get_tree().get_nodes_in_group("argosy_remoras"):
			r.queue_free()


## The head lobes: the body's dark top colour, plain (a box has no belly).
func _lobe_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.12, 0.2)
	m.roughness = 0.5
	return m
