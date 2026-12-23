class_name KillLook
extends Resource
## How one kind of enemy dies (resources/fx/kills/): its burst (flash, ring, light, sparks, chunks, embers),
## its pieces, and what a sword, a fist and an explosion do to its body. One file per enemy
## (FighterFeel.kill, Target.kill); each is that enemy's own sections of the Lab, shared with nobody.

## What of these an enemy whose body stays (DeadBodyLook) has no use for; a section that isn't here: none of it.
const NOT_WITH_A_BODY := {
	"sword kill": ["burst_too", "gravity", "stay_time", "fade_out", "opacity"],
	"punch kill": ["gravity", "opacity", "break_at", "pieces_speed", "burst", "farthest", "longest_flight"],
}

## It bursts apart when it dies: the flash, the ring, the sparks and its pieces. Off: none of them.
@export var kill_bursts_enabled := true
## On = it explodes: hundreds of sparks, chunks and embers (their settings: "Big death explosion"). Off = the simple death: it breaks into its pieces with a small flash and a few sparks ("Kill sparks").
@export var big_explosion := false
## How big the white flash is (1 = 3 metres across). 0 = none.
@export_range(0.0, 20.0, 0.1) var kill_size := 1.0
## How solid the burst is (the flash, the ring and their light). 0 = gone.
@export_range(0.0, 1.0, 0.05) var kill_opacity := 1.0
## How long the burst takes to fade out: 1 = as normal (about 0.3 seconds), 2 = twice as long.
@export_range(0.1, 20.0, 0.1) var kill_fade_out := 1.0
## How strongly it lights up the place around it (1 = normal, 0 = not at all).
@export_range(0.0, 30.0, 0.1) var kill_light := 1.0
## How far the ring goes (1 = 4 metres). 0 = no ring.
@export_range(0.0, 20.0, 0.1) var kill_ring_size := 1.0
## How wide that ring is, as a share of its size: 0.02 = a thin line, 1 = filled to the middle.
@export_range(0.01, 1.0, 0.01) var kill_ring_width := 0.15
## How solid the pieces of its body are when it breaks apart. 0 = gone.
@export_range(0.0, 1.0, 0.05) var bits_opacity := 1.0
## How long those pieces lie around before they shrink away, in seconds (each one a little more or less).
@export_range(0.2, 30.0, 0.1) var body_piece_time := 1.5

## (each a section of its own in the Lab)
@export var bits: SparkLook        ## the simple death's few sparks
@export var sparks: SparkLook      ## these three: the big explosion's
@export var chunks: SparkLook
@export var embers: SparkLook
@export var cut: CleanCutLook      ## killed by a sword
@export var punch: PunchKillLook   ## killed by a fist
@export var burn: BurntKillLook    ## killed by an explosion
@export var body: DeadBodyLook     ## its body stays, to go on hitting (none: this one's never does)


## Its sections of the Lab, all under `title` (LabLayout: they sit with that enemy).
func lab_sections(title: String) -> Array:
	bits.only_with = {"%s: kill/kill_bursts_enabled" % title: [true], "%s: kill/big_explosion" % title: [false]}
	for big: SparkLook in [sparks, chunks, embers]:
		big.only_with = {"%s: kill/kill_bursts_enabled" % title: [true], "%s: kill/big_explosion" % title: [true]}
	var bursts := {"%s: kill/kill_bursts_enabled" % title: [true]}
	var with_bursts := {"burst_too": bursts, "pieces_speed": bursts, "burst": bursts}   # (all three only call or feed the kill's burst)
	var out := [] if body == null else [["%s: dead body" % title, [body], "Enemies", false]]
	var gone := {} if body == null else {"%s: dead body/enabled" % title: [false]}   # (a body that stays doesn't burst, burn, break or fade)
	for e: Array in [["kill", self], ["kill bits", bits], ["kill sparks", sparks], ["kill chunks", chunks], ["kill embers", embers],
			["sword kill", cut], ["punch kill", punch], ["explosion kill", burn]]:
		var needs := with_bursts.duplicate()
		if body != null:
			var stay_out: Array = NOT_WITH_A_BODY.get(e[0], [""])   # ("" = the whole section)
			for setting: String in stay_out:
				needs[setting] = LabKnobs.both(needs.get(setting, {}), gone)
		out.append(["%s: %s" % [title, e[0]], [e[1]], "Enemies", false, [], needs])
	return out


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {kill_bursts_enabled = [true]}, ["bits", "sparks", "chunks", "embers", "cut", "punch", "burn", "body"])
