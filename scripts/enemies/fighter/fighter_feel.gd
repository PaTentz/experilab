class_name FighterFeel
extends Node
## How a fighter's fight FEELS (docs/boss_kit.md, "Feel and dying"): a child named "Feel". Hit-stop both ways
## (its big hits on you, your big hits on it), a flash when you hit it, how it reacts to your
## blows (by its poise: light hits make it twitch, heavy ones make it flinch), its entrance
## when it first sees you, and its death. No Feel node = none of it (hits still count).

static var you_stop_gap := 0.35   ## (Lab: enemy_hitstop_gap) after any enemy's hit freezes the game on you, no other does for this long
static var _you_stopped_at := -100.0

@export_group("Hit-stop")
## Seconds the game freezes when one of its hits lands on you. 0 = none. More = its hits feel heavier.
## (With Same Freeze Every Time off, in When you get hit: for a 20-damage hit, bigger ones up to double.)
@export var hitstop_on_you := 0.05
## Seconds the game freezes when you hit it for at least big_hit. 0 = none. Not for sword cuts while Clear Freezes is on: those have their own (Weapons > Sword > Freezes when you cut and kill).
@export var hitstop_on_it := 0.045
## A hit of yours this big (damage) or more freezes the game a moment. Not for sword cuts while Clear Freezes is on: those have their own (Weapons > Sword > Freezes when you cut and kill).
@export var big_hit := 40.0

@export_group("Flash")
## The colour it flashes when you hit it (its alpha = how strong).
@export var flash_color := Color(1.0, 1.0, 1.0, 0.55)
## How long the flash lasts, seconds.
@export var flash_time := 0.09

@export_group("Warnings")
## While its posture is broken (your finisher window) its body glows this colour, pulsing.
## Clear = no glow.
@export var broken_glow := Color(1.0, 0.8, 0.25, 0.45)

@export_group("Reactions")
## How much one hit has to push its posture to make it flinch (stop what it's doing). Less =
## it flinches easily (a light enemy); more = only heavy blows stagger it (a heavy one); 0 =
## never. A move with hyper armour (MoveDef) never flinches, nor does its swing once it's live.
@export var poise := 25.0
## Seconds a flinch holds it (its "flinch" animation, if it has one, plays instead).
@export var flinch_time := 0.4
## How far it tilts away from a hit that doesn't make it flinch (radians; 0 = it doesn't react).
@export var twitch := 0.08

@export_group("Entrance and death")
## The move it plays when it first sees you (a roar, a stance); empty = none.
@export var entrance_move := &""
## The animation in its Moves player it plays when it dies (then it's gone); empty or missing =
## it bursts at once.
@export var death_animation := &"death"
## How it dies, its own (a KillLook file: resources/fx/kills/): its burst, and what a sword, a fist and an
## explosion do to its body. Empty: the plain one.
@export var kill: KillLook
## The colour of its burst when it dies (the flash of light and the ring).
@export var death_color := Color(0.85, 0.3, 0.3)
## The colours of the little bits that fly out; empty = party confetti.
@export var death_bits: Array[Color] = []
## Its body breaks into its pieces, flying this fast (metres per second) the way your last hit
## went, and they bounce about for a moment. More = a messier kill. 0 = it's just gone.
@export_range(0.0, 30.0, 0.5, "or_greater") var death_pieces := 0.0
## How much the view shakes when it dies (fades within 12 m). 0 = none.
@export_range(0.0, 1.0) var death_shake := 0.0
## The sound of it dying, on top of your usual kill sound; empty = only that one.
@export var death_sound: SoundDef
## A boss's kill: the slow-motion moment (the view turns to it, the HUD fades). Only for a
## mini-boss or a boss (its FighterDef tier): a normal one on the same body dies plainly.
@export var kill_moment := false

