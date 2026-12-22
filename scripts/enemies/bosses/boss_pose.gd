class_name BossPose
## Plays an animation of a boss's body that no move of his plays: what he does while a scene of his plays (coming in, between two phases).
## His body's AnimationPlayer (named "Anim", with his moves) needs them by these names:
##   WayIn (he comes in): in_stand, in_leap.
##   LastAct (he breaks the floor): end_limp, end_round, end_down.
##   Shed (he sheds his hide): end_limp.


## `id`, stretched to take `over` seconds.
static func play(who: Fighter, id: StringName, over: float) -> void:
	if who._anim == null or not who._anim.has_animation(id):
		push_warning("%s has no animation \"%s\": it stands still there" % [who.def.title if who.def != null else String(who.name), id])
		return
	who._anim.speed_scale = 1.0
	who._anim.stop()
	who._anim.play(id, -1, who._anim.get_animation(id).length / maxf(over, 0.05))
