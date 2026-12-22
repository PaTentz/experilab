@icon("res://assets/editor_icons/player_part.svg")
class_name PlayerHead
extends Node3D
## Your eyes (the Head node in player.tscn, the camera hangs under it): how high they are standing, sliding, crouching and
## crawling, and how the view rocks while you crawl or reel. Its settings are the Player's (Lab: Movement > Your height).

@export var player: Player

var _getting_up := false   ## down, or not quite up again: the eyes move softly


## Every drawn frame, before your moves' own (Player._process: swimming asks how high the eyes are).
func frame(delta: float) -> void:
	_rock(delta)
	_height(delta)


## The view rolls a little with each pull along the ground, and rocks while you reel, fading as you come round.
func _rock(delta: float) -> void:
	if player.crawling:
		rotation.z = lerpf(rotation.z, sin(player.crawl_pull) * player.crawl_sway * 0.6, 1.0 - exp(-8.0 * delta))
	elif player.stagger_left > 0.0:
		rotation.z = sin(player.stagger_left * 18.0) * 0.07 * player.stagger_left / maxf(player.stagger_time, 0.01)
	elif rotation.z != 0.0:
		rotation.z = lerpf(rotation.z, 0.0, 1.0 - exp(-10.0 * delta))


func _height(delta: float) -> void:
	var eye := player.eye_slide if player.is_low() else player.eye_stand
	if player.crawling:
		eye = player.eye_crawl + sin(player.crawl_pull * 2.0) * player.crawl_sway
	if player.crawling or _getting_up:
		position.y = lerpf(position.y, eye, 1.0 - exp(-16.0 * delta))
		_getting_up = player.crawling or absf(position.y - eye) > 0.02
	elif player.slide.slide_view_time <= 0.0:
		position.y = eye
	else:
		position.y = move_toward(position.y, eye, absf(player.eye_stand - player.eye_slide) / player.slide.slide_view_time * delta)