var _flash_mat: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var blast := 0.0   ## damage you did to it in this one moment (a shotgun: all its pellets together)
var _blast_frame := -1
var _tween: Tween
var _twitch: Tween
var _body_rest := Vector3.ZERO   ## the body's rotation before the twitch
var _shake_body: Node3D   ## shaking in a freeze (shake_frozen): its body, where that belongs, where it was put last
var _shake_rest := Vector3.ZERO
var _shake_put := Vector3.INF
var _shake_mode := Node.PHYSICS_INTERPOLATION_MODE_INHERIT
var _shake_far := 0.0
var _shake_from := 0.0
var _shake_len := 0.1
var _glow_mat: StandardMaterial3D
var _burn_mat: StandardMaterial3D   ## winding up what you can only dodge (AttackColors)
var _burning := false
var _burn_t := 0.0
var _open_mat: StandardMaterial3D   ## it lies open (AttackColors)
var _lit := false
var _mark_mat: StandardMaterial3D   ## a condition's glow (mark_glow)
# A body drawn by hand (assets/shaders/comic/): what would lie over it goes into its own paint instead, and its black lines stay.
static var _in_paint := {}                # Shader -> can its paint take a colour? 0 = no, 1 = yes, 2 = yes, but its `burn` isn't ours (an eye's)
var _drawn: Array[MeshInstance3D] = []    # those of its meshes that are drawn
var _over: Material                       # what lies over all of it now
var _painted := Color(0, 0, 0, 0)         # ...as those have it


## Not in the Lab till a boss has a kill moment again (Fx.lab_leaves_out).
func lab_leaves_out() -> Array:
	return ["kill_moment"]


func _ready() -> void:
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(flash_color, 0.0)
	var body := get_parent().get_node_or_null("Body")
	if body != null:
		for m in body.find_children("*", "MeshInstance3D", true, false):
			_meshes.append(m as MeshInstance3D)
	_glow_mat = _flash_mat.duplicate() as StandardMaterial3D
	_glow_mat.albedo_color = Color(broken_glow, 0.0)
	_burn_mat = _flash_mat.duplicate() as StandardMaterial3D
	_open_mat = _flash_mat.duplicate() as StandardMaterial3D
	Look.pixels.changed.connect(_look_changed)


## One of its hits landed on you for `damage` (a crowd hitting you freezes the game at most
## once every you_stop_gap seconds).
func hit_you(damage: float) -> void:
	var ff := FightFeel.now()
	var same := ff != null and ff.same_hurt_freeze
	if hitstop_on_you > 0.0 and damage > 0.0 and not (same and damage < ff.hurt_freeze_at):
		var now := Fx.now()
		if now - _you_stopped_at < you_stop_gap:
			return
		_you_stopped_at = now
		Fx.hitstop(hitstop_on_you * (1.0 if same else clampf(damage / 20.0, 0.5, 2.0)) * (ff.fight_feel if ff != null else 1.0))
		if same:
			ff.rattle()


## You hit it: flash, maybe freeze; `from` = the way the hit travelled; `fist`: it was your bare fist.
func hit_it(damage: float, from: Vector3, fist := false) -> void:
	var frame := Engine.get_physics_frames()
	blast = damage + (blast if frame == _blast_frame else 0.0)
	_blast_frame = frame
	if hitstop_on_it > 0.0 and damage >= big_hit and not Combat.now.own_freeze:
		Fx.hitstop(hitstop_on_it)
	if flash_time > 0.0 and not _meshes.is_empty():
		_overlay(_flash_mat)
		if _tween != null:
			_tween.kill()
		_flash_mat.albedo_color = flash_color
		_tween = create_tween()
		_tween.tween_property(_flash_mat, "albedo_color:a", 0.0, flash_time * Fx.held_scale())   # (a dash cut's slow motion: as short to the eye as ever)
		if not _drawn.is_empty():
			_tween.parallel().tween_method(_paint.unbind(1), 0.0, 1.0, flash_time * Fx.held_scale())
		_tween.tween_callback(_clear_flash)
	var ff := FightFeel.now()
	_do_twitch(from, ff.lean(blast) * (ff.fist_lean() if fist else 1.0) if ff != null else 1.0)


## How it dies.
func kill_look() -> KillLook:
	return kill if kill != null else Fx.kill_look


## It's dead: its body flies apart (killed by a blade: cut in two along `cut`), with its sound and a shake.
func fall_apart(body: Node3D, way: Vector3, cut: BladeCut = null) -> void:
	_shake_over()
	heard((get_parent() as Node3D).global_position + Vector3.UP, death_sound, death_shake)
	if cut != null and kill_look().cut.enabled:
		_clear_flash()
		Fx.cut_apart(body, cut, way, kill_look())
	elif death_pieces > 0.0:
		_clear_flash()
		Fx.shatter(body, way, death_pieces, kill_look())



## Killed by a fist: its body flies off whole along `way` and breaks where it hits something, with its
## sound, its shake and its burst there.
func fly_off(body: Node3D, way: Vector3) -> void:
	_clear_flash()
	Fx.throw_body(body, way, death_color, death_bits, heard.bind(death_sound, death_shake), kill_look())


