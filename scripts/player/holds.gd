class_name Holds
extends RefCounted
## Something others hold over you for a while (Player.safe, stays_down, falls_kill, fall_line): a fight, a level, a scene
## between two phases. Each holds and lets go of its own, so two at once never leave a wrong value behind, and your own
## settings (the Lab's) stay what they are. One that is gone without letting go holds nothing any more.

var _by: Dictionary[int, Variant] = {}   # who holds it (instance id) -> the value it holds, the latest last


## `who` holds it from now on (again: with another value).
func hold(who: Object, value: Variant = true) -> void:
	_by[who.get_instance_id()] = value


func let_go(who: Object) -> void:
	_by.erase(who.get_instance_id())


## Does anybody hold it now?
func on() -> bool:
	if not _by.is_empty():
		_forget_gone()
	return not _by.is_empty()


## The value of the one who took hold last; nobody holds it: `otherwise`.
func or_else(otherwise: Variant) -> Variant:
	return _by.values().back() if on() else otherwise


func _forget_gone() -> void:
	for id: int in _by.keys():
		if not is_instance_id_valid(id):
			_by.erase(id)
