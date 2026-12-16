class_name TimeToKill
## How fast a weapon takes out a player at perfect aim: the line a weapon's Lab section shows
## over its knobs (lab_readout), so a changed number shows what it does right away.


static var guns_reload := true   ## (Ammo says: not while ammo is endless)


## A player's full health (yours, as tuned; 100 before a level is up).
static func health() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var p: Node = tree.get_first_node_in_group("player") if tree != null else null
	return float(p.get("max_health")) if p != null and p.get("max_health") != null else 100.0


## Hits it takes (0: it can't).
static func hits(per_hit: float, hp: float) -> int:
	return 0 if per_hit <= 0.0 else ceili(hp / per_hit - 0.0001)


## Seconds from the first hit... to the last: `first` before the first one (a charge), `gap`
## between hits, a reload every `mag` hits (0: none).
static func seconds(n: int, gap: float, first := 0.0, mag := 0, reload := 0.0) -> float:
	if n <= 0:
		return INF
	var reloads := (n - 1) / mag if mag > 0 else 0
	return first + (n - 1) * gap + reloads * reload


## "body 10 hits, 0.90 s" ("1 hit" when one is enough).
static func say(what: String, per_hit: float, gap: float, first := 0.0, mag := 0, reload := 0.0) -> String:
	var n := hits(per_hit, health())
	if n <= 0:
		return "%s: no damage" % what
	if n == 1:
		return "%s %d: 1 hit" % [what, roundi(per_hit)]
	return "%s %d: %d hits, %.2f s" % [what, roundi(per_hit), n, seconds(n, gap, first, mag, reload)]
