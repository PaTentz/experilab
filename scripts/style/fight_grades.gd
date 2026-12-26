class_name FightGrades
extends Resource
## How many points a fight's end letter takes (docs/style_meter.md, "The end of a fight"), for each fight: made from real fights in it.

## The fights with numbers of their own.
@export var fights: Array[FightGrade] = []
## Every other fight.
@export var others: FightGrade
## What each letter takes, as a share of what S takes: D, C, B, A, S, SS, SSS, X (the meter's ranks, in their order).
@export var shares := PackedFloat32Array([0.0, 0.15, 0.35, 0.6, 1.0, 1.5, 2.2, 3.0])


func of(arena: String) -> FightGrade:
	for g in fights:
		if g != null and g.arena == arena:
			return g
	return others if others != null else FightGrade.new()


## Which of the meter's ranks this sum is there (0 = D).
func rank_of(sum: float, grade: FightGrade) -> int:
	var out := 0
	for i in shares.size():
		if sum >= shares[i] * grade.sum_for_s:
			out = i
	return out
