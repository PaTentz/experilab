class_name WeaponHandler
extends Node3D
## Who works one family of weapons (docs/weapons.md). A WeaponDef's `kind` says which handler
## works it: the Gun (whatever shoots or throws, each with its WeaponStats file), the Sword (its own
## code), the Swinger (weapons swung by their files: the hammer, the whip, the chainsaw). A new
## family of weapons is a new handler; a new weapon in a family that exists is only files.
## Your weapons are held by the Arsenal (player.arsenal: which slot is in your hands, switching,
## what you carry); it tells every handler when your hands change. A handler stands down while
## what's in your hands isn't its own. Your buttons come through
## Player.buttons, which hands them only to the handler working what you hold.
## Everything else (the HUD, enemies reading you, recordings, friends online, the codex) asks
## the WeaponDef what it has, or the holder's weapon events (Arsenal: used, landed...), never
## "is it the gun / the sword?". A handler tells those events through tell_used and the rest.

## (Online) Something friends should see: their game hands it to show_remote on their own
## handler with the same event_id (Net binds every handler this way:
## Player.event_sources(); the fist and the hook are moves, Ability.net_event).
signal net_event(kind: String, args: Array)

@export var player: Player
var event_id := &""   ## stable: sent online. Never reuse one.


## Friends' side: `kind` happened on a friend's copy `r` (a RemotePlayer, at `at`): play it there.
func show_remote(_kind: String, _args: Array, _r: Node3D, _at: Vector3) -> void:
	pass


## Does this handler work `d`?
func works(_d: WeaponDef) -> bool:
	return false


## Is `d` (in slot `slot`) in your loadout right now?
func carries(_d: WeaponDef, _slot: int) -> bool:
	return false


## True while what's in your hands is one of this handler's weapons (in one of your hands, holding two).
func in_hand() -> bool:
	return _holder() != null and _holder().slot_of(self) >= 0


## Its weapon is in your left hand (you hold two). All that's made for the right hand is drawn the other way round then.
func in_left() -> bool:
	return _holder() != null and _holder().hand_of(self) == Arsenal.LEFT