## Killed, and its body stays (DeadBodyLook): limp, going on as fast as `speed`, with what `hit` did to it. Null: its look has nothing to stay with.
func stays(body: Node3D, speed: Vector3, hit: HitInfo) -> DeadBody:
	_shake_over()
	_clear_flash()
	var dead := DeadBody.make(body, kill_look(), speed, (get_parent() as Fighter).def.wounds)
	if dead == null:
		return null
	dead.who = (get_parent() as Fighter).title.to_lower()
	dead.was_alive = get_parent().get_instance_id()
	dead.sound = death_sound
	dead.shake = death_shake
	heard((get_parent() as Node3D).global_position + Vector3.UP, death_sound, death_shake)
	var after := AfterDeath.of(get_parent())
	if after == null or not after.starts(dead, hit, speed):
		dead.killed_by(hit)
	return dead


## Killed by an explosion: its whole body burns away like paper from `at`, with its sound and its shake.
func burn_away(body: Node3D, at: Vector3) -> void:
	heard((get_parent() as Node3D).global_position + Vector3.UP, death_sound, death_shake)
	_clear_flash()
	Fx.burn_away(body, at, kill_look())


## A death heard and felt at `at` (static: a thrown body breaks after its fighter may be gone).
static func heard(at: Vector3, sound: SoundDef, shake: float) -> void:
	Sfx.play_def(sound, at)
	var cam := Fx.get_viewport().get_camera_3d()
	if shake > 0.0 and cam != null:
		Fx.shake(shake * clampf(1.0 - cam.global_position.distance_to(at) / 12.0, 0.0, 1.0))


## Does a hit pushing posture this much make it flinch?
func flinches(push: float) -> bool:
	return poise > 0.0 and push >= poise


