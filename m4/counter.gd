extends "res://m3/counter.gd"

func _init() -> void:
	root = "user://m4/"

func new_journey(seed_value: int, wallet: int):
	return preload("res://m4/journey.gd").new(seed_value,wallet)
