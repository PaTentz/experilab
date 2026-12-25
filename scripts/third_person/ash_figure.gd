class_name AshFigure
extends ThirdPersonFigure
## Ash, the second body you can play in third person (a trial; docs/design/second_body_talk.md): the hunter's bones and everything he can do, with armour,
## poses (resources/third_person/ash/poses/) and hair of her own (FlowingStrands).

@onready var hair: FlowingStrands = $Hair


func reach(delta: float) -> void:
	var at_once := _fresh
	super(delta)
	var to := figure.global_transform
	hair.flow(to * _head, to * _chest, delta, at_once)
