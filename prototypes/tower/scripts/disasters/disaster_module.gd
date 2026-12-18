class_name DisasterModule
extends RefCounted

# Base class for ONE disaster's behaviour. The DisasterManager owns the shared
# machinery (the couple rotation, the fade intensities, the atmosphere, the
# save shape) and ticks one module per disaster:
#   update()  — simulate (pools, timers, player hits, sounds)
#   draw()    — render on the manager's canvas (ctx.host)
#   save/restore — this module's keys inside the SAME flat run.cfg disaster
#                  block (format v3 unchanged — old keeps saving/resuming).
#
# Modules are pure RefCounted (no autoloads, no tree lookups) so they are
# headless-testable like DisasterFX, and the menu storm runs the SAME
# modules with ctx.player == null (hit checks skip, strikes are visual-only,
# audio off — see menu_storm.gd).

var id := -1
var intensity := 0.0        # 0..1, written by the manager every tick before update
var ctx: DisasterContext = null


func setup(p_ctx: DisasterContext, p_id: int) -> void:
	ctx = p_ctx
	id = p_id


func update(_dt: float) -> void:
	pass


func draw() -> void:
	pass   # draws on ctx.host (the manager Node2D)


# True when the disaster is live enough to run its beats — the same >0.5 gate
# the old manager used for the per-disaster beat loops (strikes/blackout).
func is_live() -> bool:
	return intensity > 0.5


# This module's keys for the run.cfg disaster block ({} = contributes nothing,
# exactly like the old flat format — pools are never saved, they re-seed
# around the live view on resume).
func save_state() -> Dictionary:
	return {}


# Pull this module's keys back out of the disaster block (old saves may simply
# not have them — defaults restore a fresh, sane state).
func restore_state(_s: Dictionary) -> void:
	pass


# Cancel any in-flight beat and re-arm timers (the menu storm's roll-out uses
# this; the game never resets a running couple).
func reset() -> void:
	pass
