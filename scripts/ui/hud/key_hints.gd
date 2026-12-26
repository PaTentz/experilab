class_name KeyHints
extends HudWidget
## The keys, along the bottom, to the right of the panel; H folds them to a small reminder in the corner (remembered, like the Lab's groups).
## They follow what you've bound, what's in your hands (its own words: its file) and whether you hold a controller.

const FOLDED_SIZE := 12
const FOLDED_ALPHA := 0.55
const FOLDED_WIDE := 400.0
const OPEN_SIZE := 11
const MARGIN := 16.0
const VIEW_KEY := "F5"    ## first person / third person: ThirdPerson.SWITCH_KEY (naming that class here would load it before what it's made of)
const EVERY := 30         ## frames between two looks at what the keys are now

@onready var label: Label = $Text

var _for_pad := false     # what they were last written for
var _open := false        # as they are in the scene: folded


func setup() -> void:
	update()


func _process(_delta: float) -> void:
	if _for_pad != Pad.using_pad or Engine.get_process_frames() % EVERY == 0:
		update()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("hints_toggle"):
		Lab.set_folded("HUD", "key hints", not folded())
		update()


func folded() -> bool:
	return Lab.is_folded("HUD", "key hints")


func update() -> void:
	_for_pad = Pad.using_pad
	if _open == folded():
		_open = not _open
		place()
	if _open:
		label.text = _controller_keys() if _for_pad else _keyboard_keys()
	else:
		label.text = "%s  show keys" % _key("hints_toggle")


## Open: along the bottom, in what's left of the panel's right. Folded: small, in the bottom right corner.
func place() -> void:
	label.modulate.a = 1.0 if _open else FOLDED_ALPHA
	label.add_theme_font_size_override("font_size", PixelHud.text(OPEN_SIZE if _open else FOLDED_SIZE))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if PixelHud.on else TextServer.AUTOWRAP_OFF   # (those letters are wider: more lines, upward)
	label.anchor_left = 0.0 if _open else 1.0
	label.offset_left = HudPanel.RIGHT + MARGIN if _open else -FOLDED_WIDE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _open else HORIZONTAL_ALIGNMENT_RIGHT


## Two short lines: your moves, then the rest.
func _keyboard_keys() -> String:
	var dash := "%s sprint · %s dash" % [_key("sprint"), _key("dash")] if player.sprint_mode else "%s dash" % _key("sprint")
	var ab := " · %s A/B" % _key("ab_flip") if Lab.ab_slot() != "" else ""   # (it does nothing while no A/B runs)
	var hands := _two_weapon_keys() if player.arsenal.paired() else "%s · %s punch/parry" % [_weapon_keys(), _key("melee")]
	return "%s move · %s jump · %s crouch/slide/slam · %s · %s · %s hook · %s use · %s view\n" % [
		Keys.move_keys(), _key("jump"), _key("slide"), dash, hands, _key("grapple"), _key("interact"), VIEW_KEY] \
		+ "%s restart · %s pause (codex there) · %s scores (online) · %s mark · %s lab%s · %s console · %s hide this" % [
		_key("restart"), _key("ui_cancel"), _key("scoreboard"), _key("run_mark"), _key("lab_toggle"), ab, _key("limbo_console_toggle"), _key("hints_toggle")]


## A controller's own buttons, from the layout you play with.
func _controller_keys() -> String:
	var held := player.arsenal.def()
	var aim := _alt_word(held)
	var throws := " · %s throw" % Pad.button_for("throw") if player.items != null and player.items.current(Item.THROW) != null else ""
	return "%s jump · %s dash · %s slide/slam · %s %s · %s %s · %s hook · %s punch/parry%s · %s %s\n" % [
		Pad.button_for("jump"), Pad.button_for("dash"), Pad.button_for("slide"), Pad.button_for("fire"), _fire_word(held),
		Pad.button_for("aim"), aim if aim != "" else "aim", Pad.button_for("grapple"), Pad.button_for("melee"),
		throws, Pad.button_for("pad_use"), "use" if Ammo.none() else "reload/use"] \
		+ "%s last weapon (hold: wheel) · %s pause · %s mark · %s hide this" % [
		Pad.button_for("pad_swap"), Pad.button_for("pad_pause"), Pad.button_for("pad_mark"), _key("hints_toggle")]


## "LMB shoot · RMB aim · R reload", for what's in your hands.
func _weapon_keys() -> String:
	var held := player.arsenal.def()
	var alt := _alt_word(held)
	var handler := player.held_handler()
	return "%s %s" % [_key("fire"), _fire_word(held)] \
		+ (" · %s %s" % [_key("aim"), alt] if alt != "" else "") \
		+ (" · %s reload" % _key("reload") if handler != null and handler.reloads() else "")


## "LMB slash · RMB shoot · F guard · R charged shot · B swap hands", for a weapon in each hand.
func _two_weapon_keys() -> String:
	var ars := player.arsenal
	var clicks: Array[String] = []
	var others: Array[String] = []
	for h in player.hands():
		var d := ars.def_of(h)
		var first := d.action_on(WeaponAction.UseButton.PRIMARY)
		if first != null:
			clicks.append("%s %s" % [_key(WeaponButtons.button_of(first, ars.hand_of(h))), first.word])
		var second := d.second_now(ars.stats_of(ars.slot_of(h)))
		if second != null:
			others.append("%s %s" % [_key(WeaponButtons.button_of(second, ars.hand_of(h))), second.word])
	if Arsenal.main_side == Arsenal.RIGHT:
		clicks.reverse()
	return " · ".join(clicks + others + ["%s swap hands" % _key("swap_hands")])


func _key(action: String) -> String:
	return Keys.name_of(action, false, false)


## Its word for left mouse ("shoot", "slash": its file's action).
func _fire_word(d: WeaponDef) -> String:
	var word := d.word_on(WeaponAction.UseButton.PRIMARY) if d != null else ""
	return word if word != "" else "shoot"


## Its word for right mouse ("aim", "guard"); empty: right mouse does nothing with it.
func _alt_word(d: WeaponDef) -> String:
	if d == null:
		return ""
	if player.test_launcher != null and player.test_launcher.on:   # (the Lab's test launcher has right mouse)
		return "test launcher"
	var action := d.second_now(player.arsenal.held_stats())
	return action.word if action != null else ""
