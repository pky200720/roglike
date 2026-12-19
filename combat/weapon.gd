extends Node2D

signal cast(id: int)

const BEAD := preload("res://combat/Bead.tscn")
const INTERVAL := 0.50
var cooldown := 0.0
var shots := 0

func _physics_process(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)

func try_fire(player: CharacterBody2D, heading: Vector2) -> bool:
	if cooldown > 0.00001 or heading.is_zero_approx():
		return false
	cooldown = INTERVAL
	shots += 1
	var bead := BEAD.instantiate()
	bead.launch(player, heading, shots, damage_at(1))
	add_child(bead)
	cast.emit(shots)
	return true

static func damage_at(level: int, bonus := 0.0, scale := 1.0) -> int:
	var value := (20 + 2 * (level-1)) * (1.0+bonus) * scale
	return maxi(1, roundi(value)) if value > 0 else 0

func recall() -> void:
	for bead in get_children():
		bead.returning = true

func clear() -> void:
	for bead in get_children():
		remove_child(bead)
		bead.queue_free()
	shots = 0
	cooldown = 0
