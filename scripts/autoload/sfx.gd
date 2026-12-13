extends Node
## Sound effects, synthesized in code (retro "sfxr" style: tones + noise with
## pitch slides and envelopes). No audio files; every sound is a short recipe
## in BANK below, built once into an AudioStreamWAV at startup.
##
## Gameplay code doesn't call this directly: Sfx listens to the signals the
## player, gun, melee, bosses (attack_started / cue) and the run already emit,
## and rebinds after every scene reload. Volumes live in the Lab ("Sound" tab).

const RATE := 22050

@export var enabled := true    ## game sound on (the Settings sound box turns it off)
@export_range(0.0, 1.5, 0.01) var master_volume := 1.0:   ## how loud everything is, music included (the whole mix; the Settings volume goes on top). less: quieter overall
	set(v):
		master_volume = v
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
@export_range(0.0, 1.5, 0.01) var volume := 0.4   ## overall volume of the game's sounds (not the music: Music has its own). More = louder effects over the music; less = the music stands out
@export_range(0.0, 1.5, 0.01) var weapon_volume := 0.7   ## volume of guns, the sword, and the sounds of your hits and kills
@export_range(0.0, 1.5, 0.01) var player_volume := 0.8   ## volume of your own body: jumps, landings, dashes, slams, punches, parries, the hook, getting hurt
@export_range(0.0, 1.5, 0.01) var boss_volume := 1.0   ## volume of bosses and enemies: wind-ups, their shots, stuns, lava
@export_range(0.0, 1.5, 0.01) var ui_volume := 0.8   ## volume of the countdown beeps, win and lose sounds, and recording marks
@export var pitch_jitter := 0.06            ## each sound's pitch varies a little at random so repeats don't sound robotic (0 = always the same)

