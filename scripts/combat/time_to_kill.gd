class_name TimeToKill
## How fast a weapon takes out an Undertaker at perfect aim (10 health: one pistol shot): the line a
## weapon's Lab section shows over its knobs (lab_readout), so a changed number shows what it does right away.

## The enemy it measures against: the Undertaker, as tuned in its file.
const WHOM := "res://resources/enemies/undertaker/undertaker.tres"

static var guns_reload := true   ## (Ammo says: not while ammo is endless)


## Its full health. (No class names in here: the weapons' files read this, and a name would
## tie them to the whole fight code.)
static func health() -> float:
	var d: Resource = BackgroundReader.here(WHOM)
	return float(d.get("max_health")) if d != null else 10.0


## How a damage number reads: no more than two decimals, none when whole (2, 10, 17.5).
static func text(amount: float) -> String:
	var s := ("%.2f" if absf(amount) < 10.0 else "%.1f" if absf(amount) < 100.0 else "%.0f") % amount
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return s


## "an Undertaker (10 health)": the start of every weapon's line.
static func whom() -> String:
	return "an Undertaker (%s health)" % TimeToKill.text(health())


## Hits it takes (0: it can't).
static func hits(per_hit: float, hp: float) -> int:
	return 0 if per_hit <= 0.0 else ceili(hp / per_hit - 0.0001)


## Seconds from the first hit... to the last: `first` before the first one (a charge), `gap`
## between hits, a reload every `mag` hits (0: none).
static func seconds(n: int, gap: float, first := 0.0, mag := 0, reload := 0.0) -> float:
	if n <= 0:
		return INF
	@warning_ignore("integer_division")
	var reloads := (n - 1) / mag if mag > 0 else 0   # (whole magazines before the last hit)
	return first + (n - 1) * gap + reloads * reload


## "body 10 hits, 0.90 s" ("1 hit" when one is enough).
static func say(what: String, per_hit: float, gap: float, first := 0.0, mag := 0, reload := 0.0) -> String:
	var n := hits(per_hit, health())
	if n <= 0:
		return "%s: no damage" % what
	if n == 1:
		return "%s %s: 1 hit" % [what, TimeToKill.text(per_hit)]
	return "%s %s: %d hits, %.2f s" % [what, TimeToKill.text(per_hit), n, seconds(n, gap, first, mag, reload)]
