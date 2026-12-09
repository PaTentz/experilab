class_name ArcadeWallet
extends RefCounted
## Your coins (Wallet), as an arcade game sees its money: get_money() / set_money(v) /
## currency_name(), the shape a game made to run on a host's money asks for (THREE LEMONS).
## The game says what you have after each bet and win; only the difference is paid or taken,
## so coins that came from elsewhere meanwhile (a kill online) are never overwritten.
## read_only: a machine nobody plays (the cabinet's idle screen): it has no coins in it (like a real
## cabinet nobody has fed) and never moves yours.

var read_only := false
var won := 0     ## paid to you this session (telemetry)
var lost := 0    ## taken from you this session
var _told := 0   ## what the game believes you have


func _init(only_look := false) -> void:
	read_only = only_look


func get_money() -> int:
	_told = 0 if read_only else Wallet.coins
	return _told


func set_money(v: int) -> void:
	var d := v - _told
	_told = v
	if read_only or d == 0:
		return
	if d > 0:
		won += d
		Wallet.earn(d)
	else:
		lost += Wallet.take(-d)


func currency_name() -> String:
	return "coins"
