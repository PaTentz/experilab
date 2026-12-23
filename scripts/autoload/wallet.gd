extends Node
## Autoload "Wallet": your coins, the game's one currency. Kept on this PC (user://wallet.json), never lost: dying costs
## nothing, and online each player has their own. Today only the arcade machines bet and pay them (ArcadeWallet); anything
## can pay in (earn) or take out (spend, take).

const PATH := "user://wallet.json"

signal changed(coins: int, delta: int)   ## after every earn / spend (delta: + earned, - spent)

var coins := 0
var path := PATH   ## where they're saved (tests point it at a throwaway file)
var _save_file := not SafeFile.scripted_run()   # nothing of yours is read or written in a test or a tool's run


func _ready() -> void:
	if _save_file:
		_read()


## Get coins.
func earn(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	_save()
	changed.emit(coins, amount)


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


func _read() -> void:
	var saved: Variant = SafeFile.read_json(path)
	coins = maxi(int((saved as Dictionary).get("coins", 0)), 0) if saved is Dictionary else 0


func _save() -> void:
	if _save_file:
		SafeFile.write_text(path, JSON.stringify({"coins": coins}))
