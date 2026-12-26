class_name StyleBook
extends Resource
## The style meter's data (docs/style_meter.md): its ranks, the moves it names, the modifiers that
## stack on them. All editable in the Inspector: resources/style/style_book.tres.

## The ranks, lowest first (D up to X).
@export var ranks: Array[StyleRankDef] = []
## The moves it names.
@export var moves: Array[StyleMoveDef] = []
## The modifiers that stack on any move.
@export var mods: Array[StyleModDef] = []
## Freshness levels, freshest first (FRESH, USED, STALE, DEAD). Empty = no freshness.
@export var freshness: Array[StyleFreshDef] = []


## The moves for this event: the ones whose detail is in `details` if any; else the plain ones.
func moves_for(event: String, details: Array = []) -> Array[StyleMoveDef]:
	var exact: Array[StyleMoveDef] = []
	var plain: Array[StyleMoveDef] = []
	for m: StyleMoveDef in moves:
		if m == null or m.event != event:
			continue
		if m.detail == "":
			plain.append(m)
		elif details.has(m.detail):
			exact.append(m)
	return exact if not exact.is_empty() else plain


## What a plain hit's points are multiplied by for how you were moving (StyleModDef.on_hits).
func moving_mult(state: Variant, flags := -1) -> float:
	var out := 1.0
	for d: StyleModDef in mods:
		if d != null and d.on_hits and d.applies(state, flags):
			out *= d.mult
	return out


func move(id: StringName) -> StyleMoveDef:
	for m: StyleMoveDef in moves:
		if m != null and m.id == id:
			return m
	return null


## The freshness level for this much wear (null: no levels).
func fresh_level(wear: float) -> StyleFreshDef:
	for f: StyleFreshDef in freshness:
		if f != null and wear < f.wear_below:
			return f
	return freshness[freshness.size() - 1] if not freshness.is_empty() else null