## A place or a way across your view (x: right), as the hand it's in has it: the other way round in your left one. The
## same call takes it back.
func sided(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if in_left() else v


## ...and a turn (x: up / down, y: left / right, z: tilting).
func sided_turn(v: Vector3) -> Vector3:
	return Vector3(v.x, -v.y, -v.z) if in_left() else v


## Where your hand holds it (a HandHold named "Hand" in its model; null: no arm on it: PlayerBody).
func hand_hold() -> HandHold:
	return null


## What it's drawn with: how much it's stretched across and up/down for its own field of view (1 = your view's own).
func view_squeeze() -> float:
	return 1.0


## The hit you're in the middle of stops here (a dash, with Hit While Dashing off). A shot already on its way flies on.
func break_off() -> void:
	pass


## How far off-centre its hits can go right now (tangent units; the crosshair's size). 0 = dead on.
func current_spread(_i := -1) -> float:
	return 0.0


## What `d`'s Lab section edits (a gun: its WeaponStats; the sword: the Sword itself).
func lab_target(_d: WeaponDef) -> Object:
	return self


## What the HUD's weapon part shows for `d` while it's in your hands (bottom left, over your
## health). The HUD draws it the same way for every handler; any key can be left out:
##   show (bool)     on screen right now (else it fades in only when you switch)
##   counts (bool)   it also comes up for a moment when its count changes (ammo)
##   big / big_color the big number on the right ("24", "x1.4")
##   sub             small dim text after it (" / 30")
##   label / label_color   a line in place of the weapon's name ("reload: R in the gold")
##   note / note_color     a word after the name ("perfect")
##   bar (0..1)      a thin bar under it, filled this far (-1: no fill, only the track)
##   bar_color, ticks (Array of 0..1 marks), zone (Vector2 start, width) + zone_color,
##   marker (0..1, a line across) + marker_color
## `hud` is the HUD, for its own settings and flashes (its reload_style, its "perfect" flash); null: only the numbers.
## Empty: only the weapon's name.
func readout(_d: WeaponDef, _hud: Hud) -> Dictionary:
	return {}


# ---------------------------------------------------------------- the holder tells it (Arsenal)

## A switch away from `slot` started: stop what it was doing with it (a charge, a reload).
func putting_away(_slot: int) -> void:
	pass


## A switch away from `slot` was called off before it went: carry on with it.
func kept(_slot: int) -> void:
	pass


## Your two weapons just changed hands: the one in `slot`, out of view now, comes back up on the other side.
func changed_sides(_slot: int) -> void:
	pass


## Your hands changed from slot `old` to slot `now` (half-way through a switch, or at once).
func hands_changed(_old: int, _now: int) -> void:
	pass


# ---------------------------------------------------------------- the shared weapon events
# A handler tells what its weapons do through these; they come out of the holder's events
# (player.arsenal: used, charging, released, landed, blocked), the same for every weapon.
# `action` says which of its actions it was (&"fire", &"slash", &"guard", a sword move...).

## One of its actions started: a shot left, a swing began.
func tell_used(d: WeaponDef, action: StringName) -> void:
	if _holder() != null:
		_holder().used.emit(d, action)


## A held action began charging (the rail's shot).
func tell_charging(d: WeaponDef, action: StringName) -> void:
	if _holder() != null:
		_holder().charging.emit(d, action)


## A held action was let go: it fired, or the charge was dropped.
func tell_released(d: WeaponDef, action: StringName) -> void:
	if _holder() != null:
		_holder().released.emit(d, action)


## One of its hits landed (a projectile's too, however much later): the holder's `landed` says which
## weapon and action. (Player.hit_confirmed is the plain one: any hit of yours, whatever it was.)
func tell_landed(d: WeaponDef, action: StringName, r: HitResult) -> void:
	if r == null:
		return
	r.weapon = d
	if _holder() != null:
		_holder().landed.emit(d, action, r)


## It stopped a hit on you: a guard, a deflected shot (`perfect`: in the perfect window).
func tell_blocked(d: WeaponDef, action: StringName, perfect: bool) -> void:
	if _holder() != null:
		_holder().blocked.emit(d, action, perfect)


# ---------------------------------------------------------------- on the HUD (its own drawing)
# The HUD calls these on whoever works what's in your hands, while it draws: draw on `cv` (cv.draw_arc,
# UiStyle.dot(cv, ...)), round the screen's centre `c`; `outline` is the HUD's dark edge colour, `hud` is for its
# settings (its colours, its rings). The HUD itself never asks which weapon it is.

## Its own crosshair (its file says crosshair "Its own": 3). True: it drew one. False: the HUD
## draws the plain cross.
func draw_crosshair(_hud: Hud, _cv: CanvasItem, _c: Vector2, _outline: Color) -> bool:
	return false


## Over the crosshair, whichever drew it, while crosshairs are on (a charge, a bolt being worked).
## `style`: the crosshair's shape (0 cross, 1 circle, 2 dot, 3 its own, 4 small cross); `cone`: its spread in px.
func draw_over_crosshair(_hud: Hud, _cv: CanvasItem, _c: Vector2, _outline: Color, _style: int, _cone: float) -> void:
	pass


## With the crosshair, whichever drew it, and not on the rings' layer (Reload And Charge Opacity leaves it alone):
## a gun's speed curves. `cone`: the crosshair's spread in px.
func draw_with_crosshair(_hud: Hud, _cv: CanvasItem, _c: Vector2, _outline: Color, _cone: float) -> void:
	pass


## Its meters round the crosshair, crosshairs on or off (the reload ring, the guard meter).
func draw_meter(_hud: Hud, _cv: CanvasItem, _c: Vector2, _outline: Color) -> void:
	pass


## The speed lines' colour while it's in your hands (white: nothing of its own).
func speed_tint(base := Color.WHITE) -> Color:
	return base


## R reloads it (the keys help says so).
func reloads() -> bool:
	return false


# ---------------------------------------------------------------- what it's doing (for your state, friends)

## How far it's aimed down sights (0..1).
func aim_amount_now() -> float:
	return 0.0


## A held action is charging (the rail).
func charging_now() -> bool:
	return false


## Reloading.
func reloading_now() -> bool:
	return false


## Its guard is up (the sword).
func guarding_now() -> bool:
	return false


## While true, only its own weapons are carried (the Sword's "sword only" switch).
func exclusive() -> bool:
	return false


## A body hit is about to land on you (Player.receive_hit asks every handler): the damage left
## after this handler's guard. None: all of it.
func guard_hit(hit: HitInfo) -> float:
	return hit.amount


## You came back (respawn): back to whole (a guard unbroken, magazines full...).
func on_respawn() -> void:
	pass


## Your hands are locked (`on`: the 3-2-1 before a boss): what you hold does nothing, its own clocks stop, but
## it's drawn and moves with you as ever. (Its buttons give nothing meanwhile either: WeaponButtons.)
func hold_still(on: bool) -> void:
	set_physics_process(not on)


## Paused, it still draws what it holds, so a pose or look changed in the Lab shows at once (the sword).
func draws_when_paused() -> bool:
	return false


## Your hands are on the ground or empty (crawling, nothing carried): hide what it shows in
## your view; each shows itself again when it's in your hands.
func hide_in_hands() -> void:
	pass


## Its count (a gun's ammo; -1: none). The HUD brings its readout up when this changes.
func count() -> int:
	return -1


# ---------------------------------------------------------------- in the Lab (LabKnobs)

func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:   # (every class in the chain gets this, whatever _init each handler has)
		LabKnobs.join(self)
	elif what == NOTIFICATION_READY and draws_when_paused():
		process_mode = Node.PROCESS_MODE_ALWAYS   # (from then on Player.sync_hands sets it)


## Its weapons' sections: each weapon it works, where its WeaponDef says (lab_section, lab_tab),
## editing lab_target(d) (a gun: its stats; the sword: the Sword). All change the fight.
func lab_sections() -> Array:
	var out: Array = []
	for d: WeaponDef in Weapons.LIST:
		if works(d) and d.lab_section != "" and lab_target(d) != null:
			out.append([d.lab_section, [lab_target(d)], d.lab_tab, true])
	return out


## What it does to your view, turning and movement right now (aiming down sights, a raised
## guard). The player multiplies every handler's answer, so a weapon being put away fades out
## smoothly. fov_mult: the view narrows to this (0.72 = 72%); look_mult: extra mouse slow-down
## on top of the zoom match; move_mult: your top speed times this; scoped: a scope frames the view.
func fov_mult() -> float:
	return 1.0


func look_mult() -> float:
	return 1.0


func move_mult() -> float:
	return 1.0


func scoped() -> bool:
	return false


## How far it reaches in metres right now (its file's `reach`; a handler with a live number says
## that: a gun its max range, the sword its Lab reach). Enemies reading you use it to see a swing
## coming.
func reach_of(d: WeaponDef) -> float:
	return d.reach if d != null else 0.0


func _holder() -> Arsenal:
	return player.arsenal if player != null and is_instance_valid(player) else null
