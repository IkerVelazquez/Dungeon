extends Node2D

@export var card_scene: PackedScene

@export var attack_cooldown := 0.28
@export var projectile_speed := 420.0

@export_group("Probabilidades")
@export_range(0.0, 1.0) var joker_chance := 0.03

@onready var fire_point: Marker2D = $FirePoint
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var audio_player: AudioStreamPlayer2D = $AudioStreamPlayer2D

var can_attack := true


func attack() -> void:
	if not can_attack:
		return

	if card_scene == null:
		push_warning("Baraja Marcada no tiene card_scene.")
		return

	var player := GameManager.current_player

	if player == null:
		return

	if not player.has_method("get_aim_direction"):
		return

	var direction: Vector2 = player.get_aim_direction()

	if direction.length() <= 0.01:
		direction = Vector2.RIGHT

	can_attack = false

	throw_card(direction)

	if sprite.sprite_frames and sprite.sprite_frames.has_animation("attack"):
		sprite.play("attack")

	if audio_player.stream:
		audio_player.play()

	await get_tree().create_timer(attack_cooldown).timeout

	can_attack = true


func throw_card(direction: Vector2) -> void:
	var card = card_scene.instantiate()

	card.global_position = fire_point.global_position
	card.direction = direction.normalized()
	card.speed = projectile_speed

	card.card_type = roll_card_type()

	get_tree().current_scene.add_child(card)


func roll_card_type() -> int:
	# Joker tiene su propia probabilidad.
	if randf() <= joker_chance:
		return 4

	# Las cuatro cartas normales tienen la misma probabilidad.
	return randi_range(0, 3)
