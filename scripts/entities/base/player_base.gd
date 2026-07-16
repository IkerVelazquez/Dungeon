extends "res://scripts/entities/base/entity_base.gd"
class_name PlayerBase

@export var max_health_points := 8
@export var current_health_points := 8

@export var max_shield_points := 4
@export var current_shield_points := 4

@export var roll_cooldown: float = 1.0
@export var damage_cooldown := 1.5

var can_take_damage := true
var is_rolling: bool = false
var move_direction: Vector2 = Vector2.ZERO
var character_data: CharacterData = null

var melee_damage_multiplier := 1.0
var ranged_damage_multiplier := 1.0
var magic_damage_multiplier := 1.0

var melee_damage_taken_multiplier := 1.0
var projectile_damage_taken_multiplier := 1.0
var magic_damage_taken_multiplier := 1.0

signal player_stats_changed(
	current_health: int,
	max_health: int,
	current_shield: int,
	max_shield: int
)

signal player_died()
signal died_


func _ready() -> void:
	emit_stats_changed()
	var camera = get_tree().get_first_node_in_group("camera")
	if camera:
		camera.target = self

func take_damage(amount: int, damage_type: DamageType.Type = DamageType.Type.MELEE) -> void:
	if amount <= 0:
		return

	if not can_take_damage:
		return

	can_take_damage = false

	var final_amount := get_modified_incoming_damage(amount, damage_type)

	var remaining_damage: int = final_amount

	if current_shield_points > 0:
		var shield_damage: int = mini(current_shield_points, remaining_damage)
		current_shield_points -= shield_damage
		remaining_damage -= shield_damage

	if remaining_damage > 0:
		current_health_points -= remaining_damage
		current_health_points = maxi(current_health_points, 0)

	emit_stats_changed()

	if current_health_points <= 0:
		die()
		return

	await get_tree().create_timer(damage_cooldown).timeout
	can_take_damage = true

func get_modified_incoming_damage(amount: int, damage_type: DamageType.Type) -> int:
	var multiplier := 1.0

	match damage_type:
		DamageType.Type.MELEE:
			multiplier = melee_damage_taken_multiplier

		DamageType.Type.PROJECTILE:
			multiplier = projectile_damage_taken_multiplier

		DamageType.Type.MAGIC:
			multiplier = magic_damage_taken_multiplier

		DamageType.Type.TRUE:
			multiplier = 1.0

	return max(1, int(round(amount * multiplier)))
	
func heal(amount: int) -> void:
	current_health_points = min(current_health_points + amount, max_health_points)
	emit_stats_changed()


func recover_shield(amount: int) -> void:
	current_shield_points = min(current_shield_points + amount, max_shield_points)
	emit_stats_changed()


func emit_stats_changed() -> void:
	player_stats_changed.emit(
		current_health_points,
		max_health_points,
		current_shield_points,
		max_shield_points
	)

func apply_character_data(data: CharacterData) -> void:
	if data == null:
		return

	character_data = data

	var health_multiplier := 1.0 + data.health_bonus_percent / 100.0 - data.health_penalty_percent / 100.0
	var shield_multiplier := 1.0 + data.shield_bonus_percent / 100.0 - data.shield_penalty_percent / 100.0
	var speed_multiplier := 1.0 + data.speed_bonus_percent / 100.0 - data.speed_penalty_percent / 100.0

	max_health_points = max(1, int(round(data.base_health * health_multiplier)))
	current_health_points = max_health_points

	max_shield_points = max(0, int(round(data.base_shield * shield_multiplier)))
	current_shield_points = max_shield_points

	speed = max(10.0, data.base_speed * speed_multiplier)

	melee_damage_multiplier = max(0.1, 1.0 + data.melee_damage_bonus_percent / 100.0 - data.melee_damage_penalty_percent / 100.0)
	ranged_damage_multiplier = max(0.1, 1.0 + data.ranged_damage_bonus_percent / 100.0 - data.ranged_damage_penalty_percent / 100.0)
	magic_damage_multiplier = max(0.1, 1.0 + data.magic_damage_bonus_percent / 100.0 - data.magic_damage_penalty_percent / 100.0)

	melee_damage_taken_multiplier = get_taken_damage_multiplier(
		data.melee_resistance_percent,
		data.melee_resistance_penalty_percent
	)

	projectile_damage_taken_multiplier = get_taken_damage_multiplier(
		data.projectile_resistance_percent,
		data.projectile_resistance_penalty_percent
	)

	magic_damage_taken_multiplier = get_taken_damage_multiplier(
		data.magic_resistance_percent,
		data.magic_resistance_penalty_percent
	)

	emit_stats_changed()

func get_taken_damage_multiplier(resistance_percent: float, penalty_percent: float) -> float:
	var multiplier := 1.0 - resistance_percent / 100.0 + penalty_percent / 100.0
	return max(0.1, multiplier)
	
func die() -> void:
	player_died.emit()
	died_.emit()
	queue_free()


func handle_movement(delta: float) -> void:
	move_direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = move_direction * speed
	move_and_slide()
