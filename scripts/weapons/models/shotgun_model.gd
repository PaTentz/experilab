class_name ShotgunModel
extends WeaponModel
## The pump shotgun: a heavy barrel over a tube magazine, a ribbed crimson pump, spare shells on
## the left side, a brass bead. After each shot the pump slides back and comes forward again.
## Reloading: shells are fed in one after another from below. Built from the shared parts
## (GunKit); its scene has only the Muzzle.

const PUMP_Z := -0.36       ## where the pump sits when it's forward
const PUMP_TRAVEL := 0.1    ## how far it slides back, metres
const PUMP_TIME := 0.45     ## how long a rack takes, seconds
const FEEDS := 4            ## shells shown going in over a reload
const SHELL_AT := Vector3(-0.03, -0.058, -0.06)   ## the loading port (under the receiver, on the side you see)

var friend := false
var _pump := 0.0   ## 1 = fully back, right after a shot
var _reload_k := -1.0
var _pump_node: Node3D
var _shell: Node3D   ## the shell being fed in (reloading only)


func _init() -> void:
	var metal := GunKit.mat(GunKit.GRAPHITE, true)
	var dark := GunKit.mat(GunKit.DARK, true)
	var wood := GunKit.mat(GunKit.CRIMSON, false)
	var brass := GunKit.mat(GunKit.BRASS, true)
	GunKit.box(self, Vector3(0.086, 0.115, 0.26), Vector3(0, 0, -0.02), metal)            # receiver
	var stock := GunKit.box(self, Vector3(0.07, 0.115, 0.16), Vector3(0, -0.04, 0.17), wood)
	stock.rotation.x = 0.12
	var pad := GunKit.box(self, Vector3(0.074, 0.13, 0.022), Vector3(0, -0.05, 0.26), dark)
	pad.rotation.x = 0.12
	var grip := GunKit.box(self, Vector3(0.054, 0.11, 0.06), Vector3(0, -0.1, 0.09), wood, "Grip")
	grip.rotation.x = 0.35
	GunKit.box(self, Vector3(0.05, 0.012, 0.12), Vector3(0, -0.054, 0.02), dark)       # trigger guard
	GunKit.cyl(self, 0.027, 0.56, Vector3(0, 0.03, -0.43), metal)                     # barrel
	GunKit.cyl(self, 0.018, 0.004, Vector3(0, 0.03, -0.712), GunKit.mat(GunKit.SLOT, false))   # the bore
	GunKit.box(self, Vector3(0.014, 0.008, 0.5), Vector3(0, 0.061, -0.42), dark)       # vent rib
	GunKit.cyl(self, 0.022, 0.42, Vector3(0, -0.028, -0.37), metal)                    # tube magazine
	GunKit.cyl(self, 0.02, 0.03, Vector3(0, -0.028, -0.59), brass)                     # its cap
	GunKit.box(self, Vector3(0.012, 0.012, 0.012), Vector3(0, 0.072, -0.69), GunKit.glow(GunKit.BRASS, 0.5), "Bead")
	# Spare shells on the left: crimson hulls, brass bases.
	GunKit.box(self, Vector3(0.006, 0.05, 0.12), Vector3(-0.046, -0.005, -0.03), dark)
	for i in 4:
		var z := -0.075 + i * 0.03
		GunKit.box(self, Vector3(0.014, 0.03, 0.02), Vector3(-0.055, 0.004, z), wood)
		GunKit.box(self, Vector3(0.015, 0.012, 0.021), Vector3(-0.055, -0.016, z), brass)
	# The pump: ribbed.
	_pump_node = GunKit.part(self, "Pump", Vector3(0, -0.03, PUMP_Z))
	GunKit.box(_pump_node, Vector3(0.08, 0.066, 0.18), Vector3.ZERO, wood)
	for i in 4:
		GunKit.box(_pump_node, Vector3(0.083, 0.069, 0.008), Vector3(0, 0, -0.06 + i * 0.04), dark)
	# The shell being fed in (shown while reloading).
	_shell = GunKit.part(self, "Shell", SHELL_AT)
	GunKit.box(_shell, Vector3(0.02, 0.02, 0.05), Vector3(0, 0, -0.008), wood)
	GunKit.box(_shell, Vector3(0.021, 0.021, 0.014), Vector3(0, 0, 0.022), brass)
	_shell.visible = false
	GunKit.no_shadows(self)


func _ready() -> void:
	if friend:
		for g: Node in find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func fired() -> void:
	_pump = 1.0


func show_reload(on: bool, k: float, _delta: float) -> void:
	_reload_k = k if on else -1.0


func show_state(delta: float, _charge: float, _busy: bool) -> void:
	_pump = maxf(_pump - delta / PUMP_TIME, 0.0)
	_pump_node.position.z = PUMP_Z + sin(_pump * PI) * PUMP_TRAVEL
	# Reloading: each shell comes up under the receiver, is pushed in, and the next follows.
	var k := _reload_k
	var feeding := k >= 0.05 and k < 0.9
	_shell.visible = feeding
	if not feeding:
		_shell.position = SHELL_AT
	else:
		var f := fmod((k - 0.05) / 0.85 * FEEDS, 1.0)
		var up := smoothstep(0.0, 0.45, f)
		var push := smoothstep(0.5, 0.9, f)
		_shell.position = SHELL_AT + Vector3(-0.12 * (1.0 - up) + 0.03 * push, -0.1 * (1.0 - up) + 0.015 * push, -0.08 * push)
		_shell.visible = push < 0.98