## name -> [category, min seconds between plays, layers...]
## layer: w (sine/square/saw/tri/noise), f0 -> f1 Hz (exponential slide), dur, vol,
##        a (attack), d (delay), vib (Hz), vd (vibrato depth), lp (noise smoothing 0..1)
const BANK := {
	# weapon
	"shot": ["weapon", 0.0, {"w": "noise", "dur": 0.07, "vol": 0.45, "lp": 0.45}, {"w": "square", "f0": 240.0, "f1": 90.0, "dur": 0.08, "vol": 0.3}],
	"rifle": ["weapon", 0.0, {"w": "noise", "dur": 0.05, "vol": 0.5, "lp": 0.35}, {"w": "square", "f0": 900.0, "f1": 200.0, "dur": 0.04, "vol": 0.16}, {"w": "sine", "f0": 150.0, "f1": 60.0, "dur": 0.12, "vol": 0.45}, {"w": "noise", "dur": 0.14, "vol": 0.1, "lp": 0.9, "d": 0.02}, {"w": "square", "f0": 1800.0, "f1": 1500.0, "dur": 0.012, "vol": 0.07, "d": 0.035}],
	"shotgun": ["weapon", 0.0, {"w": "noise", "dur": 0.24, "vol": 0.6, "lp": 0.3}, {"w": "sine", "f0": 125.0, "f1": 42.0, "dur": 0.28, "vol": 0.7}, {"w": "square", "f0": 320.0, "f1": 95.0, "dur": 0.07, "vol": 0.25}, {"w": "noise", "dur": 0.5, "vol": 0.16, "lp": 0.93, "a": 0.03, "d": 0.05}],
	# (the pump, timed to the shotgun scene's "Shot" animation: slides back, then slams home)
	"pump": ["weapon", 0.0, {"w": "noise", "dur": 0.09, "vol": 0.3, "lp": 0.55, "d": 0.08}, {"w": "square", "f0": 520.0, "f1": 380.0, "dur": 0.04, "vol": 0.14, "d": 0.16}, {"w": "noise", "dur": 0.06, "vol": 0.34, "lp": 0.5, "d": 0.3}, {"w": "square", "f0": 780.0, "f1": 640.0, "dur": 0.03, "vol": 0.2, "d": 0.38}, {"w": "sine", "f0": 200.0, "f1": 120.0, "dur": 0.05, "vol": 0.18, "d": 0.38}],
	"rail_charge": ["weapon", 0.0, {"w": "saw", "f0": 110.0, "f1": 440.0, "dur": 0.8, "vol": 0.2, "vib": 14.0, "vd": 0.03, "a": 0.25}, {"w": "sine", "f0": 220.0, "f1": 880.0, "dur": 0.8, "vol": 0.18, "a": 0.25}],
	"rail_ready": ["weapon", 0.0, {"w": "sine", "f0": 1760.0, "dur": 0.12, "vol": 0.25}, {"w": "sine", "f0": 2640.0, "dur": 0.22, "vol": 0.2, "d": 0.05, "vib": 12.0, "vd": 0.01}],
	"rail": ["weapon", 0.0, {"w": "noise", "dur": 0.05, "vol": 0.55}, {"w": "square", "f0": 2400.0, "f1": 260.0, "dur": 0.2, "vol": 0.28}, {"w": "sine", "f0": 95.0, "f1": 34.0, "dur": 0.4, "vol": 0.65}, {"w": "sine", "f0": 1320.0, "f1": 1100.0, "dur": 0.35, "vol": 0.1, "d": 0.03, "vib": 20.0, "vd": 0.02}],
	"sniper": ["weapon", 0.0, {"w": "noise", "dur": 0.08, "vol": 0.75, "lp": 0.15}, {"w": "square", "f0": 1900.0, "f1": 180.0, "dur": 0.11, "vol": 0.22}, {"w": "sine", "f0": 88.0, "f1": 29.0, "dur": 0.6, "vol": 0.9}, {"w": "noise", "dur": 0.75, "vol": 0.2, "lp": 0.93, "a": 0.03, "d": 0.06}],
	# (the bolt, timed to the sniper scene's "Shot" animation at 1.0 s between shots: lift, pull back, push home, lock)
	"bolt": ["weapon", 0.0, {"w": "square", "f0": 980.0, "f1": 760.0, "dur": 0.022, "vol": 0.2, "d": 0.16}, {"w": "noise", "dur": 0.03, "vol": 0.18, "lp": 0.6, "d": 0.16},
		{"w": "noise", "dur": 0.12, "vol": 0.3, "lp": 0.45, "d": 0.26}, {"w": "square", "f0": 430.0, "f1": 300.0, "dur": 0.06, "vol": 0.12, "d": 0.28},
		{"w": "noise", "dur": 0.11, "vol": 0.3, "lp": 0.5, "d": 0.44}, {"w": "square", "f0": 300.0, "f1": 470.0, "dur": 0.06, "vol": 0.12, "d": 0.46},
		{"w": "square", "f0": 1150.0, "f1": 1000.0, "dur": 0.025, "vol": 0.26, "d": 0.64}, {"w": "noise", "dur": 0.035, "vol": 0.22, "lp": 0.55, "d": 0.64}],
	"hit": ["weapon", 0.03, {"w": "square", "f0": 950.0, "f1": 700.0, "dur": 0.035, "vol": 0.22}],
	"crit": ["weapon", 0.03, {"w": "sine", "f0": 1400.0, "f1": 1900.0, "dur": 0.12, "vol": 0.35}, {"w": "sine", "f0": 2100.0, "dur": 0.1, "vol": 0.15, "d": 0.02}],
	"armor": ["weapon", 0.05, {"w": "square", "f0": 2700.0, "f1": 2400.0, "dur": 0.05, "vol": 0.14}, {"w": "noise", "dur": 0.03, "vol": 0.18, "lp": 0.9}],
	"kill": ["weapon", 0.02, {"w": "sine", "f0": 450.0, "f1": 1300.0, "dur": 0.12, "vol": 0.45}, {"w": "square", "f0": 1300.0, "f1": 1900.0, "dur": 0.08, "vol": 0.18, "d": 0.06}],
	# reload steps, each gun's own (WeaponDef.reload_sounds, in step with its model)
	"mag_out": ["weapon", 0.0, {"w": "square", "f0": 520.0, "f1": 360.0, "dur": 0.03, "vol": 0.2}, {"w": "noise", "dur": 0.07, "vol": 0.25, "lp": 0.5, "d": 0.02}, {"w": "sine", "f0": 260.0, "f1": 160.0, "dur": 0.06, "vol": 0.12, "d": 0.02}],
	"mag_in": ["weapon", 0.0, {"w": "noise", "dur": 0.05, "vol": 0.32, "lp": 0.4}, {"w": "square", "f0": 700.0, "f1": 520.0, "dur": 0.025, "vol": 0.18}, {"w": "square", "f0": 980.0, "f1": 820.0, "dur": 0.02, "vol": 0.22, "d": 0.07}, {"w": "noise", "dur": 0.03, "vol": 0.22, "lp": 0.55, "d": 0.07}],
	"charge_pull": ["weapon", 0.0, {"w": "noise", "dur": 0.08, "vol": 0.25, "lp": 0.6, "a": 0.01}, {"w": "square", "f0": 420.0, "f1": 300.0, "dur": 0.05, "vol": 0.1}],
	"charge_release": ["weapon", 0.0, {"w": "square", "f0": 1100.0, "f1": 900.0, "dur": 0.02, "vol": 0.24}, {"w": "noise", "dur": 0.04, "vol": 0.3, "lp": 0.5}, {"w": "sine", "f0": 220.0, "f1": 120.0, "dur": 0.06, "vol": 0.2}],
	"shell_in": ["weapon", 0.0, {"w": "noise", "dur": 0.035, "vol": 0.28, "lp": 0.45}, {"w": "square", "f0": 820.0, "f1": 600.0, "dur": 0.02, "vol": 0.14}, {"w": "sine", "f0": 260.0, "f1": 180.0, "dur": 0.04, "vol": 0.12}],
	"bolt_open": ["weapon", 0.0, {"w": "square", "f0": 980.0, "f1": 760.0, "dur": 0.022, "vol": 0.2}, {"w": "noise", "dur": 0.1, "vol": 0.26, "lp": 0.45, "d": 0.06}, {"w": "square", "f0": 430.0, "f1": 300.0, "dur": 0.05, "vol": 0.1, "d": 0.08}],
	"round_in": ["weapon", 0.0, {"w": "square", "f0": 1200.0, "f1": 1000.0, "dur": 0.015, "vol": 0.16}, {"w": "noise", "dur": 0.03, "vol": 0.22, "lp": 0.6}],
	"bolt_close": ["weapon", 0.0, {"w": "noise", "dur": 0.1, "vol": 0.28, "lp": 0.5}, {"w": "square", "f0": 300.0, "f1": 470.0, "dur": 0.05, "vol": 0.1}, {"w": "square", "f0": 1150.0, "f1": 1000.0, "dur": 0.025, "vol": 0.26, "d": 0.12}, {"w": "noise", "dur": 0.035, "vol": 0.22, "lp": 0.55, "d": 0.12}],
	"reload": ["weapon", 0.0, {"w": "square", "f0": 600.0, "f1": 480.0, "dur": 0.03, "vol": 0.2}, {"w": "noise", "dur": 0.04, "vol": 0.15, "lp": 0.6, "d": 0.05}],
	"reloaded": ["weapon", 0.0, {"w": "square", "f0": 900.0, "dur": 0.03, "vol": 0.2}, {"w": "square", "f0": 1300.0, "dur": 0.035, "vol": 0.2, "d": 0.06}],
	"dry_click": ["weapon", 0.0, {"w": "square", "f0": 1500.0, "f1": 1300.0, "dur": 0.015, "vol": 0.18}, {"w": "noise", "dur": 0.02, "vol": 0.12, "lp": 0.7}],
	"ammo_pickup": ["weapon", 0.02, {"w": "square", "f0": 700.0, "f1": 900.0, "dur": 0.03, "vol": 0.16}, {"w": "sine", "f0": 1100.0, "f1": 1500.0, "dur": 0.08, "vol": 0.22, "d": 0.03}],
	"perfect": ["weapon", 0.0, {"w": "sine", "f0": 880.0, "dur": 0.08, "vol": 0.3}, {"w": "sine", "f0": 1320.0, "dur": 0.08, "vol": 0.3, "d": 0.07}, {"w": "sine", "f0": 1760.0, "dur": 0.18, "vol": 0.3, "d": 0.14}],
	"jam": ["weapon", 0.0, {"w": "saw", "f0": 110.0, "dur": 0.28, "vol": 0.3, "vib": 18.0, "vd": 0.08}],
	"swing": ["weapon", 0.0, {"w": "noise", "dur": 0.17, "vol": 0.42, "lp": 0.85, "a": 0.06}, {"w": "sine", "f0": 700.0, "f1": 220.0, "dur": 0.13, "vol": 0.06}],
	"swing_big": ["weapon", 0.0, {"w": "noise", "dur": 0.26, "vol": 0.52, "lp": 0.88, "a": 0.08}, {"w": "sine", "f0": 380.0, "f1": 110.0, "dur": 0.22, "vol": 0.12}],
	"sword_hit": ["weapon", 0.02, {"w": "noise", "dur": 0.035, "vol": 0.45, "lp": 0.55}, {"w": "noise", "dur": 0.12, "vol": 0.55, "lp": 0.12}, {"w": "sine", "f0": 190.0, "f1": 55.0, "dur": 0.18, "vol": 0.55}, {"w": "sine", "f0": 2600.0, "f1": 2350.0, "dur": 0.09, "vol": 0.07, "d": 0.01}],
	"sword_kill": ["weapon", 0.02, {"w": "noise", "dur": 0.05, "vol": 0.5, "lp": 0.6}, {"w": "noise", "dur": 0.2, "vol": 0.5, "lp": 0.1}, {"w": "sine", "f0": 150.0, "f1": 40.0, "dur": 0.28, "vol": 0.6}, {"w": "sine", "f0": 3100.0, "dur": 0.35, "vol": 0.1, "vib": 25.0, "vd": 0.004, "d": 0.02}, {"w": "sine", "f0": 4650.0, "dur": 0.25, "vol": 0.05, "d": 0.02}],
	"sword_clang": ["weapon", 0.05, {"w": "square", "f0": 2300.0, "f1": 2150.0, "dur": 0.1, "vol": 0.12, "vib": 30.0, "vd": 0.01}, {"w": "sine", "f0": 3450.0, "dur": 0.32, "vol": 0.12, "d": 0.01}, {"w": "noise", "dur": 0.035, "vol": 0.35, "lp": 0.92}],
	"guard_up": ["weapon", 0.05, {"w": "noise", "dur": 0.05, "vol": 0.18, "lp": 0.7}, {"w": "square", "f0": 1400.0, "f1": 1100.0, "dur": 0.03, "vol": 0.06}],
	"block": ["weapon", 0.03, {"w": "square", "f0": 820.0, "f1": 620.0, "dur": 0.07, "vol": 0.22}, {"w": "noise", "dur": 0.07, "vol": 0.4, "lp": 0.45}, {"w": "sine", "f0": 160.0, "f1": 80.0, "dur": 0.12, "vol": 0.35}],
	"block_shot": ["weapon", 0.02, {"w": "sine", "f0": 2900.0, "f1": 2500.0, "dur": 0.16, "vol": 0.16, "vib": 40.0, "vd": 0.01}, {"w": "square", "f0": 1500.0, "f1": 1100.0, "dur": 0.035, "vol": 0.1}, {"w": "noise", "dur": 0.03, "vol": 0.3, "lp": 0.85}],
	"block_cut": ["weapon", 0.03, {"w": "noise", "dur": 0.16, "vol": 0.32, "lp": 0.75, "a": 0.005}, {"w": "saw", "f0": 1900.0, "f1": 1300.0, "dur": 0.14, "vol": 0.08}, {"w": "sine", "f0": 3200.0, "dur": 0.3, "vol": 0.1, "d": 0.02, "vib": 22.0, "vd": 0.01}, {"w": "sine", "f0": 240.0, "f1": 110.0, "dur": 0.1, "vol": 0.25}],
	"block_heavy": ["weapon", 0.05, {"w": "noise", "dur": 0.12, "vol": 0.55, "lp": 0.3}, {"w": "square", "f0": 520.0, "f1": 300.0, "dur": 0.12, "vol": 0.2}, {"w": "sine", "f0": 110.0, "f1": 45.0, "dur": 0.26, "vol": 0.6}, {"w": "sine", "f0": 1700.0, "dur": 0.4, "vol": 0.07, "d": 0.03, "vib": 14.0, "vd": 0.02}],
	"guard_strain": ["weapon", 0.12, {"w": "saw", "f0": 360.0, "f1": 420.0, "dur": 0.18, "vol": 0.1, "vib": 31.0, "vd": 0.05, "a": 0.03}, {"w": "noise", "dur": 0.12, "vol": 0.12, "lp": 0.2}],
	"guard_break": ["weapon", 0.2, {"w": "noise", "dur": 0.08, "vol": 0.7, "lp": 0.9}, {"w": "square", "f0": 900.0, "f1": 180.0, "dur": 0.22, "vol": 0.24}, {"w": "sine", "f0": 140.0, "f1": 35.0, "dur": 0.38, "vol": 0.7}, {"w": "noise", "dur": 0.35, "vol": 0.3, "lp": 0.15, "d": 0.04}, {"w": "sine", "f0": 2600.0, "f1": 900.0, "dur": 0.3, "vol": 0.08, "d": 0.02}],
	# player
	"punch": ["player", 0.0, {"w": "noise", "dur": 0.09, "vol": 0.4, "lp": 0.3, "a": 0.02}, {"w": "sine", "f0": 170.0, "f1": 70.0, "dur": 0.1, "vol": 0.35}],
	"parry": ["player", 0.0, {"w": "sine", "f0": 1760.0, "dur": 0.4, "vol": 0.4, "vib": 9.0, "vd": 0.01}, {"w": "sine", "f0": 2640.0, "dur": 0.3, "vol": 0.22}, {"w": "noise", "dur": 0.04, "vol": 0.3}],
	"perfect_dodge": ["player", 0.15, {"w": "noise", "dur": 0.3, "vol": 0.35, "lp": 0.6, "a": 0.02}, {"w": "sine", "f0": 1200.0, "f1": 300.0, "dur": 0.45, "vol": 0.25}, {"w": "sine", "f0": 2400.0, "dur": 0.5, "vol": 0.12, "d": 0.04, "vib": 8.0, "vd": 0.02}],
	"mantle": ["player", 0.1, {"w": "noise", "dur": 0.13, "vol": 0.32, "lp": 0.55, "a": 0.01}, {"w": "sine", "f0": 150.0, "f1": 70.0, "dur": 0.13, "vol": 0.38}],
	"jump": ["player", 0.0, {"w": "square", "f0": 280.0, "f1": 560.0, "dur": 0.09, "vol": 0.13}],
	"land": ["player", 0.08, {"w": "sine", "f0": 130.0, "f1": 50.0, "dur": 0.1, "vol": 0.4}, {"w": "noise", "dur": 0.05, "vol": 0.18, "lp": 0.2}],
	"splash": ["player", 0.08, {"w": "noise", "dur": 0.09, "vol": 0.55, "lp": 0.25}, {"w": "noise", "dur": 0.55, "vol": 0.4, "lp": 0.6, "a": 0.02, "d": 0.03}, {"w": "sine", "f0": 140.0, "f1": 60.0, "dur": 0.2, "vol": 0.35}, {"w": "sine", "f0": 900.0, "f1": 1500.0, "dur": 0.05, "vol": 0.08, "d": 0.12}, {"w": "sine", "f0": 1100.0, "f1": 1800.0, "dur": 0.04, "vol": 0.06, "d": 0.21}],
	"splash_small": ["player", 0.06, {"w": "noise", "dur": 0.25, "vol": 0.3, "lp": 0.55, "a": 0.01}, {"w": "sine", "f0": 700.0, "f1": 1300.0, "dur": 0.05, "vol": 0.08, "d": 0.05}],
	"dash": ["player", 0.0, {"w": "noise", "dur": 0.18, "vol": 0.35, "lp": 0.35, "a": 0.04}, {"w": "sine", "f0": 400.0, "f1": 950.0, "dur": 0.15, "vol": 0.1}],
	"slam": ["player", 0.0, {"w": "sine", "f0": 95.0, "f1": 35.0, "dur": 0.45, "vol": 0.75}, {"w": "noise", "dur": 0.3, "vol": 0.5, "lp": 0.15}],
	"throw": ["player", 0.05, {"w": "noise", "dur": 0.12, "vol": 0.3, "lp": 0.45, "a": 0.03}, {"w": "sine", "f0": 300.0, "f1": 520.0, "dur": 0.08, "vol": 0.1}],
	"blast": ["player", 0.08, {"w": "noise", "dur": 0.08, "vol": 0.6, "lp": 0.7}, {"w": "noise", "dur": 0.55, "vol": 0.6, "lp": 0.1}, {"w": "sine", "f0": 120.0, "f1": 30.0, "dur": 0.6, "vol": 0.8}],
	"hurt": ["player", 0.1, {"w": "saw", "f0": 190.0, "f1": 90.0, "dur": 0.18, "vol": 0.4}, {"w": "noise", "dur": 0.1, "vol": 0.25, "lp": 0.4}],
	"death": ["player", 0.0, {"w": "saw", "f0": 320.0, "f1": 55.0, "dur": 0.7, "vol": 0.5, "vib": 7.0, "vd": 0.05}],
	"hook_fire": ["player", 0.0, {"w": "noise", "dur": 0.12, "vol": 0.3, "lp": 0.5, "a": 0.01}, {"w": "square", "f0": 900.0, "f1": 1600.0, "dur": 0.1, "vol": 0.12}],
	"hook_hit": ["player", 0.0, {"w": "square", "f0": 1700.0, "f1": 1200.0, "dur": 0.05, "vol": 0.25}, {"w": "sine", "f0": 220.0, "f1": 110.0, "dur": 0.12, "vol": 0.35}],
	"hook_release": ["player", 0.0, {"w": "sine", "f0": 600.0, "f1": 300.0, "dur": 0.08, "vol": 0.18}],
	# boss (positional)
	"windup": ["boss", 0.0, {"w": "sine", "f0": 220.0, "f1": 820.0, "dur": 0.5, "vol": 0.35, "a": 0.05}],
	"windup_low": ["boss", 0.0, {"w": "saw", "f0": 90.0, "f1": 260.0, "dur": 0.5, "vol": 0.3, "a": 0.05}],
	"charge_windup": ["boss", 0.0, {"w": "saw", "f0": 70.0, "f1": 170.0, "dur": 0.85, "vol": 0.45, "vib": 9.0, "vd": 0.12, "a": 0.1}],
	"spin_up": ["boss", 0.0, {"w": "square", "f0": 120.0, "f1": 700.0, "dur": 0.6, "vol": 0.22, "vib": 24.0, "vd": 0.1, "a": 0.05}],
	"gold": ["boss", 0.0, {"w": "sine", "f0": 1046.0, "dur": 0.15, "vol": 0.3}, {"w": "sine", "f0": 1318.0, "dur": 0.15, "vol": 0.3, "d": 0.1}, {"w": "sine", "f0": 1568.0, "dur": 0.35, "vol": 0.3, "d": 0.2}],
	"boss_shot": ["boss", 0.07, {"w": "square", "f0": 520.0, "f1": 260.0, "dur": 0.09, "vol": 0.22}],
	"boss_land": ["boss", 0.0, {"w": "sine", "f0": 75.0, "f1": 30.0, "dur": 0.55, "vol": 0.85}, {"w": "noise", "dur": 0.4, "vol": 0.5, "lp": 0.12}],
	"rev": ["boss", 0.0, {"w": "saw", "f0": 70.0, "f1": 340.0, "dur": 0.45, "vol": 0.35, "a": 0.03, "vib": 30.0, "vd": 0.05}, {"w": "noise", "dur": 0.3, "vol": 0.25, "lp": 0.2}],
	"skid": ["boss", 0.0, {"w": "noise", "dur": 0.7, "vol": 0.45, "lp": 0.35, "a": 0.02}, {"w": "square", "f0": 900.0, "f1": 600.0, "dur": 0.5, "vol": 0.06, "vib": 40.0, "vd": 0.03}],
	"clash": ["boss", 0.0, {"w": "noise", "dur": 0.08, "vol": 0.6, "lp": 0.8}, {"w": "sine", "f0": 1400.0, "f1": 1300.0, "dur": 0.6, "vol": 0.2, "vib": 18.0, "vd": 0.01, "d": 0.01}, {"w": "sine", "f0": 120.0, "f1": 45.0, "dur": 0.4, "vol": 0.7}],
	"call": ["boss", 0.5, {"w": "saw", "f0": 70.0, "f1": 150.0, "dur": 1.4, "vol": 0.35, "a": 0.3, "vib": 4.0, "vd": 0.06}, {"w": "sine", "f0": 140.0, "f1": 300.0, "dur": 1.3, "vol": 0.3, "a": 0.35, "vib": 4.0, "vd": 0.05}, {"w": "sine", "f0": 290.0, "f1": 210.0, "dur": 0.9, "vol": 0.12, "a": 0.2, "d": 0.5}],
	"call_low": ["boss", 0.5, {"w": "saw", "f0": 55.0, "f1": 38.0, "dur": 1.6, "vol": 0.45, "a": 0.25, "vib": 3.0, "vd": 0.08}, {"w": "sine", "f0": 110.0, "f1": 70.0, "dur": 1.6, "vol": 0.35, "a": 0.25}],
	"gust": ["boss", 0.1, {"w": "noise", "dur": 0.9, "vol": 0.55, "lp": 0.06, "a": 0.25}, {"w": "noise", "dur": 0.5, "vol": 0.3, "lp": 0.3, "a": 0.05, "d": 0.3}],
	"thunder": ["boss", 0.1, {"w": "noise", "dur": 0.12, "vol": 0.8, "lp": 0.9}, {"w": "noise", "dur": 1.6, "vol": 0.6, "lp": 0.05, "d": 0.05}, {"w": "sine", "f0": 60.0, "f1": 28.0, "dur": 1.4, "vol": 0.6, "d": 0.05}],
	"breach": ["boss", 0.2, {"w": "noise", "dur": 1.0, "vol": 0.6, "lp": 0.1, "a": 0.08}, {"w": "sine", "f0": 45.0, "f1": 120.0, "dur": 0.9, "vol": 0.6, "a": 0.1}],
	"whistle": ["boss", 0.2, {"w": "sine", "f0": 700.0, "f1": 1500.0, "dur": 1.1, "vol": 0.14, "a": 0.6, "vib": 9.0, "vd": 0.02}, {"w": "noise", "dur": 1.1, "vol": 0.25, "lp": 0.2, "a": 0.7}],
	"wall": ["boss", 0.0, {"w": "sine", "f0": 160.0, "f1": 60.0, "dur": 0.3, "vol": 0.6}, {"w": "square", "f0": 320.0, "f1": 200.0, "dur": 0.15, "vol": 0.3}],
	"bounce": ["boss", 0.05, {"w": "square", "f0": 230.0, "f1": 110.0, "dur": 0.12, "vol": 0.4}, {"w": "noise", "dur": 0.06, "vol": 0.3, "lp": 0.5}],
	"crack": ["boss", 0.0, {"w": "noise", "dur": 0.12, "vol": 0.55, "lp": 0.7}, {"w": "square", "f0": 420.0, "f1": 150.0, "dur": 0.1, "vol": 0.3}],
	"stunned": ["boss", 0.0, {"w": "noise", "dur": 0.35, "vol": 0.5, "lp": 0.5}, {"w": "sine", "f0": 620.0, "dur": 0.9, "vol": 0.22, "vib": 6.0, "vd": 0.3, "d": 0.1}],
	"phase2": ["boss", 0.0, {"w": "saw", "f0": 60.0, "f1": 130.0, "dur": 1.0, "vol": 0.5, "vib": 5.0, "vd": 0.15}],
	"rumble": ["boss", 0.0, {"w": "saw", "f0": 45.0, "f1": 70.0, "dur": 0.9, "vol": 0.5, "vib": 11.0, "vd": 0.2, "a": 0.1}, {"w": "noise", "dur": 0.8, "vol": 0.35, "lp": 0.08, "a": 0.1}],
	"sizzle": ["boss", 0.3, {"w": "noise", "dur": 0.45, "vol": 0.3, "lp": 0.0, "a": 0.03}],
	"vent": ["boss", 0.0, {"w": "noise", "dur": 0.5, "vol": 0.45, "lp": 0.25, "a": 0.02}, {"w": "sine", "f0": 300.0, "f1": 900.0, "dur": 0.35, "vol": 0.25}],
	"burp": ["boss", 0.0, {"w": "saw", "f0": 140.0, "f1": 55.0, "dur": 0.35, "vol": 0.5, "vib": 25.0, "vd": 0.15}],
	"split": ["boss", 0.05, {"w": "sine", "f0": 520.0, "f1": 140.0, "dur": 0.22, "vol": 0.5, "vib": 30.0, "vd": 0.2}, {"w": "noise", "dur": 0.12, "vol": 0.3, "lp": 0.6}],
	"pop": ["boss", 0.04, {"w": "sine", "f0": 700.0, "f1": 1500.0, "dur": 0.09, "vol": 0.45}, {"w": "noise", "dur": 0.05, "vol": 0.25, "lp": 0.3}],
	"squish": ["boss", 0.08, {"w": "sine", "f0": 160.0, "f1": 60.0, "dur": 0.18, "vol": 0.45, "vib": 20.0, "vd": 0.2}, {"w": "noise", "dur": 0.1, "vol": 0.2, "lp": 0.7}],
	"merge": ["boss", 0.0, {"w": "sine", "f0": 140.0, "f1": 420.0, "dur": 0.45, "vol": 0.5, "vib": 14.0, "vd": 0.25}, {"w": "sine", "f0": 280.0, "f1": 840.0, "dur": 0.4, "vol": 0.2, "d": 0.05}],
	"draw": ["boss", 0.0, {"w": "noise", "dur": 0.3, "vol": 0.25, "lp": 0.8, "a": 0.15}, {"w": "sine", "f0": 900.0, "f1": 1300.0, "dur": 0.3, "vol": 0.08, "a": 0.15}],
	"glint": ["boss", 0.0, {"w": "sine", "f0": 2600.0, "dur": 0.16, "vol": 0.3, "vib": 30.0, "vd": 0.01}, {"w": "sine", "f0": 3900.0, "dur": 0.1, "vol": 0.15}],
	"slash": ["boss", 0.03, {"w": "noise", "dur": 0.14, "vol": 0.45, "lp": 0.75, "a": 0.03}, {"w": "sine", "f0": 1200.0, "f1": 500.0, "dur": 0.12, "vol": 0.12}],
	"clang": ["boss", 0.0, {"w": "square", "f0": 1900.0, "f1": 1700.0, "dur": 0.18, "vol": 0.3, "vib": 40.0, "vd": 0.02}, {"w": "sine", "f0": 2850.0, "dur": 0.4, "vol": 0.25}, {"w": "noise", "dur": 0.05, "vol": 0.35}],
	"grab_warn": ["boss", 0.0, {"w": "saw", "f0": 440.0, "dur": 0.12, "vol": 0.35}, {"w": "saw", "f0": 440.0, "dur": 0.12, "vol": 0.35, "d": 0.18}],
	"grab_hit": ["boss", 0.0, {"w": "sine", "f0": 110.0, "f1": 45.0, "dur": 0.4, "vol": 0.8}, {"w": "noise", "dur": 0.2, "vol": 0.5, "lp": 0.3}],
	"posture_break": ["boss", 0.0, {"w": "noise", "dur": 0.4, "vol": 0.55, "lp": 0.6}, {"w": "square", "f0": 300.0, "f1": 80.0, "dur": 0.4, "vol": 0.3}],
	"finisher": ["boss", 0.0, {"w": "sine", "f0": 90.0, "f1": 35.0, "dur": 0.7, "vol": 0.9}, {"w": "sine", "f0": 1760.0, "dur": 0.5, "vol": 0.25, "d": 0.05}, {"w": "noise", "dur": 0.3, "vol": 0.5, "lp": 0.4}],
	"danger": ["boss", 0.0, {"w": "square", "f0": 1320.0, "f1": 1760.0, "dur": 0.09, "vol": 0.3, "a": 0.004}, {"w": "square", "f0": 1760.0, "dur": 0.14, "vol": 0.28, "d": 0.1}],
	"boss_death": ["boss", 0.0, {"w": "square", "f0": 523.0, "dur": 0.1, "vol": 0.3}, {"w": "square", "f0": 659.0, "dur": 0.1, "vol": 0.3, "d": 0.1}, {"w": "square", "f0": 784.0, "dur": 0.1, "vol": 0.3, "d": 0.2}, {"w": "square", "f0": 1046.0, "dur": 0.45, "vol": 0.3, "d": 0.3}, {"w": "noise", "dur": 0.5, "vol": 0.4, "lp": 0.3}],
	"shrike_call": ["boss", 0.6, {"w": "sine", "f0": 1900.0, "f1": 2500.0, "dur": 0.09, "vol": 0.22, "vib": 40.0, "vd": 0.03}, {"w": "sine", "f0": 1900.0, "f1": 2600.0, "dur": 0.09, "vol": 0.22, "d": 0.16, "vib": 40.0, "vd": 0.03}, {"w": "noise", "dur": 0.08, "vol": 0.08, "lp": 0.8, "d": 0.16}],
	"shrike_alert": ["boss", 0.3, {"w": "saw", "f0": 2400.0, "f1": 3200.0, "dur": 0.22, "vol": 0.22, "vib": 55.0, "vd": 0.05}, {"w": "square", "f0": 1200.0, "f1": 1600.0, "dur": 0.2, "vol": 0.12}],
	"flask": ["boss", 0.2, {"w": "sine", "f0": 220.0, "f1": 330.0, "dur": 0.12, "vol": 0.35}, {"w": "sine", "f0": 240.0, "f1": 360.0, "dur": 0.12, "vol": 0.35, "d": 0.3}, {"w": "sine", "f0": 260.0, "f1": 400.0, "dur": 0.14, "vol": 0.35, "d": 0.62}],
	"flare": ["boss", 0.1, {"w": "noise", "dur": 0.9, "vol": 0.35, "lp": 0.55, "a": 0.05}, {"w": "sine", "f0": 900.0, "f1": 300.0, "dur": 0.3, "vol": 0.2}],
	# ui / run
	"beep": ["ui", 0.0, {"w": "square", "f0": 660.0, "dur": 0.12, "vol": 0.28}],
	"go": ["ui", 0.0, {"w": "square", "f0": 990.0, "dur": 0.3, "vol": 0.32}, {"w": "square", "f0": 1485.0, "dur": 0.3, "vol": 0.12}],
	"win": ["ui", 0.0, {"w": "square", "f0": 784.0, "dur": 0.12, "vol": 0.25}, {"w": "square", "f0": 988.0, "dur": 0.12, "vol": 0.25, "d": 0.13}, {"w": "square", "f0": 1175.0, "dur": 0.12, "vol": 0.25, "d": 0.26}, {"w": "square", "f0": 1568.0, "dur": 0.5, "vol": 0.28, "d": 0.39, "vib": 6.0, "vd": 0.01}],
	"lose": ["ui", 0.0, {"w": "saw", "f0": 392.0, "f1": 370.0, "dur": 0.28, "vol": 0.25}, {"w": "saw", "f0": 370.0, "f1": 349.0, "dur": 0.28, "vol": 0.25, "d": 0.3}, {"w": "saw", "f0": 349.0, "f1": 330.0, "dur": 0.28, "vol": 0.25, "d": 0.6}, {"w": "saw", "f0": 330.0, "f1": 300.0, "dur": 0.8, "vol": 0.25, "d": 0.9, "vib": 5.0, "vd": 0.03}],
	"mark": ["ui", 0.0, {"w": "sine", "f0": 1200.0, "dur": 0.05, "vol": 0.25}, {"w": "sine", "f0": 1600.0, "dur": 0.06, "vol": 0.25, "d": 0.06}],
	# NPCs (the talk panel and the Real Estate Consultant)
	"oof": ["boss", 0.0, {"w": "sine", "f0": 260.0, "f1": 140.0, "dur": 0.18, "vol": 0.4}, {"w": "noise", "dur": 0.06, "vol": 0.15}],
	"squeak": ["boss", 0.0, {"w": "sine", "f0": 1300.0, "f1": 2300.0, "dur": 0.16, "vol": 0.3, "vib": 32.0, "vd": 0.06}, {"w": "sine", "f0": 2300.0, "f1": 1700.0, "dur": 0.12, "vol": 0.2, "d": 0.14}],
	# an enemy staggered by a hook punch: little tweets going round (Critter.show_stagger)
	"dazed": ["boss", 0.0, {"w": "sine", "f0": 2100.0, "f1": 2600.0, "dur": 0.06, "vol": 0.13}, {"w": "sine", "f0": 1800.0, "f1": 2300.0, "dur": 0.06, "vol": 0.11, "d": 0.11}, {"w": "sine", "f0": 2000.0, "f1": 2500.0, "dur": 0.06, "vol": 0.09, "d": 0.22}, {"w": "sine", "f0": 1700.0, "f1": 2200.0, "dur": 0.07, "vol": 0.07, "d": 0.33}],
	# the leprechaun park: a giggle (three quick rising hiccups) and a puff of coins
	"giggle": ["boss", 0.12, {"w": "sine", "f0": 900.0, "f1": 1250.0, "dur": 0.07, "vol": 0.22, "vib": 30.0, "vd": 0.05}, {"w": "sine", "f0": 1000.0, "f1": 1400.0, "dur": 0.07, "vol": 0.22, "d": 0.1, "vib": 30.0, "vd": 0.05}, {"w": "sine", "f0": 1150.0, "f1": 1600.0, "dur": 0.09, "vol": 0.2, "d": 0.2, "vib": 30.0, "vd": 0.05}],
	"coins": ["boss", 0.05, {"w": "square", "f0": 2100.0, "dur": 0.05, "vol": 0.12}, {"w": "square", "f0": 2800.0, "dur": 0.06, "vol": 0.12, "d": 0.05}, {"w": "sine", "f0": 3300.0, "dur": 0.12, "vol": 0.1, "d": 0.1}, {"w": "sine", "f0": 2500.0, "dur": 0.1, "vol": 0.08, "d": 0.17}, {"w": "noise", "dur": 0.06, "vol": 0.1, "lp": 0.95}],
	# conditions and reactions (docs/conditions.md)
	"ignite": ["weapon", 0.1, {"w": "noise", "dur": 0.35, "vol": 0.4, "lp": 0.35, "a": 0.04}, {"w": "saw", "f0": 140.0, "f1": 220.0, "dur": 0.25, "vol": 0.12}],
	"douse": ["weapon", 0.1, {"w": "noise", "dur": 0.5, "vol": 0.35, "lp": 0.75, "a": 0.02}],
	"zap": ["weapon", 0.08, {"w": "square", "f0": 2600.0, "f1": 900.0, "dur": 0.08, "vol": 0.18, "vib": 60.0, "vd": 0.2}, {"w": "noise", "dur": 0.06, "vol": 0.3, "lp": 0.9}],
	"chill": ["weapon", 0.1, {"w": "sine", "f0": 2400.0, "f1": 1800.0, "dur": 0.2, "vol": 0.14, "vib": 20.0, "vd": 0.02}],
	"freeze": ["weapon", 0.1, {"w": "noise", "dur": 0.2, "vol": 0.3, "lp": 0.85}, {"w": "sine", "f0": 3200.0, "f1": 2200.0, "dur": 0.3, "vol": 0.16, "vib": 25.0, "vd": 0.03}],
	"shatter": ["weapon", 0.05, {"w": "noise", "dur": 0.25, "vol": 0.55, "lp": 0.92}, {"w": "square", "f0": 3400.0, "f1": 1500.0, "dur": 0.15, "vol": 0.18}, {"w": "sine", "f0": 160.0, "f1": 60.0, "dur": 0.25, "vol": 0.4}],
	"splat": ["weapon", 0.08, {"w": "noise", "dur": 0.12, "vol": 0.4, "lp": 0.2}, {"w": "sine", "f0": 220.0, "f1": 90.0, "dur": 0.1, "vol": 0.25}],
	"marked": ["weapon", 0.08, {"w": "sine", "f0": 1500.0, "dur": 0.06, "vol": 0.2}, {"w": "sine", "f0": 2250.0, "dur": 0.1, "vol": 0.16, "d": 0.05}],
	"flare_up": ["weapon", 0.05, {"w": "noise", "dur": 0.6, "vol": 0.6, "lp": 0.25, "a": 0.02}, {"w": "sine", "f0": 90.0, "f1": 45.0, "dur": 0.5, "vol": 0.5}],
	"steam": ["weapon", 0.1, {"w": "noise", "dur": 0.9, "vol": 0.35, "lp": 0.88, "a": 0.05}],
	"chain": ["weapon", 0.05, {"w": "saw", "f0": 1800.0, "f1": 400.0, "dur": 0.18, "vol": 0.16, "vib": 80.0, "vd": 0.3}, {"w": "noise", "dur": 0.1, "vol": 0.3, "lp": 0.95}],
	"title_up": ["ui", 0.0, {"w": "square", "f0": 392.0, "dur": 0.1, "vol": 0.2}, {"w": "square", "f0": 523.0, "dur": 0.1, "vol": 0.2, "d": 0.1}, {"w": "saw", "f0": 659.0, "f1": 520.0, "dur": 0.5, "vol": 0.2, "d": 0.2, "vib": 7.0, "vd": 0.04}],
}

