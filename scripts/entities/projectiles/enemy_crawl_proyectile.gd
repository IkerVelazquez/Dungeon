extends Node2D

@export var speed := 220.0
@export var damage := 1
@export var lifetime := 4.0
@export var rotation_offset := PI / 2.0
@export var turn_speed := 5.0  # Qué tan rápido gira hacia el jugador

var direction := Vector2.UP
var target: Node2D = null
var hit_targets: Array[Node] = []

@onready var hitbox: Area2D = $Hitbox


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	update_rotation()

	await get_tree().create_timer(lifetime).timeout
	queue_free()


func _physics_process(delta: float) -> void:
	if target and is_instance_valid(target):
		var desired_direction = global_position.direction_to(target.global_position)

		# Interpolación para que gire suave (tipo Metal Slug)
		direction = direction.lerp(desired_direction, turn_speed * delta).normalized()

	global_position += direction * speed * delta
	update_rotation()


func update_rotation() -> void:
	if direction.length() <= 0.01:
		return

	rotation = direction.angle() + rotation_offset


func _on_hitbox_body_entered(body: Node2D) -> void:
	if hit_targets.has(body):
		return

	if body.is_in_group("player") and body.has_method("take_damage"):
		hit_targets.append(body)
		body.take_damage(damage, DamageType.Type.MAGIC)
		queue_free()