func _do_twitch(from: Vector3, much := 1.0) -> void:
	var body := get_parent().get_node_or_null("Body") as Node3D
	if twitch <= 0.0 or body == null:
		return
	var local := body.global_basis.inverse() * Vector3(from.x, 0.0, from.z).normalized()
	var tilt := Vector3(local.z, 0.0, -local.x) * twitch * much   # (leans the way the hit pushes)
	if _twitch != null and _twitch.is_running():
		_twitch.kill()
	else:
		_body_rest = body.rotation   # (how it's built or posed now: it leans from there and comes back to it)
	_twitch = create_tween()
	_twitch.tween_property(body, "rotation", _body_rest + tilt, 0.05)
	_twitch.tween_property(body, "rotation", _body_rest, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## It shakes where it stands while the game is frozen on the hit, `far` metres to each side across your view at
## first and less and less, and is back in its place when the freeze ends. Look only.
func shake_frozen(far: float) -> void:
	var body := get_parent().get_node_or_null("Body") as Node3D
	if body == null or far <= 0.0 or Fx.freeze_left() <= 0.0:
		return
	if _shake_body == null:
		_shake_body = body
		_shake_rest = body.position
		_shake_mode = body.physics_interpolation_mode
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (frozen, the next physics step is half a second away)
		_shake_far = 0.0
	_shake_far = maxf(_shake_far, far)
	_shake_from = Fx.now()
	_shake_len = Fx.freeze_left()
	if flash_time > 0.0 and not _meshes.is_empty():   # (killed too: lit up, so you see it shake in the dark)
		_overlay(_flash_mat)
	set_process(true)


func _shake() -> void:
	if _shake_body.position != _shake_put and _shake_put != Vector3.INF:   # (its animation moved it: it shakes from there)
		_shake_rest = _shake_body.position
	var t := Fx.now() - _shake_from
	if Fx.freeze_left() <= 0.0 or t >= _shake_len:
		_shake_over()
		return
	var cam := get_viewport().get_camera_3d()
	var side := cam.global_basis.x if cam != null else Vector3.RIGHT
	var off := side * (_shake_far * cos(t * 60.0 * PI * 0.8) * (1.0 - 0.6 * t / _shake_len))
	_shake_put = _shake_rest + (_shake_body.get_parent() as Node3D).global_basis.inverse() * off
	_shake_body.position = _shake_put


func _shake_over() -> void:
	if _shake_body == null:
		return
	_shake_body.position = _shake_rest
	_shake_body.physics_interpolation_mode = _shake_mode
	_shake_body.reset_physics_interpolation()
	_shake_body = null
	_shake_put = Vector3.INF


## Is it shaking in a freeze now? (tests)
func shaking() -> bool:
	return _shake_body != null


## A flinch took over (its own reaction): the twitch stops, the body back as it was.
func stop_twitch() -> void:
	if _twitch != null and _twitch.is_running():
		_twitch.kill()
		var body := get_parent().get_node_or_null("Body") as Node3D
		if body != null:
			body.rotation = _body_rest


## Cut through, and waiting to come apart (BladeCut.together): no flash on it, only the line.
func stands_cut() -> void:
	_clear_flash()


func _clear_flash() -> void:
	_overlay(null)


## A move you can't parry is winding up: its whole body burns in that colour until its blow is over (AttackColors), and the
## danger sound plays.
func danger() -> void:
	Sfx.play("danger", get_parent().global_position + Vector3.UP)
	if AttackColors.LOOK.burn <= 0.0 or _meshes.is_empty():
		return
	_burning = true
	_burn_t = 0.0
	_burn()
	if _tween == null or not _tween.is_running():
		_overlay(null)
	set_process(true)


## This one, outside its body, glows by itself whenever its body does (its strips of hide in the pixel look): what lies over the body is in its "glow".
func glows_too(m: MeshInstance3D) -> void:
	m.add_to_group(&"own_glow")
	_meshes.append(m)
	if _burning or _lit:
		_overlay(null)


## Is it burning: it's doing something you can only dodge?
func burning() -> bool:
	return _burning


## How strongly it burns now, 0..1 (0: it doesn't).
func burn_now() -> float:
	return _burn_mat.albedo_color.a if _burning else 0.0


## Is this the red light that lies over it as it burns?
func burns_with(m: Material) -> bool:
	return m != null and m == _burn_mat


# The pixel look went on or off, or its red: burning now, it burns the other way from here on.
func _look_changed() -> void:
	if _burning and (_tween == null or not _tween.is_running()):
		_overlay(null)


## It fell open: if it's a boss, its whole body is lit for as long as that lasts, fainter as it runs out (AttackColors).
func lies_open() -> void:
	var f := get_parent() as Fighter
	if f == null or not f.shows_open() or AttackColors.LOOK.open_strength <= 0.0 or _meshes.is_empty():
		return
	_lit = true
	_light_open(f)
	if _tween == null or not _tween.is_running():
		_overlay(null)
	set_process(true)


## Is it lit because it's open?
func lit_open() -> bool:
	return _lit


func _light_open(f: Fighter) -> void:
	_open_mat.albedo_color = Color(AttackColors.LOOK.open, AttackColors.LOOK.open_strength * sqrt(f.open_left()))


func _burn() -> void:   # (a flare as it starts, then it holds, flickering a little)
	var a := AttackColors.LOOK.burn
	_burn_mat.albedo_color = Color(AttackColors.LOOK.only_dodge, clampf(a + (1.0 - a) * 0.6 * exp(-_burn_t * 9.0) + a * 0.12 * sin(_burn_t * 40.0), 0.0, 1.0))


func _process(delta: float) -> void:
	var f := get_parent() as Fighter
	if f == null:
		return
	if _shake_body != null:
		_shake()
	if _burning:
		_burn_t += delta
		if f.move == null or f.stage == Fighter.Stage.RECOVER or f.health.is_dead or not AttackColors.is_only_dodge(f.move_flags()):
			_burning = false
			if _tween == null or not _tween.is_running() or _over == _burn_mat:   # (the red never outlasts the blow, not even during a hit's flash)
				_overlay(null)
		else:
			_burn()
			_paint()
			return
	if _lit:
		_lit = f.shows_open()
		if _lit:
			_light_open(f)
			_paint()
			return
		if _tween == null or not _tween.is_running():
			_overlay(null)
	var on := f.posture != null and f.posture.is_broken and not f.health.is_dead and broken_glow.a > 0.0
	if on:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 2.5)
		_glow_mat.albedo_color = Color(broken_glow, broken_glow.a * pulse)
		if _tween == null or not _tween.is_running():   # (a hit flash wins for its moment)
			_overlay(_glow_mat)
			_paint()
	elif _glow_mat.albedo_color.a > 0.0:
		_glow_mat.albedo_color.a = 0.0
		if _over == _glow_mat:
			_overlay(null)
	elif _shake_body == null:
		set_process(false)   # (nothing to glow: no update each frame for every fighter; a posture break turns it on, Fighter._on_posture_broke)


## Is it glowing for your finisher now? (tests)
func glowing() -> bool:
	return not _meshes.is_empty() and _over == _glow_mat and _glow_mat.albedo_color.a > 0.0


