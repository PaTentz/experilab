class_name SettingDefs
extends RefCounted
## Every player setting, in the order the pause menu shows them (its headings follow each
## one's `section`). A new setting = its SettingDef file + a line here. See SettingDef.

const LIST: Array[SettingDef] = [
	preload("res://resources/settings/mouse_sensitivity.tres"),
	preload("res://resources/settings/ads_sensitivity.tres"),
	preload("res://resources/settings/invert_y.tres"),
	preload("res://resources/settings/stick_sensitivity.tres"),
	preload("res://resources/settings/invert_stick.tres"),
	preload("res://resources/settings/aim_assist.tres"),
	preload("res://resources/settings/controller_layout.tres"),
	preload("res://resources/settings/fullscreen.tres"),
	preload("res://resources/settings/field_of_view.tres"),
	preload("res://resources/settings/sky_detail.tres"),
	preload("res://resources/settings/attack_warnings.tres"),
	preload("res://resources/settings/hud_always_show.tres"),
	preload("res://resources/settings/crosshair_ring.tres"),
	preload("res://resources/settings/sound.tres"),
	preload("res://resources/settings/volume.tres"),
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
