class_name FightScore
extends RefCounted
## The end of a fight in points (docs/style_meter.md): where they came from, line by line, then the sum and one letter for the
## whole fight. FightEnd shows it, FightRecords keeps your best.

const GRADES := "res://resources/style/fight_grades.tres"

var lines: Array = []      ## [[what, points]], only what isn't nothing; together they are the sum
var sum := 0
var rank := 0              ## among the meter's ranks (0 = D)
var letter := ""
var color := Color.WHITE


## This fight's, from your meter's numbers. Null: the meter is off, or counts the older way.
static func of(a: FightArena, player: Player) -> FightScore:
	if a == null or player == null or player.style == null or not player.style.on or not player.style.different_on:
		return null
	return make(player.style, a.scene_file_path.get_file().get_basename(), a.time if a.won and a.ended_boss and not a.only_phase else -1.0)


## `won_in`: seconds it took to win (below 0: you didn't, or time doesn't count there).
static func make(meter: StyleMeter, arena: String, won_in := -1.0) -> FightScore:
	var s := FightScore.new()
	var grades := BackgroundReader.here(GRADES) as FightGrades
	var grade := grades.of(arena)
	var stats := meter.fight_stats()
	var from: Dictionary = stats["from"]
	s._line("KILLS", from.get(StyleMeter.KILLS, 0.0))
	s._line("DAMAGE", from.get(StyleMeter.DAMAGE, 0.0))
	s._line("MOVES", from.get(StyleMeter.MOVES, 0.0))
	s._line("DIFFERENT THINGS", from.get(StyleMeter.DIFFERENT, 0.0))
	if won_in >= 0.0:
		s._line("TIME", grade.time_points * clampf(1.0 - (won_in - grade.good_time) / (2.0 * maxf(grade.good_time, 0.01)), 0.0, 1.0))
	s._line("HITS YOU TOOK", -minf(float(stats["hurt"]) * meter.hurt_cost, s.sum))   # (never below nothing)
	s.rank = mini(grades.rank_of(s.sum, grade), meter.book.ranks.size() - 1)
	var r := meter.book.ranks[s.rank]
	s.letter = r.letter
	s.color = r.color
	return s


func _line(what: String, points: float) -> void:
	var p := roundi(points)
	if p != 0:
		lines.append([what, p])
		sum += p


## 12400 -> "12,400".
static func written(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if n < 0 else "") + out
