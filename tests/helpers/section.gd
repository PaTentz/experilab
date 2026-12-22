extends RefCounted
## One row of a suite's sections(): a name to run it by, a line that says what it checks, and the checks themselves.
## Made with section(...) in a suite; the words after it (.on_main(), .after(), .alone()) say what else the runner has to know.

var name: String
var about: String        ## one line: what it checks (--list, and next to a FAIL)
var checks: Callable
var is_on_main := false
var is_alone := false
var goes_after := ""


func _init(its_name: String, its_about: String, its_checks: Callable) -> void:
	name = its_name
	about = its_about
	checks = its_checks


## About playing (a fight, an enemy, a level, moving): it runs on the owner's MAIN preset, the numbers every exe starts
## from. One that fails after MAIN was saved anew says something no longer works at the new numbers. A section about what
## one setting does stays on the scripts' own numbers.
func on_main() -> RefCounted:
	is_on_main = true
	return self


## It uses what the section `other` leaves behind: both run in the same process, in this order.
func after(other: String) -> RefCounted:
	goes_after = other
	return self


## It measures time, so nothing else may run beside it: a full run does it last, by itself.
func alone() -> RefCounted:
	is_alone = true
	return self
