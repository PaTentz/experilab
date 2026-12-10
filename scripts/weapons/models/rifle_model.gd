class_name RifleModel
extends WeaponModel
## The rifle: a short receiver with a rail and a small sight (an acid-green dot), a vented
## handguard, a curved magazine, deep purple furniture. Each shot kicks the bolt back on the
## right side. Reloading: the magazine drops out, a fresh one comes up and seats, then the
## charging handle is pulled and let go. Built from the shared parts (GunKit); its scene has
## only the Muzzle.

const BOLT_BACK := 0.045   ## how far the bolt kicks back on a shot, metres
const BOLT_TIME := 0.07    ## how long it takes to come home again, seconds
const MAG_AT := Vector3(0.0, -0.075, -0.16)
## The reload's steps, as shares of it: [start, end].
const MAG_OUT := Vector2(0.08, 0.3)
const MAG_IN := Vector2(0.36, 0.6)
const SEAT := Vector2(0.6, 0.66)
const CHARGE := Vector2(0.7, 0.8)
const LET_GO := Vector2(0.82, 0.86)

var friend := false
var _kick := 0.0       ## 1 right after a shot
var _reload_k := -1.0  ## how far through a reload (-1: not reloading)
var _bolt: Node3D
var _mag: Node3D
var _dot: StandardMaterial3D


func _init() -> void:
	var metal := GunKit.mat(GunKit.GRAPHITE, true)
	var dark := GunKit.mat(GunKit.DARK, true)
	var wood := GunKit.mat(GunKit.PURPLE, false)
	var brass := GunKit.mat(GunKit.BRASS, true)
	GunKit.box(self, Vector3(0.07, 0.1, 0.34), Vector3(0, 0, -0.08), metal)            # receiver
	GunKit.box(self, Vector3(0.062, 0.045, 0.2), Vector3(0, -0.068, -0.07), metal)      # lower (magazine well)
	GunKit.box(self, Vector3(0.06, 0.1, 0.14), Vector3(0, -0.02, 0.16), wood)           # stock
	GunKit.box(self, Vector3(0.064, 0.12, 0.02), Vector3(0, -0.025, 0.24), dark)        # butt pad
	GunKit.box(self, Vector3(0.062, 0.006, 0.12), Vector3(0, 0.032, 0.16), brass)       # brass line along the stock
	var grip := GunKit.box(self, Vector3(0.05, 0.12, 0.06), Vector3(0, -0.12, 0.05), wood, "Grip")
	grip.rotation.x = 0.3
	GunKit.box(self, Vector3(0.074, 0.082, 0.26), Vector3(0, 0.0, -0.38), wood)         # handguard
	GunKit.vents(self, 4, Vector3(0, 0.01, -0.29), 0.055, Vector3(0.004, 0.02, 0.03), 0.037)
	GunKit.cyl(self, 0.014, 0.22, Vector3(0, 0.01, -0.6), metal)                         # barrel
	GunKit.box(self, Vector3(0.036, 0.036, 0.06), Vector3(0, 0.01, -0.72), dark)        # flash hider
	GunKit.vents(self, 2, Vector3(0, 0.01, -0.705), 0.03, Vector3(0.004, 0.024, 0.012), 0.018)
	GunKit.rail(self, 0.3, Vector3(0, 0.056, -0.15))
	# The sight: a small housing with a glass, an acid-green dot in it.
	GunKit.box(self, Vector3(0.05, 0.05, 0.07), Vector3(0, 0.095, -0.1), metal)
	GunKit.box(self, Vector3(0.036, 0.034, 0.072), Vector3(0, 0.098, -0.1), GunKit.mat(GunKit.SLOT, false))
	_dot = GunKit.glow(GunKit.ACID, 1.2)
	GunKit.box(self, Vector3(0.008, 0.008, 0.004), Vector3(0, 0.1, -0.12), _dot, "Dot")
	# The magazine: curved (two pieces), a brass base.
	_mag = GunKit.part(self, "Mag", MAG_AT)
	GunKit.box(_mag, Vector3(0.046, 0.1, 0.07), Vector3(0, -0.04, 0), metal)
	var low := GunKit.box(_mag, Vector3(0.044, 0.08, 0.066), Vector3(0, -0.115, -0.022), metal)
	low.rotation.x = -0.3
	var base := GunKit.box(_mag, Vector3(0.05, 0.012, 0.07), Vector3(0, -0.155, -0.035), brass)
	base.rotation.x = -0.3
	# The bolt on the right: a dark carrier and a brass charging knob.
	_bolt = GunKit.part(self, "Bolt", Vector3(0.037, 0.022, -0.05))
	GunKit.box(_bolt, Vector3(0.01, 0.03, 0.08), Vector3.ZERO, dark)
	GunKit.box(_bolt, Vector3(0.026, 0.016, 0.016), Vector3(0.016, 0.0, 0.03), brass)
	GunKit.no_shadows(self)


func _ready() -> void:
	if friend:
		for g: Node in find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func fired() -> void:
	_kick = 1.0


func show_reload(on: bool, k: float, _delta: float) -> void:
	_reload_k = k if on else -1.0


func show_state(delta: float, _charge: float, _busy: bool) -> void:
	_kick = maxf(_kick - delta / BOLT_TIME, 0.0)
	var back := _kick
	var k := _reload_k
	var drop := 0.0
	if k >= 0.0:   # out (down and away), a fresh one up and seated, then the handle
		drop = GunKit.step(k, MAG_OUT) * (1.0 - GunKit.step(k, MAG_IN))
		var seat := GunKit.step(k, SEAT) * (1.0 - GunKit.step(k, Vector2(SEAT.y, SEAT.y + 0.05)))
		_mag.position = MAG_AT + Vector3(0.0, -0.3 * drop + 0.012 * seat, 0.04 * drop)
		_mag.rotation.x = 0.5 * drop
		_mag.visible = drop < 0.95
		back = maxf(back, GunKit.step(k, CHARGE) * (1.0 - GunKit.step(k, LET_GO)) * 1.4)
	else:
		_mag.position = MAG_AT
		_mag.rotation.x = 0.0
		_mag.visible = true
	_bolt.position.z = -0.05 + back * BOLT_BACK
	_dot.emission_energy_multiplier = 1.2 + sin(Time.get_ticks_msec() * 0.003) * 0.2