## A condition's glow over the whole body (Conditions: the pistol's mark). It sits under the hit
## flash and the finisher's glow. Clear (alpha 0) = off.
func mark_glow(c: Color) -> void:
	if _mark_mat == null:
		if c.a <= 0.0 or _flash_mat == null:
			return
		_mark_mat = _flash_mat.duplicate() as StandardMaterial3D
	var was_on := _mark_mat.albedo_color.a > 0.0
	_mark_mat.albedo_color = c
	if was_on != (c.a > 0.0) and not _meshes.is_empty() and is_instance_valid(_meshes[0]) \
			and _over != _flash_mat and _over != _glow_mat:
		_overlay(null)
	_paint()


## How strongly it glows from a condition now, 0..1.
func mark_glow_now() -> float:
	return _mark_mat.albedo_color.a if _mark_mat != null else 0.0


## Its meshes' overlay (null: back to a condition's glow, or their own, a cracked part's cracks).
func _overlay(mat: Material) -> void:
	if mat == null and _burning and not (get_parent() as Fighter).health.is_dead:   # (not on a body it left behind either)
		mat = _burn_mat
	if mat == null and _lit and (get_parent() as Fighter).shows_open():   # (not on a body it left behind)
		mat = _open_mat
	if mat == null and mark_glow_now() > 0.0:
		mat = _mark_mat
	_over = mat
	_drawn.clear()
	for m in _meshes:
		if is_instance_valid(m) and m.is_in_group(&"own_glow"):   # (cloth that moves in its shader: it glows there, its rig hands it on)
			m.set_meta(&"glow", mat)
		elif is_instance_valid(m) and mat == _burn_mat and mat != null and PixelLook.burns_painted(m):   # (it turns red in its own drawing: no light over it)
			m.material_overlay = null
		elif is_instance_valid(m) and _takes_colour(m) > 0:
			m.material_overlay = m.get_meta("kit_overlay") if m.has_meta("kit_overlay") else null
			_drawn.append(m)
		elif is_instance_valid(m):
			m.material_overlay = mat if mat != null else (m.get_meta("kit_overlay") if m.has_meta("kit_overlay") else null)
	_paint()


# Is it drawn by hand, with a paint that can take a colour?
static func _takes_colour(m: MeshInstance3D) -> int:
	var mat := m.material_override as ShaderMaterial
	if mat == null and m.material_override == null and m.mesh != null and m.mesh.get_surface_count() > 0:
		mat = m.get_active_material(0) as ShaderMaterial
	if mat == null or mat.shader == null:
		return 0
	if not _in_paint.has(mat.shader):
		var code := mat.shader.code
		_in_paint[mat.shader] = 0 if not code.contains("instance uniform vec4 over") else 2 if code.contains("OWN_BURN") else 1
	return _in_paint[mat.shader]


## This shader has another text now (ComicWorld): can its paint take a colour? Asked again.
static func other_paint(s: Shader) -> void:
	_in_paint.erase(s)


## The colour in the paint of a drawn body now, alpha = how much (its rig hands it on to what isn't a mesh of the body).
func painted() -> Color:
	return _painted


## What lies over the whole of it now, for who draws it another way (SeeThroughPicture): a hit's white, the red of "only dodge", a condition's glow; alpha = how much. Nothing for a
## drawn body: that has it in its paint.
func lies_over() -> Color:
	return (_over as StandardMaterial3D).albedo_color if _over is StandardMaterial3D and _drawn.is_empty() else Color(0, 0, 0, 0)


## ...and how much of that is its burning, 0..1.
func painted_red() -> float:
	return _painted.a if _over == _burn_mat else 0.0


# The drawn ones get in their paint what lies over the others: burning, all of it is that red; a hit is a flat white, in two steps.
func _paint() -> void:
	if _drawn.is_empty():
		return
	var c := (_over as StandardMaterial3D).albedo_color if _over is StandardMaterial3D else Color(0, 0, 0, 0)
	if _over == _burn_mat:
		c.a = minf(AttackColors.painted_red(c.a), 1.0)
	elif _over == _flash_mat:
		var left := c.a / maxf(flash_color.a, 0.01)
		c.a = 0.85 if left > 0.45 else 0.4 if left > 0.15 else 0.0
	if c == _painted:
		return
	_painted = c
	for m in _drawn:
		if is_instance_valid(m):
			m.set_instance_shader_parameter(&"over", c)
			if _takes_colour(m) == 1:
				m.set_instance_shader_parameter(&"burn", c.a if _over == _burn_mat else 0.0)
