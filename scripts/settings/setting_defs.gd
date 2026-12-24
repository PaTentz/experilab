class_name SettingDefs
extends RefCounted
## Every player setting, in the order the pause menu shows them (its headings follow each
## one's `section`). A new setting = its SettingDef file + a line here. See SettingDef.

const LIST: Array[SettingDef] = [
	preload("res://resources/settings/mouse_sensitivity.tres"),
	preload("res://resources/settings/ads_sensitivity.tres"),
	preload("res://resources/settings/invert_y.tres"),
	preload("res://resources/settings/sprint_mode.tres"),
	preload("res://resources/settings/sprint_toggle.tres"),
	preload("res://resources/settings/stick_sensitivity.tres"),
	preload("res://resources/settings/invert_stick.tres"),
	preload("res://resources/settings/stick_deadzone.tres"),
	preload("res://resources/settings/aim_assist.tres"),
	preload("res://resources/settings/vibration.tres"),
	preload("res://resources/settings/controller_layout.tres"),
	preload("res://resources/settings/fullscreen.tres"),
	preload("res://resources/settings/third_person.tres"),
	preload("res://resources/settings/field_of_view.tres"),
	preload("res://resources/settings/speed_widening.tres"),
	preload("res://resources/settings/view_tilt.tres"),
	preload("res://resources/settings/screen_shake.tres"),
	preload("res://resources/settings/speed_lines.tres"),
	preload("res://resources/settings/attack_warnings.tres"),
	preload("res://resources/settings/hud_always_show.tres"),
	preload("res://resources/settings/crosshair_ring.tres"),
	preload("res://resources/settings/damage_numbers.tres"),
	preload("res://resources/settings/style_meter.tres"),
	preload("res://resources/settings/style_meter_size.tres"),
	preload("res://resources/settings/render_scale.tres"),
	preload("res://resources/settings/frame_limit.tres"),
	preload("res://resources/settings/vsync.tres"),
	preload("res://resources/settings/anti_aliasing.tres"),
	preload("res://resources/settings/sky_detail.tres"),
	preload("res://resources/settings/sound.tres"),
	preload("res://resources/settings/volume.tres"),
	preload("res://resources/settings/effects_volume.tres"),
	preload("res://resources/settings/music_volume.tres"),
]


static func by_id(id: String) -> SettingDef:
	for d in LIST:
		if d.id == id:
			return d
	return null


## The settings that work on this Lab knob ("Section", "knob"), in list order.
static func on_knob(section: String, knob: String) -> Array[SettingDef]:
	var key := section + "/" + knob
	var out: Array[SettingDef] = []
	for d in LIST:
		if d.targets.has(key):
			out.append(d)
	return out
