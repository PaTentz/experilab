class_name FightGrade
extends Resource
## What one fight asks for its end letter (resources/style/fight_grades.tres, FightGrades).

## Its arena's scene file, without folder or ending ("blade_arena").
@export var arena := ""
## The sum of points that makes an S in it. More = harder to get a good letter.
@export_range(1.0, 100000.0, 50.0, "or_greater") var sum_for_s := 4000.0
## Win in this many seconds or faster and you get all of Time Points. Three times as long: none. Only for a fight with a boss.
@export_range(1.0, 3600.0, 1.0, "or_greater", "suffix:s") var good_time := 240.0
## The points a fast win gives.
@export_range(0.0, 10000.0, 10.0, "or_greater") var time_points := 1000.0
