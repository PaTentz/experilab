extends RefCounted
## What was asked for after "--" on the command line. The runner knows no other words: one it doesn't know stops it, so a
## typo never runs something else and says PASS.

const WORDS := {   ## every option, and what it does (tests/README.md)
	"--lab-defaults": "needed always: without it the Lab saves over the owner's own tuning",
	"--only=a,b": "only these sections",
	"--skip=a,b": "all but these",
	"--shard=2/4": "the second of four parts of about the same length (tests/section_times.txt)",
	"--alone": "only the sections that measure time and need the PC to themselves",
	"--main": "every section on the owner's MAIN preset",
	"--new-shots": "every section with the enemies' shots flying by the hundreds (the Lab's New Enemy Shots)",
	"--times": "how long each section took, slowest first",
	"--record-traces": "save the recordings of the moves anew instead of comparing with them",
	"--quiet-setup": "leave out the PASS lines of the start (another process prints them)",
	"--list": "only say which sections there are",
}

var only: PackedStringArray = []
var skip: PackedStringArray = []
var asked_for_some := false   ## --only was given (with nothing after it, it's a mistake, not "all")
var shard := 0                ## which part of them, from 1 (0: not split)
var shards := 1
var alone := false
var on_main := false
var new_shots := false
var times := false
var record_traces := false
var quiet_setup := false
var list := false
var mistakes: PackedStringArray = []


func _init(words: PackedStringArray) -> void:
	for word in words:
		var value := word.get_slice("=", 1)
		match word.get_slice("=", 0) + ("=" if word.contains("=") else ""):
			"--lab-defaults": pass
			"--only=":
				only.append_array(value.split(",", false))
				asked_for_some = true
			"--skip=": skip.append_array(value.split(",", false))
			"--shard=":
				shard = value.get_slice("/", 0).to_int()
				shards = value.get_slice("/", 1).to_int()
				if shard < 1 or shard > shards:
					mistakes.append("%s: it is --shard=<which part>/<how many parts>" % word)
			"--alone": alone = true
			"--main": on_main = true
			"--new-shots": new_shots = true
			"--times": times = true
			"--record-traces": record_traces = true
			"--quiet-setup": quiet_setup = true
			"--list": list = true
			_: mistakes.append("there is no option \"%s\". There are: %s" % [word, "  ".join(WORDS.keys())])
	if asked_for_some and only.is_empty():
		mistakes.append("--only= names no section")
