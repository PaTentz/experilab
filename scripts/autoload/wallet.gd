extends Node
## Autoload "Wallet": your coins, the game's one currency. Kept on this PC (user://wallet.json),
## never lost (dying costs nothing). Today only enemies pay (each kind's "coins" knob in its
## Lab section, paid to whoever's hit killed it: online each player has their own wallet).
## Anything can pay into it (earn) or take from it (spend, take): the arcade machines bet it
## (ArcadeWallet), shops and rewards later.

const PATH := "user://wallet.json"

signal changed(coins: int, delta: int)   ## after every earn / spend (delta: + earned, - spent)

var coins := 0
var _save_file := true


func _ready() -> void:
	_save_file = not OS.get_cmdline_user_args().has("--lab-defaults")
	if _save_file and FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			coins = maxi(int((d as Dictionary).get("coins", 0)), 0)


## Get coins; `at` (a world point) shows a gold "+N" rising there.
func earn(amount: int, at: Variant = null) -> void:
	if amount <= 0:
		return
	coins += amount
	_save()
	changed.emit(coins, amount)
	if at is Vector3:
		Fx.coin_number(at, amount)


## Pay coins. False (and nothing taken) if there aren't enough.
func spend(amount: int) -> bool:
	if amount < 0 or amount > coins:
		return false
	if amount == 0:
		return true
	coins -= amount
	_save()
	changed.emit(coins, -amount)
	return true


## Take up to `amount`, as much as there is (a machine settling a bet it already showed); what
## was taken.
func take(amount: int) -> int:
	var n := clampi(amount, 0, coins)
	if n > 0:
		coins -= n
		_save()
		changed.emit(coins, -n)
	return n


func can_afford(amount: int) -> bool:
	return amount <= coins


func _save() -> void:
	if not _save_file:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"coins": coins}))