## What each boss attack sounds like when it starts (its telegraph).
const ATTACK_SOUND := {
	&"volley": "windup", &"shockwave": "windup_low", &"charge": "charge_windup",
	&"spiral": "spin_up", &"ring": "windup", &"gold": "gold", &"ricochet": "spin_up",
	&"rings": "rumble", &"sweep": "rumble", &"flood": "rumble", &"spit": "windup",
	&"spray": "windup", &"stomp": "charge_windup", &"rally": "windup_low",
	&"lunge": "draw", &"combo": "windup_low", &"daggers": "windup", &"leap": "charge_windup", &"grab": "grab_warn", &"spin": "spin_up",
	&"drift": "windup_low", &"pounce": "charge_windup",
	&"reform": "spin_up", &"quake": "charge_windup", &"barrage": "windup", &"dive": "windup", &"engulf": "rumble",
	&"cleave": "draw", &"flurry": "windup_low", &"rush": "draw",
	&"swoop": "call", &"strafe": "windup", &"gust": "windup_low", &"smash": "call_low", &"remoras": "call", &"breach": "call_low",
	&"bank": "windup_low", &"shake": "whistle", &"spines": "windup", &"plunge": "call_low",
}

var _streams := {}
var _pending: Array = []
var _last_play := {}
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _bound_player: Node
var _bound_boss: Node
var _bound_run: Node
var _sound_vol := {}     ## per-sound volume (0 = muted), shown in the Lab under each category
var _sound_pitch := {}   ## per-sound pitch
var _def_streams := {}   ## SoundDef instance id -> its synthesized recipe (fight kit sounds)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool2d.append(p)
	for i in 10:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 18.0          # stays loud across the arena, but you can hear where
		p3.max_db = 3.0
		p3.panning_strength = 1.0
		add_child(p3)
		_pool3d.append(p3)
	_pending = BANK.keys()


