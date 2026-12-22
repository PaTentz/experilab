class_name FighterDeath
extends RefCounted
## How a fighter dies: your last hit on it decides (Fighter.death). A blade cuts it in two, a fist sends it flying, an explosion burns it
## away, each at once if its KillLook has that on; anything else plays its death animation (FighterFeel) and then it bursts.

const WAITS_AT_MOST := 0.5   ## game seconds a cut body stands before it comes apart by itself

var f: Fighter
var cut: BladeCut             ## the cut your last hit made: it comes apart along it (null: it wasn't a blade)
var hit_way := Vector3.ZERO   ## which way that hit travelled: its pieces fly that way
var _hit_at := Vector3.ZERO   # where it landed: the fire starts there
var _thrown := Vector3.ZERO   # it was a fist: it flies off whole this way (zero: it wasn't)
var _blasted := false         # it was an explosion


func _init(of: Fighter) -> void:
	f = of


## This hit is landing on it now: the one that kills it, for all it knows.
func remember(hit: HitInfo) -> void:
	hit_way = hit.from_dir
	_hit_at = hit.at
	cut = hit.cut
	_thrown = hit.throws * (f.feel.kill_look().punch.hook_punch_mult if f.feel != null and hit.has("hook punch") else 1.0)
	_blasted = hit.has("explosive") and not hit.soft


## It's dead (Fighter._die): what you see of that.
func begin() -> void:
	if not _waits_for_the_rest():
		_fall()
		return
	if f._anim != null:   # (stopped as it stood, cut through; a moment at most if nobody opens it)
		f._anim.pause()
	if f.feel != null:
		f.feel.stands_cut()
	cut.together.opened.connect(_fall, CONNECT_ONE_SHOT)
	f.get_tree().create_timer(WAITS_AT_MOST, false).timeout.connect(cut.together.now)


# Its death animation first (if it has one), then it bursts and is gone.
func _fall() -> void:
	var anim := f._anim
	var dying := 0.0
	if anim != null:
		anim.stop()
		if not _comes_apart() and not _flies_off() and not _burns_away() and f.feel != null and f.feel.death_animation != &"" and anim.has_animation(f.feel.death_animation):
			anim.speed_scale = 1.0
			anim.play(f.feel.death_animation)
			dying = anim.get_animation(f.feel.death_animation).length
	f.get_tree().create_timer(dying, false).timeout.connect(_burst)


func _burst() -> void:
	if not f.is_inside_tree():   # (a retry took its arena away first)
		return
	var feel := f.feel
	var body := f.get_node_or_null("Body") as Node3D
	var flies := body != null and _flies_off()
	if flies:
		feel.fly_off(body, _thrown)
	elif body != null and _burns_away():
		feel.burn_away(body, _hit_at)
	elif body != null and feel != null:
		feel.fall_apart(body, hit_way, cut)
	if body != null:
		body.visible = false
	if not flies and (not _comes_apart() or feel.kill_look().cut.burst_too) and (not _burns_away() or feel.kill_look().burn.burst_too):   # (flying: it bursts where it breaks)
		Fx.kill(Combat.center(f), feel.death_color if feel != null else Color(0.85, 0.3, 0.3), feel.death_bits if feel != null else [], hit_way, feel.kill_look() if feel != null else null)
	f.get_tree().create_timer(f.corpse_time, false).timeout.connect(f.queue_free)


# Did a blade kill it, and does that cut it in two (Lab: its Sword kill)?
func _comes_apart() -> bool:
	return cut != null and f.feel != null and f.feel.kill_look().cut.enabled


# Did your fist kill it, and does that send it flying whole (Lab: its Punch kill)?
func _flies_off() -> bool:
	return _thrown != Vector3.ZERO and f.feel != null and f.feel.kill_look().punch.enabled


# Did an explosion kill it, and does that burn it away (Lab: its Explosion kill)?
func _burns_away() -> bool:
	return _blasted and not _comes_apart() and not _flies_off() and f.feel != null and f.feel.kill_look().burn.enabled


# Cut by a move that has everything it kills come apart at once (BladeCut.together)? Never a boss: it has its own end.
func _waits_for_the_rest() -> bool:
	return cut != null and cut.together != null and not cut.together.open and f.def.tier < FighterDef.Tier.MINI_BOSS
