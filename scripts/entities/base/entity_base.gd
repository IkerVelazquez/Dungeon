extends CharacterBody2D
# SIN class_name

@export var max_health: int = 100
@export var current_health: int = 100
@export var speed: float = 100.0

signal health_changed(new_health, max_health)
signal died()

func take_damage(amount: int) -> void:
	current_health -= amount
	health_changed.emit(current_health, max_health)
	if current_health <= 0:
		die()

func die() -> void:
	died.emit()
	queue_free()