func _process(_delta: float) -> void:
	# Build a few sounds per frame so startup doesn't hitch.
	var budget := Time.get_ticks_usec() + 3000
	while not _pending.is_empty() and Time.get_ticks_usec() < budget:
		var n: String = _pending.pop_back()
		if not _streams.has(n):
			_streams[n] = _build(BANK[n])
	_bind()


# ---------------------------------------------------------------- play

## Play a sound by name; at = world position for positional (boss) sounds.
func play(sound: String, at: Variant = null, gain := 1.0, pitch := 1.0) -> void:
	if Fx.mirror > 0 and at is Vector3:   # (online, host: an enemy's sound, heard by friends too)
		Net.mirror_fx("sound", [sound, at, gain, pitch])
	if not enabled or not BANK.has(sound):
		return
	var spec: Array = BANK[sound]
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(sound, -9.0)) < float(spec[1]):
		return
	_last_play[sound] = now
	if not _streams.has(sound):
		_streams[sound] = _build(spec)
	var vol := volume * gain * float(get(String(spec[0]) + "_volume")) * float(_sound_vol.get(sound, 1.0))
	if vol <= 0.001:
		return
	var db := linear_to_db(vol)
	var ps := pitch * float(_sound_pitch.get(sound, 1.0)) * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	if at is Vector3 and get_viewport().get_camera_3d() != null:
		var p3 := _free3d()
		p3.stream = _streams[sound]
		p3.volume_db = db
		p3.pitch_scale = ps
		p3.global_position = at
		p3.play()
	else:
		var p := _free2d()
		p.stream = _streams[sound]
		p.volume_db = db
		p.pitch_scale = ps
		p.play()


