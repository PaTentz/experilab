class_name GunHeat
extends RefCounted
## Guns that heat (WeaponStats heat_shots: the AR): every bullet heats them, full they overheat and stop
## until they're cold; Burn Out (right mouse) pours the heat out in one burst. The heat itself stays with
## each weapon (WeaponInstance), so it cools in the holster too. The Gun calls these.

const BURN_FROM := 0.02   ## colder than this there's nothing to burn out


## Every tick, every gun. It cools a little after its last bullet; overheated, it cools to cold while it
## can't fire. A Burn Out goes on only in your hands: putting it away ends it.
static func tick(w: WeaponInstance, delta: float, in_hand: bool) -> void:
	var s := w.stats
	if s == null or s.heat_shots <= 0:
		w.heat = 0.0
		return
	w.heat_idle += delta
	if w.burn_t > 0.0 and not in_hand:
		w.burn_t = 0.0
		w.heat = 0.0
	if w.overheat_t > 0.0:
		w.overheat_t -= delta
		w.heat = maxf(w.heat - delta / maxf(s.overheat_stop, 0.01), 0.0) if w.overheat_t > 0.0 else 0.0
	elif w.burn_t <= 0.0 and w.heat_idle > s.heat_cools_after:
		w.heat = maxf(w.heat - delta / maxf(s.heat_cool_time, 0.01), 0.0)


## One bullet's heat (not a Burn Out's). True: that was one too many, it overheated.
static func add_bullet(w: WeaponInstance) -> bool:
	if w.stats == null or w.stats.heat_shots <= 0:
		return false
	w.heat_idle = 0.0
	w.heat = minf(w.heat + 1.0 / w.stats.heat_shots, 1.0)
	if w.heat < 0.9999:
		return false
	w.heat = 1.0
	if w.stats.overheat_stop <= 0.0:
		return false
	w.overheat_t = w.stats.overheat_stop
	return true


## Pour the heat out. False: it's cold, overheated or already burning.
static func start_burn_out(w: WeaponInstance) -> bool:
	if w.stats.heat_shots <= 0 or w.heat < BURN_FROM or w.overheat_t > 0.0 or w.burn_t > 0.0:
		return false
	w.burn_from = w.heat
	w.burn_len = maxf(w.stats.burn_time * w.heat, 0.05)
	w.burn_t = w.burn_len
	return true


## A Burn Out goes on: the heat drains as it goes. True while it lasts.
static func tick_burn_out(w: WeaponInstance, delta: float) -> bool:
	if w.burn_t <= 0.0:
		return false
	w.burn_t = maxf(w.burn_t - delta, 0.0)
	w.heat = w.burn_from * w.burn_t / w.burn_len
	return true
