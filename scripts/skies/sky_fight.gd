class_name SkyFight
extends Node
## The sky in a fight (a child of Skies; its knobs are Skies' "fight" ones). It follows the
## place's Fight Kit arena: its main fighter's phases, and the arena's win:
##   - each phase: the sky darkens a step, its veins drift faster and burn brighter
##   - the kill: the veins stop dead for a moment, then the sky lets go in one bright pulse
##   - cleared: after that, a calm version of the world's sky, until you leave
##   - warnings: a boss can flush the sky before a big attack (Skies.flare)
## And anywhere: low on health, the sky's colour drains out (yours only).

var skies: Node
var arena: Node             ## the fight being followed (a FightArena; null: none here)
var boss: Node              ## its main fighter, whose phases the sky shows (it can come in after the arena)
var phase := 1              ## the phase the sky shows
var cleared := false        ## the boss is beaten: the sky is calm
var _kill_t := -1.0         ## seconds since the kill (the exhale comes after the freeze)


func _ready() -> void:
	skies = get_parent()


func _process(delta: float) -> void:
	var a := get_tree().get_first_node_in_group("fight_arenas") if skies.look != null else null
	if a != arena:
		_follow(a)
	if arena != null and is_instance_valid(arena):
		var b: Node = arena.call("main_fighter")
		if b != null and (not is_instance_valid(boss) or b != boss):
			boss = b
			if b.has_signal("phase_changed") and not b.phase_changed.is_connected(_on_phase):
				b.phase_changed.connect(_on_phase)
	if _kill_t >= 0.0:
		_kill_t += delta
		if _kill_t >= skies.kill_freeze:
			_kill_t = -1.0
			_exhale()


## A new fight (or none): the fight moods start over.
func _follow(a: Node) -> void:
	arena = a
	boss = null
	phase = 1
	cleared = false
	_kill_t = -1.0
	for m: String in ["fight_phase", "fight_freeze", "fight_exhale", "fight_cleared"]:
		skies._moods = skies._moods.filter(func(x: Dictionary) -> bool: return x["name"] != m)
	if a != null and a.has_signal("won_fight"):
		a.won_fight.connect(_on_defeated)


func _on_phase(p: int) -> void:
	if not skies.fight_sky or cleared or p <= phase:
		return
	phase = p
	var step := float(p - 1)
	var dark := pow(1.0 - skies.phase_dark, step)
	skies.mood("fight_phase", {}, {"top_color": dark, "mid_color": dark, "speed": 1.0 + skies.phase_speed * step,
		"vein_glow": 1.0 + 0.45 * step, "vein_cover": 1.0 + 0.3 * step, "vein_thin": 1.0 - 0.2 * step, "horizon_glow": 1.0 + 0.45 * step, "below_color": 1.0 + 0.5 * step}, INF, 1.5)


func _on_defeated() -> void:
	if not skies.fight_sky or cleared:
		return
	cleared = true
	_kill_t = 0.0
	skies.mood("fight_freeze", {}, {"speed": 0.0}, skies.kill_freeze, 0.05, 0.3)   # (the veins stop dead)


## The sky lets go: one bright pulse, then the calm cleared sky stays.
func _exhale() -> void:
	skies.end_mood("fight_phase")
	var k: float = skies.kill_flare
	skies.mood("fight_exhale", {"pulse": 2.5 * k}, {"horizon_glow": 1.0 + 1.5 * k, "stars": 1.0 + k, "moon_bright": 1.0 + 0.6 * k}, 0.25, 0.08, 1.6)
	skies.mood("fight_cleared", {}, calm(skies.cleared_calm), INF, 3.0)


## How much colour the sky loses now (you, low on health).
func drain() -> float:
	if not skies.fight_sky or skies.low_health_at <= 0.0:
		return 0.0
	var p := Players.local()
	if p == null or p.max_health <= 0.0:
		return 0.0
	var r := p.health / p.max_health
	return clampf((skies.low_health_at - r) / skies.low_health_at, 0.0, 1.0) * skies.low_health_drain


## A world once its boss is beaten (`c` 0..1: how calm), as SkyLook values to scale by.
## The cleared sky here, and a beaten boss's door window in the hub.
static func calm(c: float) -> Dictionary:
	return {"speed": 1.0 - 0.7 * c, "veins": 1.0 - 0.5 * c, "vein_glow": 1.0 - 0.3 * c,
		"horizon_glow": 1.0 - 0.2 * c, "moon_bright": 1.0 + 0.2 * c, "stars": 1.0 + 0.3 * c}