## Play a SoundDef (fight kit data: a file, a recipe of layers, or one of BANK's names), as
## a boss sound. A recipe is synthesized once and kept.
func play_def(d: SoundDef, at: Variant = null, gain := 1.0, pitch := 1.0) -> void:
	if d == null or not d.is_set():
		return
	if d.file == null and d.layers.is_empty():
		play(d.named, at, gain * d.volume, pitch * d.pitch)
		return
	if not enabled:
		return
	var stream: AudioStream = d.file
	if stream == null:
		var key := d.get_instance_id()
		if not _def_streams.has(key):
			var spec: Array = ["boss", 0.0]
			for l in d.layers:
				if l != null:
					spec.append(l.to_recipe())
			_def_streams[key] = _build(spec)
		stream = _def_streams[key]
	var vol := volume * gain * d.volume * boss_volume
	if vol <= 0.001:
		return
	var ps := pitch * d.pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	if at is Vector3 and get_viewport().get_camera_3d() != null:
		var p3 := _free3d()
		p3.stream = stream
		p3.volume_db = linear_to_db(vol)
		p3.pitch_scale = ps
		p3.global_position = at
		p3.play()
	else:
		var p := _free2d()
		p.stream = stream
		p.volume_db = linear_to_db(vol)
		p.pitch_scale = ps
		p.play()


