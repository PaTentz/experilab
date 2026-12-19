extends "res://prototypes/ritual_loop/screens/ring.gd"
## At the butcher's, with your arms full: lay out your ring and burn what you can't carry.


func _init(main = null) -> void:
	super(main, true)


func _done() -> void:
	if g.run.too_many() > 0:
		g.play("no")
		return
	g.close_over()