func _free2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	return _pool2d[randi() % _pool2d.size()]   # all busy: steal one


func _free3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	return _pool3d[randi() % _pool3d.size()]


# ---------------------------------------------------------------- lab: one volume + pitch per sound

const CATEGORY_TITLE := {"weapon": "Gun sounds", "player": "Player sounds", "boss": "Boss sounds (all bosses)", "ui": "UI + run sounds"}
## Boss sounds only one boss makes get that boss's own group in the Lab.
const BOSS_OF_SOUND := {
	"wall": "BONK",
	"gold": "SPINDL", "bounce": "SPINDL", "crack": "SPINDL",
	"rumble": "MOLTO", "sizzle": "MOLTO", "vent": "MOLTO", "burp": "MOLTO",
	"split": "GLOOP", "pop": "GLOOP", "squish": "GLOOP", "merge": "GLOOP",
	"draw": "PIQUE", "glint": "PIQUE", "slash": "PIQUE", "clang": "PIQUE", "grab_warn": "PIQUE",
	"grab_hit": "PIQUE", "posture_break": "PIQUE", "finisher": "PIQUE",
	"rev": "DROMO", "skid": "DROMO", "clash": "DROMO",
	"call": "ARGOSY", "call_low": "ARGOSY", "gust": "ARGOSY", "thunder": "ARGOSY", "breach": "ARGOSY", "whistle": "ARGOSY",
	"shrike_call": "SHRIKE", "shrike_alert": "SHRIKE", "flask": "SHRIKE", "flare": "SHRIKE",
}


## Lab groups in order: [title, [sound, ...]].
func sound_groups() -> Array:
	var out := []
	for cat: String in CATEGORY_TITLE:
		var own := []
		for sound: String in BANK:
			if BANK[sound][0] == cat and not BOSS_OF_SOUND.has(sound):
				own.append(sound)
		out.append([CATEGORY_TITLE[cat], own])
		if cat == "boss":
			for boss: String in Modes.boss_names():
				out.append(["%s sounds" % boss, BANK.keys().filter(func(k: String) -> bool: return BOSS_OF_SOUND.get(k, "") == boss)])
	return out


func _get_property_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Array in sound_groups():
		out.append({"name": g[0], "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP, "hint_string": ""})
		for sound: String in g[1]:
			for kind: String in ["vol", "pitch"]:
				out.append({"name": "%s_%s" % [sound, kind], "type": TYPE_FLOAT, "hint": PROPERTY_HINT_RANGE,
					"hint_string": "0,2,0.01" if kind == "vol" else "0.25,3,0.01",
					"usage": PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE})
	return out


func _get(property: StringName) -> Variant:
	var p := String(property)
	if p.ends_with("_vol") and BANK.has(p.trim_suffix("_vol")):
		return float(_sound_vol.get(p.trim_suffix("_vol"), 1.0))
	if p.ends_with("_pitch") and BANK.has(p.trim_suffix("_pitch")):
		return float(_sound_pitch.get(p.trim_suffix("_pitch"), 1.0))
	return null


func _set(property: StringName, value: Variant) -> bool:
	var p := String(property)
	if p.ends_with("_vol") and BANK.has(p.trim_suffix("_vol")):
		_sound_vol[p.trim_suffix("_vol")] = float(value)
		return true
	if p.ends_with("_pitch") and BANK.has(p.trim_suffix("_pitch")):
		_sound_pitch[p.trim_suffix("_pitch")] = float(value)
		return true
	return false


## The Lab puts a play button on these rows.
## What a per-sound knob does, for the Lab's description line.
func lab_knob_doc(prop: String) -> String:
	var snd := lab_preview_sound(prop)
	if snd == "":
		return ""
	var nice := snd.replace("_", " ")
	if prop.ends_with("_vol"):
		return "volume of the \"%s\" sound (1 = normal, 0 = silent); press ▶ to hear it" % nice
	return "pitch of the \"%s\" sound (1 = normal, higher = higher and shorter); press ▶ to hear it" % nice


func lab_preview_sound(prop: String) -> String:
	for suf: String in ["_vol", "_pitch"]:
		if prop.ends_with(suf) and BANK.has(prop.trim_suffix(suf)):
			return prop.trim_suffix(suf)
	return ""


# ---------------------------------------------------------------- synth

func _build(spec: Array) -> AudioStreamWAV:
	var total := 0.0
	for i in range(2, spec.size()):
		var l: Dictionary = spec[i]
		total = maxf(total, float(l.get("d", 0.0)) + float(l["dur"]))
	var n := int(total * RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(2, spec.size()):
		_mix_layer(buf, spec[i])
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s := tanh(buf[i] * 1.2)   # soft clip
		bytes.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _mix_layer(buf: PackedFloat32Array, l: Dictionary) -> void:
	var w: String = l["w"]
	var f0: float = l.get("f0", 440.0)
	var f1: float = l.get("f1", f0)
	var dur: float = l["dur"]
	var vol: float = l.get("vol", 0.3)
	var att: float = maxf(l.get("a", 0.004), 0.001)
	var start := int(float(l.get("d", 0.0)) * RATE)
	var vib: float = l.get("vib", 0.0)
	var vd: float = l.get("vd", 0.0)
	var lp: float = l.get("lp", 0.0)
	var count := int(dur * RATE)
	var phase := 0.0
	var prev := 0.0
	for i in count:
		var idx := start + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		var k := t / dur
		var f := f0 * pow(f1 / f0, k)
		if vib > 0.0:
			f *= 1.0 + sin(TAU * vib * t) * vd
		phase = fmod(phase + f / RATE, 1.0)
		var s := 0.0
		match w:
			"sine":
				s = sin(TAU * phase)
			"square":
				s = 1.0 if phase < 0.5 else -1.0
			"saw":
				s = phase * 2.0 - 1.0
			"tri":
				s = 1.0 - absf(phase * 4.0 - 2.0)
			"noise":
				s = randf_range(-1.0, 1.0)
				s = lerpf(s, prev, lp)
				prev = s
		var env := minf(t / att, 1.0) * pow(1.0 - k, 2.0)
		buf[idx] += s * env * vol


# ---------------------------------------------------------------- listening

## (Re)connect to the scene's player / boss / run after every load.
func _bind() -> void:
	if is_instance_valid(_bound_player):
		return
	var player := Players.local()
	if player == null:
		return
	_bound_player = player
	player.jumped.connect(func() -> void: play("jump"))
	player.double_jumped.connect(func() -> void: play("jump", null, 0.8, 1.45))
	player.dashed.connect(func() -> void: play("dash"))
	player.mantled.connect(func() -> void:
		if player.mantle.mantle_feel:
			play("mantle"))
	player.perfect_dodged.connect(func() -> void: play("perfect_dodge"))
	player.landed.connect(func(fall: float) -> void:
		if fall > 6.0:
			play("land", null, clampf(fall / 20.0, 0.3, 1.0)))
	player.slammed.connect(func(_fall: float) -> void: play("slam"))
	player.hurt.connect(func(_a: float) -> void: if not player.last_hit_soft: play("hurt"))
	player.died.connect(func() -> void: play("death"))
	player.hit_confirmed.connect(_on_hit)
	var gun := player.gun
	if gun != null:
		gun.fired.connect(func() -> void: _on_fired(gun))
		# Charging (its WeaponDef's charge sounds): a hum that climbs with the charge, a ping when full.
		var hum := [""]   # (the one playing, to stop it: the weapon may change mid-charge)
		gun.charge_started.connect(func() -> void:
			var d := gun.def()
			hum[0] = d.charge_sound if d != null else ""
			if hum[0] != "":
				play(hum[0], null, 1.0, 0.8 / maxf(gun.stats.charge_time, 0.05)))
		gun.charge_full.connect(func() -> void:
			var d := gun.def()
			if d != null and d.charge_full_sound != "":
				play(d.charge_full_sound))
		gun.charge_ended.connect(func() -> void:
			if hum[0] != "":
				stop(hum[0])
			hum[0] = "")
		gun.hit_confirmed.connect(_on_hit)
		# A gun with its own reload sounds plays them step by step (reload_cue); the rest click and beep.
		gun.reload_started.connect(func() -> void:
			if gun.def() == null or gun.def().reload_sounds.is_empty():
				play("reload"))
		gun.reload_cue.connect(func(sound: String) -> void: play(sound))
		gun.reloaded.connect(func(perfect: bool) -> void:
			if perfect:
				play("perfect")
			elif gun.def() == null or gun.def().reload_sounds.is_empty():
				play("reloaded"))
		gun.hot_reloaded.connect(func(_w: int) -> void: play("reloaded", null, 0.45, 1.15))   # quiet: it happened in the holster
		gun.jammed.connect(func() -> void: play("jam"))
	var melee := player.melee
	if melee != null:
		melee.punched.connect(func() -> void: play("punch"))
		melee.parried.connect(func(_n: int) -> void: play("parry"))
		melee.hook_punched.connect(func() -> void: play("slam"))
	var sword := player.sword
	if sword != null:   # whoosh pitched by your speed (faster = lower, heavier), a meaty hit, metal on walls
		sword.swung.connect(func(_step: int, power: float) -> void:
			play("swing_big" if sword.is_big() else "swing", null, clampf(0.7 + power * 0.25, 0.6, 1.3), lerpf(1.15, 0.85, clampf((power - 0.6) / 1.4, 0.0, 1.0))))
		# A kill rings out; each extra body in one slash (a dash through a crowd) pitches up.
		sword.slashed.connect(func(r: HitResult) -> void:
			var top := sword.top_heat(sword.swing_power())   # top speed: louder, deeper
			play("sword_kill" if r.killed else "sword_hit", null, 1.0 + 0.3 * top, (1.0 + 0.1 * clampi(sword.cut_count() - 1, 0, 5)) * lerpf(1.0, 0.8, top)))
		sword.clanged.connect(func() -> void: play("sword_clang"))
		sword.guard_raised.connect(func() -> void: play("guard_up"))
		sword.deflected.connect(func(_n: int, perfect: bool) -> void:
			if perfect:
				play("parry"))
		sword.blocked.connect(func(perfect: bool) -> void:
			if perfect:
				play("parry"))
		sword.block_landed.connect(func(kind: String, meter_left: float) -> void:   # each block its own sound; a low meter strains (higher the emptier)
			play("block_" + kind, null, 1.0, randf_range(0.94, 1.06))
			if meter_left < 0.35:
				play("guard_strain", null, 1.0, lerpf(1.0, 1.4, 1.0 - meter_left / 0.35)))
		sword.guard_broken.connect(func() -> void: play("guard_break"))
	var hook := player.grapple
	if hook != null:
		hook.fired.connect(func() -> void: play("hook_fire"))
		hook.attached.connect(func(_d: float) -> void: play("hook_hit"))
		hook.released.connect(func() -> void: play("hook_release"))
		hook.slingshot_fired.connect(func(_b: float) -> void: play("hook_release", null, 1.4, 1.7))
	var b := get_tree().get_first_node_in_group("boss") as BossBase
	_bound_boss = b
	if b != null:
		b.attack_started.connect(func(a: StringName) -> void:
			if ATTACK_SOUND.has(a):
				play(ATTACK_SOUND[a], b.global_position))
		b.cue.connect(func(c: StringName) -> void: play(String(c), b.global_position))
		b.phase_changed.connect(func(_p: int) -> void: play("phase2", b.global_position))
		b.defeated.connect(func() -> void: play("boss_death"))
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if n.has_signal("cue"):
			n.cue.connect(func(c: StringName) -> void: play(String(c), (n as Node3D).global_position))
	var run := get_tree().get_first_node_in_group("run") as Run
	_bound_run = run
	if run != null:
		run.countdown_tick.connect(func(n: int) -> void: play("go" if n <= 0 else "beep"))
		run.state_changed.connect(func(s: int) -> void:
			if s == Run.State.WON:
				play("win")
			elif s == Run.State.LOST:
				play("lose"))


## Each gun its own bang (its WeaponDef's shot_sounds): the shotgun booms then racks the
## pump, the rail cracks (a weak, early release is quieter and thinner).
func _on_fired(gun: Gun) -> void:
	play_shot(gun.def(), gun.charge)


## A weapon's shot sounds (yours: `at` null; a friend's: where they are).
func play_shot(d: WeaponDef, charge: float, at: Variant = null) -> void:
	if d == null:
		return
	for i in d.shot_sounds.size():
		if i == 0 and d.sound_by_charge:
			play(d.shot_sounds[i], at, lerpf(0.55, 1.0, charge), lerpf(1.3, 1.0, charge))
		else:
			play(d.shot_sounds[i], at)


## Cut a sound that's still playing (the rail hum when you let go or it's cancelled).
func stop(sound: String) -> void:
	if not _streams.has(sound):
		return
	for p in _pool2d:
		if p.playing and p.stream == _streams[sound]:
			p.stop()


func _on_hit(r: HitResult) -> void:
	if r.killed:
		play("kill")
	elif r.armored:
		play("armor")
	elif r.crit:
		play("crit")
	else:
		play("hit")
